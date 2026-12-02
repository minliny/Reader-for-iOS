import SwiftUI
import UIKit
import WebKit
import OSLog

#if DEBUG
private let readerEbookSurfaceLogger = Logger(subsystem: "io.reader.minliny", category: "reader-ebook")
#endif

extension ReaderEbookSurface.Coordinator {
    var usesNativeCurl: Bool {
        parent.paged && parent.transition == .simulation && !(parent.reduceMotion || parent.reducePageMotion)
    }

    private var curlKey: String {
        "\(parent.document.identity)|\(parent.content.bodyVersion)|\(parent.content.processingVersion)|\(layoutToken)|\(container?.bounds.size ?? .zero)|\(layoutAppearance)"
    }

    /// No parser or second document is involved. These are actual WebKit
    /// layout facts, excluding temporary scroll position and the JS epoch.
    private func curlGeometry(_ webView: WKWebView) async throws -> String {
        let value = try await pageJavaScript.call(webView, script:
            "if(document.images.length>2048)return null;return JSON.stringify([innerWidth,innerHeight,document.documentElement.scrollHeight,visualViewport?.scale||1,document.fonts?.status||'',Array.from(document.images).map(i=>[i.complete,i.naturalWidth,i.naturalHeight])])")
        guard let result = value as? String else { throw ReaderEbookError.invalidDocument }
        return result
    }

    private func ensureCurl(_ webView: WKWebView) -> ReaderEbookCurlPager? {
        let paper = UIColor(parent.paper.paper)
        if let curlPager, curlPaper?.isEqual(paper) == true { return curlPager }
        if curlPager != nil { retireCurl(webView) }
        guard usesNativeCurl, let container else { return nil }
        let pager = ReaderEbookCurlPager(in: container, webView: webView, paper: paper)
        pager.began = { [weak self, weak webView, weak pager] token, direction in
            guard let self, let webView, let pager, self.curlPager === pager else { return }
            self.curlBegan(webView, pager: pager, token: token, direction: direction)
        }
        pager.ended = { [weak self, weak webView, weak pager] token, direction, completed in
            guard let self, let webView, let pager, self.curlPager === pager else { return }
            guard self.curlTurnIdentity == token else {
                pager.settled(committed: false, token: token)
                DispatchQueue.main.async { [weak self, weak webView] in
                    guard let self, let webView else { return }; self.prepareCurl(webView)
                }
                return
            }
            self.curlFinished = completed
            self.finishCurlIfArmed(webView, pager: pager, token: token, direction: direction)
        }
        pager.manualBegan = { [weak self, weak webView] in
            guard let self, let webView else { return }
            self.parent.manualInteraction()
            if self.activePageTurn != nil { self.cancelPage(webView) }
        }
        pager.memoryPressure = { [weak self, weak webView] in
            guard let self, let webView else { return }
            self.curlPreparationSuspended = true; self.cancelPage(webView)
        }
        guard pager.attach() else { return nil }
        curlPager = pager; curlPaper = paper
        return pager
    }

