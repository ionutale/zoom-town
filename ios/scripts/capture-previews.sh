#!/usr/bin/env bash
#
# Record the raw App Preview footage from the real Zoom Town app on the
# iPhone 17 Pro Max simulator (1320 x 2868 portrait, iOS 26.5):
#
#   ios/build/previews/iphone-en-raw.mov
#   ios/build/previews/iphone-en-timeline.json
#   ios/build/previews/iphone-en-manifest.json
#
# Usage:
#   ./scripts/capture-previews.sh              # English and Italian
#   ./scripts/capture-previews.sh --lang en    # one language
#   ./scripts/capture-previews.sh --no-build   # reuse the last Debug build
#
# The app is launched with the DEBUG-only `-ui-test-preview -demo-preview`
# arguments: the seeded garage opens, the scripted scenario warms the race
# screen and returns, holds the garage, taps GO, steers toward the balloons,
# boosts, finishes with the 15-balloon demo finish and writes the scenario
# timeline into its Documents directory. The recorder drops the take (exit 1)
# if the scenario timeline is incomplete or the recorded frames stall for more
# than 0.5 s after the countdown starts. `simctl io recordVideo` captures video
# only; compose-previews.py mixes the app's own bundled music, voice and
# effects onto the trimmed recording.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$IOS_DIR"

RUN_OS="${PREVIEW_OS:-26-5}"
IPHONE_NAME="${PREVIEW_IPHONE_NAME:-iPhone 17 Pro Max}"
BUILD_DIR="$IOS_DIR/build/previews"
DERIVED_DIR="$IOS_DIR/build/PreviewDerivedData"
APP_PATH="$DERIVED_DIR/Build/Products/Debug-iphonesimulator/ZoomTown.app"
BUNDLE_ID="com.aiu-media.zoomtown"

WANT_LANG="all"
DO_BUILD=1

while [[ $# -gt 0 ]]; do
    case "$1" in
        --lang)
            WANT_LANG="${2:-all}"
            shift 2
            ;;
        --no-build)
            DO_BUILD=0
            shift
            ;;
        -h|--help)
            sed -n '2,22p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

find_simulator() {
    xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
data = json.load(sys.stdin)
for key, devices in data["devices"].items():
    if f"iOS-{runtime}" not in key:
        continue
    for device in devices:
        if device.get("name") == name and device.get("isAvailable"):
            print(device["udid"])
            raise SystemExit(0)
raise SystemExit(1)
' "$IPHONE_NAME" "$RUN_OS"
}

