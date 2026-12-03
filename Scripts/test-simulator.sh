#!/usr/bin/env bash
# An explicit, already-authorized, isolated iOS Simulator is required.
# The two process phases share only synthetic data in the test app's container.
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:?usage: test-simulator.sh build|write|cold|wave2write|wave2cold|design|m2host|m2edit|m2write|m2cold|m2ui|m2ui-source|m2ui-online|m3write|m3cold|m3download-kill|m3switch-kill|m3speech|m3ui-manga|m3ui-speech|m4-exact47-write|m4-exact47-cold|m4-exact47-rollback-write|m4-exact47-rollback-cold|m4-lostack-write|m4-lostack-cold|m4-reject-write|m4-reject-cold <UDID> <derived> <evidence>}"
device="${2:?isolated simulator UDID required}"
derived="${3:?isolated DerivedData path required}"
evidence="${4:?immutable evidence directory required}"
mkdir -p "$evidence"
target="platform=iOS Simulator,id=$device"

reset_ui_app_data() {
  xcrun simctl terminate "$device" io.reader.minliny 2>/dev/null || true
  xcrun simctl uninstall "$device" io.reader.minliny 2>/dev/null || true
  xcrun simctl uninstall "$device" io.reader.minliny.rebuild.m1.ui-tests.xctrunner 2>/dev/null || true
}

