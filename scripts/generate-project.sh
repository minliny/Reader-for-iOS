#!/usr/bin/env bash
set -euo pipefail
ios_root="$(cd "$(dirname "$0")/.." && pwd)"
force=0
sync_args=()
while (( $# > 0 )); do
  case "$1" in
    --force) force=1; shift ;;
    --local-core-manifest)
      manifest="${2:?--local-core-manifest requires a path}"
      sync_args=(--local-core-manifest "$manifest")
      shift 2 ;;
    *)
      echo 'Usage: scripts/generate-project.sh [--force] [--local-core-manifest PATH]' >&2
      exit 2 ;;
  esac
done

python3 "$ios_root/scripts/core-dependency.py" sync ${sync_args[@]+"${sync_args[@]}"}
cd "$ios_root"

compute_fingerprint() {
  python3 - "$ios_root" <<'PY'
import hashlib
import os
import sys
from pathlib import Path

root = Path(sys.argv[1])
h = hashlib.sha256()

def add_file(rel: str) -> None:
    p = root / rel
    if p.is_file():
        h.update(f"F:{rel}\0".encode())
        h.update(p.read_bytes())
        h.update(b"\0")

add_file("project.yml")
add_file("scripts/core-dependency.json")
add_file(".build/ReaderCore.xcframework/Info.plist")
add_file("Reader.xcodeproj/project.pbxproj")

for folder in ("Sources", "Vendor", "Resources", "Configuration", "Tests"):
    base = root / folder
    if base.exists():
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames.sort()
            for name in sorted(filenames):
                rel = (Path(dirpath) / name).relative_to(root).as_posix()
                h.update(f"P:{rel}\0".encode())

print(h.hexdigest())
PY
}

stamp_file="$ios_root/.build/project-gen.sha256"
pbxproj="$ios_root/Reader.xcodeproj/project.pbxproj"
current_hash="$(compute_fingerprint)"
if (( force == 0 )) && [[ -f "$pbxproj" && -f "$stamp_file" ]] && [[ "$(cat "$stamp_file")" == "$current_hash" ]]; then
  echo 'Xcode project inputs unchanged; skipping xcodegen generate.'
  exit 0
fi

xcodegen generate --spec project.yml
mkdir -p "$ios_root/.build"
compute_fingerprint > "$stamp_file"