    func prepareCurl(_ webView: WKWebView) {
        guard usesNativeCurl, layoutIsReady, !retired, activeView === webView, !hasSelection,
              pendingRestorationID == nil, restorationID == parent.restorationID,
              appliedAppearance == appearance,
              !curlPreparationSuspended,
              activePageTurn == nil, !manualPage, snapshotTask == nil, nativeSnapshotRequest == nil,
              !pageJavaScript.hasPendingCall(for: webView),
              let pager = ensureCurl(webView), pager.canPrepare else { return }
        let key = curlKey
        guard curlPreparedKey != key else { return }
        pager.discardPrepared()
        let generation = UUID(); pageGeneration = generation; snapshotGeneration = generation
        let origin = webView.scrollView.contentOffset
        curlPreparationOffset = origin
        let expectedSession = session
        snapshotTask = Task { [weak self, weak webView, weak pager] in
            guard let self, let webView, let pager else { return }
            defer {
                if self.snapshotGeneration == generation {
                    self.snapshotTask = nil; self.snapshotGeneration = nil
                    self.curlPreparationOffset = nil
                    self.drainQueuedManual(webView)
                }
            }
            do {
                let current = try await self.snapshot(webView)
                try Task.checkCancellation()
                guard self.validCurl(webView, pager: pager, generation: generation, key: key, session: expectedSession) else { return }
                pager.coverCurrent(current)
                let geometry = try await self.curlGeometry(webView)
                var neighbours: [Int: UIImage] = [:]
                var destinations: [Int: CurlDestination] = [:]
                for direction in [-1, 1] {
                    let value = try await self.pageJavaScript.call(webView, script: "return window.__readerEbook.pageTarget(direction)",
                        arguments: ["direction": direction])
                    try Task.checkCancellation()
                    guard self.validCurl(webView, pager: pager, generation: generation, key: key, session: expectedSession),
                          let target = value as? [String: Any], let epoch = target["epoch"] as? NSNumber,
                          let y = target["y"] as? NSNumber, y.doubleValue.isFinite else { throw ReaderEbookError.invalidDocument }
                    if target["end"] as? Bool != true {
                        let offset = CGPoint(x: 0, y: CGFloat(y.doubleValue))
                        webView.scrollView.setContentOffset(offset, animated: false)
                        try await self.curlFrames(webView)
                        let image = try await self.snapshot(webView)
                        let value = try await self.pageJavaScript.call(webView, script: "return await window.__readerEbook.commitPage(epoch)",
                            arguments: ["epoch": epoch])
                        guard let scalar = value as? NSNumber, scalar.doubleValue.isFinite, scalar.doubleValue >= 0,
                              scalar.uint64Value <= self.parent.content.scalarCount,
                              try await self.curlGeometry(webView) == geometry else { throw ReaderEbookError.invalidDocument }
                        neighbours[direction] = image
                        destinations[direction] = CurlDestination(offset: offset, scalar: scalar.uint64Value, geometry: geometry)
                    }
                    // pageTurning gates native temporary scrolling. Restore
                    // before cancelling it; never acknowledge a preparation.
                    webView.scrollView.setContentOffset(origin, animated: false)
                    try await self.curlFrames(webView)
                    _ = try await self.pageJavaScript.call(webView, script: "window.__readerEbook.cancelPage()")
                    try Task.checkCancellation()
                }
                guard self.validCurl(webView, pager: pager, generation: generation, key: key, session: expectedSession),
                      try await self.curlGeometry(webView) == geometry,
                      pager.prepared(current: current, previous: neighbours[-1], next: neighbours[1]) else { throw ReaderEbookError.invalidDocument }
                self.curlDestinations = destinations; self.curlPreparedKey = key
                self.parent.layoutReady()
            } catch {
                guard self.pageGeneration == generation, self.curlPager === pager else { return }
                webView.scrollView.setContentOffset(origin, animated: false)
                webView.callAsyncJavaScript("window.__readerEbook?.cancelPage()", arguments: [:],
                    in: nil, in: .defaultClient, completionHandler: nil)
                pager.discardPrepared()
                self.curlPreparedKey = nil; self.curlDestinations = [:]
                self.curlPreparationSuspended = true; self.queuedManualDirection = nil
                // Real body/selection remain available. Failure to prepare
                // a neighbour is never a scalar advance or an auto ACK.
            }
        }
    }

    private func validCurl(_ webView: WKWebView, pager: ReaderEbookCurlPager, generation: UUID, key: String, session: String) -> Bool {
        !retired && activeView === webView && curlPager === pager && pageGeneration == generation
            && self.session == session && usesNativeCurl && key == curlKey && !hasSelection
            && pendingRestorationID == nil && restorationID == parent.restorationID && appliedAppearance == appearance
    }

    private func requestCurl(_ webView: WKWebView, direction: Int, request: UUID?) {
        guard !pageJavaScript.hasPendingCall(for: webView) else {
            if let request { parent.pageCommitted(request, .cancelled) }; return
        }
        guard layoutIsReady, !hasSelection, let pager = ensureCurl(webView),
              activePageTurn == nil, !manualPage, !pager.isTurning else {
            if let request { parent.pageCommitted(request, .cancelled) }; return
        }
        guard curlPreparedKey == curlKey, pager.isReady else {
            if let request { parent.pageCommitted(request, .cancelled) }
            else { queuedManualDirection = (direction, false, nil); curlPreparationSuspended = false }
            prepareCurl(webView); return
        }
        guard pager.contains(direction) else {
            if let request { parent.pageCommitted(request, .chapterEnd) } else { parent.pageBoundary(direction) }
            return
        }
        activePageTurn = request; manualPage = request == nil; pageCallback = parent.pageCommitted
        if !pager.turn(direction) { cancelPage(webView) }
    }

