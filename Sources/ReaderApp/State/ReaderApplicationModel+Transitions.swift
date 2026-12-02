import Foundation

extension ReaderApplicationModel {
    /// Core owns replacement and position migration. Freeze the old scope
    /// until a terminal plus its fresh CAS observation can be adopted together.
    func refreshOnlineChapter(sessionID: UUID, restorationID: UUID) async {
        guard let current = reader, current.id == sessionID, current.restorationID == restorationID,
              current.book.sourceId != "local", !chapterLoading, !closingReader, !sourceSwitchFrozen,
              let adapter = service as? any ReaderOnlineContentRefreshing else { return }
        onlineChapterRefreshIntent = .init(original: current)
        onlineChapterRefreshBusy = true
        chapterLoading = true
        selection = nil
        saveDebounce?.cancel(); saveDebounce = nil
        cancelReadingCacheWindow()
        defer { onlineChapterRefreshBusy = false; chapterLoading = false }

        // This is the sole old-scope flush. No background edge or stale native
        // callback may enqueue that scope after the request starts.
        sourceSwitchFlushing = true
        let saved = await flushReading(onlineRefreshFlush: true)
        sourceSwitchFlushing = false
        guard saved, reader?.id == current.id, saveDrain == nil else {
            onlineChapterRefreshIntent = nil
            return
        }
        do {
            let result = try await adapter.refreshOnlineContent(for: current.book, current: current.content,
                scalarOffset: current.scalarOffset, upgradeCachedContent: current.content.sourceCorrectionRequired)
            let anchor = result.positionMigration.anchors.first { $0.id == "viewport" }
            guard let anchor, anchor.previousOffset == current.scalarOffset else { throw ReaderLibraryError.invalidPosition }
            try adoptOnlineChapterSnapshot(.init(content: result.content, progressSnapshot: result.progressSnapshot),
                original: current, viewportOffset: anchor.offset)
            if result.positionMigration.status == "preserved" {
                showFeedback("本章未替换，已保留原正文与位置")
            } else if result.positionMigration.isPartial {
                showFeedback("正文已更新，部分位置未能恢复，请检查书签与笔记")
            } else if result.positionMigration.status == "unchanged" {
                showFeedback("本章正文未变，阅读位置已保留")
            } else {
                showFeedback("本章已更新")
            }
            await reloadHighlights()
        } catch {
            // A new observation is recovery of the displayed scope, never an
            // acknowledgement of the lost request. Runtime must first fence
            // that original request before permitting this cache-only read.
            do {
                let observed = try await adapter.reconcileOnlineContent(for: current.book,
                    chapterIndex: current.content.chapterIndex)
                let sameScope = observed.content.bodyVersion == current.content.bodyVersion &&
                    observed.content.processingVersion == current.content.processingVersion &&
                    observed.progressSnapshot.progress?.chapterOffset == current.scalarOffset
                try adoptOnlineChapterSnapshot(observed, original: current)
                if sameScope {
                    if case ReaderLibraryError.core(_, let message, _, let reason) = error,
                       reason == "SOURCE_RULE_FAILED" {
                        showFeedback(message + "，已保留当前正文")
                    } else {
                        showFeedback("本章重新获取未完成，已保留当前正文与位置")
                    }
                } else {
                    showFeedback("重新获取的结果未确认，已按当前正文与位置恢复阅读")
                }
                await reloadHighlights()
            } catch {
                // Keep the old session visible and frozen. The existing
                // recovery surface offers only reconciliation, never replay.
            }
        }
    }

    func reconcileOnlineChapterRefresh() async {
        guard let intent = onlineChapterRefreshIntent, !onlineChapterRefreshBusy,
              reader?.id == intent.original.id,
              let adapter = service as? any ReaderOnlineContentRefreshing else { return }
        onlineChapterRefreshBusy = true; chapterLoading = true
        defer { onlineChapterRefreshBusy = false; chapterLoading = false }
        do {
            let observed = try await adapter.reconcileOnlineContent(for: intent.original.book,
                chapterIndex: intent.original.content.chapterIndex)
            try adoptOnlineChapterSnapshot(observed, original: intent.original)
            showFeedback("已核对当前正文与阅读位置")
            await reloadHighlights()
        } catch {
            // Retain the same frozen intent. Closing a message cannot authorize
            // old-body writes or a second HTTP request.
        }
    }

