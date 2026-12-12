import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys

project = Path(sys.argv[1])
build = project / ".build"
framework = build / "ReaderCore.xcframework"
simulator_archive = framework / "ios-arm64-simulator" / "libreader_core.a"
core = json.loads((project / "Scripts/pins.json").read_text())["core"]
receipt_path = build / "framework-receipt.json"
identity = json.loads((build / "core-build-identity.json").read_text())
if identity["gitCommit"] != core or identity["gitDirty"]:
    raise SystemExit(f"unexpected embedded Core identity {identity}")
input_fingerprint = json.loads((build / "core-inputs.json").read_text())["fingerprint"]
source_sha = (build / "core-source.sha256").read_text().strip()
files = {
    str(path.relative_to(framework)): hashlib.sha256(path.read_bytes()).hexdigest()
    for path in sorted(framework.rglob("*")) if path.is_file()
}
expected_platforms = {
    "ios-arm64": {"2", "IOS"},
    "ios-arm64-simulator": {"7", "IOSSIMULATOR"},
}


def valid_slice(identifier, platforms, minimums):
    return (bool(platforms) and set(platforms) <= expected_platforms[identifier]
            and bool(minimums) and all(
                tuple(map(int, version.split(".")))[:2] <= (17, 0) for version in minimums
            ))


if sys.argv[2:] == ["--check"]:
    saved = json.loads(receipt_path.read_bytes())
    slices = saved.get("slices", {})
    slices_match = set(slices) == set(expected_platforms) and all(
        valid_slice(identifier, facts["platforms"], facts["minimumVersions"])
        and files.get(f"{identifier}/libreader_core.a") == facts["archiveSHA256"]
        for identifier, facts in slices.items()
    )
    if (not simulator_archive.is_file() or saved["core"] != core or saved["identity"] != identity
            or saved["CoreInputFingerprint"] != input_fingerprint
            or saved["sourceArchiveSHA256"] != source_sha or saved["files"] != files
            or not slices_match):
        raise SystemExit(f"XCFramework receipt mismatches the pinned build {core}")
    print(f"XCFramework input and file SHA-256 match the receipt for {core}")
    sys.exit(0)
if sys.argv[2:]:
    raise SystemExit("usage: framework-receipt.py <project> [--check]")

info = plistlib.loads((framework / "Info.plist").read_bytes())
available = {
    entry["LibraryIdentifier"]: entry for entry in info["AvailableLibraries"]
}
if set(available) != set(expected_platforms):
    raise SystemExit(f"unexpected XCFramework slices: {sorted(available)}")
slices = {}
for identifier, archive in (
    ("ios-arm64", framework / "ios-arm64" / "libreader_core.a"),
    ("ios-arm64-simulator", simulator_archive),
):
    if not archive.is_file() or available[identifier].get("BinaryPath") != "libreader_core.a":
        raise SystemExit(f"missing {identifier} static library")
    load = subprocess.check_output(["xcrun", "otool", "-l", str(archive)], text=True)
    platforms = sorted(set(re.findall(r"^\s+platform (\S+)", load, re.MULTILINE)))
    minimums = sorted(set(re.findall(r"^\s+minos (\S+)", load, re.MULTILINE)))
    if not valid_slice(identifier, platforms, minimums):
        raise SystemExit(
            f"unexpected {identifier} platform/deployment versions {platforms} {minimums}"
        )
    slices[identifier] = {
        "platforms": platforms,
        "minimumVersions": minimums,
        "archiveSHA256": files[f"{identifier}/libreader_core.a"],
    }
receipt = {
    "core": core,
    "identity": identity,
    "CoreInputFingerprint": input_fingerprint,
    "sourceArchiveSHA256": source_sha,
    "slices": slices,
    "files": files,
}
receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
print(json.dumps(receipt, indent=2))