    private func curlBegan(_ webView: WKWebView, pager: ReaderEbookCurlPager, token: UUID, direction: Int) {
        guard !retired, activeView === webView, curlPreparedKey == curlKey,
              let target = curlDestinations[direction] else { pager.cancel(); return }
        pageGeneration = UUID(); let generation = pageGeneration
        pageStartOffset = webView.scrollView.contentOffset
        if activePageTurn == nil { manualPage = true; pageCallback = parent.pageCommitted; parent.manualInteraction() }
        curlTurnIdentity = token; curlFinished = nil; curlArmed = false; curlDirection = direction
        traceCurl("began", webView: webView)
        let key = curlKey, expectedSession = session
        webView.callAsyncJavaScript("return window.__readerEbook.pageTarget(direction)", arguments: ["direction": direction],
            in: nil, in: .defaultClient) { [weak self, weak webView, weak pager] result in
                guard let self, let webView, let pager,
                      self.validCurl(webView, pager: pager, generation: generation, key: key, session: expectedSession),
                      self.curlTurnIdentity == token else { return }
                guard case let .success(value) = result, let raw = value as? [String: Any], raw["end"] as? Bool != true,
                      let y = raw["y"] as? NSNumber, y.doubleValue.isFinite,
                      abs(CGFloat(y.doubleValue) - target.offset.y) <= 0.5,
                      let epoch = raw["epoch"] as? NSNumber else { self.cancelPage(webView); return }
                self.pageEpoch = epoch.intValue; self.curlArmed = true
                self.finishCurlIfArmed(webView, pager: pager, token: token, direction: direction)
            }
    }

    private func finishCurlIfArmed(_ webView: WKWebView, pager: ReaderEbookCurlPager, token: UUID, direction: Int) {
        guard curlTurnIdentity == token, let completed = curlFinished else { return }
        if !completed { cancelPage(webView); return }
        guard curlArmed, snapshotTask == nil, let target = curlDestinations[direction] else { return }
        // UIKit has completed and its old child may be off-window. Keep
        // the target snapshot above the sole live WK while WebKit settles;
        // no source position or automatic acknowledgement changes here.
        guard pager.stageSettlement(token) else { cancelPage(webView); return }
        traceCurl("settling-live", webView: webView)
        let generation = pageGeneration, key = curlKey, expectedSession = session, epoch = pageEpoch
        snapshotGeneration = generation
        snapshotTask = Task { [weak self, weak webView, weak pager] in
            guard let self, let webView, let pager else { return }
            defer {
                if self.snapshotGeneration == generation {
                    self.snapshotTask = nil; self.snapshotGeneration = nil
                    self.prepareCurl(webView)
                }
            }
            do {
                guard try await self.curlGeometry(webView) == target.geometry else { throw ReaderEbookError.invalidDocument }
                webView.scrollView.setContentOffset(target.offset, animated: false)
                try await self.curlFrames(webView)
                let value = try await self.pageJavaScript.call(webView, script: "return await window.__readerEbook.commitPage(epoch)",
                    arguments: ["epoch": epoch])
                let actualGeometry = try await self.curlGeometry(webView)
                try Task.checkCancellation()
                guard self.validCurl(webView, pager: pager, generation: generation, key: key, session: expectedSession),
                      self.curlTurnIdentity == token, pager.stageSettlement(token), let scalar = value as? NSNumber,
                      scalar.doubleValue.isFinite, scalar.doubleValue >= 0, scalar.uint64Value == target.scalar,
                      actualGeometry == target.geometry else { throw ReaderEbookError.invalidDocument }
                let request = self.activePageTurn, callback = self.pageCallback
                self.activePageTurn = nil; self.manualPage = false; self.pageCallback = nil; self.pageStartOffset = nil
                self.curlTurnIdentity = nil; self.curlFinished = nil; self.curlArmed = false
                self.curlPreparedKey = nil; self.curlDestinations = [:]
                pager.settled(committed: true, token: token)
                self.traceCurl("settled-validated", webView: webView)
                webView.callAsyncJavaScript("window.__readerEbook.acknowledgePage(epoch,scalar)",
                    arguments: ["epoch": epoch, "scalar": scalar], in: nil, in: .defaultClient, completionHandler: nil)
                self.parent.positionChanged(scalar.uint64Value)
                if let request { callback?(request, .advanced) }
            } catch {
                if self.pageGeneration == generation { self.cancelPage(webView) }
            }
        }
    }