    private func adoptOnlineChapterSnapshot(_ snapshot: ReaderOnlineContentSnapshot,
                                           original: ReaderActiveSession, viewportOffset: UInt64? = nil) throws {
        let content = snapshot.content, observed = snapshot.progressSnapshot
        guard onlineChapterRefreshIntent?.original.id == original.id, reader?.id == original.id,
              content.sourceId == original.book.sourceId, content.bookId == original.book.bookId,
              content.chapterIndex == original.content.chapterIndex,
              let body = content.bodyVersion, !body.isEmpty,
              let processing = content.processingVersion, !processing.isEmpty,
              let revision = observed.progressRevision, !revision.isEmpty, observed.found,
              let position = observed.progress, position.sourceId == content.sourceId,
              position.bookId == content.bookId, position.chapterIndex == content.chapterIndex,
              position.bodyVersion == body, position.processingVersion == processing,
              position.chapterOffset <= content.scalarCount,
              (viewportOffset ?? position.chapterOffset) <= content.scalarCount else {
            throw ReaderLibraryError.invalidPosition
        }
        saveDebounce?.cancel(); saveDebounce = nil; pendingLocation = nil
        chapterGeneration = UUID(); navigationGeneration = UUID()
        reader = ReaderActiveSession(id: UUID(), book: original.book, chapters: original.chapters,
            catalogGeneration: original.catalogGeneration, content: content,
            scalarOffset: viewportOffset ?? position.chapterOffset, progressRevision: revision, restorationID: UUID())
        selection = nil; highlights = []
        lastConfirmedLocation = locationKey(content: content, offset: position.chapterOffset)
        locationSaveFailed = false; recoveryMessage = nil
        onlineChapterRefreshIntent = nil
        scheduleReadingCacheWindow()
    }

