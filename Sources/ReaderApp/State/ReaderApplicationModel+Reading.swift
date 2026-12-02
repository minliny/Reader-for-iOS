import Foundation

extension ReaderApplicationModel {
    func open(_ book: ReaderBook, chapterIndex requestedIndex: UInt32? = nil) {
        guard !featureRecovery.blocksNewReader else { showFeedback("请先核对原换源或重新处理操作，再继续阅读"); return }
        guard openingBookID == nil, reader == nil else { return }
        let generation = UUID()
        navigationGeneration = generation
        openingBookID = book.bookId
        recoveryMessage = nil
        resetFeedback()
        Task {
            do {
                let chapters = try await service.chapters(for: book)
                let saved = try await service.progress(for: book)
                if let requestedIndex, !chapters.contains(where: { $0.index == requestedIndex }) { throw ReaderLibraryError.invalidPosition }
                let index = requestedIndex ?? saved.progress?.chapterIndex ?? chapters.first?.index ?? 0
                let selected = chapters.first(where: { $0.index == index })?.index ?? chapters.first?.index ?? 0
                let content = try await service.content(for: book, chapterIndex: selected)
                guard generation == navigationGeneration else { return }
                let sameBody = saved.progress?.chapterIndex == selected && saved.progress?.bodyVersion == content.bodyVersion &&
                    saved.progress?.processingVersion == content.processingVersion
                let offset = sameBody ? min(saved.progress?.chapterOffset ?? 0, content.scalarCount) : 0
                reader = ReaderActiveSession(id: UUID(), book: book, chapters: chapters, content: content,
                    scalarOffset: offset, progressRevision: saved.progressRevision, restorationID: UUID())
                lastConfirmedLocation = saved.found && sameBody ? locationKey(content: content, offset: offset) : nil
                locationSaveFailed = false
                openingBookID = nil
                scheduleReadingCacheWindow()
                await reloadHighlights()
            } catch {
                guard generation == navigationGeneration else { return }
                openingBookID = nil
                showFeedback(Self.readingFailureMessage(error, opening: true))
            }
        }
    }

    /// Translate stable Core outcomes into the smallest user-facing fact.
    /// Localized Core text remains a fallback; category/retryability carries
    /// the contract needed to distinguish an uncached body from a network
    /// request that can be retried.
    static func readingFailureMessage(_ error: Error, opening: Bool) -> String {
        guard let libraryError = error as? ReaderLibraryError else {
            return opening ? "暂时无法打开这本书，请重试" : "章节加载失败，已保留当前正文"
        }
        if case .core(_, _, let retryable, let reason) = libraryError {
            switch reason?.uppercased() {
            case "CACHE_MISSING", "CHAPTER_CACHE_MISSING":
                return opening ? "本章尚未缓存，请联网后重试" : "本章尚未缓存，已保留当前正文"
            case "NETWORK", "NETWORK_ENVIRONMENT", "HOST_NETWORK", "NETWORK_UNAVAILABLE":
                return opening ? "网络未完成，请联网后重试" : "网络未完成，已保留当前正文"
            default:
                if retryable { return opening ? "网络请求未完成，请联网后重试" : "网络请求未完成，已保留当前正文" }
            }
        }
        return opening ? "暂时无法打开这本书，请重试" : "章节加载失败，已保留当前正文"
    }

    /// Installs only the current Core catalog projection. A catalog read never
    /// acknowledges a write or replaces the live content/position/CAS lease.
    func refreshOnlineCatalog(sessionID: UUID, bookID: String) async throws -> ReaderOnlineDetail {
        guard let current = reader, current.id == sessionID, current.book.id == bookID,
              current.book.sourceId != "local", !chapterLoading, !closingReader, !sourceSwitchFrozen,
              let online = service as? any ReaderOnlineServing else { throw ReaderLibraryError.busy }
        let generation = UUID(); catalogGeneration = generation
        let detail = try await online.refreshOnlineCatalog(for: current.book)
        try Task.checkCancellation()
        guard catalogGeneration == generation, let live = reader, live.id == sessionID,
              live.book.id == bookID, !chapterLoading, !closingReader, !sourceSwitchFrozen else {
            throw CancellationError()
        }
        guard detail.book.id == live.book.id, !detail.chapters.isEmpty,
              Set(detail.chapters.map(\.index)).count == detail.chapters.count else {
            throw ReaderLibraryError.invalidResponse("updated catalog identity")
        }
        // Keep an already displayed body only when its canonical chapter still
        // has the same identity. Reordering/rebinding is not a position remap.
        guard let before = live.chapters.first(where: { $0.index == live.content.chapterIndex }),
              let after = detail.chapters.first(where: { $0.index == live.content.chapterIndex }),
              !after.url.isEmpty, before.url == after.url else { throw ReaderLibraryError.invalidPosition }
        if live.chapters != detail.chapters {
            var updated = live
            updated.chapters = detail.chapters
            updated.catalogGeneration = UUID()
            reader = updated
        }
        return detail
    }