    private func curlFrames(_ webView: WKWebView) async throws {
        _ = try await pageJavaScript.call(webView,
            script: "await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)))")
        try Task.checkCancellation()
    }

    private func traceCurl(_ event: String, webView: WKWebView) {
        #if DEBUG
        let generation = pageGeneration
        let geometry = "\(event) generation=\(generation) token=\(String(describing: curlTurnIdentity)) epoch=\(pageEpoch) window=\(webView.window != nil) offset=\(webView.scrollView.contentOffset) start=\(String(describing: pageStartOffset)) bounds=\(webView.bounds) zoom=\(webView.scrollView.zoomScale) layout=\(layoutToken)"
        readerEbookSurfaceLogger.info("\(geometry, privacy: .public)")
        webView.callAsyncJavaScript("return JSON.stringify({y:scrollY,top:document.scrollingElement?.scrollTop,width:innerWidth,height:innerHeight,scale:visualViewport?.scale,visibility:document.visibilityState})",
            arguments: [:], in: nil, in: .defaultClient) { result in
                if case let .success(value) = result, let geometry = value as? String {
                    let message = "\(event)-dom generation=\(generation) geometry=\(geometry)"
                    readerEbookSurfaceLogger.info("\(message, privacy: .public)")
                } else {
                    let message = "\(event)-dom generation=\(generation) geometry=unavailable"
                    readerEbookSurfaceLogger.info("\(message, privacy: .public)")
                }
            }
        #endif
    }

    func retireCurl(_ webView: WKWebView) {
        guard let pager = curlPager else { return }
        curlPager = nil; curlPaper = nil; curlPreparedKey = nil; curlDestinations = [:]
        pager.retire()
        container?.mount(webView)
    }

    func advancePage(_ webView: WKWebView, direction: Int, request: UUID?, interactive: Bool = false) {
        guard pendingRestorationID == nil, restorationID == parent.restorationID,
              appliedAppearance == appearance else {
            if let request { parent.pageCommitted(request, .cancelled) }; return
        }
        if usesNativeCurl {
            requestCurl(webView, direction: direction < 0 ? -1 : 1, request: request)
            return
        }
        guard !pageJavaScript.hasPendingCall(for: webView) else {
            if let request { parent.pageCommitted(request, .cancelled) }; return
        }
        if snapshotTask != nil || nativeSnapshotRequest != nil {
            if let request { parent.pageCommitted(request, .cancelled) }
            else { queuedManualDirection = (direction, interactive, interactive ? panIdentity : nil) }
            return
        }
        guard layoutIsReady, !hasSelection, activePageTurn == nil, !manualPage else {
            if let request { parent.pageCommitted(request, .cancelled) }
            return
        }
        pageGeneration = UUID()
        let generation = pageGeneration
        activePageTurn = request
        manualPage = request == nil
        pageCallback = parent.pageCommitted
        pageStartOffset = webView.scrollView.contentOffset
        pageDirection = direction
        let expectedSession = session
        webView.callAsyncJavaScript("return window.__readerEbook.pageTarget(direction)", arguments: ["direction": direction],
            in: nil, in: .defaultClient) { [weak self, weak webView] result in
            guard let self, let webView, !self.retired, self.session == expectedSession,
                  self.activeView === webView, self.pageGeneration == generation else { return }
            guard case let .success(value) = result, let target = value as? [String: Any],
                  let y = target["y"] as? NSNumber, y.doubleValue.isFinite,
                  let epoch = target["epoch"] as? NSNumber else {
                self.cancelPage(webView); return
            }
            self.pageEpoch = epoch.intValue
            if target["end"] as? Bool == true {
                let callback = self.pageCallback
                self.activePageTurn = nil; self.manualPage = false
                self.pageCallback = nil; self.pageStartOffset = nil
                if let request { callback?(request, .chapterEnd) }
                else if interactive {
                    self.panBoundary = direction
                    if !self.panTracking, self.panRelease == true { self.parent.pageBoundary(direction); self.panBoundary = nil }
                } else { self.parent.pageBoundary(direction) }
                return
            }
            let destination = CGPoint(x: 0, y: CGFloat(y.doubleValue))
            if !self.parent.paged {
                webView.scrollView.setContentOffset(destination,
                    animated: !(self.parent.reducePageMotion || self.parent.reduceMotion))
                if self.parent.reducePageMotion || self.parent.reduceMotion {
                    self.commitPage(webView, generation: generation)
                }
            } else if self.parent.reducePageMotion || self.parent.reduceMotion || self.parent.transition == .none {
                webView.scrollView.setContentOffset(destination, animated: false)
                self.commitPage(webView, generation: generation)
            } else {
                self.animatePage(webView, destination: destination, direction: direction, generation: generation, interactive: interactive)
            }
        }
    }