    /// A switch owns the original session until Runtime confirms its terminal.
    /// An acknowledged target is retained across later Host catalog failures;
    /// retrying that adoption never sends a second switch intent.
    func switchOnlineSource(_ candidate: ReaderOnlineCandidate, operationID: String) async throws {
        guard !operationID.isEmpty, !sourceSwitchInFlight, localReprocessIntent == nil, onlineChapterRefreshIntent == nil,
              let adapter = service as? any ReaderSourceSwitchServing,
              let current = reader, current.book.sourceId != "local", !chapterLoading, !closingReader else {
            throw ReaderLibraryError.busy
        }
        sourceSwitchInFlight = true
        defer { sourceSwitchInFlight = false }
        if let original = sourceSwitchIntent {
            guard original.id == operationID, original.original.id == current.id,
                  original.candidate == candidate else { throw ReaderLibraryError.busy }
        } else {
            guard current.book.id != candidate.id else { throw ReaderLibraryError.invalidPosition }
            guard let admission = service as? any ReaderSourceSwitchCandidateServing else {
                throw ReaderLibraryError.core(code: "INVALID_PARAMS", message: "暂时无法核对同书来源，原书已保留。",
                                              retryable: false, reason: "SOURCE_SWITCH_CANDIDATE_ADMISSION_FAILED")
            }
            let admitted = try await admission.sourceSwitchCandidates(for: current.book, among: [candidate])
            guard reader?.id == current.id, reader?.restorationID == current.restorationID,
                  !chapterLoading, !closingReader, localReprocessIntent == nil, onlineChapterRefreshIntent == nil else {
                throw ReaderLibraryError.busy
            }
            guard admitted.contains(where: {
                Data($0.sourceId.utf8) == Data(candidate.sourceId.utf8) && Data($0.bookId.utf8) == Data(candidate.bookId.utf8)
            }) else {
                throw ReaderLibraryError.core(code: "INVALID_PARAMS", message: "该候选未通过同书核对，原书与阅读位置已保留。",
                                              retryable: false, reason: "SOURCE_SWITCH_CANDIDATE_ADMISSION_FAILED")
            }
            sourceSwitchIntent = SourceSwitchIntent(id: operationID, original: current, candidate: candidate)
            selection = nil
            saveDebounce?.cancel(); saveDebounce = nil
            cancelReadingCacheWindow()
        }
        if let restoredBook = sourceSwitchIntent?.rollbackBook {
            if sourceSwitchIntent?.rollbackNeedsTerminal == true, let intent = sourceSwitchIntent {
                do {
                    _ = try await adapter.switchOnlineBook(from: intent.original.book,
                        currentChapterIndex: intent.original.content.chapterIndex,
                        currentChapterTitle: intent.original.content.chapterTitle, candidate: intent.candidate, operationID: intent.id)
                    throw ReaderLibraryError.operationPending(operationID)
                } catch let rollback as ReaderSourceSwitchRolledBack {
                    sourceSwitchIntent?.rollbackSnapshot = rollback.restoredProgressSnapshot
                    sourceSwitchIntent?.rollbackFailure = rollback.localizedDescription
                    sourceSwitchIntent?.rollbackNeedsTerminal = false
                } catch { throw ReaderLibraryError.operationPending(operationID) }
            }
            let failure = sourceSwitchIntent?.rollbackFailure ?? "已恢复原书"
            do { try await refreshRolledBackSession(restoredBook, operationID: operationID) }
            catch { throw ReaderLibraryError.operationPending(operationID) }
            throw ReaderLibraryError.core(code: "SOURCE_SWITCH_ROLLED_BACK", message: failure, retryable: false, reason: nil)
        }
        do {
            guard let intent = sourceSwitchIntent else { throw ReaderLibraryError.invalidPosition }
            if !intent.oldPositionConfirmed {
                sourceSwitchFlushing = true
                let saved = await flushReading()
                sourceSwitchFlushing = false
                guard saved, reader?.id == intent.original.id else { throw ReaderLibraryError.operationPending(operationID) }
                sourceSwitchIntent?.oldPositionConfirmed = true
            }
            if sourceSwitchIntent?.prepared == nil {
                let result = try await adapter.switchOnlineBook(from: intent.original.book,
                    currentChapterIndex: intent.original.content.chapterIndex,
                    currentChapterTitle: intent.original.content.chapterTitle, candidate: candidate, operationID: operationID)
                guard sourceSwitchIntent?.id == operationID, reader?.id == intent.original.id else {
                    throw ReaderLibraryError.operationPending(operationID)
                }
                sourceSwitchIntent?.prepared = result
            }
            guard let result = sourceSwitchIntent?.prepared,
                  result.book.id == candidate.id, result.content.sourceId == result.book.sourceId,
                  result.content.bookId == result.book.bookId else { throw ReaderLibraryError.operationPending(operationID) }
            let chapters = try await service.chapters(for: result.book)
            guard chapters.contains(where: { $0.index == result.content.chapterIndex }),
                  sourceSwitchIntent?.id == operationID, reader?.id == intent.original.id else {
                throw ReaderLibraryError.operationPending(operationID)
            }
            let position = result.progressSnapshot.progress
            let matching = position?.sourceId == result.book.sourceId && position?.bookId == result.book.bookId &&
                position?.chapterIndex == result.content.chapterIndex && position?.bodyVersion == result.content.bodyVersion &&
                position?.processingVersion == result.content.processingVersion
            let offset = matching ? min(position?.chapterOffset ?? 0, result.content.scalarCount) : 0
            saveDebounce?.cancel(); saveDebounce = nil
            pendingLocation = nil
            chapterGeneration = UUID(); navigationGeneration = UUID()
            let restorationID = UUID()
            reader = ReaderActiveSession(id: UUID(), book: result.book, chapters: chapters, content: result.content,
                scalarOffset: offset, progressRevision: result.progressSnapshot.progressRevision, restorationID: restorationID)
            selection = nil; highlights = []
            lastConfirmedLocation = result.progressSnapshot.found && matching ? locationKey(content: result.content, offset: offset) : nil
            locationSaveFailed = false; recoveryMessage = nil
            sourceSwitchIntent = nil
            scheduleReadingCacheWindow()
            await reloadHighlights()
            await reloadLibrary()
            if reader?.restorationID == restorationID, let notice = result.positionNotice { showFeedback(notice) }
        } catch {
            sourceSwitchFlushing = false
            if let rollback = error as? ReaderSourceSwitchRolledBack {
                sourceSwitchIntent?.rollbackBook = rollback.restoredBook
                sourceSwitchIntent?.rollbackSnapshot = rollback.restoredProgressSnapshot
                sourceSwitchIntent?.rollbackNeedsTerminal = false
                sourceSwitchIntent?.rollbackFailure = rollback.localizedDescription
                do { try await refreshRolledBackSession(rollback.restoredBook, operationID: operationID) }
                catch { throw ReaderLibraryError.operationPending(operationID) }
                throw error
            }
            if let refresh = error as? ReaderSourceSwitchRefreshRequired {
                sourceSwitchIntent?.rollbackBook = refresh.restoredBook
                sourceSwitchIntent?.rollbackNeedsTerminal = true
                sourceSwitchIntent?.rollbackFailure = refresh.localizedDescription
                throw ReaderLibraryError.operationPending(operationID)
            }
            if sourceSwitchIntent?.prepared != nil { throw ReaderLibraryError.operationPending(operationID) }
            if case ReaderLibraryError.operationPending = error { throw ReaderLibraryError.operationPending(operationID) }
            // Only a confirmed absence of unfinished original work releases the
            // old session. Query failure is uncertainty, never permission to write.
            if let feature = service as? any ReaderLibraryFeatures,
               let pending = try? await feature.pendingFeatureOperations(), !pending.contains(where: { $0.id == operationID }) {
                sourceSwitchIntent = nil
                scheduleReadingCacheWindow()
                throw error
            }
            throw ReaderLibraryError.operationPending(operationID)
        }
    }

