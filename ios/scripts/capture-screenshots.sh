#!/usr/bin/env bash
#
# Captures the App Store screenshot set from deterministic DEBUG demo
# launches. The output is portrait PNG, no alpha and no device frame:
#
#   6.9-inch  1320 x 2868   iPhone 16 Pro Max (iOS 18.5)
#   6.5-inch  1242 x 2688   iPhone 11 Pro Max (iOS 18.5)
#
# Both capture devices stay on iOS 18.5: the iOS 26.4/26.5 simulator cannot
# load the StoreKit test configuration from xcodebuild (FB22237318), so the
# seventh Full game sheet would show an unavailable price there.
#
# Usage:
#   ./scripts/capture-screenshots.sh                 # both sizes, Italian+English
#   ./scripts/capture-screenshots.sh --device 6.9    # one size
#   ./scripts/capture-screenshots.sh --lang en       # one language
#   ./scripts/capture-screenshots.sh --no-build      # reuse the last build
#
# The demo launch arguments (-unlock-demo, -demo-*) exist only in DEBUG builds
# and are compiled out of Release. Results and the trophy still come from the
# real race finish path; no product screen or price is faked.
#
# The Full game sheet is the seventh shot. `simctl launch` has no StoreKit
# session, so that one runs through the UI test target with `SKTestSession`,
# which loads the committed product and its real displayPrice. The test
# attaches the screen pixels and the script extracts them from the xcresult.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$IOS_DIR"

OUT_DIR="$IOS_DIR/AppStore/screenshots"
DERIVED_DIR="$IOS_DIR/build/screenshots"
APP_PATH="$DERIVED_DIR/Build/Products/Debug-iphonesimulator/ZoomTown.app"
BUNDLE_ID="com.aiu-media.zoomtown"

DEVICE_69_NAME="${ZT_DEVICE_69_NAME:-iPhone 16 Pro Max}"
DEVICE_69_OS="${ZT_DEVICE_69_OS:-18.5}"
DEVICE_69_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max"
DEVICE_65_NAME="${ZT_DEVICE_65_NAME:-iPhone 11 Pro Max}"
DEVICE_65_OS="${ZT_DEVICE_65_OS:-18.5}"
DEVICE_65_TYPE="com.apple.CoreSimulator.SimDeviceType.iPhone-11-Pro-Max"

# Only the stock default names are created on demand. An explicit
# ZT_DEVICE_*_NAME override must already exist, so a typo never creates a
# second simulator silently.
CREATE_69=0
CREATE_65=0
[[ -z "${ZT_DEVICE_69_NAME:-}" ]] && CREATE_69=1
[[ -z "${ZT_DEVICE_65_NAME:-}" ]] && CREATE_65=1

WANT_DEVICE="all"
WANT_LANG="all"
DO_BUILD=1

while [[ $# -gt 0 ]]; do
    case "$1" in
        --device)
            WANT_DEVICE="${2:-all}"
            shift 2
            ;;
        --lang)
            WANT_LANG="${2:-all}"
            shift 2
            ;;
        --no-build)
            DO_BUILD=0
            shift
            ;;
        -h|--help)
            sed -n '2,30p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

resolve_udid() {
    local name="$1"
    local os="$2"
    xcrun simctl list devices available --json | python3 -c '
import json, sys
data = json.load(sys.stdin)["devices"]
name, os_version = sys.argv[1], sys.argv[2].replace(".", "-")
for runtime, devices in data.items():
    if os_version and os_version not in runtime:
        continue
    for device in devices:
        if device.get("name") == name and device.get("isAvailable", True):
            print(device["udid"])
            raise SystemExit(0)
raise SystemExit(1)
' "$name" "$os"
}

resolve_runtime_id() {
    local os="$1"
    xcrun simctl list runtimes --json | python3 -c '
import json, sys
data = json.load(sys.stdin)["runtimes"]
wanted = sys.argv[1].replace(".", "-")
for runtime in data:
    if runtime.get("isAvailable", True) and wanted in runtime["identifier"]:
        print(runtime["identifier"])
        raise SystemExit(0)
raise SystemExit(1)
' "$os"
}

# Resolves a simulator by name and OS, optionally creating the stock device on
# the required runtime. Prints only the UDID so callers can capture it.
ensure_simulator() {
    local name="$1"
    local os="$2"
    local device_type="$3"
    local may_create="$4"
    local udid
    local runtime_id

    if udid="$(resolve_udid "$name" "$os")"; then
        printf '%s\n' "$udid"
        return 0
    fi

    if [[ "$may_create" != "1" ]]; then
        return 1
    fi

    if ! runtime_id="$(resolve_runtime_id "$os")"; then
        echo "ERROR: iOS $os simulator runtime is not installed." >&2
        echo "Install it in Xcode > Settings > Components, or set the matching ZT_DEVICE_*_OS." >&2
        return 1
    fi

    echo "Simulator '$name' ($os) not found; creating the stock device..." >&2
    if ! udid="$(xcrun simctl create "$name" "$device_type" "$runtime_id")"; then
        echo "ERROR: could not create simulator '$name' on $runtime_id." >&2
        return 1
    fi
    printf '%s\n' "$udid"
}