    private func animatePage(_ webView: WKWebView, destination: CGPoint, direction: Int, generation: UUID, interactive: Bool) {
        guard let container, snapshotTask == nil else { cancelPage(webView); return }
        let transition = parent.transition
        let paper = UIColor(parent.paper.paper)
        snapshotGeneration = generation
        snapshotTask = Task { [weak self, weak webView, weak container] in
            guard let self, let webView, let container else { return }
            defer {
                if self.snapshotGeneration == generation {
                    self.snapshotTask = nil; self.snapshotGeneration = nil
                    self.drainQueuedManual(webView)
                }
            }
            do {
                let before = try await self.snapshot(webView)
                try Task.checkCancellation()
                guard !self.retired, self.activeView === webView, self.pageGeneration == generation else { return }
                let shield = UIImageView(image: before)
                shield.frame = container.bounds; shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                shield.contentMode = .scaleToFill; shield.backgroundColor = paper
                shield.accessibilityElementsHidden = true
                container.addSubview(shield); self.snapshotShield = shield
                webView.scrollView.setContentOffset(destination, animated: false)
                try await self.curlFrames(webView)
                try Task.checkCancellation()
                guard !self.retired, self.activeView === webView, self.pageGeneration == generation else { return }
                let after = try await self.snapshot(webView)
                try Task.checkCancellation()
                guard !self.retired, self.activeView === webView, self.pageGeneration == generation else { return }
                let animation = ReaderEbookPageTurn(in: container, before: before, after: after,
                    direction: direction, transition: transition, paper: paper, interactive: interactive) { [weak self, weak webView] committed in
                        guard let self, let webView, self.activeView === webView,
                              self.pageGeneration == generation else { return }
                        self.pageAnimation = nil
                        if committed { self.commitPage(webView, generation: generation) }
                        else { self.cancelPage(webView) }
                    }
                guard let animation else { self.cancelPage(webView); return }
                self.pageAnimation = animation
                if interactive {
                    animation.updateProgress(self.dragProgress(width: container.bounds.width))
                    if let released = self.panRelease { animation.release(commit: released, velocity: self.panVelocity) }
                }
                self.snapshotShield?.image = nil
                self.snapshotShield?.removeFromSuperview(); self.snapshotShield = nil
            } catch {
                if self.pageGeneration == generation { self.cancelPage(webView) }
            }
        }
    }

    private func snapshot(_ webView: WKWebView) async throws -> UIImage {
        try Task.checkCancellation()
        guard nativeSnapshotRequest == nil else { throw CancellationError() }
        let rect = webView.bounds
        guard rect.width > 0, rect.height > 0 else { throw ReaderEbookError.invalidDocument }
        let maximum = CGFloat(ReaderEbookPageTurn.maximumSnapshotPixels)
        let scale = min(webView.window?.screen.scale ?? 2, sqrt(maximum / (rect.width * rect.height)))
        let config = WKSnapshotConfiguration()
        config.rect = rect
        // WK snapshotWidth uses points and the result uses display scale.
        let displayScale = webView.window?.screen.scale ?? 2
        config.snapshotWidth = NSNumber(value: Double(floor(rect.width * scale / displayScale)))
        config.afterScreenUpdates = true
        let request = ReaderEbookSnapshotRequest { [weak self, weak webView] finished in
            guard let self, self.nativeSnapshotRequest === finished else { return }
            self.nativeSnapshotRequest = nil
            DispatchQueue.main.async { [weak self, weak webView] in
                guard let self, let webView else { return }
                self.drainQueuedManual(webView)
            }
        }
        nativeSnapshotRequest = request
        return try await request.capture(webView, configuration: config)
    }