record_language() {
    local lang="$1"
    local udid="$2"
    local raw="$BUILD_DIR/iphone-${lang}-raw.mov"
    local log="$BUILD_DIR/iphone-${lang}-record.log"
    local rec_start_file="$BUILD_DIR/iphone-${lang}-record-start.txt"
    local timeline_copy="$BUILD_DIR/iphone-${lang}-timeline.json"
    local manifest="$BUILD_DIR/iphone-${lang}-manifest.json"
    local gap_report=""

    echo "Preparing the iPhone simulator for $lang..."
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1 || true
    xcrun simctl ui "$udid" appearance light >/dev/null 2>&1 || true
    xcrun simctl status_bar "$udid" override \
        --time "9:41" \
        --dataNetwork wifi \
        --wifiMode active \
        --wifiBars 3 \
        --cellularMode active \
        --cellularBars 4 \
        --batteryState charged \
        --batteryLevel 100 >/dev/null 2>&1 || true
    xcrun simctl uninstall "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl install "$udid" "$APP_PATH"

    rm -f "$raw" "$log" "$rec_start_file" "$timeline_copy" "$manifest"
    echo "Recording $lang..."
    xcrun simctl io "$udid" recordVideo --codec=h264 --force "$raw" 2> "$log" &
    local rec_pid=$!

    local started=0
    for _ in $(seq 1 250); do
        if grep -q 'Recording started' "$log" 2>/dev/null; then
            started=1
            break
        fi
        sleep 0.02
    done
    if [[ "$started" != "1" ]]; then
        kill -INT "$rec_pid" 2>/dev/null || true
        wait "$rec_pid" 2>/dev/null || true
        echo "error: recordVideo did not start for $lang" >&2
        cat "$log" >&2 || true
        return 1
    fi
    python3 -c 'import time; print(time.time())' > "$rec_start_file"

    xcrun simctl launch "$udid" "$BUNDLE_ID" \
        -ui-test-preview \
        -demo-preview \
        -reset-save \
        -demo-lang "$lang" >/dev/null

    local data_dir=""
    local timeline=""
    for _ in $(seq 1 240); do
        data_dir="$(xcrun simctl get_app_container "$udid" "$BUNDLE_ID" data 2>/dev/null || true)"
        if [[ -n "$data_dir" ]]; then
            timeline="$data_dir/Documents/preview-timeline.json"
            if [[ -f "$timeline" ]]; then
                break
            fi
        fi
        sleep 0.5
    done
    if [[ -z "$timeline" || ! -f "$timeline" ]]; then
        echo "error: preview-timeline.json did not appear for $lang" >&2
        kill -INT "$rec_pid" 2>/dev/null || true
        wait "$rec_pid" 2>/dev/null || true
        return 1
    fi
    cp "$timeline" "$timeline_copy"

    # A short tail after the end event so the recorder never cuts early.
    sleep 1.2
    kill -INT "$rec_pid" 2>/dev/null || true
    wait "$rec_pid" 2>/dev/null || true
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl status_bar "$udid" clear >/dev/null 2>&1 || true

    python3 - "$lang" "$timeline_copy" "$rec_start_file" "$raw" "$manifest" <<'PY'
import json, pathlib, sys

lang, timeline_path, record_start_path, raw_path, manifest_path = sys.argv[1:6]
timeline = json.loads(pathlib.Path(timeline_path).read_text(encoding="utf-8"))
if timeline.get("error"):
    raise SystemExit(f"preview scenario error for {lang}: {timeline['error']}")
record_start = float(pathlib.Path(record_start_path).read_text().strip())
offset = float(timeline["scenario_start"]) - record_start
duration = float(timeline["duration"])
if offset < 0 or offset > 45:
    raise SystemExit(f"unexpected recording offset {offset:.2f}s for {lang}")
if not (15 <= duration <= 30):
    raise SystemExit(f"preview duration {duration:.2f}s out of range for {lang}")
manifest = {
    "lang": lang,
    "raw": raw_path,
    "timeline": timeline,
    "offset": offset,
    "duration": duration,
}
pathlib.Path(manifest_path).write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print(f"{lang}: offset {offset:.2f}s, scenario duration {duration:.2f}s")
PY

    if ! gap_report="$(python3 - "$raw" "$manifest" <<'PY'
import json, pathlib, subprocess, sys

raw_path, manifest_path = sys.argv[1:3]
manifest = json.loads(pathlib.Path(manifest_path).read_text(encoding="utf-8"))
probe = subprocess.run(
    [
        "ffprobe", "-v", "error", "-select_streams", "v:0",
        "-show_entries", "frame=pts_time", "-of", "csv=p=0", raw_path,
    ],
    capture_output=True,
    text=True,
    check=True,
)
times = sorted(
    float(line.strip().rstrip(","))
    for line in probe.stdout.splitlines()
    if line.strip().rstrip(",") not in ("", "N/A")
)
events = {
    item["name"]: float(item["time"])
    for item in manifest["timeline"].get("events", [])
    if "name" in item and "time" in item
}
count_3 = events.get("count_3", events["racing"] - 3.0)
scenario = float(manifest["offset"]) + 0.25
start = scenario + count_3
end = scenario + float(manifest["duration"])
inside = [time for time in times if start - 0.05 <= time <= end + 0.05]
if not inside:
    raise SystemExit("no video frames after the countdown starts")
gaps = (
    [max(0.0, inside[0] - start), max(0.0, end - inside[-1])]
    + [inside[i + 1] - inside[i] for i in range(len(inside) - 1)]
)
max_gap = max(gaps)
print(f"max frame gap {max_gap:.2f}s after countdown over {len(inside)} frames")
if max_gap > 0.5:
    raise SystemExit(3)
PY
)"; then
        echo "error: recording stalled (frame gap over 0.5 s) for $lang" >&2
        echo "  $gap_report" >&2
        echo "       raw kept at $raw; retake when the host is less busy" >&2
        return 1
    fi
    echo "  $gap_report"
    echo "Captured $lang raw footage: $raw"
}

if [[ "$DO_BUILD" -eq 1 ]]; then
    echo "Building the DEBUG app for previews..."
    (cd "$IOS_DIR" && xcodegen generate >/dev/null)
    xcodebuild build \
        -project "$IOS_DIR/ZoomTown.xcodeproj" \
        -scheme ZoomTown \
        -configuration Debug \
        -destination "generic/platform=iOS Simulator" \
        -derivedDataPath "$DERIVED_DIR" \
        CODE_SIGNING_ALLOWED=NO \
        -quiet
fi

if [[ ! -d "$APP_PATH" ]]; then
    echo "error: $APP_PATH is missing; run without --no-build" >&2
    exit 1
fi

mkdir -p "$BUILD_DIR"
UDID="$(find_simulator)" \
    || { echo "error: no $IPHONE_NAME on iOS ${RUN_OS//-/ }" >&2; exit 1; }

declare -a LANGS=()
if [[ "$WANT_LANG" == "all" || "$WANT_LANG" == "en" ]]; then
    LANGS+=("en")
fi
if [[ "$WANT_LANG" == "all" || "$WANT_LANG" == "it" ]]; then
    LANGS+=("it")
fi
if [[ ${#LANGS[@]} -eq 0 ]]; then
    echo "error: --lang must be en, it or all" >&2
    exit 2
fi

for lang in "${LANGS[@]}"; do
    record_language "$lang" "$UDID"
done

echo "Raw preview footage ready in $BUILD_DIR"
echo "Next: python3 scripts/compose-previews.py"
