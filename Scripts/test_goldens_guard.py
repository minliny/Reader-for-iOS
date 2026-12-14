#!/usr/bin/env python3
"""Isolated fixture tests for Scripts/test-goldens.sh identity and reuse guards."""

from __future__ import annotations

import json
import os
from pathlib import Path
import plistlib
import shutil
import stat
import subprocess
import tempfile
import unittest

REPO_ROOT = Path(__file__).resolve().parent.parent
SIMULATOR_UDID = "11111111-2222-3333-4444-555555555555"


def make_executable(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


def write_plist(path: Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as handle:
        plistlib.dump(payload, handle, sort_keys=False)


class TestGoldensGuard(unittest.TestCase):
    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.root = Path(self.temp_dir.name)
        self.repo = self.root / "repo"
        self.derived = self.root / "derived"
        self.evidence = self.root / "evidence"
        self.bin_dir = self.root / "bin"
        self.xcodebuild_log = self.root / "xcodebuild.log"
        self._build_fixture_repo()
        self._build_stub_tools()
        self._build_derived_products()

    def tearDown(self) -> None:
        self.temp_dir.cleanup()

    def _git(self, *args: str) -> str:
        return subprocess.check_output(
            ["git", "-C", str(self.repo), *args],
            text=True,
        ).strip()

    def _build_fixture_repo(self) -> None:
        self.repo.mkdir()
        self._git("init")
        self._git("config", "user.email", "ci-fixture@example.invalid")
        self._git("config", "user.name", "CI Fixture")

        scripts = self.repo / "Scripts"
        scripts.mkdir()
        for name in ("test-goldens.sh", "simulator-common.sh", "simulator-artifacts.py"):
            shutil.copy2(REPO_ROOT / "Scripts" / name, scripts / name)

        make_executable(
            scripts / "sync-inputs.py",
            """#!/usr/bin/env python3
import os, sys
if os.environ.get("READER_TEST_FAIL_SYNC") == "1":
    print("stale pinned inputs", file=sys.stderr)
    raise SystemExit(1)
print("0 stale")
""",
        )
        make_executable(
            scripts / "framework-receipt.py",
            """#!/usr/bin/env python3
import os, sys
if os.environ.get("READER_TEST_FAIL_FRAMEWORK") == "1":
    print("XCFramework receipt mismatches the pinned build", file=sys.stderr)
    raise SystemExit(1)
print("XCFramework receipt ok")
""",
        )
        make_executable(
            scripts / "check-bundle.py",
            """#!/usr/bin/env python3
print('{"fixtureIsolation": true}')
""",
        )

        (self.repo / "project.yml").write_text("name: ReaderRebuild\n", encoding="utf-8")
        (self.repo / "Sources").mkdir()
        (self.repo / "Sources/App.swift").write_text("struct AppMain {}\n", encoding="utf-8")
        (self.repo / "Resources").mkdir()
        (self.repo / "Resources/info.txt").write_text("resource\n", encoding="utf-8")
        (self.repo / "Tests").mkdir()
        (self.repo / "Tests/SampleTests.swift").write_text("final class SampleTests {}\n", encoding="utf-8")
        (self.repo / "UITests").mkdir()
        (self.repo / "UITests/SampleUITests.swift").write_text("final class SampleUITests {}\n", encoding="utf-8")
        (scripts / "pins.json").write_text('{"core": "abc"}\n', encoding="utf-8")
        (scripts / "input-receipt.json").write_text('{"files": {}}\n', encoding="utf-8")
        build_dir = self.repo / ".build"
        build_dir.mkdir()
        (build_dir / "framework-receipt.json").write_text('{"core": "abc"}\n', encoding="utf-8")

        self._git("add", ".")
        self._git("commit", "-m", "initial fixture")

    def _build_stub_tools(self) -> None:
        self.bin_dir.mkdir()
        make_executable(
            self.bin_dir / "codesign",
            "#!/usr/bin/env bash\nexit 0\n",
        )
        make_executable(
            self.bin_dir / "xcodebuild",
            f"""#!/usr/bin/env bash
set -euo pipefail
printf '%s\\n' "$*" >> {json.dumps(str(self.xcodebuild_log))}
result=""
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "-resultBundlePath" ]]; then
    result="$2"
    shift 2
    continue
  fi
  shift
done
mkdir -p "$result"
""",
        )
        make_executable(
            self.bin_dir / "xcrun",
            f"""#!/usr/bin/env python3
import json
import sys

args = sys.argv[1:]
if args[:3] == ["simctl", "list", "devices"]:
    print(json.dumps({{
        "devices": {{
            "com.apple.CoreSimulator.SimRuntime.iOS-26-5": [{{
                "udid": {json.dumps(SIMULATOR_UDID)},
                "name": "Reader Isolated",
                "isAvailable": True,
                "state": "Shutdown",
            }}]
        }}
    }}))
elif args[:3] == ["xcresulttool", "get", "test-results"] and len(args) >= 4:
    kind = args[3]
    if kind == "summary":
        print(json.dumps({{
            "result": "Passed",
            "passedTests": 3,
            "totalTestCount": 3,
            "failedTests": 0,
            "skippedTests": 0,
            "expectedFailures": 0,
        }}))
    elif kind == "tests":
        print(json.dumps({{
            "devices": [{{"deviceId": {json.dumps(SIMULATOR_UDID)}}}],
            "testNodes": [{{
                "nodeType": "Unit test bundle",
                "name": "ReaderAppTests",
                "children": [
                    {{"nodeType": "Test Case", "result": "Passed", "nodeIdentifier": "Wave2GoldenTests/testM1Goldens()"}},
                    {{"nodeType": "Test Case", "result": "Passed", "nodeIdentifier": "Wave2GoldenTests/testM2Goldens()"}},
                    {{"nodeType": "Test Case", "result": "Passed", "nodeIdentifier": "Wave2GoldenTests/testM3Goldens()"}},
                ],
            }}],
        }}))
    else:
        raise SystemExit(f"Unexpected xcresulttool kind: {{kind}}")
else:
    raise SystemExit(f"Unexpected xcrun args: {{args}}")
""",
        )

    def _build_derived_products(self) -> None:
        products = self.derived / "Build" / "Products"
        config = products / "Debug-iphonesimulator"
        app = config / "ReaderApp.app"
        hosted = app / "PlugIns" / "ReaderAppTests.xctest"
        runner = config / "ReaderAppUITests-Runner.app"
        ui_bundle = runner / "PlugIns" / "ReaderAppUITests.xctest"

        write_plist(app / "Info.plist", {"CFBundleIdentifier": "io.reader.minliny"})
        write_plist(hosted / "Info.plist", {"CFBundleIdentifier": "io.reader.minliny.rebuild.m1.tests"})
        write_plist(runner / "Info.plist", {"CFBundleIdentifier": "io.reader.minliny.rebuild.m1.ui-tests.xctrunner"})
        write_plist(ui_bundle / "Info.plist", {"CFBundleIdentifier": "io.reader.minliny.rebuild.m1.ui-tests"})

        self.xctestrun = products / "ReaderRebuild_iphonesimulator.xctestrun"
        write_plist(
            self.xctestrun,
            {
                "__xctestrun_metadata__": {"FormatVersion": 1},
                "ReaderAppTests": {
                    "TestHostPath": "__TESTROOT__/Debug-iphonesimulator/ReaderApp.app",
                    "TestBundlePath": "__TESTHOST__/PlugIns/ReaderAppTests.xctest",
                    "TestHostBundleIdentifier": "io.reader.minliny",
                    "DependentProductPaths": [
                        "__TESTROOT__/Debug-iphonesimulator/ReaderApp.app",
                        "__TESTROOT__/Debug-iphonesimulator/ReaderApp.app/PlugIns/ReaderAppTests.xctest",
                    ],
                },
                "ReaderAppUITests": {
                    "TestHostPath": "__TESTROOT__/Debug-iphonesimulator/ReaderAppUITests-Runner.app",
                    "TestBundlePath": "__TESTHOST__/PlugIns/ReaderAppUITests.xctest",
                    "TestHostBundleIdentifier": "io.reader.minliny.rebuild.m1.ui-tests.xctrunner",
                    "UITargetAppPath": "__TESTROOT__/Debug-iphonesimulator/ReaderApp.app",
                    "DependentProductPaths": [
                        "__TESTROOT__/Debug-iphonesimulator/ReaderAppUITests-Runner.app",
                        "__TESTROOT__/Debug-iphonesimulator/ReaderAppUITests-Runner.app/PlugIns/ReaderAppUITests.xctest",
                    ],
                },
            },
        )
        snapshot = self.root / "inputs.json"
        subprocess.check_call(
            ["python3", "Scripts/simulator-artifacts.py", "snapshot", str(snapshot)],
            cwd=self.repo,
        )
        subprocess.check_call(
            ["python3", "Scripts/simulator-artifacts.py", "record", str(self.derived), str(snapshot)],
            cwd=self.repo,
            stdout=subprocess.DEVNULL,
        )

    def _run_goldens(self, mode: str = "verify", extra_env: dict[str, str] | None = None) -> subprocess.CompletedProcess:
        env = os.environ.copy()
        env["PATH"] = f"{self.bin_dir}:{env['PATH']}"
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            ["bash", "Scripts/test-goldens.sh", mode, SIMULATOR_UDID, str(self.derived), str(self.evidence)],
            cwd=self.repo,
            env=env,
            capture_output=True,
            text=True,
        )

    def test_valid_matching_receipt_runs_xcodebuild_and_verifies(self) -> None:
        result = self._run_goldens()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("xcresult verified", result.stdout)
        self.assertTrue(self.xcodebuild_log.exists())
        logged = self.xcodebuild_log.read_text(encoding="utf-8")
        self.assertIn("-only-testing:ReaderAppTests/Wave2GoldenTests", logged)
        self.assertIn("test-without-building", logged)

    def test_rejects_missing_receipt_before_reusing_xctestrun(self) -> None:
        (self.derived / "Build/Products/reader-simulator-receipt.json").unlink()
        result = self._run_goldens()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("reader-simulator-receipt.json", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_stale_xctestrun_after_new_commit(self) -> None:
        (self.repo / "Tests/SampleTests.swift").write_text("final class SampleTests { let v = 2 }\n", encoding="utf-8")
        self._git("add", "Tests/SampleTests.swift")
        self._git("commit", "-m", "advance head past build")
        result = self._run_goldens()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Simulator build receipt does not match current inputs or products", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_dirty_source_tree_before_reusing_xctestrun(self) -> None:
        (self.repo / "Sources/App.swift").write_text("struct AppMain { let dirty = true }\n", encoding="utf-8")
        result = self._run_goldens()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Simulator build receipt does not match current inputs or products", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_modified_xctestrun_after_receipt_recorded(self) -> None:
        data = plistlib.loads(self.xctestrun.read_bytes())
        data["ReaderAppTests"]["EnvironmentVariables"] = {"TAMPERED": "1"}
        write_plist(self.xctestrun, data)
        result = self._run_goldens()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Simulator build receipt does not match current inputs or products", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_existing_xcresult_bundle(self) -> None:
        (self.evidence / "goldens-verify.xcresult").mkdir(parents=True)
        result = self._run_goldens()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Refusing to reuse existing xcresult", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_existing_recorded_directory_in_record_mode(self) -> None:
        (self.evidence / "recorded").mkdir(parents=True)
        result = self._run_goldens(mode="record")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Refusing to reuse existing golden recording directory", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_framework_receipt_mismatch(self) -> None:
        result = self._run_goldens(extra_env={"READER_TEST_FAIL_FRAMEWORK": "1"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("XCFramework receipt mismatches", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())

    def test_rejects_stale_pinned_inputs(self) -> None:
        result = self._run_goldens(extra_env={"READER_TEST_FAIL_SYNC": "1"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("stale pinned inputs", result.stderr)
        self.assertFalse(self.xcodebuild_log.exists())


if __name__ == "__main__":
    unittest.main()
