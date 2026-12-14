#!/usr/bin/env bash
# Shared isolated-simulator, artifact-identity, and xcresult verification helpers.

require_new_result() {
  if [[ -e "$1" || -L "$1" ]]; then
    echo "Refusing to reuse existing xcresult: $1" >&2
    return 1
  fi
}

verify_isolated_simulator() {
  local device="$1"
  local destructive="${2:-0}"
  if [[ ! "$device" =~ ^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$ ]]; then
    echo "Refusing simulator UDID '$device': expected canonical UUID" >&2
    return 1
  fi
  local devices_json
  devices_json="$(xcrun simctl list devices -j)"
  python3 - "$device" "$devices_json" "$destructive" <<'PY'
import json
import os
import re
import sys

target_udid = sys.argv[1].upper()
payload = json.loads(sys.argv[2])
matched = None
for runtime, items in payload.get("devices", {}).items():
    for entry in items:
        if str(entry.get("udid", "")).upper() == target_udid:
            matched = (runtime, entry)
            break
    if matched:
        break
if not matched:
    raise SystemExit(f"Simulator UDID not found in xcrun simctl list: {target_udid}")
runtime, entry = matched
if entry.get("isAvailable") is not True:
    raise SystemExit(f"Simulator UDID {target_udid} is unavailable ({entry.get('availabilityError', 'unknown')})")
name = str(entry.get("name", ""))
confirmed = os.environ.get("READER_ISOLATED_SIMULATOR_UDID", "").upper() == target_udid
if sys.argv[3] == "1" and not confirmed:
    raise SystemExit(f"Destructive simulator test requires READER_ISOLATED_SIMULATOR_UDID={target_udid}")
if sys.argv[3] == "1" and entry.get("state") != "Booted":
    raise SystemExit(f"Isolated simulator {target_udid} must be Booted for this test")
if not confirmed and not re.search(r"(reader|isolated)", name, re.IGNORECASE):
    raise SystemExit(
        f"Refusing simulator '{name}' ({target_udid}): rename isolated simulator to include 'Reader'/'Isolated' "
        f"or set READER_ISOLATED_SIMULATOR_UDID={target_udid}"
    )
PY
}

verify_reuse_artifacts() {
  local device="$1"
  local derived="$2"
  local require_ui="${3:-0}"
  verify_isolated_simulator "$device" "$require_ui"
  python3 Scripts/sync-inputs.py --check
  python3 Scripts/framework-receipt.py "$PWD" --check
  python3 Scripts/simulator-artifacts.py check "$derived"
  local products_dir="$derived/Build/Products/Debug-iphonesimulator"
  local product="$products_dir/ReaderApp.app"
  if [[ ! -d "$product" ]]; then
    echo "Missing built simulator app: $product" >&2
    return 1
  fi
  codesign --verify --deep --strict "$product"
  local hosted="$product/PlugIns/ReaderAppTests.xctest"
  if [[ ! -d "$hosted" ]]; then hosted="$(dirname "$product")/ReaderAppTests.xctest"; fi
  python3 Scripts/check-bundle.py "$product" "$hosted"
  codesign --verify --deep --strict "$hosted"
  local ui_runner="$products_dir/ReaderAppUITests-Runner.app"
  codesign --verify --deep --strict "$ui_runner"
}

verify_xcresult() {
  local device="$1"
  local bundle="$2"
  shift 2
  if [[ ! -d "$bundle" ]]; then
    echo "Missing xcresult bundle: $bundle" >&2
    return 1
  fi
  local summary="$bundle-summary.json" cases="$bundle-tests.json"
  xcrun xcresulttool get test-results summary --path "$bundle" > "$summary"
  xcrun xcresulttool get test-results tests --path "$bundle" > "$cases"
  python3 - "$summary" "$cases" "$device" "$@" <<'PY'
import json
import sys
from pathlib import Path

summary_path, tests_path, device, *selectors = sys.argv[1:]
summary = json.loads(Path(summary_path).read_bytes())
report = json.loads(Path(tests_path).read_bytes())
passed = summary.get("passedTests", 0)
if (
    summary.get("result") != "Passed" or type(passed) is not int or passed < 1
    or summary.get("totalTestCount") != passed
    or any(summary.get(key) != 0 for key in ("failedTests", "skippedTests", "expectedFailures"))
):
    raise SystemExit(f"Unexpected xcresult summary: {summary_path}")
if {entry["deviceId"].upper() for entry in report["devices"]} != {device.upper()}:
    raise SystemExit(f"xcresult simulator does not match {device}: {tests_path}")


def test_cases(nodes, target=None):
    for node in nodes:
        kind = node["nodeType"]
        if kind in {"Unit test bundle", "UI test bundle"}:
            yield from test_cases(node.get("children", []), node["name"])
        elif kind == "Test Case":
            if target is None or node["result"] != "Passed":
                raise SystemExit(f"Unexpected xcresult case: {node}")
            yield target + "/" + node["nodeIdentifier"].removesuffix("()")
        else:
            yield from test_cases(node.get("children", []), target)


actual = list(test_cases(report["testNodes"]))
expected = {selector.removeprefix("-only-testing:") for selector in selectors}
missing = sorted(expected - set(actual))
unexpected = sorted(set(actual) - expected)
if len(actual) != passed or len(set(actual)) != passed or missing or unexpected:
    raise SystemExit(
        f"Unexpected xcresult cases: missing={missing} unexpected={unexpected} "
        f"passed={passed} actual={actual}"
    )
print(f"xcresult verified ({tests_path}): passed={passed} cases={actual}")
PY
}
