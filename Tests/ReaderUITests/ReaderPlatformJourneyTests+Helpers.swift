import UIKit
import Vision
import XCTest
import CoreImage
import ImageIO
import CryptoKit

/// Use the explicitly owned platform and an unchanged, real picker-imported
/// Downloads original. No Runtime call or generated reading fixture participates.
extension ReaderPlatformJourneyTests {
    func actualElement(_ id: String, app: XCUIApplication) -> XCUIElement {
        let matches = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", id))
        XCTAssertEqual(matches.count, 1, "Use the unique real visible surface: " + id)
        return matches.element
    }

    func assertContained(_ element: XCUIElement, in surface: XCUIElement, name: String) {
        XCTAssertGreaterThan(element.frame.width, 0, name)
        XCTAssertGreaterThan(element.frame.height, 0, name)
        XCTAssertTrue(surface.frame.insetBy(dx: -1, dy: -1).contains(element.frame),
                      "The actual maximum-size text must fit its painted surface: \(name), text=\(element.frame), surface=\(surface.frame)")
    }

    func assertMaximumSizeReadingHeader(_ app: XCUIApplication) throws {
        let surface = actualElement("reading-header-surface", app: app)
        let title = actualElement("reading-header-book-title", app: app)
        let chapter = actualElement("reading-header-chapter-title", app: app)
        assertWithinWindow(surface, app: app, label: "actual maximum-size reading header")
        assertContained(title, in: surface, name: "actual book title")
        assertContained(chapter, in: surface, name: "actual chapter/source title")
        XCTAssertLessThanOrEqual(title.frame.maxY, chapter.frame.minY + 1,
                                 "The real book/chapter lines may not overlap at maximum system size")
        try assertShortLabel("仙子请听我解释", on: title, app: app, name: "maximum-size-contained-reading-book-title")
        try assertShortLabel("深山古庙", on: chapter, app: app, name: "maximum-size-contained-reading-chapter-title")
    }

    func assertMaximumSizeContinueCard(_ app: XCUIApplication) throws {
        let surface = actualElement("shelf-continue-card", app: app)
        let title = actualElement("shelf-continue-title", app: app)
        let chapter = actualElement("shelf-continue-chapter", app: app)
        assertInteractiveWithinWindow(surface, app: app, label: "actual maximum-size continue card")
        assertContained(title, in: surface, name: "actual continue book title")
        assertContained(chapter, in: surface, name: "actual continue chapter title")
        let nextHeading = app.staticTexts["全部书籍"]
        XCTAssertTrue(nextHeading.exists)
        XCTAssertLessThanOrEqual(surface.frame.maxY, nextHeading.frame.minY + 1,
                                 "The actual continue chapter must not overlap the next shelf section")
        try assertShortLabel("仙子请听我解释", on: title, app: app, name: "maximum-size-contained-continue-title")
        try assertShortLabel("深山古庙", on: chapter, app: app, name: "maximum-size-contained-continue-chapter")
    }

    func showAllShelfGroups(_ app: XCUIApplication) {
        if app.textFields["shelf-filter"].exists { app.buttons["bookshelf-filter-close"].tap() }
        if app.buttons["全部分组"].exists { return }
        let sorts = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '默认顺序' OR label BEGINSWITH '加入时间' OR label BEGINSWITH '最近阅读' OR label BEGINSWITH '书名' OR label BEGINSWITH '作者'"))
        let sort = sorts.allElementsBoundByIndex.filter(\.isHittable).sorted {
            abs($0.frame.midY - $1.frame.midY) < 10 ? $0.frame.maxX > $1.frame.maxX : $0.frame.midY < $1.frame.midY
        }.first
        guard let sort else { XCTFail("Actual shelf sort/group row missing"); return }
        let groups = app.buttons.allElementsBoundByIndex.filter {
            $0.isHittable && $0.frame.maxX < sort.frame.minX && abs($0.frame.midY - sort.frame.midY) < 10
        }
        XCTAssertEqual(groups.count, 1, "The real existing group menu must be unambiguous")
        guard let group = groups.first else { return }
        assertInteractiveWithinWindow(group, app: app, label: "actual shelf group filter"); group.tap()
        let all = app.buttons["全部分组"]
        XCTAssertTrue(all.waitForExistence(timeout: 5)); all.tap()
    }

