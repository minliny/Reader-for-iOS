import ReaderDesign
import SwiftUI
import UIKit
import XCTest
@testable import ReaderApp

@MainActor
final class DesignContractTests: XCTestCase {
    func testPinnedFontsAndEightReadingPapers() throws {
        XCTAssertTrue(ReaderTypography.nativeFont(ReaderDesignMetrics.shelfTitle).fontName.hasPrefix("NotoSansSC"))
        XCTAssertTrue(ReaderTypography.nativeFont(ReaderDesignMetrics.rowLabel).fontName.hasPrefix("NotoSansSC"))
        XCTAssertTrue(ReaderTypography.nativeFont(ReaderDesignMetrics.readerBody).fontName.hasPrefix("NotoSerifSC"))
        XCTAssertEqual(ReaderPaper.all.count, 8)
        XCTAssertEqual(Set(ReaderPaper.all.map(\.id)).count, 8)
        let lightPaper = ReaderPaper(id: "day")
        XCTAssertFalse(lightPaper.isDark)
        XCTAssertEqual(lightPaper.webBackground, "#ECE5D8")
        XCTAssertEqual(lightPaper.statusForegroundARGB, 0xFF2B241D)

        let frameworkURL = try XCTUnwrap(Bundle.main.privateFrameworksURL).appendingPathComponent("ReaderDesign.framework")
        let bundle = try XCTUnwrap(Bundle(url: frameworkURL))
        for (name, size) in [("reader_control_header_chevron", 12.0), ("settings_gen_navigation", 48.0)] {
            let image = try XCTUnwrap(UIImage(named: name, in: bundle, compatibleWith: nil))
            XCTAssertEqual(image.size.width, size)
            XCTAssertEqual(image.renderingMode, .alwaysTemplate)
        }
    }

    func testToastDeduplicatesWithinItsHostAndRejectsBackground() async throws {
        let front = ReaderToastPresenter()
        let another = ReaderToastPresenter()
        XCTAssertTrue(front.show(message: "已完成", key: "finish", feedbackEnabled: true, sceneActive: true))
        XCTAssertFalse(front.show(message: "重复", key: "finish", feedbackEnabled: true, sceneActive: true))
        XCTAssertEqual(front.message, "已完成")
        XCTAssertFalse(front.show(message: "页面已退场", key: "other", feedbackEnabled: false, sceneActive: true))
        XCTAssertNil(front.message)
        XCTAssertTrue(another.show(message: "另一个宿主", key: "finish", feedbackEnabled: true, sceneActive: true))
        XCTAssertFalse(another.show(message: "应用后台", key: "other", feedbackEnabled: true, sceneActive: false))
        XCTAssertNil(another.message)
        try await Task.sleep(for: .milliseconds(ReaderDesignMetrics.shortFeedbackMillis + 25))
        XCTAssertTrue(front.show(message: "窗口已结束", key: "finish", feedbackEnabled: true, sceneActive: true))
        front.dismiss()
    }

    func testBoundedOverlayStateSuspendsForegroundAndUsesReducedMotion() {
        XCTAssertFalse(ReaderOverlayState.hidden.showsPassiveOverlay)
        XCTAssertTrue(ReaderOverlayState.passive.showsPassiveOverlay)
        XCTAssertFalse(ReaderOverlayState.passive.foregroundOccupied)
        XCTAssertFalse(ReaderOverlayState.foreground.showsPassiveOverlay)
        XCTAssertTrue(ReaderOverlayState.foreground.foregroundOccupied)

        let occupied = ReaderOverlayState(passiveVisible: true, foregroundOccupied: true)
        XCTAssertFalse(occupied.showsPassiveOverlay)
        XCTAssertEqual(
            ReaderOverlayState(isPresented: true, suspendsUnderlyingContent: false),
            .passive
        )
        XCTAssertEqual(
            ReaderOverlayState(isPresented: true, suspendsUnderlyingContent: true),
            .foreground
        )

        XCTAssertEqual(ReaderMotion.overlayDuration(reduceMotion: true), 0.12, accuracy: 0.000_1)
        XCTAssertGreaterThan(ReaderMotion.overlayDuration(reduceMotion: false), 0.12)
    }

    func testBoundedOverlayDoesNotReflowThePage() {
        let content = Color.red.frame(height: 120)
        let oversizedOverlay = Color.blue.frame(width: 900, height: 1_400)
        let hidden = ReaderPageScaffold("", overlayState: .hidden) {
            content
        } boundedOverlay: {
            oversizedOverlay
        }
        let passive = ReaderPageScaffold("", overlayState: .passive) {
            content
        } boundedOverlay: {
            oversizedOverlay
        }
        let foreground = ReaderPageScaffold("", overlayState: .foreground) {
            content
        } boundedOverlay: {
            oversizedOverlay
        }

        let hiddenSize = fittingSize(hidden, width: 320)
        XCTAssertEqual(hiddenSize.width, 320, accuracy: 0.5)
        XCTAssertEqual(hiddenSize.height, 120, accuracy: 0.5)
        XCTAssertEqual(fittingSize(passive, width: 320), hiddenSize)
        XCTAssertEqual(fittingSize(foreground, width: 320), hiddenSize)
    }

    func testInteractivePrimitivesMeetMinimumHitTarget() {
        let minimum = CGFloat(ReaderDesignMetrics.minimumActionTarget)
        let controls: [(String, AnyView)] = [
            ("button", AnyView(ReaderButton("继续", action: {}))),
            ("textField", AnyView(ReaderTextField(text: .constant(""), prompt: "名称"))),
            ("searchField", AnyView(ReaderSearchField(text: .constant("")))),
            ("toggleRow", AnyView(ReaderToggleRow("常亮", isOn: .constant(true)))),
            ("segmentedControl", AnyView(ReaderSegmentedControl(options: [0, 1], selection: .constant(0),
                                                                title: { "\($0)" }))),
            ("choiceRow", AnyView(ReaderChoiceRow("选项", selected: true, action: {}))),
            ("floatingBottomBar", AnyView(ReaderFloatingBottomBar { Text("操作") })),
        ]

        for (name, control) in controls {
            let size = fittingSize(control, width: 320)
            XCTAssertGreaterThanOrEqual(size.height, minimum, name)
            XCTAssertGreaterThanOrEqual(size.width, minimum, name)
        }
    }

    func testReaderUiStateExposesRetryWithoutOwningBusinessState() {
        let failed = ReaderUiState(page: .failed("稍后重试", actionGeneration: 17),
                                   overlay: .foreground, isBusy: false)
        XCTAssertEqual(failed.retryIntent, .retry(actionGeneration: 17))
        XCTAssertFalse(failed.overlay.showsPassiveOverlay)
    }

    private func fittingSize(_ view: some View, width: CGFloat) -> CGSize {
        let hosting = UIHostingController(rootView: view.readerDesign().frame(width: width))
        hosting.view.frame = CGRect(x: 0, y: 0, width: width, height: 1)
        hosting.view.setNeedsLayout()
        hosting.view.layoutIfNeeded()
        return hosting.view.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }
}
