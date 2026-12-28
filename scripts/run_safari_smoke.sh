#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PORT=8765
DEFAULT_YOUTUBE_URL="https://www.youtube.com/watch?v=M7lc1UVf-VE&autoplay=1"
SERVER_PID=""

cleanup() {
    local exit_code=$?
    set +e
    if [[ -n "$SERVER_PID" ]]; then
        kill "$SERVER_PID" 2>/dev/null
    fi
    return "$exit_code"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

PREFLIGHT_OUTPUT="$(python3 - "$ROOT_DIR" <<'PY'
import filecmp
import plistlib
import re
import subprocess
import sys
from pathlib import Path

root = Path(sys.argv[1])
bundle_id = "com.vd.AutoPiP.Extension"
result = subprocess.run(
    ["pluginkit", "-m", "-A", "-D", "-v", "-i", bundle_id],
    capture_output=True,
    text=True,
)
registered = []
for line in (result.stdout + result.stderr).splitlines():
    match = re.search(r"(/.*\.appex)\s*$", line)
    if match and match.group(1) not in registered:
        registered.append(match.group(1))

derived_data = Path.home() / "Library/Developer/Xcode/DerivedData"
candidates = []
for app in derived_data.glob("AutoPiP-*/Build/Products/Debug/AutoPiP.app"):
    if "ArchiveIntermediates" in app.parts:
        continue
    extension = app / "Contents/PlugIns/AutoPiP Extension.appex"
    if extension.is_dir():
        candidates.append((extension.stat().st_mtime, app, extension))

errors = []
warnings = []
if not candidates:
    errors.append("No signed AutoPiP Xcode build was found in DerivedData")
else:
    _, app, extension = max(candidates, key=lambda candidate: candidate[0])
    expected_path = str(extension)
    if expected_path not in registered:
        errors.append(f"Newest Xcode extension is not registered: {expected_path}")

    competing = [
        path for path in registered
        if path != expected_path and "ArchiveIntermediates" not in Path(path).parts
    ]
    if competing:
        errors.append("Competing AutoPiP registrations:\n  " + "\n  ".join(competing))

    def metadata(bundle):
        with (bundle / "Contents/Info.plist").open("rb") as info_file:
            info = plistlib.load(info_file)
        return (
            info.get("CFBundleIdentifier"),
            info.get("CFBundleShortVersionString"),
            info.get("CFBundleVersion"),
            info.get("CFBundleExecutable"),
        )

    host_metadata = metadata(app)
    extension_metadata = metadata(extension)
    if host_metadata[0] != "com.vd.AutoPiP":
        errors.append(f"Unexpected host bundle identifier: {host_metadata[0]}")
    if extension_metadata[0] != bundle_id:
        errors.append(f"Unexpected extension bundle identifier: {extension_metadata[0]}")
    if host_metadata[1:3] != extension_metadata[1:3]:
        errors.append("Host and extension version/build numbers differ")

    expected_archive_metadata = extension_metadata[:3]
    for archive_path in registered:
        if "ArchiveIntermediates" not in Path(archive_path).parts:
            continue
        archive = Path(archive_path)
        try:
            if metadata(archive)[:3] != expected_archive_metadata:
                errors.append(f"Archive registration has different metadata: {archive_path}")
            else:
                warnings.append(f"Ignoring matching archive registration: {archive_path}")
        except (OSError, plistlib.InvalidFileException) as error:
            warnings.append(f"Ignoring stale archive registration {archive_path}: {error}")

    host_executable = app / "Contents/MacOS" / str(host_metadata[3])
    extension_executable = extension / "Contents/MacOS" / str(extension_metadata[3])
    if not host_executable.is_file() or not extension_executable.is_file():
        errors.append("The selected Xcode build is missing an executable")
    else:
        stale = []
        for name, bundle, executable in [
            ("AutoPiP", app, host_executable),
            ("AutoPiP Extension", extension, extension_executable),
        ]:
            source_root = root / name
            build_time = executable.stat().st_mtime
            for source in source_root.rglob("*.swift"):
                if source.stat().st_mtime > build_time:
                    stale.append(source.relative_to(root))
            # Xcode can copy resources without relinking the executable.
            for source in (source_root / "Resources").rglob("*"):
                if not source.is_file() or source.name.startswith("."):
                    continue
                target = bundle / "Contents" / source.relative_to(source_root)
                if not target.is_file() or not filecmp.cmp(source, target, shallow=False):
                    stale.append(source.relative_to(root))
        if stale:
            errors.append(
                "Xcode build has outdated sources or mismatched resources:\n  "
                + "\n  ".join(str(path) for path in sorted(set(stale))[:20])
            )

    print(f"Safari preflight: expected {expected_path}")
    print(f"Safari preflight: {len(registered)} registered path(s)")
    print(f"AUTOPIP_EXPECTED_APP={app}")

for warning in warnings:
    print(f"warning: {warning}", file=sys.stderr)
if errors:
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    print("Safari smoke NOT READY", file=sys.stderr)
    sys.exit(1)
print("Safari preflight: PASS")
PY
)"
printf '%s\n' "$PREFLIGHT_OUTPUT"

