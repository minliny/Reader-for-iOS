#!/usr/bin/env bash
set -euo pipefail
ios_root="$(cd "$(dirname "$0")/.." && pwd)"
configuration=Debug
skip_core=0
local_core_manifest=
fresh_derived_data="${READER_FRESH_DERIVED_DATA:-0}"
while (( $# > 0 )); do
  case "$1" in
    --skip-core) skip_core=1; shift ;;
    --local-core-manifest) local_core_manifest="${2:?--local-core-manifest requires a captured input manifest}"; shift 2 ;;
    --configuration) configuration="${2:?--configuration requires Debug or Release}"; shift 2 ;;
    --fresh-derived-data) fresh_derived_data=1; shift ;;
    --help)
      echo 'Usage: scripts/build.sh [--skip-core] [--local-core-manifest PATH] [--configuration Debug|Release] [--fresh-derived-data]'
      echo 'Builds the iOS Simulator app. Does not run tests, boot, install or launch.'
      exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done
case "$configuration" in Debug|Release) ;; *) echo 'Expected Debug or Release' >&2; exit 2 ;; esac
if [[ -n "$local_core_manifest" ]]; then
  if (( skip_core == 0 )); then echo 'Local Core must be built and recorded explicitly; pass --skip-core.' >&2; exit 2; fi
  set -- --local-core-manifest "$local_core_manifest"
fi
if (( skip_core == 0 )); then bash "$ios_root/scripts/build-core.sh" --platform simulator; fi
python3 "$ios_root/scripts/core-dependency.py" verify-framework "$@"
bash "$ios_root/scripts/generate-project.sh" "$@"
app_run_id="$(python3 "$ios_root/scripts/app-artifact.py" capture --configuration "$configuration" "$@")"
app_derived_root="$(python3 "$ios_root/scripts/build-paths.py" --kind app-derived)"
extra_build_flags=()
record_args=()
if [[ "$configuration" == "Debug" && "$fresh_derived_data" != "1" ]]; then
  app_derived="$app_derived_root/debug-incremental"
  extra_build_flags=(ENABLE_PREVIEWS=NO COMPILER_INDEX_STORE_ENABLE=NO)
  record_args=(--derived-data-dir "$app_derived")
else
  app_derived="$app_derived_root/$app_run_id"
fi
xcodebuild -project "$ios_root/Reader.xcodeproj" -scheme Reader \
  -configuration "$configuration" -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$app_derived" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES ${extra_build_flags[@]+"${extra_build_flags[@]}"} build
python3 "$ios_root/scripts/core-dependency.py" verify-framework "$@"
# record verifies both the original App and its sealed copy before publishing.
python3 "$ios_root/scripts/app-artifact.py" record --configuration "$configuration" --run-id "$app_run_id" ${record_args[@]+"${record_args[@]}"} "$@"
