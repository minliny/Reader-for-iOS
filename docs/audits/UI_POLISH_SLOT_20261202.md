# UI Polish Slot Ledger

- Date: 2026-12-02
- Branch: `rebuild/ios-baseline-20261201`
- Source baseline: `7acce12`
- Scope: UI, design tokens, and documentation only.
- Visual authority: pinned Reader-UI `00797043d3f992946fe196b23e62ef1e1fc5bb3c` and its generated iOS metrics.
- Evidence level: source inspection and static audit. No simulator, golden-image, device, or user-acceptance result is claimed.

## Status Vocabulary

| Status | Meaning |
| --- | --- |
| `MIGRATED` | The source literal now resolves to a semantic metric. This is not visual or user acceptance. |
| `DEFERRED` | A visual treatment remains an explicit polish slot. It has no acceptance claim. |

## Markers

| Marker | Location | Scope | Status |
| --- | --- | --- | --- |
| `UI_POLISH_SLOT: button-press-decoration` | `Sources/ReaderDesign/UI/ReaderPrimitives.swift` | Existing slot for future pressed-state decoration on `ReaderButton`; interaction and ownership are unchanged. | `DEFERRED` |
| `UI_POLISH_SLOT: local-semantic-metrics-promotion` | `Sources/ReaderDesign/Theme/ReaderTheme.swift` | New local bridge for semantic cover, paper-swatch, speech-surface, and form-target metrics missing from the pinned Reader-UI metric generator. Promote to Reader-UI when the next UI input update is authorized. | `DEFERRED` |
| `UI_POLISH_SLOT: shadow-radius-tokenization` | Shared visual effects | Shadow blur radii remain source-local and are outside this corner-radius/touch-target closure. Representative sites are `ReaderPrimitives.swift`, `TransientToast.swift`, `ControlPanel.swift`, `ReaderReadingChrome.swift`, `SpeechPlaybackViews.swift`, and `MangaReadingPresentation.swift`. | `DEFERRED` |

## Migrated Metrics

| Value | Semantic metric | Source sites |
| --- | --- | --- |
| Shelf cover radius `7` | `ReaderDesignMetrics.shelfBookCoverRadius` | `Sources/ReaderApp/Bookshelf/ShelfBookRow.swift` |
| Paper swatch radius `7` | `ReaderDesignMetrics.paperSwatchRadius` | `Sources/ReaderApp/Reading/Controls/PaperControls.swift` |
| Generic book-row cover radius `8` | `ReaderDesignMetrics.bookRowCoverRadius` | `Sources/ReaderDesign/UI/ReaderPrimitives.swift` |
| Speech configuration section radius `16` | `ReaderDesignMetrics.speechConfigSectionRadius` | `Sources/ReaderApp/Settings/SpeechConfigurationScreen.swift` |
| Speech artwork radius `13` | `ReaderDesignMetrics.speechPlaybackArtworkRadius` | `Sources/ReaderApp/Reading/Controls/SpeechPlaybackViews.swift` |
| Speech preset radius `12` | `ReaderDesignMetrics.speechPlaybackPresetRadius` | `Sources/ReaderApp/Reading/Controls/SpeechPlaybackViews.swift` |
| Source form height `40` | `ReaderDesignMetrics.sourceFormFieldMinimumHeight` (`44`) | `Sources/ReaderApp/Source/SourceImportPage.swift` |

## Static Audit

- Production hard-coded colors: none found after excluding generated token plumbing. `ReaderThemeColor` conversions and `ReaderPaper` colors are derived from generated tokens; `Color.clear` is used only as layout spacing.
- Production literal corner radii: none found in `Sources/**` after migration.
- `ReaderAppRole` direct business use: none found outside `Sources/ReaderDesign`.
- Shadow blur radii remain literal source-local values and are recorded as the deferred `UI_POLISH_SLOT: shadow-radius-tokenization` slot above.

## Owner Handoff

The active source-Page decoupling moved the two `ReaderDesignMetrics.sourceFormFieldHeight` callsites to `Sources/ReaderApp/Source/SourceImportPage.swift`. That Page remained owned by the concurrent decoupling task and was not edited here. The Page owner switched both callsites to `ReaderDesignMetrics.sourceFormFieldMinimumHeight` (`44`) with no other visual change.

## Validation

- `python3 Scripts/check-architecture.py`: `PASS`.
- `python3 Scripts/sync-inputs.py --check`: `71 pinned inputs; 0 stale`.
- Isolated `ReaderDesign` compile: `PASS`.
- Full app compile: `PASS` with isolated `/private/tmp/reader-ui-polish-design-derived` DerivedData, `CODE_SIGNING_ALLOWED=NO`, and no simulator launch.

## Not Run

- Simulator/UI tests: `NOT_RUN`.
- Golden screenshot comparison: `NOT_RUN`.
- Device or interactive visual review: `NOT_RUN`.
- User acceptance: `NOT_RUN`.

