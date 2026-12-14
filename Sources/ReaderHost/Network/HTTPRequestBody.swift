import Foundation
import ReaderCoreBridge

struct EncodedHTTPBody {
    let data: Data
    let contentType: String?
}

enum HTTPRequestBody {
    static func encode(_ value: ReaderM1JSONValue?, charset: String,
                       limit: Int) throws -> EncodedHTTPBody? {
        guard let value else { return nil }
        switch value {
        case .null:
            return nil
        case .string(let text):
            return EncodedHTTPBody(
                data: try encodeText(text, charset: charset, limit: limit),
                contentType: nil
            )
        case .object(let object):
            return try encodeForm(object, charset: charset, limit: limit)
        default:
            throw invalid("HTTP body must be text, form fields, or multipart files")
        }
    }

    private static let budgetErrorMessage = "HTTP request body exceeds the 8 MiB budget"

    private static func encodeForm(_ object: [String: ReaderM1JSONValue],
                                   charset: String, limit: Int) throws -> EncodedHTTPBody {
        guard !object.isEmpty else {
            throw invalid("HTTP body object must contain fields or files")
        }
        guard object.keys.allSatisfy({ $0 == "fields" || $0 == "files" }) else {
            throw invalid("HTTP body contains an unknown field")
        }
        let fields = try pairs(object["fields"])
        guard let filesValue = object["files"] else {
            var body = Data()
            for (index, pair) in fields.enumerated() {
                if index > 0 { try appendByte(0x26, limit: limit, to: &body) }
                try appendPercentEncoded(pair.0, charset: charset, limit: limit, to: &body)
                try appendByte(0x3d, limit: limit, to: &body)
                try appendPercentEncoded(pair.1, charset: charset, limit: limit, to: &body)
            }
            return EncodedHTTPBody(
                data: body,
                contentType: "application/x-www-form-urlencoded; charset=\(charset)"
            )
        }
        return try encodeMultipart(fields: fields, filesValue: filesValue, charset: charset, limit: limit)
    }

    private static func encodeMultipart(
        fields: [(String, String)],
        filesValue: ReaderM1JSONValue,
        charset: String,
        limit: Int
    ) throws -> EncodedHTTPBody {
        let boundary = "ReaderBoundary-\(UUID().uuidString)"
        let closingBoundary = "--\(boundary)--\r\n"
        let closingBoundaryBytes = closingBoundary.utf8.count
        var body = Data()
        for (name, value) in fields {
            try validateMultipartToken(name)
            try append("--\(boundary)\r\n", limit: limit, to: &body)
            try append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n", limit: limit, to: &body)
            try append(try encodeBoundedText(value, charset: charset, remaining: limit - body.count), limit: limit, to: &body)
            try append("\r\n", limit: limit, to: &body)
        }
        guard closingBoundaryBytes <= limit - body.count else {
            throw invalid(budgetErrorMessage)
        }
        let plannedFiles = try planMultipartFiles(
            filesValue,
            boundary: boundary,
            availableBytes: limit - body.count - closingBoundaryBytes
        )
        let totalFileBytes = plannedFiles.reduce(0) { $0 + $1.totalBytes }
        body.reserveCapacity(body.count + totalFileBytes + closingBoundaryBytes)
        for file in plannedFiles {
            try append(file.header, limit: limit, to: &body)
            for value in file.values {
                try appendByte(try byteValue(value), limit: limit, to: &body)
            }
            try append("\r\n", limit: limit, to: &body)
        }
        try append(closingBoundary, limit: limit, to: &body)
        return EncodedHTTPBody(data: body, contentType: "multipart/form-data; boundary=\(boundary)")
    }

    private static func pairs(_ value: ReaderM1JSONValue?) throws -> [(String, String)] {
        guard let value else { return [] }
        guard case .array(let entries) = value else {
            throw invalid("HTTP form fields must be an array")
        }
        return try entries.map { entry in
            guard case .array(let pair) = entry, pair.count == 2,
                  case .string(let name) = pair[0],
                  case .string(let value) = pair[1] else {
                throw invalid("HTTP form field must contain two strings")
            }
            return (name, value)
        }
    }

    private struct PlannedMultipartFile {
        let header: String
        let values: [ReaderM1JSONValue]
        let totalBytes: Int
    }