m3_run_mid_operation_kill() {
  local scenario="$1"
  local flag="$2"
  local writer_test="$3"
  local cold_test="$4"
  local checkpoint_name="$5"
  local -a runs
  shopt -s nullglob
  runs=("$derived"/Build/Products/*.xctestrun)
  [[ ${#runs[@]} -eq 1 ]]
  local source_run="${runs[0]}"
  local temporary configured_run
  temporary="$(mktemp "$(dirname "$source_run")/.${scenario}.XXXXXXXX")"
  configured_run="${temporary}.xctestrun"
  mv "$temporary" "$configured_run"
  trap 'rm -f "$configured_run"' EXIT
  python3 - "$source_run" "$configured_run" "$flag" <<'PY'
import plistlib
import sys

with open(sys.argv[1], "rb") as source:
    run = plistlib.load(source)
host = run["ReaderAppTests"]
environment = host.setdefault("EnvironmentVariables", {})
environment[sys.argv[3]] = "1"
with open(sys.argv[2], "wb") as output:
    plistlib.dump(run, output, sort_keys=False)
PY

  local writer_log="$evidence/${scenario}-writer.log"
  local writer_result="$evidence/${scenario}-writer.xcresult"
  local cold_log="$evidence/${scenario}-cold.log"
  local cold_result="$evidence/${scenario}-cold.xcresult"
  local receipt="$evidence/${scenario}-receipt.txt"
  local process_receipt="$evidence/${scenario}-writer-process.txt"

  xcodebuild -xctestrun "$configured_run" -destination "$target" -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 120 \
    -collect-test-diagnostics never -resultBundlePath "$writer_result" \
    -only-testing:"$writer_test" test-without-building > "$writer_log" 2>&1 &
  local writer_xcodebuild_pid=$!
  local deadline=$((SECONDS + 120))
  local writer_test_pid=""
  local checkpoint=""
  while (( SECONDS < deadline )); do
    local container=""
    if container="$(xcrun simctl get_app_container "$device" io.reader.minliny data 2>/dev/null)"; then
      checkpoint="$container/Library/Application Support/XPLAT-M1-WAVE1-XCTest/$checkpoint_name"
      if [[ -f "$checkpoint" ]]; then
        local candidate=""
        if candidate="$(python3 - "$checkpoint" <<'PY'
import json
import sys

try:
    with open(sys.argv[1], "r", encoding="utf-8") as source:
        pid = json.load(source).get("pid")
except (OSError, ValueError):
    raise SystemExit(1)
if not isinstance(pid, int) or pid <= 1:
    raise SystemExit(1)
print(pid)
PY
)"; then
          local command=""
          command="$(ps -p "$candidate" -o command= 2>/dev/null || true)"
          if [[ "$command" == *"ReaderApp"* ]]; then
            writer_test_pid="$candidate"
            break
          fi
        fi
      fi
    fi
    if ! kill -0 "$writer_xcodebuild_pid" 2>/dev/null; then
      echo "M3 writer xcodebuild exited before producing a checkpoint: $scenario" >&2
      tail -n 120 "$writer_log" >&2
      return 1
    fi
    sleep 0.2
  done
  if [[ -z "$writer_test_pid" ]]; then
    echo "M3 writer PID checkpoint timeout: $scenario" >&2
    kill -TERM "$writer_xcodebuild_pid" 2>/dev/null || true
    wait "$writer_xcodebuild_pid" 2>/dev/null || true
    return 1
  fi
  if [[ "$writer_test_pid" == "$writer_xcodebuild_pid" ]]; then
    echo "M3 checkpoint PID resolved to xcodebuild instead of the test host" >&2
    return 1
  fi

  cp "$checkpoint" "$evidence/${scenario}-writer-checkpoint.json"
  ps -p "$writer_test_pid" -o pid=,ppid=,etime=,command= > "$process_receipt"
  printf 'writer_xcodebuild_pid=%s\nwriter_test_pid=%s\ncheckpoint=%s\n' \
    "$writer_xcodebuild_pid" "$writer_test_pid" "$checkpoint" >> "$process_receipt"
  if ! kill -KILL "$writer_test_pid"; then
    echo "Could not SIGKILL exact M3 writer test PID $writer_test_pid" >&2
    return 1
  fi

  local wait_deadline=$((SECONDS + 60))
  while kill -0 "$writer_xcodebuild_pid" 2>/dev/null && (( SECONDS < wait_deadline )); do
    sleep 0.2
  done
  if kill -0 "$writer_xcodebuild_pid" 2>/dev/null; then
    echo "M3 writer xcodebuild did not exit after the test host SIGKILL" >&2
    kill -TERM "$writer_xcodebuild_pid" 2>/dev/null || true
    wait "$writer_xcodebuild_pid" 2>/dev/null || true
    return 1
  fi
  local writer_status=0
  wait "$writer_xcodebuild_pid" || writer_status=$?
  if kill -0 "$writer_test_pid" 2>/dev/null; then
    echo "M3 writer test PID $writer_test_pid survived SIGKILL" >&2
    return 1
  fi
  if (( writer_status == 0 )); then
    echo "M3 writer test exited normally; expected external SIGKILL" >&2
    return 1
  fi

  printf 'scenario=%s\nwriter_test=%s\nwriter_xcodebuild_pid=%s\nwriter_test_pid=%s\nwriter_sigkill=PASS\nwriter_xcodebuild_status=%s\ncold_test=%s\n' \
    "$scenario" "$writer_test" "$writer_xcodebuild_pid" "$writer_test_pid" "$writer_status" "$cold_test" > "$receipt"
  xcodebuild -xctestrun "$source_run" -destination "$target" -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 120 \
    -collect-test-diagnostics never -resultBundlePath "$cold_result" \
    -only-testing:"$cold_test" test-without-building 2>&1 | tee "$cold_log"
  printf 'cold_xcresult=%s\n' "$cold_result" >> "$receipt"
  trap - EXIT
  rm -f "$configured_run"
}

case "$mode" in
  build)
    python3 Scripts/sync-inputs.py --check
    python3 Scripts/framework-receipt.py "$PWD" --check
    xcodegen generate
    xcodebuild -project ReaderRebuild.xcodeproj -scheme ReaderRebuild -configuration Debug \
      -destination "${READER_TEST_BUILD_DESTINATION:-$target}" -derivedDataPath "$derived" -parallelizeTargets -jobs 4 -showBuildTimingSummary \
      ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES \
      build-for-testing
    product="$derived/Build/Products/Debug-iphonesimulator/ReaderApp.app"
    # macOS can attach FinderInfo to generated package folders. Strip
    # only this metadata on the isolated output before strict validation.
    xattr -dr com.apple.FinderInfo "$product" 2>/dev/null || true
    codesign --verify --deep --strict "$product"
    codesign -d -v "$product"
    hosted="$product/PlugIns/ReaderAppTests.xctest"
    if [[ ! -d "$hosted" ]]; then hosted="$(dirname "$product")/ReaderAppTests.xctest"; fi
    python3 Scripts/check-bundle.py "$product" "$hosted"
    ui_runner="$(dirname "$product")/ReaderAppUITests-Runner.app"
    xattr -dr com.apple.FinderInfo "$ui_runner" 2>/dev/null || true
    codesign --verify --deep --strict "$ui_runner"
    codesign -d -v "$ui_runner"
    ;;
  m3download-kill)
    m3_run_mid_operation_kill \
      m3download-kill READER_M3_KILL_DOWNLOAD_WRITER \
      ReaderAppTests/M3MangaTests/test03KillMidMangaDownloadWriter \
      ReaderAppTests/M3MangaTests/test04MangaDownloadRecoversAfterSIGKILL \
      M3-download-kill.json
    ;;
  m3switch-kill)
    m3_run_mid_operation_kill \
      m3switch-kill READER_M3_KILL_SWITCH_WRITER \
      ReaderAppTests/M3MangaTests/test05KillMidMangaSourceSwitchWriter \
      ReaderAppTests/M3MangaTests/test06MangaSourceSwitchRecoversAfterSIGKILL \
      M3-source-switch-kill.json
    ;;
  write|cold|wave2write|wave2cold|design|m2host|m2edit|m2write|m2cold|m2ui|m2ui-source|m2ui-online|m3write|m3cold|m3speech|m3ui-manga|m3ui-speech|m4-exact47-write|m4-exact47-cold|m4-exact47-rollback-write|m4-exact47-rollback-cold|m4-lostack-write|m4-lostack-cold|m4-reject-write|m4-reject-cold)
    if [[ "$mode" == m2ui* || "$mode" == m3ui-* ]]; then
      reset_ui_app_data
    fi
    shopt -s nullglob
    runs=("$derived"/Build/Products/*.xctestrun)
    [[ ${#runs[@]} -eq 1 ]]
    timeout=120
    if [[ "$mode" == m3write ]]; then
      tests=(-only-testing:ReaderAppTests/M3MangaTests/test01LoopbackTransferRetryTilesBudgetAndSave)
    elif [[ "$mode" == m3cold ]]; then
      tests=(-only-testing:ReaderAppTests/M3MangaTests/test02IndependentProcessRestoresLogicalPageAndPoint)
    elif [[ "$mode" == m4-exact47-write ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test10ExactLibrary47RestoreCompletesFourStages)
      timeout=240
    elif [[ "$mode" == m4-exact47-cold ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test11ExactLibrary47IndependentColdReadback)
      timeout=240
    elif [[ "$mode" == m4-exact47-rollback-write ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test12ExactLibrary47PhysicalRollbackWriter)
      timeout=240
    elif [[ "$mode" == m4-exact47-rollback-cold ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test13ExactLibrary47RollbackColdOriginalReadback)
      timeout=240
    elif [[ "$mode" == m4-lostack-write ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test14ExactLibrary47LostAckWriterCheckpoint)
      timeout=240
    elif [[ "$mode" == m4-lostack-cold ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test15ExactLibrary47IndependentColdResume)
      timeout=240
    elif [[ "$mode" == m4-reject-write ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test16ExactLibrary47RejectsStandaloneGroupAndRollsBack)
      timeout=240
    elif [[ "$mode" == m4-reject-cold ]]; then
      tests=(-only-testing:ReaderAppTests/M4BackupTests/test17ExactLibrary47RejectedApplyColdOriginalReadback)
      timeout=240
    elif [[ "$mode" == m3speech ]]; then
      tests=(-only-testing:ReaderAppTests/M3SpeechTests)
    elif [[ "$mode" == m3ui-manga ]]; then
      tests=(-only-testing:ReaderAppUITests/M3ProductUITests/test01MangaPreviewRetryChaptersAndColdRead)
      timeout=480
    elif [[ "$mode" == m3ui-speech ]]; then
      tests=(-only-testing:ReaderAppUITests/M3ProductUITests/test02SpeechHighlightCapsuleAndConfiguration)
      timeout=420
    elif [[ "$mode" == wave2write ]]; then
      tests=(
        -only-testing:ReaderAppTests/Wave2CoreTextTests
        -only-testing:ReaderAppTests/Wave2ProductJourneyTests/test01ProductImportDetailReadBookmarkAndSave
      )
    elif [[ "$mode" == wave2cold ]]; then
      tests=(-only-testing:ReaderAppTests/Wave2ProductJourneyTests/test02ProductIndependentColdRestoresThreeNativeAnchors)
    elif [[ "$mode" == write ]]; then
      tests=(
        -only-testing:ReaderAppTests/ClientsRPCIntegrationTests/test01FreshImportWriteAndFence
        -only-testing:ReaderAppTests/ClientsRPCIntegrationTests/test03CapabilityRejectionAndReverseTerminals
        -only-testing:ReaderAppTests/EbookRuntimeIntegrationTests/test04WebKitImportSelectReflowSaveAndRejectOldDocument
      )
    elif [[ "$mode" == cold ]]; then
      tests=(
        -only-testing:ReaderAppTests/ClientsRPCIntegrationTests/test02ColdProcessReadAndExisting47
        -only-testing:ReaderAppTests/EbookRuntimeIntegrationTests/test05ColdProcessRestoresVisibleEpubAnchor
      )
    elif [[ "$mode" == design ]]; then
      tests=(-only-testing:ReaderAppTests/DesignContractTests)
    elif [[ "$mode" == m2host ]]; then
      tests=(-only-testing:ReaderAppTests/M2NetworkHostTests)
    elif [[ "$mode" == m2edit ]]; then
      tests=(-only-testing:ReaderAppTests/M2BusinessJourneyTests/test05ConditionalSourceEditConflictsAndPreservesRules)
    elif [[ "$mode" == m2write ]]; then
      tests=(
        -only-testing:ReaderAppTests/M2BusinessJourneyTests/test01SourceManagementV9Transactions
        -only-testing:ReaderAppTests/M2BusinessJourneyTests/test02SearchOnlineReadingAndSourceSwitch
        -only-testing:ReaderAppTests/M2BusinessJourneyTests/test03DownloadControlsAndWriteColdReceipt
      )
    elif [[ "$mode" == m2ui* ]]; then
      selector="-only-testing:ReaderAppUITests/M2ProductUITests"
      case "$mode" in
        m2ui-source) selector="$selector/test01SourceV9ThroughProductUI" ;;
        m2ui-online) selector="$selector/test02SearchReadSwitchAndDownloadThroughProductUI" ;;
      esac
      tests=("$selector")
      timeout=360
    else
      tests=(-only-testing:ReaderAppTests/M2BusinessJourneyTests/test04ColdProcessRecoversOriginalDownload)
    fi
    xcodebuild -xctestrun "${runs[0]}" -destination "$target" -parallel-testing-enabled NO \
      -test-timeouts-enabled YES -default-test-execution-time-allowance "$timeout" \
      -collect-test-diagnostics never -resultBundlePath "$evidence/$mode.xcresult" \
      "${tests[@]}" test-without-building
    ;;
  *) exit 2 ;;
esac