    private func drainQueuedManual(_ webView: WKWebView) {
        guard !retired, activeView === webView, snapshotTask == nil, nativeSnapshotRequest == nil,
              activePageTurn == nil, !manualPage, let queued = queuedManualDirection else { return }
        queuedManualDirection = nil
        guard !queued.interactive || queued.drag == panIdentity else { return }
        advancePage(webView, direction: queued.direction, request: nil, interactive: queued.interactive)
    }

    private func commitPage(_ webView: WKWebView, generation: UUID) {
        guard !retired, activeView === webView, pageGeneration == generation else { return }
        let epoch = pageEpoch
        webView.callAsyncJavaScript("return await window.__readerEbook.commitPage(epoch)", arguments: ["epoch": epoch],
            in: nil, in: .defaultClient) { [weak self, weak webView] result in
                guard let self, let webView, !self.retired, self.activeView === webView,
                      self.pageGeneration == generation else { return }
                guard case let .success(value) = result, let scalar = value as? NSNumber,
                      scalar.doubleValue.isFinite, scalar.doubleValue >= 0,
                      scalar.uint64Value <= self.parent.content.scalarCount else { self.cancelPage(webView); return }
                let completed = self.activePageTurn, callback = self.pageCallback
                self.activePageTurn = nil; self.manualPage = false
                self.pageCallback = nil; self.pageStartOffset = nil
                webView.callAsyncJavaScript("window.__readerEbook.acknowledgePage(epoch,scalar)",
                    arguments: ["epoch": epoch, "scalar": scalar], in: nil, in: .defaultClient, completionHandler: nil)
                self.parent.positionChanged(scalar.uint64Value)
                if let completed { callback?(completed, .advanced) }
                self.drainQueuedManual(webView)
            }
    }

    func cancelPage(_ webView: WKWebView) {
        pendingRestorationID = nil
        if curlPager?.isTurning == true || curlTurnIdentity != nil { traceCurl("cancel-before", webView: webView) }
        let previous = activePageTurn
        let wasManual = manualPage
        let callback = pageCallback
        activePageTurn = nil; manualPage = false
        pageGeneration = UUID()
        pageCallback = nil
        queuedManualDirection = nil
        panTracking = false; panIdentity = nil; panRelease = nil; panBoundary = nil
        snapshotGeneration = nil
        snapshotTask?.cancel(); snapshotTask = nil
        nativeSnapshotRequest?.cancel()
        // Reader stops waiting immediately. The existing fire-and-forget
        // epoch cancellation below deliberately bypasses the drain fence.
        pageJavaScript.cancel()
        curlTurnIdentity = nil; curlFinished = nil; curlArmed = false
        curlPreparedKey = nil; curlDestinations = [:]
        curlPager?.cancel()
        pageAnimation?.cancel(); pageAnimation = nil
        snapshotShield?.image = nil
        snapshotShield?.removeFromSuperview(); snapshotShield = nil
        if previous != nil || wasManual || curlPreparationOffset != nil {
            webView.scrollView.setContentOffset(pageStartOffset ?? curlPreparationOffset ?? webView.scrollView.contentOffset, animated: false)
            webView.callAsyncJavaScript("window.__readerEbook?.cancelPage()", arguments: [:],
                in: nil, in: .defaultClient, completionHandler: nil)
        }
        pageStartOffset = nil
        curlPreparationOffset = nil
        if usesNativeCurl { traceCurl("cancel-restored", webView: webView) }
        if let previous { callback?(previous, .cancelled) }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === pagePan, parent.paged, !hasSelection, layoutIsReady,
              let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
        let velocity = pan.velocity(in: pan.view)
        if usesNativeCurl {
            // A missing chapter neighbour has no native page to curl.
            // Reuse only the boundary release gesture; all real page turns
            // remain owned by UIKit's own pan recognizer/data source.
            guard curlPreparedKey == curlKey, let curlPager, curlPager.isReady,
                  !curlPager.contains(velocity.x < 0 ? 1 : -1) else { return false }
        }
        return abs(velocity.x) > abs(velocity.y) && abs(velocity.x) > 1
    }