    private static func planMultipartFiles(
        _ value: ReaderM1JSONValue,
        boundary: String,
        availableBytes: Int
    ) throws -> [PlannedMultipartFile] {
        guard case .array(let entries) = value else {
            throw invalid("HTTP multipart files must be an array")
        }
        var planned: [PlannedMultipartFile] = []
        planned.reserveCapacity(entries.count)
        var accumulatedBytes = 0
        for entry in entries {
            guard case .object(let object) = entry,
                  object.keys.allSatisfy({
                      ["fieldName", "filename", "contentType", "data", "filePath"].contains($0)
                  }),
                  case .string(let fieldName)? = object["fieldName"],
                  case .string(let filename)? = object["filename"],
                  case .string(let contentType)? = object["contentType"] else {
                throw invalid("HTTP multipart file descriptor is invalid")
            }
            if let filePath = object["filePath"], filePath != .null {
                throw NetworkHostFailure(
                    code: .permissionDenied, phase: .request,
                    message: "HTTP multipart filePath (@path) is not permitted; inline data bytes from Core are required"
                )
            }
            try validateMultipartToken(fieldName)
            try validateMultipartToken(filename)
            guard !containsLineBreak(contentType) else {
                throw invalid("HTTP multipart content type is invalid")
            }
            guard case .array(let values) = object["data"] else {
                throw invalid("HTTP multipart file data must be an array")
            }
            let header = "--\(boundary)\r\n"
                + "Content-Disposition: form-data; name=\"\(fieldName)\"; filename=\"\(filename)\"\r\n"
                + "Content-Type: \(contentType)\r\n\r\n"
            let overhead = header.utf8.count + 2
            let remaining = availableBytes - accumulatedBytes
            guard overhead <= remaining, values.count <= remaining - overhead else {
                throw invalid(budgetErrorMessage)
            }
            for item in values {
                _ = try byteValue(item)
            }
            let entryBytes = overhead + values.count
            accumulatedBytes += entryBytes
            planned.append(PlannedMultipartFile(header: header, values: values, totalBytes: entryBytes))
        }
        return planned
    }

    private static func byteValue(_ value: ReaderM1JSONValue) throws -> UInt8 {
        let number: Int64
        switch value {
        case .integer(let value): number = value
        case .unsignedInteger(let value): number = Int64(clamping: value)
        default: throw invalid("HTTP multipart bytes must be integers")
        }
        guard (0...255).contains(number) else {
            throw invalid("HTTP multipart byte is out of range")
        }
        return UInt8(number)
    }

    private static func encodeBoundedText(_ text: String, charset: String, remaining: Int) throws -> Data {
        if text.isEmpty {
            _ = try encodeText("", charset: charset, limit: max(1, remaining))
            return Data()
        }
        guard remaining > 0 else {
            throw invalid(budgetErrorMessage)
        }
        return try encodeText(text, charset: charset, limit: remaining)
    }

    private static func encodeText(_ text: String, charset: String, limit: Int) throws -> Data {
        do {
            return try CoreFileABI.encodeText(text, charset: charset, maximumBytes: limit)
        } catch {
            throw NetworkHostFailure(
                code: .invalidResponse, phase: .request,
                message: "Core refused request body encoding for \(charset)"
            )
        }
    }

    private static func appendPercentEncoded(_ text: String, charset: String,
                                             limit: Int, to body: inout Data) throws {
        let bytes = try encodeBoundedText(text, charset: charset, remaining: limit - body.count)
        let hex = Array("0123456789ABCDEF".utf8)
        for byte in bytes {
            if isFormUnreserved(byte) {
                try appendByte(byte, limit: limit, to: &body)
            } else if byte == 0x20 {
                try appendByte(0x2b, limit: limit, to: &body)
            } else {
                guard 3 <= limit - body.count else {
                    throw invalid(budgetErrorMessage)
                }
                body.append(0x25)
                body.append(hex[Int(byte >> 4)])
                body.append(hex[Int(byte & 0x0f)])
            }
        }
    }

    private static func appendByte(_ byte: UInt8, limit: Int, to body: inout Data) throws {
        guard 1 <= limit - body.count else {
            throw invalid(budgetErrorMessage)
        }
        body.append(byte)
    }

    private static func isFormUnreserved(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x30...0x39, 0x41...0x5a, 0x61...0x7a, 0x2a, 0x2d, 0x2e, 0x5f:
            return true
        default:
            return false
        }
    }

    private static func containsLineBreak(_ value: String) -> Bool {
        value.unicodeScalars.contains { $0 == "\r" || $0 == "\n" }
    }

    private static func validateMultipartToken(_ value: String) throws {
        guard !containsLineBreak(value), !value.unicodeScalars.contains("\"") else {
            throw invalid("HTTP multipart name is invalid")
        }
    }

    private static func append(_ text: String, limit: Int, to body: inout Data) throws {
        try append(Data(text.utf8), limit: limit, to: &body)
    }

    private static func append(_ data: Data, limit: Int, to body: inout Data) throws {
        guard data.count <= limit - body.count else {
            throw invalid(budgetErrorMessage)
        }
        body.append(data)
    }

    private static func invalid(_ message: String) -> NetworkHostFailure {
        NetworkHostFailure(code: .invalidResponse, phase: .request, message: message)
    }
}