EXPECTED_APP="$(printf '%s\n' "$PREFLIGHT_OUTPUT" | sed -n 's/^AUTOPIP_EXPECTED_APP=//p' | tail -1)"
if [[ -z "$EXPECTED_APP" ]]; then
    echo "Could not determine the expected AutoPiP Xcode app" >&2
    exit 1
fi

EXTENSION_STATE="$("$EXPECTED_APP/Contents/MacOS/AutoPiP" --report-safari-extension-state 2>&1)"
case "$EXTENSION_STATE" in
    *"AUTOPIP_EXTENSION_ENABLED=true"*)
        echo "Safari preflight: extension enabled"
        ;;
    *"AUTOPIP_EXTENSION_ENABLED=false"*)
        echo "AutoPiP's current Xcode extension is disabled in Safari." >&2
        echo "Enable AutoPiP in Safari Settings > Extensions, then rerun this script." >&2
        exit 1
        ;;
    *)
        echo "Could not verify whether AutoPiP is enabled in Safari:" >&2
        echo "$EXTENSION_STATE" >&2
        exit 1
        ;;
esac

if [[ "${AUTOPIP_PREFLIGHT_ONLY:-}" == "1" ]]; then
    exit 0
fi

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT_DIR/tests/fixtures" >/dev/null 2>&1 &
SERVER_PID=$!

for attempt in 1 2 3 4 5 6 7 8 9 10; do
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        break
    fi
    if curl --fail --silent --output /dev/null "http://127.0.0.1:$PORT/video.html"; then
        break
    fi
    sleep 0.2
done

if ! kill -0 "$SERVER_PID" 2>/dev/null || ! curl --fail --silent --output /dev/null "http://127.0.0.1:$PORT/video.html"; then
    echo "Could not start the local video fixture on port $PORT" >&2
    exit 1
fi

export TEST_RUNNER_AUTOPIP_FIXTURE_URL="http://127.0.0.1:$PORT/video.html"
export TEST_RUNNER_AUTOPIP_YOUTUBE_URL="${AUTOPIP_YOUTUBE_URL:-$DEFAULT_YOUTUBE_URL}"
if [[ "${AUTOPIP_TEST_SPACE:-}" == "1" ]]; then
    export TEST_RUNNER_AUTOPIP_TEST_SPACE=1
fi

xcodebuild test -quiet \
    -project "$ROOT_DIR/AutoPiP.xcodeproj" \
    -scheme AutoPiP \
    -destination 'platform=macOS,arch=arm64' \
    -only-testing:AutoPiPUITests/SafariSmokeTests \
    -parallel-testing-enabled NO