    /// A native chapter-end callback can outlive the page turn before its Task
    /// first runs. Validate its original owner and position before dispatch.
    func changeChapterAutomatically(to index: UInt32, fromChapter chapterIndex: UInt32,
                                    sessionID: UUID, restorationID: UUID, turnID: UUID,
                                    owner: ReaderAutoPageOwner) async {
        guard owner.isWaitingForChapter(index, turn: turnID),
              let current = reader, current.id == sessionID, current.restorationID == restorationID,
              current.content.chapterIndex == chapterIndex, foreground, selection == nil,
              !chapterLoading, !closingReader, !sourceSwitchFrozen else { return }
        await changeChapter(to: index)
        // Success replaces restorationID. Completion still belongs only to
        // this session's pending turn, never a resumed or replacement turn.
        guard reader?.id == sessionID, owner.isWaitingForChapter(index, turn: turnID) else { return }
        if reader?.content.chapterIndex != index { owner.pause() }
    }

    func changeChapter(to index: UInt32, landingAtEnd: Bool = false) async {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen,
              current.chapters.contains(where: { $0.index == index }), index != current.content.chapterIndex else { return }
        let generation = UUID()
        chapterGeneration = generation
        chapterLoading = true
        cancelReadingCacheWindow()
        guard await flushReading(), reader?.id == current.id, chapterGeneration == generation else {
            chapterLoading = false
            return
        }
        do {
            let content = try await service.content(for: current.book, chapterIndex: index)
            guard reader?.id == current.id, chapterGeneration == generation else { return }
            reader?.content = content
            reader?.scalarOffset = landingAtEnd ? content.scalarCount : 0
            reader?.restorationID = UUID()
            selection = nil
            lastConfirmedLocation = nil
            chapterLoading = false
            enqueueCurrentLocation()
            scheduleReadingCacheWindow()
            await reloadHighlights()
        } catch {
            guard reader?.id == current.id, chapterGeneration == generation else { return }
            chapterLoading = false
            showFeedback(Self.readingFailureMessage(error, opening: false))
        }
    }

    func moveChapter(_ direction: Int, landingAtEnd: Bool = false) async {
        guard let current = reader,
              let position = current.chapters.firstIndex(where: { $0.index == current.content.chapterIndex }) else { return }
        let target = position + direction
        guard current.chapters.indices.contains(target) else { return }
        await changeChapter(to: current.chapters[target].index, landingAtEnd: landingAtEnd)
    }