boot_device() {
    local udid="$1"
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
}

prepare_device() {
    local udid="$1"
    boot_device "$udid"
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
    xcrun simctl install "$udid" "$APP_PATH" >/dev/null
}

clear_status_bar() {
    xcrun simctl status_bar "$1" clear >/dev/null 2>&1 || true
}

strip_alpha() {
    local input="$1"
    local output="$2"
    if command -v magick >/dev/null 2>&1; then
        magick "$input" -alpha off -strip \
            -define png:compression-level=9 "$output"
    elif command -v convert >/dev/null 2>&1; then
        convert "$input" -alpha off -strip \
            -define png:compression-level=9 "$output"
    else
        python3 - "$input" "$output" <<'PY'
import sys
from PIL import Image

source, destination = sys.argv[1], sys.argv[2]
image = Image.open(source)
if image.mode in ("RGBA", "LA", "P"):
    image = image.convert("RGBA")
    background = Image.new("RGB", image.size, (255, 255, 255))
    background.paste(image, mask=image.getchannel("A"))
    image = background
else:
    image = image.convert("RGB")
image.save(destination, "PNG", optimize=True)
PY
    fi
}

image_size() {
    local image="$1"
    if command -v magick >/dev/null 2>&1; then
        magick identify -format "%wx%h" "$image"
    elif command -v identify >/dev/null 2>&1; then
        identify -format "%wx%h" "$image"
    else
        python3 - "$image" <<'PY'
import sys
from PIL import Image
with Image.open(sys.argv[1]) as image:
    print(f"{image.width}x{image.height}", end="")
PY
    fi
}

capture() {
    local size_dir="$1"
    local udid="$2"
    local expected="$3"
    local lang="$4"
    local slug="$5"
    local wait_seconds="$6"
    shift 6

    local folder="$OUT_DIR/$size_dir/$lang"
    mkdir -p "$folder"

    local raw="$OUT_DIR/.raw-$size_dir-$lang-$slug.png"
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$BUNDLE_ID" "$@" >/dev/null
    sleep "$wait_seconds"
    xcrun simctl io "$udid" screenshot --type=png "$raw" >/dev/null
    strip_alpha "$raw" "$folder/$slug.png"
    rm -f "$raw"

    local actual
    actual="$(image_size "$folder/$slug.png")"
    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: $folder/$slug.png is $actual, expected $expected" >&2
        exit 1
    fi
    if sips -g hasAlpha "$folder/$slug.png" 2>/dev/null | grep -q "hasAlpha: yes"; then
        echo "ERROR: $folder/$slug.png still has an alpha channel" >&2
        exit 1
    fi
    echo "  $size_dir/$lang/$slug.png  $actual"
}

capture_set() {
    local size_dir="$1"
    local udid="$2"
    local expected="$3"
    local lang="$4"

    local common_demo=(
        "-reset-save"
        "-unlock-demo"
        "-demo-lang" "$lang"
    )
    local normal_race=("-reset-save" "-race-demo" "-demo-lang" "$lang")

    capture "$size_dir" "$udid" "$expected" "$lang" \
        "01-snow-town-garage" 4 \
        "${common_demo[@]}" "-demo-garage"
    # ~11 s clears the start gantry, so the car is in the open circuit.
    capture "$size_dir" "$udid" "$expected" "$lang" \
        "02-snow-town-race" 11 \
        "${common_demo[@]}" "-demo-race"
    capture "$size_dir" "$udid" "$expected" "$lang" \
        "03-sunny-town-race" 11 \
        "${normal_race[@]}"
    capture "$size_dir" "$udid" "$expected" "$lang" \
        "04-results" 4 \
        "${common_demo[@]}" "-demo-results"
    capture "$size_dir" "$udid" "$expected" "$lang" \
        "05-trophy" 4 \
        "${common_demo[@]}" "-demo-trophy"
    capture "$size_dir" "$udid" "$expected" "$lang" \
        "06-profiles" 4 \
        "${common_demo[@]}" "-demo-profiles"
    capture_full_game "$size_dir" "$udid" "$expected" "$lang"
}

