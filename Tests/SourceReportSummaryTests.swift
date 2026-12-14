import ReaderCoreBridge
@testable import ReaderApp
import XCTest

/// Core always reports L1..L5. Requested levels after the failing one are never
/// executed and keep the initial `blocked` status without a reason, matching
/// `source_check_report::start` + `source_check_report::record`.
private func report(
    failing: (level: M2SourceCheckReportStepsItemLevel, status: M2SourceCheckReportStepsItemStatus, reason: String?)? = nil,
    contentKind: M2SourceCheckReportContentKind? = nil
) -> M2SourceCheckReport {
    let levels = M2SourceCheckReportStepsItemLevel.allCases
    let failIndex = failing.map { levels.firstIndex(of: $0.level) ?? levels.count } ?? levels.count
    return .init(
        version: .v2, mode: .search, traceId: "source-check-run:7:1", inputDigest: String(repeating: "b", count: 64),
        contentKind: contentKind,
        steps: levels.enumerated().map { index, level in
            if index < failIndex {
                return .init(level: level, requested: true, executed: true, status: .pass, durationMs: Int64(index + 1) * 20)
            }
            if index == failIndex, let failing {
                return .init(level: level, requested: true, executed: true, status: failing.status, durationMs: 300, reason: failing.reason)
            }
            return .init(level: level, requested: true, executed: false, status: .blocked, durationMs: 0)
        }
    )
}

private func row(_ sourceId: String, _ report: M2SourceCheckReport?) -> SourceReportRow {
    .init(sourceId: sourceId, name: sourceId, report: report)
}

final class SourceReportSummaryTests: XCTestCase {
    func testUnsupportedContentIsNeitherPassedNorFailed() {
        // L1-L4 pass + L5 not_supported: the text reader cannot verify the capability, so the
        // source is neither passed nor a rule failure. Same verdict as HarmonyOS and Android.
        for kind in [M2SourceCheckReportContentKind.image, .urlOnly] {
            let result = row("https://comic.example", report(
                failing: (.l5, .notSupported, "parse"), contentKind: kind
            )).filter
            XCTAssertEqual(result, .notExecuted, kind.rawValue)
        }
    }

    func testFailedStepWinsOverBlockedCancelledAndUnsupportedSteps() {
        // Core `source_check_run_failure_kind`: the only reasons Core emits.
        for reason in ["network", "login", "storage", "request", "parse"] {
            XCTAssertEqual(row("https://\(reason).example", report(failing: (.l2, .fail, reason))).filter, .failed, reason)
        }
        // Unknown or future Core reason codes stay a plain failure, never a pass.
        XCTAssertEqual(row("https://unknown.example", report(failing: (.l3, .fail, "quantum_flux"))).filter, .failed)
    }

    func testCancelledAndBlockedWithoutFailureAreNotExecuted() {
        XCTAssertEqual(row("https://cancelled.example", report(failing: (.l2, .cancelled, nil))).filter, .notExecuted)
        XCTAssertEqual(row("https://none.example", nil).filter, .notExecuted)
    }

    func testAllPassingStepsPassAndStaleOrErroredRowsAreNotExecutedOrFailed() {
        XCTAssertEqual(row("https://pass.example", report()).filter, .passed)
        var stale = row("https://stale.example", report())
        stale.stale = true
        XCTAssertEqual(stale.filter, .notExecuted)
        var errored = row("https://error.example", nil)
        errored.error = "书源未返回检测结果"
        XCTAssertEqual(errored.filter, .failed)
    }

    func testDiagnosticMappingCoversCoreReasonsLegacyCodesAndUnsupportedContentKinds() {
        let coreExpected: [(String, String)] = [
            ("network", "网络请求或连接失败，请检查网络环境或站点连通性后重试。"),
            ("login", "书源需要登录验证，请先登录账号后再重新检测。"),
            ("storage", "本地书源数据读取异常，请确认书源已保存后重试。"),
            ("request", "请求构造失败，请检查搜索或请求规则配置。"),
            ("parse", "规则解析失败，未提取到预期内容，请检查当前层级规则。"),
        ]
        for (reason, expected) in coreExpected {
            XCTAssertEqual(userFacingSourceDiagnostic(status: .fail, reason: reason, contentKind: nil), expected, reason)
        }

        let legacyExpected: [(String, String)] = [
            ("SOURCE_DISABLED", "书源已停用"),
            ("HTTP_ERROR", "服务响应失败"),
            ("TIMEOUT", "请求超时"),
            ("CAPABILITY_UNAVAILABLE", "所需平台能力不可用"),
            ("LOGIN_REQUIRED", "需要登录后重新检测"),
            ("no_search_results", "没有找到匹配结果"),
        ]
        for (reason, expected) in legacyExpected {
            XCTAssertEqual(userFacingSourceDiagnostic(status: .fail, reason: reason, contentKind: nil), expected, reason)
        }

        XCTAssertEqual(
            userFacingSourceDiagnostic(status: .fail, reason: "quantum_flux", contentKind: nil),
            "可检查当前层级规则后重新检测。"
        )
        XCTAssertNil(userFacingSourceDiagnostic(status: .pass, reason: nil, contentKind: nil))
        XCTAssertNil(userFacingSourceDiagnostic(status: .fail, reason: nil, contentKind: nil))

        let unsupportedExpected: [(M2SourceCheckReportContentKind?, String)] = [
            (.image, "当前为图片/漫画内容，纯文本阅读器暂不支持正文文本校验。"),
            (.urlOnly, "当前仅返回外部链接，纯文本阅读器暂不支持正文文本校验。"),
            (.audio, "当前为有声/音频内容，纯文本阅读器暂不支持正文文本校验。"),
            (nil, "该书源内容类型当前不支持纯文本校验。"),
        ]
        for (kind, expected) in unsupportedExpected {
            for reason in ["parse", nil] as [String?] {
                XCTAssertEqual(
                    userFacingSourceDiagnostic(status: .notSupported, reason: reason, contentKind: kind),
                    expected,
                    "\(kind?.rawValue ?? "nil"):\(reason ?? "nil")"
                )
            }
        }

        // Verify SourceReportRow.pageState wires step.status, step.reason, and report.contentKind.
        let imageRow = row("https://comic.example", report(
            failing: (.l5, .notSupported, "parse"), contentKind: .image
        ))
        XCTAssertEqual(
            imageRow.pageState.steps.first(where: { $0.level == "L5" })?.reason,
            "当前为图片/漫画内容，纯文本阅读器暂不支持正文文本校验。"
        )
        let networkRow = row("https://net.example", report(failing: (.l2, .fail, "network")))
        XCTAssertEqual(
            networkRow.pageState.steps.first(where: { $0.level == "L2" })?.reason,
            "网络请求或连接失败，请检查网络环境或站点连通性后重试。"
        )
    }
}
