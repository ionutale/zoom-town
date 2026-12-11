#!/usr/bin/env bash
#
# Render the committed 1024 x 1024 App Store icon from its SVG source.
#
# Usage: ./scripts/generate-app-icon.sh [--check]
#
#   --check   Render to a temporary file and compare with the committed PNG
#             without replacing it. Exits non-zero when the committed icon is
#             missing, is not 1024 RGB, or no longer matches the source.
#
# Requirements: rsvg-convert (librsvg) and ImageMagick. Both are optional for
# building the app because the final PNG is committed; they are only needed to
# regenerate it. Install with: brew install librsvg imagemagick
#
# The output has no alpha channel, no rounded corners and no text. The subject
# is inset from the edges so Apple's squircle mask never clips the bear.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
SOURCE="$IOS_DIR/AppStore/icon/zoom-town-icon.svg"
TARGET="$IOS_DIR/ZoomTown/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"

CHECK=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --check) CHECK=1; shift ;;
        -h|--help)
            sed -n '2,18p' "$0"
            exit 0
            ;;
        *)
            printf 'generate-app-icon: unknown argument: %s\n' "$1" >&2
            exit 2
            ;;
    esac
done

die() {
    printf 'generate-app-icon: %s\n' "$*" >&2
    exit 1
}

[[ -f "$SOURCE" ]] || die "icon source not found: $SOURCE"
command -v rsvg-convert >/dev/null 2>&1 \
    || die "rsvg-convert is not installed. Install it with 'brew install librsvg'."
command -v magick >/dev/null 2>&1 \
    || die "ImageMagick is not installed. Install it with 'brew install imagemagick'."

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/zoomtown-icon.XXXXXX")"
trap 'rm -rf -- "$TMP_DIR"' EXIT

RENDERED="$TMP_DIR/icon-rendered.png"
FLATTENED="$TMP_DIR/icon-flat.png"

printf 'Rendering %s\n' "${SOURCE#$IOS_DIR/}"
rsvg-convert --width 1024 --height 1024 --keep-aspect-ratio \
    --output "$RENDERED" "$SOURCE"

# Flatten any translucent pixels onto the icon's sky colour and drop alpha.
magick "$RENDERED" \
    -background '#3FA9E0' -alpha remove -alpha off \
    -strip -define png:compression-level=9 \
    "$FLATTENED"

SIZE="$(magick identify -format '%wx%h' "$FLATTENED")"
[[ "$SIZE" == "1024x1024" ]] \
    || die "rendered icon is $SIZE, expected 1024x1024"

# PNG colour type 2 is truecolour without alpha; 6 would be RGBA.
COLOR_TYPE="$(python3 - "$FLATTENED" <<'PY'
import struct, sys
with open(sys.argv[1], "rb") as handle:
    header = handle.read(26)
if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
    raise SystemExit("not a PNG: " + sys.argv[1])
print(struct.unpack(">B", header[25:26])[0])
PY
)"
[[ "$COLOR_TYPE" == "2" ]] || die "rendered icon uses PNG colour type $COLOR_TYPE, expected 2 (RGB, no alpha)"

if [[ "$CHECK" -eq 1 ]]; then
    [[ -f "$TARGET" ]] || die "committed icon is missing: $TARGET"
    # Compare pixels, not PNG bytes: encoder versions may compress differently
    # while the artwork is identical.
    PIXEL_DIFF="$(magick compare -metric AE "$TARGET" "$FLATTENED" null: 2>&1 || true)"
    if [[ "${PIXEL_DIFF%% *}" == "0" ]]; then
        printf 'OK: %s matches the SVG source\n' "${TARGET#$IOS_DIR/}"
        exit 0
    fi
    die "committed icon differs from the SVG source (${PIXEL_DIFF:-unknown} pixels). Re-run without --check."
fi

mkdir -p "$(dirname -- "$TARGET")"
cp "$FLATTENED" "$TARGET"
printf 'Wrote %s (1024x1024, RGB, no alpha)\n' "${TARGET#$IOS_DIR/}"
