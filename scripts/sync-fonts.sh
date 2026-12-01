#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
UI_ROOT=${READER_UI_DIR:-"$(CDPATH= cd -- "$REPO_ROOT/.." && pwd)/Reader-UI"}
SYNC_SCRIPT="$UI_ROOT/scripts/sync-fonts.mjs"

if [ ! -f "$SYNC_SCRIPT" ]; then
  echo "Missing Reader-UI sync script at $SYNC_SCRIPT (set READER_UI_DIR to override)." >&2
  exit 2
fi

if [ "$#" -eq 0 ]; then
  set -- --write
fi

exec node "$SYNC_SCRIPT" "$@" --target ios --ui-root "$UI_ROOT" --ios-dir "$REPO_ROOT"
