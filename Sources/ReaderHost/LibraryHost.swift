import Foundation
import ReaderCoreBridge

public struct LibraryHost: Sendable {
    public let dataDirectory: URL
    public let probe: LibraryProbe
    public let supportsDedicatedSourceGroups: Bool
    public let info: CoreInfoData
    public let runtime: CoreRuntimeActor
    public let network: NetworkAndWebHost?

    public static func open(
        directory: URL, host: (any CoreHost)? = nil
    ) async throws -> LibraryHost {
        let probe = try await Task.detached {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return try CoreFileABI.probe(directory)
        }.value
        let network: NetworkAndWebHost?
        if let host {
            network = host as? NetworkAndWebHost
        } else {
            network = try await NetworkAndWebHost(directory: directory.appendingPathComponent("host", isDirectory: true))
        }
        let runtime = try await CoreRuntimeActor.open(
            config: ReaderRuntimeConfig(dataDirectory: directory.path, freshStorageFormat: .library50),
            host: host ?? network ?? SystemSurfaceHost()
        )
        do {
            let info = try await runtime.request(ReaderM1.coreInfo, EmptyParams()).value
            let layout = try await Task.detached { try CoreFileABI.probe(directory).observation.layout }.value
            guard info.sqliteUserVersion == 50, info.storageFormat?.format == .library50,
                  let layout, layout.layoutId == "reader-sqlite-50-remote" else {
                throw CoreBridgeFailure.endpointMismatch
            }
            if !probe.observation.freshStorage {
                guard let existing = probe.observation.layout,
                      let existingIdentity = existing.databaseIdentity,
                      !existingIdentity.isEmpty,
                      existingIdentity == layout.databaseIdentity else {
                    throw CoreBridgeFailure.endpointMismatch
                }
            }
            return LibraryHost(
                dataDirectory: directory, probe: probe,
                supportsDedicatedSourceGroups: false,
                info: info, runtime: runtime, network: network
            )
        } catch {
            await runtime.close()
            throw error
        }
    }
}
