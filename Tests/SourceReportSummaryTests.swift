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
}