    func assertInteractiveWithinWindow(_ element: XCUIElement, app: XCUIApplication, label: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), label)
        XCTAssertTrue(element.isHittable && element.isEnabled, label)
        assertWithinWindow(element, app: app, label: label)
    }

    func assertShortLabel(_ text: String, on element: XCUIElement, app: XCUIApplication, name: String) throws {
        assertInteractiveWithinWindow(element, app: app, label: name)
        // OCR exactly this actual control's on-screen frame. A matching label
        // elsewhere in a hidden/duplicate module cannot satisfy this check.
        let lines = try ocr(app, region: element.frame,
            labelMetadata: "name=\(name); expectedLabel=\(text); identifier=\(element.identifier); actualLabel=\(element.label); actualControlFrame=\(element.frame)")
        let actual = normalized(lines.joined())
        let attachment = XCTAttachment(string: "label=\(text); actualControlFrame=\(element.frame); actualOCR=\(lines.joined(separator: "\n")); \(lastOCRGeometry)")
        attachment.name = name + "-actual-visible-label"; attachment.lifetime = .keepAlways; add(attachment)
        evidence(app, name: name)
        XCTAssertTrue(actual.contains(normalized(text)), "The actual maximum-size label must be painted inside its own visible control")
    }

    func captureMaximumSizeProseAnchor(_ app: XCUIApplication) throws -> String {
        let lines = try ocr(app)
        let prose = lines.filter {
            let value = normalized($0)
            return !value.isEmpty && !value.contains("第一章") && !value.contains("深山古庙")
        }
        XCTAssertGreaterThanOrEqual(prose.count, 4, "An actual long prose chapter must provide visible body lines")
        let anchor = String(normalized(prose.joined()).prefix(24))
        XCTAssertGreaterThanOrEqual(anchor.count, 18, "Combine naturally wrapped real prose; do not accept a short title/tail anchor")
        let text = XCTAttachment(string: anchor)
        text.name = "maximum-size-original-prose-actual-native-OCR"; text.lifetime = .keepAlways; add(text)
        evidence(app, name: "maximum-size-original-prose-before-controls")
        return anchor
    }

    func showModule(_ module: String, app: XCUIApplication) {
        let button = app.buttons["control-module-" + module]
        if !button.isHittable {
            let body = app.textViews["reading-body"]
            XCTAssertTrue(body.waitForExistence(timeout: 10))
            body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        }
        XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(button.isHittable); button.tap()
    }

    func showDirectory(_ app: XCUIApplication) {
        showModule("directory", app: app)
        let grabber = app.buttons["control-grabber"]
        XCTAssertTrue(grabber.waitForExistence(timeout: 5))
        if !grabber.label.hasPrefix("完整控制栏") { grabber.tap() }
        waitUntil("The actual directory controls must finish opening", timeout: 5) {
            grabber.label.hasPrefix("完整控制栏") && app.textFields["directory-query"].isHittable
        }
    }

    func hideControls(_ app: XCUIApplication) {
        let hide = app.buttons["收起阅读控制"]
        XCTAssertTrue(hide.waitForExistence(timeout: 5)); hide.tap()
        waitUntil("The real reading surface must own input again", timeout: 5) {
            app.textViews["reading-body"].isHittable && !app.buttons["control-grabber"].isHittable
        }
    }

    func assertDirectoryWithinWindow(_ app: XCUIApplication, name: String) {
        showDirectory(app)
        let chapter = app.buttons["chapter-1"]
        waitUntil("The current actual chapter must remain selected after reflow", timeout: 10) { chapter.isSelected }
        let controls: [(String, XCUIElement)] = [
            ("grabber", app.buttons["control-grabber"]),
            ("directory module", app.buttons["control-module-directory"]),
            ("directory filter", app.textFields["directory-query"]),
            ("locate current chapter", app.buttons["locate-current-chapter"]),
            ("selected original chapter", chapter),
            ("normal close", app.buttons["收起阅读控制"]),
            ("normal reader exit", app.buttons["leave-reader"])
        ]
        for (label, element) in controls {
            XCTAssertTrue(element.exists, label)
            XCTAssertTrue(element.isHittable, label)
            assertWithinWindow(element, app: app, label: label)
        }
        evidence(app, name: name)
        hideControls(app)
    }

    func assertReadingWithinWindow(_ app: XCUIApplication) {
        let body = app.textViews["reading-body"]
        let footer = app.staticTexts["reading-progress"]
        XCTAssertTrue(body.exists); XCTAssertTrue(footer.exists)
        assertWithinWindow(body, app: app, label: "native body viewport")
        assertWithinWindow(footer, app: app, label: "native reading footer")
        XCTAssertLessThanOrEqual(body.frame.maxY, footer.frame.minY + 1,
            "The native body must not paint under the reserved footer after a real window rotation")
    }

    func assertWithinWindow(_ element: XCUIElement, app: XCUIApplication, label: String) {
        let frame = element.frame
        XCTAssertGreaterThan(frame.width, 0, label)
        XCTAssertGreaterThan(frame.height, 0, label)
        XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(frame),
            "\(label) lies outside the actual app window: element=\(frame), window=\(app.frame)")
    }

    func waitForOrientation(_ app: XCUIApplication, landscape: Bool, stage: String) {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = app.frame
            return frame.width > 0 && frame.height > 0 && (landscape ? frame.width > frame.height : frame.height > frame.width)
        }, object: nil)
        let result = XCTWaiter.wait(for: [expected], timeout: 15)
        let screenshot = app.screenshot().image
        let facts = "stage=\(stage); requestedWindowClass=\(landscape ? "landscape" : "portrait"); result=\(result.rawValue); uptime=\(ProcessInfo.processInfo.systemUptime); actualSensorOrientation=\(XCUIDevice.shared.orientation.rawValue); appState=\(app.state.rawValue); actualAppFrame=\(app.frame); screenshotOrientation=\(screenshot.imageOrientation.rawValue); screenshotPixels=\(screenshot.cgImage?.width ?? 0)x\(screenshot.cgImage?.height ?? 0); \(fullScreenOrientationEvidence(stage: stage)); readerDirectionPreferenceUnchanged=true"
        let audit = XCTAttachment(string: facts)
        audit.name = "ipad-actual-orientation-\(stage)"; audit.lifetime = .keepAlways; add(audit)
        if result != .completed {
            evidence(app, name: "ipad-orientation-\(stage)-failure")
        }
        XCTAssertEqual(result, .completed, "The actual app window must rotate; a requested orientation alone is insufficient")
    }

    func fullScreenOrientationEvidence(stage: String) -> String {
        let screenshot = XCUIScreen.main.screenshot()
        let image = screenshot.image
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "ipad-orientation-\(stage)-actual-full-screen"; attachment.lifetime = .keepAlways; add(attachment)
        return "fullScreenOrientation=\(image.imageOrientation.rawValue); fullScreenPixels=\(image.cgImage?.width ?? 0)x\(image.cgImage?.height ?? 0)"
    }

    /// A repeated identical XCTest sensor value may emit no new event. Only
    /// when that exact value already disagrees with the live window, establish
    /// one observed opposite input before returning to the requested baseline.
    /// This does not set an App preference or call the App's scene APIs.
    func establishOrientationInput(_ app: XCUIApplication, desired: UIDeviceOrientation, stage: String) {
        let device = XCUIDevice.shared
        let beforeSensor = device.orientation
        let beforeFrame = app.frame
        let validWindow = beforeFrame.width > 0 && beforeFrame.height > 0
        let windowMatches = validWindow && (desired.isLandscape
            ? beforeFrame.width > beforeFrame.height : beforeFrame.height > beforeFrame.width)
        let requiresFreshEvent = beforeSensor == desired && validWindow && !windowMatches
        let before = XCTAttachment(string: "stage=\(stage); uptime=\(ProcessInfo.processInfo.systemUptime); desiredSensor=\(desired.rawValue); beforeSensor=\(beforeSensor.rawValue); beforeWindow=\(beforeFrame); singleAwayBackRequired=\(requiresFreshEvent); maximumAwayBackCycles=1; readerDirectionPreferenceUnchanged=true")
        before.name = "ipad-orientation-input-\(stage)-before"; before.lifetime = .keepAlways; add(before)
        if requiresFreshEvent {
            let away: UIDeviceOrientation = desired.isLandscape ? .portrait : .landscapeLeft
            device.orientation = away
            let observedAway = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                let frame = app.frame
                return device.orientation == away && frame.width > 0 && frame.height > 0 &&
                    (away.isLandscape ? frame.width > frame.height : frame.height > frame.width)
            }, object: nil)
            let result = XCTWaiter.wait(for: [observedAway], timeout: 15)
            let screenshot = app.screenshot().image
            let awayFacts = XCTAttachment(string: "stage=\(stage); requestedAwaySensor=\(away.rawValue); actualSensor=\(device.orientation.rawValue); actualWindow=\(app.frame); result=\(result.rawValue); screenshotOrientation=\(screenshot.imageOrientation.rawValue); screenshotPixels=\(screenshot.cgImage?.width ?? 0)x\(screenshot.cgImage?.height ?? 0); awayBackCycle=1; readerDirectionPreferenceUnchanged=true")
            awayFacts.name = "ipad-orientation-input-\(stage)-away"; awayFacts.lifetime = .keepAlways; add(awayFacts)
            guard result == .completed else {
                evidence(app, name: "ipad-orientation-input-\(stage)-away-failure")
                XCTAssertEqual(result, .completed, "The single real away input must change the sensor and match the actual window before returning")
                return
            }
        }
        device.orientation = desired
        waitForOrientation(app, landscape: desired.isLandscape, stage: stage)
        let after = XCTAttachment(string: "stage=\(stage); uptime=\(ProcessInfo.processInfo.systemUptime); requestedSensor=\(desired.rawValue); actualSensor=\(device.orientation.rawValue); actualWindow=\(app.frame); awayBackCycles=\(requiresFreshEvent ? 1 : 0); readerDirectionPreferenceUnchanged=true")
        after.name = "ipad-orientation-input-\(stage)-after"; after.lifetime = .keepAlways; add(after)
        XCTAssertEqual(device.orientation, desired, "The observed sensor must match the requested baseline as well as the actual window")
    }

    func replace(_ field: XCUIElement, text: String) {
        field.tap()
        let old = field.value as? String ?? ""
        if old != (field.placeholderValue ?? "") { field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count)) }
        field.typeText(text + "\n")
    }

    func captureAnchor(_ app: XCUIApplication, name: String) throws -> String {
        let lines = try ocr(app)
        XCTAssertGreaterThanOrEqual(lines.count, 4, "Real prose must be visible; a short title-only chapter cannot prove rotation recovery")
        let anchor = String(normalized(lines.dropFirst().prefix(2).joined()).prefix(24))
        XCTAssertGreaterThanOrEqual(anchor.count, 18)
        evidence(app, name: name)
        let text = XCTAttachment(string: anchor)
        text.name = name + "-actual-native-OCR"; text.lifetime = .keepAlways; add(text)
        return anchor
    }

    func assertVisible(_ anchor: String, app: XCUIApplication, name: String) throws {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let lines = try? self.ocr(app) else { return false }
            return self.normalized(lines.joined()).contains(anchor)
        }, object: nil)
        let result = XCTWaiter.wait(for: [expected], timeout: 15)
        if result != .completed {
            let geometry = XCTAttachment(string: lastOCRGeometry + "\nexpected=" + anchor + "\nactual=" + lastOCRLines.joined(separator: "\n"))
            geometry.name = name + "-actual-OCR-geometry-failure"; geometry.lifetime = .keepAlways; add(geometry)
            if let lastOCRImage {
                let image = XCTAttachment(image: lastOCRImage)
                image.name = name + "-actual-upright-OCR-crop-failure"; image.lifetime = .keepAlways; add(image)
            }
            evidence(app, name: name + "-failure")
        }
        XCTAssertEqual(result, .completed, "The same original passage must remain visible after actual rotation")
        XCTAssertTrue(normalized(try ocr(app).joined()).contains(anchor))
        evidence(app, name: name)
    }

    func ocr(_ app: XCUIApplication, region: CGRect? = nil, labelMetadata: String? = nil) throws -> [String] {
        let captureTime = Date()
        let capture = app.screenshot()
        let screenshot = capture.image
        let raw = try XCTUnwrap(screenshot.cgImage)
        let oriented = CIImage(cgImage: raw).oriented(try imageOrientation(screenshot.imageOrientation))
        let source = try XCTUnwrap(CIContext(options: [.cacheIntermediates: false]).createCGImage(oriented, from: oriented.extent))
        let window = app.frame
        let frame = region?.intersection(window)
            ?? app.textViews["reading-body"].frame.intersection(window).insetBy(dx: 6, dy: 6)
        lastOCRLines = []; lastOCRImage = nil
        lastOCRGeometry = "raw=\(raw.width)x\(raw.height); UIImageOrientation=\(screenshot.imageOrientation.rawValue); upright=\(source.width)x\(source.height); window=\(window); bodyCrop=\(frame)"
        guard window.width > 0, window.height > 0, frame.width > 0, frame.height > 0 else {
            recordViewportMismatch(capture, image: screenshot, raw: raw, normalized: source,
                app: app, window: window, region: region, crop: frame, captureTime: captureTime,
                labelMetadata: labelMetadata, reason: "invalid-window-or-ROI")
            throw Prerequisite.invalidViewport
        }
        // App coordinates describe the displayed, upright image. Never stretch
        // pixels to a guessed orientation or crop an earlier portrait frame
        // using a landscape window while the real rotation is still settling.
        guard abs(CGFloat(source.width) / CGFloat(source.height) - window.width / window.height) < 0.01 else {
            recordViewportMismatch(capture, image: screenshot, raw: raw, normalized: source,
                app: app, window: window, region: region, crop: frame, captureTime: captureTime,
                labelMetadata: labelMetadata, reason: "strict-normalized-image-window-aspect-mismatch")
            throw Prerequisite.invalidViewport
        }
        let crop = CGRect(x: (frame.minX - window.minX) * CGFloat(source.width) / window.width,
            y: (frame.minY - window.minY) * CGFloat(source.height) / window.height,
            width: frame.width * CGFloat(source.width) / window.width,
            height: frame.height * CGFloat(source.height) / window.height).integral
        let image = try XCTUnwrap(source.cropping(to: crop))
        lastOCRImage = UIImage(cgImage: image)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate; request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])
        let lines = (request.results ?? []).sorted {
            abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.01
                ? $0.boundingBox.midY > $1.boundingBox.midY : $0.boundingBox.minX < $1.boundingBox.minX
        }.compactMap { $0.topCandidates(1).first?.string }
        lastOCRLines = lines
        return lines
    }

    /// Diagnostic attachments share one retained XCUIScreenshot. Direct
    /// CGImage encoding never draws a UIImage or applies orientation metadata;
    /// the system PNG is kept independently so serialization can be compared.
    func recordViewportMismatch(_ capture: XCUIScreenshot, image: UIImage, raw: CGImage,
                                        normalized: CGImage, app: XCUIApplication, window: CGRect,
                                        region: CGRect?, crop: CGRect, captureTime: Date,
                                        labelMetadata: String?, reason: String) {
        let identity = UUID().uuidString
        var encodings = [String]()
        func attachCG(_ pixels: CGImage, name: String) {
            guard let bytes = CFDataCreateMutable(nil, 0),
                  let destination = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil) else {
                encodings.append("\(name)=destination-unavailable"); return
            }
            CGImageDestinationAddImage(destination, pixels, nil)
            guard CGImageDestinationFinalize(destination) else {
                encodings.append("\(name)=encoding-failed"); return
            }
            let data = bytes as Data
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = "platform-viewport-\(identity)-\(name)"
            attachment.lifetime = .keepAlways; add(attachment)
            encodings.append("\(name)=\(pixels.width)x\(pixels.height),bytes=\(data.count),orientationProperty=omitted")
        }
        attachCG(raw, name: "raw-CGImage-no-transform")
        let systemPNG = capture.pngRepresentation
        let original = XCTAttachment(data: systemPNG, uniformTypeIdentifier: "public.png")
        original.name = "platform-viewport-\(identity)-same-XCUIScreenshot-pngRepresentation"
        original.lifetime = .keepAlways; add(original)
        encodings.append("systemPNGBytes=\(systemPNG.count)")
        attachCG(normalized, name: "current-normalized-CGImage-no-extra-transform")
        let windows = app.windows.allElementsBoundByIndex.map { "identifier=\($0.identifier),frame=\($0.frame)" }.joined(separator: "; ")
        let facts = "captureID=\(identity); captureRequestedAt=\(captureTime.timeIntervalSince1970); reason=\(reason); sameRetainedScreenshot=true; extraScreenshotCapture=false; rawCG=\(raw.width)x\(raw.height); UIImageOrientation=\(image.imageOrientation.rawValue); UIImageScale=\(image.scale); UIImageSize=\(image.size); normalizedCG=\(normalized.width)x\(normalized.height); capturedAppFrame=\(window); observedAppFrameAfterEncoding=\(app.frame); appWindows=[\(windows)]; appState=\(app.state.rawValue); observedSensorAfterCapture=\(XCUIDevice.shared.orientation.rawValue); requestedRegion=\(String(describing: region)); intersectedROI=\(crop); labelMetadata=\(labelMetadata ?? "body ROI"); encodings=[\(encodings.joined(separator: "; "))]; originalAspectAndROIRulesUnchanged=true"
        let metadata = XCTAttachment(string: facts)
        metadata.name = "platform-viewport-\(identity)-same-capture-metadata"
        metadata.lifetime = .keepAlways; add(metadata)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "platform-viewport-\(identity)-AX-after-same-capture"
        hierarchy.lifetime = .keepAlways; add(hierarchy)
    }

    func imageOrientation(_ orientation: UIImage.Orientation) throws -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: throw Prerequisite.invalidViewport
        }
    }

    func normalized(_ value: String) -> String {
        String(String.UnicodeScalarView(value.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
    }

    func evidence(_ app: XCUIApplication, name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name; image.lifetime = .keepAlways; add(image)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = name + "-native-window-and-controls"; hierarchy.lifetime = .keepAlways; add(hierarchy)
    }

    func waitUntil(_ fact: String, timeout: TimeInterval, _ condition: @escaping () -> Bool) {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: timeout), .completed, fact)
    }
}