# The Full game sheet needs a live StoreKit product. The UI test target links
# StoreKitTest and creates an `SKTestSession`, which loads the committed
# product and shows its real displayPrice. The test attaches the screen; this
# extracts the attachment, strips alpha and applies the same size checks.
capture_full_game() {
    local size_dir="$1"
    local udid="$2"
    local expected="$3"
    local lang="$4"

    local folder="$OUT_DIR/$size_dir/$lang"
    mkdir -p "$folder"

    local test_name="testFullGameSheetItalian"
    [[ "$lang" == "en" ]] && test_name="testFullGameSheetEnglish"

    local result="$DERIVED_DIR/full-game-$size_dir-$lang.xcresult"
    local attachments="$DERIVED_DIR/full-game-$size_dir-$lang-attachments"
    rm -rf "$result" "$attachments"

    echo "  Capturing the Full game sheet via StoreKit Test..."
    xcodebuild test \
        -project ZoomTown.xcodeproj \
        -scheme ZoomTown \
        -destination "id=$udid" \
        -only-testing:"ZoomTownUITests/StoreKitScreenshotTests/$test_name" \
        -resultBundlePath "$result" \
        -derivedDataPath "$DERIVED_DIR" \
        CODE_SIGNING_ALLOWED=NO >/dev/null

    xcrun xcresulttool export attachments \
        --path "$result" \
        --output-path "$attachments" >/dev/null

    local exported
    exported="$(python3 - "$attachments/manifest.json" "$lang" <<'PY'
import json, sys

manifest_path, lang = sys.argv[1], sys.argv[2]
prefix = f"full-game-sheet-{lang}_"
with open(manifest_path, encoding="utf-8") as handle:
    manifest = json.load(handle)
for test in manifest:
    for attachment in test.get("attachments", []):
        if attachment.get("suggestedHumanReadableName", "").startswith(prefix):
            print(attachment["exportedFileName"])
            raise SystemExit(0)
raise SystemExit(1)
PY
)"

    local raw="$attachments/$exported"
    strip_alpha "$raw" "$folder/07-full-game.png"
    rm -rf "$result" "$attachments"

    local actual
    actual="$(image_size "$folder/07-full-game.png")"
    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: $folder/07-full-game.png is $actual, expected $expected" >&2
        exit 1
    fi
    if sips -g hasAlpha "$folder/07-full-game.png" 2>/dev/null | grep -q "hasAlpha: yes"; then
        echo "ERROR: $folder/07-full-game.png still has an alpha channel" >&2
        exit 1
    fi
    echo "  $size_dir/$lang/07-full-game.png  $actual"
}

if [[ "$DO_BUILD" -eq 1 ]]; then
    echo "Building the DEBUG app for screenshots..."
    xcodebuild \
        -project ZoomTown.xcodeproj \
        -scheme ZoomTown \
        -configuration Debug \
        -destination "generic/platform=iOS Simulator" \
        -derivedDataPath "$DERIVED_DIR" \
        build \
        CODE_SIGNING_ALLOWED=NO >/dev/null
fi

if [[ ! -d "$APP_PATH" ]]; then
    echo "ERROR: $APP_PATH is missing; run without --no-build" >&2
    exit 1
fi

declare -a TARGET_SIZES=()
if [[ "$WANT_DEVICE" == "all" || "$WANT_DEVICE" == "6.9" ]]; then
    TARGET_SIZES+=("6.9-inch")
fi
if [[ "$WANT_DEVICE" == "all" || "$WANT_DEVICE" == "6.5" ]]; then
    TARGET_SIZES+=("6.5-inch")
fi
if [[ ${#TARGET_SIZES[@]} -eq 0 ]]; then
    echo "ERROR: --device must be 6.9, 6.5 or all" >&2
    exit 2
fi

declare -a TARGET_LANGS=()
if [[ "$WANT_LANG" == "all" || "$WANT_LANG" == "it" ]]; then
    TARGET_LANGS+=("it")
fi
if [[ "$WANT_LANG" == "all" || "$WANT_LANG" == "en" ]]; then
    TARGET_LANGS+=("en")
fi
if [[ ${#TARGET_LANGS[@]} -eq 0 ]]; then
    echo "ERROR: --lang must be it, en or all" >&2
    exit 2
fi

mkdir -p "$OUT_DIR"
for size_dir in "${TARGET_SIZES[@]}"; do
    if [[ "$size_dir" == "6.9-inch" ]]; then
        if ! udid="$(ensure_simulator "$DEVICE_69_NAME" "$DEVICE_69_OS" "$DEVICE_69_TYPE" "$CREATE_69")"; then
            echo "ERROR: simulator '$DEVICE_69_NAME' ($DEVICE_69_OS) not found." >&2
            echo "Install the runtime in Xcode > Settings > Components or set ZT_DEVICE_69_NAME to an existing device." >&2
            exit 1
        fi
        expected="1320x2868"
        device_label="$DEVICE_69_NAME ($DEVICE_69_OS)"
    else
        if ! udid="$(ensure_simulator "$DEVICE_65_NAME" "$DEVICE_65_OS" "$DEVICE_65_TYPE" "$CREATE_65")"; then
            echo "ERROR: simulator '$DEVICE_65_NAME' ($DEVICE_65_OS) not found." >&2
            echo "Install the runtime in Xcode > Settings > Components or set ZT_DEVICE_65_NAME to an existing device." >&2
            exit 1
        fi
        expected="1242x2688"
        device_label="$DEVICE_65_NAME ($DEVICE_65_OS)"
    fi
    echo "Capturing $size_dir on $device_label, simulator $udid..."
    prepare_device "$udid"
    for lang in "${TARGET_LANGS[@]}"; do
        capture_set "$size_dir" "$udid" "$expected" "$lang"
    done
    clear_status_bar "$udid"
done

echo "Screenshots written to $OUT_DIR"