    /// Reprocessing is explicit and separate from saving a rule. Core alone
    /// reparses and migrates scalar anchors; Host adopts only its new snapshot.
    func reprocessLocalCurrentBook(operationID: String) async throws {
        guard !operationID.isEmpty, !localReprocessInFlight, sourceSwitchIntent == nil,
              let feature = service as? any ReaderLibraryFeatures, let current = reader,
              current.book.sourceId == "local", !chapterLoading, !closingReader else { throw ReaderLibraryError.busy }
        if let intent = localReprocessIntent {
            guard intent.id == operationID, intent.original.id == current.id else { throw ReaderLibraryError.busy }
        } else {
            localReprocessIntent = LocalReprocessIntent(id: operationID, original: current)
            selection = nil; saveDebounce?.cancel(); saveDebounce = nil; cancelReadingCacheWindow()
        }
        localReprocessInFlight = true
        defer { localReprocessInFlight = false; sourceSwitchFlushing = false }
        do {
            guard let intent = localReprocessIntent else { throw ReaderLibraryError.invalidPosition }
            if !intent.oldPositionConfirmed {
                sourceSwitchFlushing = true
                let saved = await flushReading()
                sourceSwitchFlushing = false
                guard saved, reader?.id == intent.original.id else { throw ReaderLibraryError.operationPending(operationID) }
                localReprocessIntent?.oldPositionConfirmed = true
            }
            if localReprocessIntent?.prepared == nil {
                let result = try await feature.reprocessLocalBook(intent.original.book, operationID: operationID)
                guard localReprocessIntent?.id == operationID, reader?.id == intent.original.id else {
                    throw ReaderLibraryError.operationPending(operationID)
                }
                localReprocessIntent?.prepared = result
            }
            guard let result = localReprocessIntent?.prepared, result.book.id == intent.original.book.id else {
                throw ReaderLibraryError.operationPending(operationID)
            }
            let chapters = try await service.chapters(for: result.book)
            let snapshot = try await service.progress(for: result.book)
            let requested = snapshot.progress?.chapterIndex ?? chapters.first?.index ?? 0
            let selected = chapters.first(where: { $0.index == requested })?.index ?? chapters.first?.index ?? 0
            let content = try await service.content(for: result.book, chapterIndex: selected)
            guard localReprocessIntent?.id == operationID, reader?.id == intent.original.id else {
                throw ReaderLibraryError.operationPending(operationID)
            }
            let matching = snapshot.progress?.chapterIndex == content.chapterIndex &&
                snapshot.progress?.bodyVersion == content.bodyVersion && snapshot.progress?.processingVersion == content.processingVersion
            let offset = matching ? min(snapshot.progress?.chapterOffset ?? 0, content.scalarCount) : 0
            pendingLocation = nil; saveDebounce?.cancel(); saveDebounce = nil
            chapterGeneration = UUID(); navigationGeneration = UUID()
            reader = ReaderActiveSession(id: UUID(), book: result.book, chapters: chapters, content: content,
                scalarOffset: offset, progressRevision: snapshot.progressRevision, restorationID: UUID())
            selection = nil; highlights = []; locationSaveFailed = false; recoveryMessage = nil
            lastConfirmedLocation = snapshot.found && matching ? locationKey(content: content, offset: offset) : nil
            localReprocessIntent = nil
            await reloadHighlights(); await reloadLibrary()
        } catch {
            if localReprocessIntent?.prepared != nil { throw ReaderLibraryError.operationPending(operationID) }
            if case ReaderLibraryError.operationPending = error { throw error }
            if let pending = try? await feature.pendingFeatureOperations(), !pending.contains(where: { $0.id == operationID }) {
                localReprocessIntent = nil
                throw error
            }
            throw ReaderLibraryError.operationPending(operationID)
        }
    }

