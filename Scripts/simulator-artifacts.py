#!/usr/bin/env python3
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def checked_path(root, host, entry, field, expected):
    raw = entry.get(field)
    if not isinstance(raw, str) or not raw:
        raise ValueError(f"Missing {field}")
    path = Path(raw.replace("__TESTROOT__", str(root)).replace("__TESTHOST__", str(host)))
    if path.resolve() != expected or not expected.is_dir():
        raise ValueError(f"Unexpected {field}: {raw} (expected {expected})")


def source_inputs():
    inputs = [
        "project.yml", "Sources", "Resources", "Tests", "UITests",
        "Scripts/pins.json", "Scripts/input-receipt.json",
    ]
    paths = subprocess.check_output([
        "git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--",
        *inputs,
    ]).decode().split("\0")
    return {
        "commit": subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip(),
        "buildSourceDirty": bool(subprocess.check_output([
            "git", "status", "--porcelain", "--untracked-files=all", "--", *inputs,
        ])),
        "files": {name: sha256(Path(name)) for name in sorted(set(paths) - {""})},
        "frameworkReceiptSHA256": sha256(Path(".build/framework-receipt.json")),
    }


def main():
    mode, derived, *arguments = sys.argv[1:]
    if mode == "snapshot" and not arguments:
        Path(derived).write_text(json.dumps(source_inputs(), indent=2) + "\n", encoding="utf-8")
        return
    products = (Path(derived) / "Build" / "Products").resolve()
    runs = sorted(products.glob("*.xctestrun"))
    if len(runs) != 1 or runs[0].is_symlink():
        raise ValueError(f"Expected exactly one regular .xctestrun in {products}, found {len(runs)}")
    run = runs[0]
    configuration = products / "Debug-iphonesimulator"
    app = configuration / "ReaderApp.app"
    runner = configuration / "ReaderAppUITests-Runner.app"
    hosted = app / "PlugIns" / "ReaderAppTests.xctest"
    if not hosted.is_dir():
        hosted = configuration / "ReaderAppTests.xctest"
    ui_bundle = runner / "PlugIns" / "ReaderAppUITests.xctest"
    data = plistlib.loads(run.read_bytes())
    metadata = data.pop("__xctestrun_metadata__", {})
    if metadata.get("FormatVersion") != 1 or set(data) != {"ReaderAppTests", "ReaderAppUITests"}:
        raise ValueError(f"Unexpected XCTest targets or format in {run}")
    for key, host, bundle, identifier, test_identifier in (
        ("ReaderAppTests", app, hosted, "io.reader.minliny", "io.reader.minliny.rebuild.m1.tests"),
        ("ReaderAppUITests", runner, ui_bundle, "io.reader.minliny.rebuild.m1.ui-tests.xctrunner",
         "io.reader.minliny.rebuild.m1.ui-tests"),
    ):
        entry = data[key]
        checked_path(products, host, entry, "TestHostPath", host)
        checked_path(products, host, entry, "TestBundlePath", bundle)
        if entry.get("TestHostBundleIdentifier") != identifier:
            raise ValueError(f"Unexpected TestHostBundleIdentifier for {key}")
        for product, expected_id in ((host, identifier), (bundle, test_identifier)):
            info = plistlib.loads((product / "Info.plist").read_bytes())
            if info.get("CFBundleIdentifier") != expected_id:
                raise ValueError(f"Unexpected CFBundleIdentifier in {product}: expected {expected_id}")
        if key == "ReaderAppUITests":
            checked_path(products, host, entry, "UITargetAppPath", app)
        elif "UITargetAppPath" in entry:
            raise ValueError(f"Unexpected UITargetAppPath for {key}")
        dependencies = {app, hosted, runner, ui_bundle}
        dependencies.update(configuration.glob("Reader*.framework"))
        for raw in entry.get("DependentProductPaths", []):
            path = Path(raw.replace("__TESTROOT__", str(products))).resolve()
            if path not in dependencies or not path.is_dir():
                raise ValueError(f"Unexpected DependentProductPaths entry for {key}: {raw}")

    files = {run.name: sha256(run)}
    for path in sorted(configuration.rglob("*")):
        if path.is_symlink():
            if not path.resolve().is_relative_to(configuration):
                raise ValueError(f"Simulator product symlink escapes {configuration}: {path}")
            files[str(path.relative_to(products))] = {"symlink": str(path.readlink())}
        elif path.is_file():
            files[str(path.relative_to(products))] = sha256(path)
    receipt = products / "reader-simulator-receipt.json"
    candidate = {"inputs": source_inputs(), "products": files}
    if mode == "record" and len(arguments) == 1:
        if json.loads(Path(arguments[0]).read_bytes()) != candidate["inputs"]:
            raise ValueError("Simulator build inputs changed during build-for-testing")
        with tempfile.NamedTemporaryFile(
            mode="w", encoding="utf-8", dir=products, prefix=".reader-simulator-receipt.", delete=False
        ) as output:
            temporary = Path(output.name)
            try:
                json.dump(candidate, output, indent=2)
                output.write("\n")
                output.close()
                temporary.replace(receipt)
            finally:
                temporary.unlink(missing_ok=True)
    elif mode == "check" and not arguments:
        if receipt.is_symlink() or json.loads(receipt.read_bytes()) != candidate:
            raise ValueError(f"Simulator build receipt does not match current inputs or products: {receipt}")
    else:
        raise ValueError(f"Invalid simulator receipt command: {mode}")
    print(f"Simulator artifact {mode} verified: {run}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, AttributeError, TypeError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