    @objc func panned(_ pan: UIPanGestureRecognizer) {
        guard parent.paged, let webView = activeView, !retired else { return }
        let delta = pan.translation(in: pan.view)
        if usesNativeCurl {
            switch pan.state {
            case .began:
                parent.manualInteraction(); panTracking = true
                panDirection = pan.velocity(in: pan.view).x < 0 ? 1 : -1
            case .ended, .cancelled, .failed:
                guard panTracking else { return }; panTracking = false
                guard pan.state == .ended, -delta.x * CGFloat(panDirection) >= 8,
                      abs(delta.x) >= abs(delta.y) * 1.5, curlPreparedKey == curlKey,
                      curlPager?.contains(panDirection) == false else { return }
                parent.pageBoundary(panDirection)
            default: break
            }
            return
        }
        let followsFinger = !(parent.reduceMotion || parent.reducePageMotion)
            && (parent.transition == .cover || parent.transition == .slide)
        switch pan.state {
        case .began:
            parent.manualInteraction()
            if followsFinger, let animation = pageAnimation, animation.canRegrab {
                let original = activePageTurn, callback = pageCallback
                activePageTurn = nil; pageCallback = nil; manualPage = true
                if let original { callback?(original, .cancelled) }
                panDirection = pageDirection; panStart = animation.pauseForInteraction()
            } else {
                cancelPage(webView); panDirection = 0; panStart = 0
            }
            panIdentity = UUID(); panTracking = true; panRelease = nil; panBoundary = nil
            panDelta = .zero; panVelocity = 0; pan.setTranslation(.zero, in: pan.view)
        case .changed:
            guard panTracking else { return }
            panDelta = delta
            if followsFinger, panDirection == 0, abs(delta.x) >= 16, abs(delta.x) >= abs(delta.y) * 1.5 {
                panDirection = delta.x < 0 ? 1 : -1
                advancePage(webView, direction: panDirection, request: nil, interactive: true)
            }
            if followsFinger, panStart == 0, panDirection != 0,
               delta.x * CGFloat(panDirection) > 16, abs(delta.x) >= abs(delta.y) * 1.5 {
                cancelPage(webView)
                panIdentity = UUID(); panTracking = true; panDelta = delta; panStart = 0
                panDirection = delta.x < 0 ? 1 : -1
                advancePage(webView, direction: panDirection, request: nil, interactive: true)
            }
            pageAnimation?.updateProgress(dragProgress(width: pan.view?.bounds.width ?? 0))
        case .ended, .cancelled, .failed:
            guard panTracking else { return }
            panTracking = false; panDelta = delta
            if panDirection == 0 { panDirection = delta.x < 0 ? 1 : -1 }
            let signed = panStart * (pan.view?.bounds.width ?? 0) - delta.x * CGFloat(panDirection)
            let qualifies = pan.state == .ended && signed >= 8 && abs(delta.y) < max(abs(delta.x), 8) * 1.5
            panRelease = qualifies
            panVelocity = pan.velocity(in: pan.view).x * -CGFloat(panDirection)
            if let boundary = panBoundary {
                panBoundary = nil
                if qualifies { parent.pageBoundary(boundary) } else { cancelPage(webView) }
            } else if let animation = pageAnimation, animation.canRegrab {
                animation.release(commit: qualifies, velocity: panVelocity)
            } else if !qualifies { cancelPage(webView) }
            else if !manualPage && activePageTurn == nil {
                advancePage(webView, direction: panDirection, request: nil)
            }
        default: break
        }
    }

    private func dragProgress(width: CGFloat) -> CGFloat {
        max(0, min(1, panStart - panDelta.x * CGFloat(panDirection) / max(1, width)))
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        guard !parent.paged, let webView = activeView, webView.scrollView === scrollView else { return }
        parent.manualInteraction(); cancelPage(webView)
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        // Paged transitions acknowledge only their exact native animator.
        // A late UIScrollView completion must not commit a new finger drag.
        guard !parent.paged, activePageTurn != nil || manualPage, let webView = activeView,
              webView.scrollView === scrollView else { return }
        commitPage(webView, generation: pageGeneration)
    }
}