    /// Called only after Runtime's original rollback terminal. The fresh read
    /// supplies the newly leased observation revision; it never confirms rollback.
    private func refreshRolledBackSession(_ book: ReaderBook, operationID: String) async throws {
        guard let intent = sourceSwitchIntent, intent.id == operationID,
              reader?.id == intent.original.id, book.id == intent.original.book.id else {
            throw ReaderLibraryError.operationPending(operationID)
        }
        let snapshot: ReaderProgressSnapshot
        if let confirmed = intent.rollbackSnapshot { snapshot = confirmed }
        else { snapshot = try await service.progress(for: book) }
        let position = snapshot.progress
        let index = position?.chapterIndex ?? intent.original.content.chapterIndex
        let content: ReaderChapterContent
        if index == intent.original.content.chapterIndex,
           position?.bodyVersion == intent.original.content.bodyVersion,
           position?.processingVersion == intent.original.content.processingVersion {
            content = intent.original.content
        } else { content = try await service.content(for: book, chapterIndex: index) }
        guard sourceSwitchIntent?.id == operationID, reader?.id == intent.original.id else {
            throw ReaderLibraryError.operationPending(operationID)
        }
        let matching = position?.sourceId == book.sourceId && position?.bookId == book.bookId &&
            position?.chapterIndex == content.chapterIndex && position?.bodyVersion == content.bodyVersion &&
            position?.processingVersion == content.processingVersion
        let offset = matching ? min(position?.chapterOffset ?? 0, content.scalarCount) : 0
        reader?.content = content
        reader?.scalarOffset = offset
        reader?.progressRevision = snapshot.progressRevision
        reader?.restorationID = UUID()
        lastConfirmedLocation = snapshot.found && matching ? locationKey(content: content, offset: offset) : nil
        selection = nil; locationSaveFailed = false; recoveryMessage = nil
        sourceSwitchIntent = nil
        scheduleReadingCacheWindow()
    }

    func cancelReadingCacheWindow() {
        cacheWindowGeneration = UUID()
        cacheWindowTask?.cancel(); cacheWindowTask = nil
        if let generation = cacheWindowFeedbackGeneration, generation == feedbackGeneration {
            resetFeedback()
        }
        cacheWindowFeedbackGeneration = nil
    }

    /// Opportunistic current/adjacent-body cache, separate from the user's
    /// explicit download queue. A failed or obsolete window never clears text.
    func scheduleReadingCacheWindow() {
        cancelReadingCacheWindow()
        guard foreground, !sourceSwitchFrozen, let current = reader, current.book.sourceId != "local",
              let downloads = service as? any ReaderDownloadServing else { return }
        let generation = cacheWindowGeneration
        cacheWindowTask = Task { [weak self] in
            defer {
                if let self, generation == self.cacheWindowGeneration { self.cacheWindowTask = nil }
            }
            do {
                let result = try await downloads.cacheReadingWindow(current.book, around: current.content.chapterIndex)
                guard let self, !Task.isCancelled, foreground, !sourceSwitchFrozen,
                      generation == cacheWindowGeneration, let active = reader,
                      active.id == current.id, active.book.id == current.book.id,
                      active.content.chapterIndex == current.content.chapterIndex,
                      active.content.bodyVersion == current.content.bodyVersion,
                      active.content.processingVersion == current.content.processingVersion,
                      !result.failedIndexes.isEmpty, feedback == nil,
                      cacheWindowFailureReportedSessionID != current.id else { return }
                let feedbackToken = UUID()
                cacheWindowFailureReportedSessionID = current.id
                cacheWindowFeedbackGeneration = feedbackToken
                presentFeedback("相邻章节缓存未完成", generation: feedbackToken)
            } catch {
                // Cancellation, a draining window's busy slot, and failures
                // before chapter results do not establish failed neighbours.
            }
        }
    }
}