    func recordVisibleOffset(_ offset: UInt64, sessionID: UUID, restorationID: UUID) {
        guard reader?.id == sessionID, reader?.restorationID == restorationID, !chapterLoading, !closingReader, !sourceSwitchFrozen,
              let count = reader?.content.scalarCount else { return }
        reader?.scalarOffset = min(offset, count)
        saveDebounce?.cancel()
        if !foreground {
            // A decelerating UITextView may deliver a final current-session
            // position after the background-edge flush has already finished.
            // Dispatch now so the save owns a lease before this job returns.
            saveDebounce = nil
            enqueueCurrentLocation()
            return
        }
        saveDebounce = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.enqueueCurrentLocation()
        }
    }

    func seek(to fraction: Double) {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen else { return }
        let fraction = min(1, max(0, fraction))
        reader?.scalarOffset = UInt64(Double(current.content.scalarCount) * fraction)
        reader?.restorationID = UUID()
        selection = nil
        enqueueCurrentLocation()
    }

    func seek(toScalar offset: UInt64) {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen else { return }
        reader?.scalarOffset = min(offset, current.content.scalarCount)
        reader?.restorationID = UUID()
        selection = nil
        enqueueCurrentLocation()
    }

    func jump(chapterIndex: UInt32, scalarOffset: UInt64) async {
        guard let current = reader else { return }
        if current.content.chapterIndex != chapterIndex { await changeChapter(to: chapterIndex) }
        guard reader?.id == current.id, reader?.content.chapterIndex == chapterIndex else { return }
        seek(toScalar: scalarOffset)
    }

    func jump(scope: ReaderContentPositionScope, scalarOffset: UInt64) async {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen,
              scope.sourceId == current.book.sourceId, scope.bookId == current.book.bookId,
              current.chapters.contains(where: { $0.index == scope.chapterIndex }) else { return }
        let generation = UUID()
        chapterGeneration = generation
        chapterLoading = true
        cancelReadingCacheWindow()
        defer { if chapterGeneration == generation { chapterLoading = false } }
        do {
            let content = try await service.content(for: current.book, chapterIndex: scope.chapterIndex)
            guard content.bodyVersion == scope.bodyVersion, content.processingVersion == scope.processingVersion,
                  scalarOffset <= content.scalarCount else { throw ReaderLibraryError.invalidPosition }
            guard await flushReading(), reader?.id == current.id, chapterGeneration == generation else { return }
            reader?.content = content
            reader?.scalarOffset = scalarOffset
            reader?.restorationID = UUID()
            selection = nil
            lastConfirmedLocation = nil
            enqueueCurrentLocation()
            scheduleReadingCacheWindow()
            await reloadHighlights()
        } catch {
            guard reader?.id == current.id, chapterGeneration == generation else { return }
            if current.book.sourceId != "local", let failure = error as? ReaderLibraryError,
               case .core = failure {
                showFeedback(Self.readingFailureMessage(failure, opening: false))
            } else {
                showFeedback(error.localizedDescription)
            }
        }
    }

    func jump(node: ReaderDirectoryNode, snapshot: ReaderDirectorySnapshot) async {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen,
              snapshot.sourceId == current.book.sourceId, snapshot.bookId == current.book.bookId,
              let feature = service as? any ReaderLibraryFeatures else { return }
        let generation = UUID(); chapterGeneration = generation; chapterLoading = true
        cancelReadingCacheWindow()
        defer { if chapterGeneration == generation { chapterLoading = false } }
        do {
            let target = try await feature.resolveDirectoryTarget(node, in: snapshot)
            let content = try await feature.content(for: current.book, target: target)
            let offset = target.chapterOffsetScalar ?? 0
            if let scope = target.positionScope {
                guard scope == (try ReaderContentPositionScope(book: current.book, content: content)) else { throw ReaderLibraryError.invalidPosition }
            }
            guard offset <= content.scalarCount else { throw ReaderLibraryError.invalidPosition }
            guard await flushReading(), reader?.id == current.id, chapterGeneration == generation else { return }
            reader?.content = content; reader?.scalarOffset = offset; reader?.restorationID = UUID()
            selection = nil; lastConfirmedLocation = nil; enqueueCurrentLocation()
            scheduleReadingCacheWindow()
            await reloadHighlights()
        } catch {
            guard reader?.id == current.id, chapterGeneration == generation else { return }
            if current.book.sourceId != "local", let failure = error as? ReaderLibraryError,
               case .core = failure {
                showFeedback(Self.readingFailureMessage(failure, opening: false))
            } else {
                showFeedback(error.localizedDescription)
            }
        }
    }

    @discardableResult
    func addBookmark(note: String = "") async -> Bool {
        guard let current = reader, !sourceSwitchFrozen, let feature = service as? any ReaderLibraryFeatures else { return false }
        let selected = selection.flatMap { $0.sourceId == current.book.sourceId && $0.bookId == current.book.bookId &&
            $0.chapterIndex == current.content.chapterIndex && $0.bodyVersion == current.content.bodyVersion &&
            $0.processingVersion == current.content.processingVersion ? $0 : nil }
        let offset = selected?.start ?? current.scalarOffset
        let text = selected?.text ?? String(current.content.content.unicodeScalars.dropFirst(Int(offset)).prefix(120))
        let result = await actions.perform("保存书签", scope: current.book.id) { id in
            _ = try await feature.createBookmark(for: current.book, content: current.content,
                scalarOffset: offset, text: text, note: note, operationID: id)
        }
        if result, reader?.id == current.id { showFeedback("书签已保存") }
        return result
    }

    func updateSelection(start: UInt64, end: UInt64, text: String, sessionID: UUID, restorationID: UUID) {
        guard let current = reader, !sourceSwitchFrozen, current.id == sessionID, current.restorationID == restorationID else { return }
        guard end > start, end <= current.content.scalarCount else { selection = nil; return }
        selection = ReaderTextSelection(sourceId: current.book.sourceId, bookId: current.book.bookId,
            chapterIndex: current.content.chapterIndex, bodyVersion: current.content.bodyVersion,
            processingVersion: current.content.processingVersion, start: start, end: end, text: text)
    }

    func reloadHighlights() async {
        guard let current = reader, let tools = service as? any ReaderReadingToolsServing else { return }
        do {
            let values = try await tools.highlights(for: current.book)
            guard reader?.id == current.id else { return }
            highlights = values
        } catch {
            guard reader?.id == current.id else { return }
            showFeedback("笔记读取失败，已有正文保留")
        }
    }

    func closeReader() async {
        guard let current = reader, !chapterLoading, !closingReader, !sourceSwitchFrozen else { return }
        closingReader = true
        cancelReadingCacheWindow()
        defer { closingReader = false }
        let generation = navigationGeneration
        guard await flushReading(), reader?.id == current.id, generation == navigationGeneration else { return }
        cancelReadingCacheWindow()
        navigationGeneration = UUID()
        chapterGeneration = UUID()
        reader = nil
        selection = nil
        highlights = []
        lastConfirmedLocation = nil
        observedReadingVisit = nil
        pendingReadingVisit = nil
        dispatchedReadingVisit = nil
        recoveryMessage = nil
        resetFeedback()
        await reloadLibrary()
    }

    @discardableResult
    func flushReading() async -> Bool {
        await flushReading(onlineRefreshFlush: false)
    }

    func flushReading(onlineRefreshFlush: Bool) async -> Bool {
        guard onlineChapterRefreshIntent == nil || onlineRefreshFlush else { return false }
        guard !sourceSwitchFrozen || sourceSwitchFlushing else { return false }
        let sessionID = reader?.id
        let navigation = navigationGeneration
        let generation = UUID()
        flushGeneration = generation
        saveDebounce?.cancel()
        enqueueCurrentLocation()
        await saveDrain?.value
        guard reader?.id == sessionID, navigationGeneration == navigation, flushGeneration == generation else { return false }
        do {
            try await service.flush()
            guard reader?.id == sessionID, navigationGeneration == navigation, flushGeneration == generation else { return false }
            if !locationSaveFailed { recoveryMessage = nil }
        }
        catch {
            guard reader?.id == sessionID, navigationGeneration == navigation, flushGeneration == generation else { return false }
            recoveryMessage = "阅读位置尚未确认保存，请重试原保存操作"
        }
        return recoveryMessage == nil
    }

    func enqueueCurrentLocation() {
        guard let current = reader, !sourceSwitchFrozen || sourceSwitchFlushing else { return }
        let key = locationKey(content: current.content, offset: current.scalarOffset)
        guard key != lastConfirmedLocation || pendingReadingVisit == current.id else { return }
        pendingLocation = (current.id, current.content, current.scalarOffset)
        guard saveDrain == nil else { return }
        saveDrain = Task { [weak self] in
            guard let self else { return }
            while let next = pendingLocation {
                pendingLocation = nil
                guard let current = reader, current.id == next.session else { continue }
                let targetKey = locationKey(content: next.content, offset: next.offset)
                // A flush may have queued the same location while its original
                // write was in flight. Its ACK must retire that duplicate too.
                guard targetKey != lastConfirmedLocation || pendingReadingVisit == next.session else { continue }
                do {
                    if let originalReceipt = try await service.reconcilePendingProgress(for: current.book) {
                        guard reader?.id == next.session else { continue }
                        reader?.progressRevision = originalReceipt.progressRevision
                        if let progress = originalReceipt.progress {
                            lastConfirmedLocation = "\(progress.chapterIndex):\(progress.bodyVersion ?? ""):\(progress.processingVersion ?? ""):\(progress.chapterOffset)"
                        }
                        if lastConfirmedLocation == targetKey {
                            if pendingReadingVisit == next.session, dispatchedReadingVisit == next.session {
                                pendingReadingVisit = nil
                                dispatchedReadingVisit = nil
                            }
                            if pendingReadingVisit != next.session {
                                locationSaveFailed = false
                                recoveryMessage = nil
                                continue
                            }
                        }
                    }
                    guard reader?.id == next.session else { continue }
                    if pendingReadingVisit == next.session { dispatchedReadingVisit = next.session }
                    let receipt = try await service.saveProgress(for: current.book, content: next.content,
                        scalarOffset: next.offset, expectedRevision: reader?.progressRevision)
                    guard reader?.id == next.session else { continue }
                    reader?.progressRevision = receipt.progressRevision
                    lastConfirmedLocation = locationKey(content: next.content, offset: next.offset)
                    if pendingReadingVisit == next.session { pendingReadingVisit = nil }
                    if dispatchedReadingVisit == next.session { dispatchedReadingVisit = nil }
                    locationSaveFailed = false
                    recoveryMessage = nil
                } catch {
                    guard reader?.id == next.session else { continue }
                    locationSaveFailed = true
                    recoveryMessage = "阅读位置尚未确认保存，请重试原保存操作"
                    break
                }
            }
            saveDrain = nil
            updateBackgroundLease()
        }
        updateBackgroundLease()
    }

    func locationKey(content: ReaderChapterContent, offset: UInt64) -> String {
        "\(content.chapterIndex):\(content.bodyVersion ?? ""):\(content.processingVersion ?? ""):\(offset)"
    }
}
