#!/usr/bin/env bash
#
# Build a signed Release archive and export an App Store Connect IPA.
#
# Usage:
#   ./scripts/archive.sh [--dry-run] [--build-number <n>]
#
# Environment:
#   TEAM_ID       Apple team id        (default: V3YLAFRD23)
#   BUNDLE_ID     Expected app bundle id; must match project.yml
#                 (default: com.aiu-media.zoomtown)
#   SCHEME        Xcode scheme         (default: ZoomTown)
#   PROJECT       Xcode project        (default: ZoomTown.xcodeproj)
#   BUILD_NUMBER  Build number override (same as --build-number)
#
# The script never reads or prints secrets. App Store Connect credentials are
# only used later by the upload commands in ios/scripts/upload.md.
#
# Checks run before any Xcode command: the team id, the bundle id against
# project.yml, the bundled audio/font/localization assets, the App Store packet
# and the export options. A validation failure happens before Xcode starts.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./scripts/archive.sh [--dry-run] [--build-number <n>]

  --dry-run            Print the resolved commands and paths, then exit 0
                       without archiving or exporting. Validation still runs.
  --build-number <n>   Override CFBundleVersion for this build. Default keeps
                       the project's current build number.
  -h, --help           Show this help.

Environment overrides: TEAM_ID, BUNDLE_ID, SCHEME, PROJECT, BUILD_NUMBER.
EOF
}

die() {
    printf 'archive: %s\n' "$*" >&2
    exit 1
}

quote_cmd() {
    local arg
    for arg in "$@"; do
        printf ' %q' "$arg"
    done
    printf '\n'
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

TEAM_ID="${TEAM_ID-V3YLAFRD23}"
BUNDLE_ID="${BUNDLE_ID-com.aiu-media.zoomtown}"
SCHEME="${SCHEME-ZoomTown}"
PROJECT="${PROJECT-ZoomTown.xcodeproj}"
BUILD_NUMBER="${BUILD_NUMBER-}"

DRY_RUN=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --build-number)
            [[ $# -ge 2 && -n "$2" ]] || die "--build-number needs a value"
            BUILD_NUMBER="$2"
            shift 2
            ;;
        --build-number=*)
            BUILD_NUMBER="${1#*=}"
            [[ -n "$BUILD_NUMBER" ]] || die "--build-number needs a value"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'archive: unknown argument: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

# --- Validation: fail before touching Xcode -------------------------------

case "$TEAM_ID" in
    ""|YOUR_TEAM_ID|XXXXXXXXXX|TEAM_ID|TODO)
        die "TEAM_ID is empty or a placeholder. Set TEAM_ID to the 10-character Apple team id."
        ;;
esac

if [[ ! "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
    die "TEAM_ID '$TEAM_ID' is not a valid 10-character Apple team id."
fi

if [[ -n "$BUILD_NUMBER" && ! "$BUILD_NUMBER" =~ ^[1-9][0-9]*$ ]]; then
    die "BUILD_NUMBER '$BUILD_NUMBER' must be a positive integer."
fi

if [[ "$PROJECT" = /* ]]; then
    PROJECT_PATH="$PROJECT"
else
    PROJECT_PATH="$IOS_DIR/$PROJECT"
fi

PROJECT_SPEC="$IOS_DIR/project.yml"
[[ -f "$PROJECT_SPEC" ]] || die "project.yml not found: $PROJECT_SPEC. It defines the expected PRODUCT_BUNDLE_IDENTIFIER."

PROJECT_BUNDLE_ID="$(awk '/^[[:space:]]*PRODUCT_BUNDLE_IDENTIFIER:/ {print $2; exit}' "$PROJECT_SPEC" | tr -d '"')"
[[ -n "$PROJECT_BUNDLE_ID" ]] || die "Could not read PRODUCT_BUNDLE_IDENTIFIER from $PROJECT_SPEC"
[[ "$PROJECT_BUNDLE_ID" == "$BUNDLE_ID" ]] || die "BUNDLE_ID '$BUNDLE_ID' does not match project.yml PRODUCT_BUNDLE_IDENTIFIER '$PROJECT_BUNDLE_ID'."

PROJECT_TEAM_ID="$(awk '/^[[:space:]]*DEVELOPMENT_TEAM:/ {print $2; exit}' "$PROJECT_SPEC" | tr -d '"')"
[[ -n "$PROJECT_TEAM_ID" ]] || die "project.yml has no DEVELOPMENT_TEAM; set one before archiving."
if [[ "$PROJECT_TEAM_ID" != "$TEAM_ID" ]]; then
    printf 'archive: note: using TEAM_ID %s instead of project.yml team %s\n' "$TEAM_ID" "$PROJECT_TEAM_ID" >&2
fi

# The app is built from bundled audio, fonts and localization; a partial export
# must stop here rather than produce an archive that silently lacks them.
REQUIRED_FILES=(
    "ZoomTown/Resources/Info.plist"
    "ZoomTown/Resources/PrivacyInfo.xcprivacy"
    "ZoomTown/Resources/ZoomTown.entitlements"
    "ZoomTown/Resources/ZoomTown.storekit"
    "ZoomTown/Resources/Localizable.xcstrings"
    "ZoomTown/Resources/Fonts/Fredoka.ttf"
    "ZoomTown/Resources/Audio/music/town-loop.m4a"
    "ZoomTown/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
    "AppStore/metadata/en-US/name.txt"
    "AppStore/metadata/it/name.txt"
    "AppStore/privacy-policy.md"
    "AppStore/support.md"
    "AppStore/README.md"
)
for relative in "${REQUIRED_FILES[@]}"; do
    [[ -f "$IOS_DIR/$relative" ]] || die "generated content is missing: ios/$relative"
done

AUDIO_COUNT="$(find "$IOS_DIR/ZoomTown/Resources/Audio" -type f -name '*.m4a' | wc -l | tr -d ' ')"
[[ "$AUDIO_COUNT" == "37" ]] || die "generated audio is incomplete: found $AUDIO_COUNT .m4a files, expected 37."

VOICE_EN="$(find "$IOS_DIR/ZoomTown/Resources/Audio/voice/en" -type f -name '*.m4a' | wc -l | tr -d ' ')"
VOICE_IT="$(find "$IOS_DIR/ZoomTown/Resources/Audio/voice/it" -type f -name '*.m4a' | wc -l | tr -d ' ')"
[[ "$VOICE_EN" == "$VOICE_IT" && "$VOICE_EN" != "0" ]] \
    || die "generated voices are not in parity: en=$VOICE_EN it=$VOICE_IT."

EXPORT_OPTIONS="$IOS_DIR/ExportOptions.plist"
[[ -f "$EXPORT_OPTIONS" ]] || die "Export options not found: $EXPORT_OPTIONS"
plutil -lint "$EXPORT_OPTIONS" >/dev/null || die "Export options are not a valid plist: $EXPORT_OPTIONS"

EXPORT_PLIST_TEAM="$(/usr/libexec/PlistBuddy -c 'Print :teamID' "$EXPORT_OPTIONS" 2>/dev/null || true)"
[[ -n "$EXPORT_PLIST_TEAM" ]] || die "ExportOptions.plist is missing the teamID key: $EXPORT_OPTIONS"

RESOLVED_EXPORT_OPTIONS="$IOS_DIR/build/ExportOptions.resolved.plist"
if [[ "$TEAM_ID" == "$EXPORT_PLIST_TEAM" ]]; then
    EXPORT_OPTIONS_USED="$EXPORT_OPTIONS"
else
    # The committed plist carries the default team. For an override, export
    # from a generated copy under ios/build (gitignored) so signing and export
    # always use the same team.
    EXPORT_OPTIONS_USED="$RESOLVED_EXPORT_OPTIONS"
fi

ARCHIVE_PATH="$IOS_DIR/build/ZoomTown.xcarchive"
EXPORT_DIR="$IOS_DIR/build/export"
IPA_PATH="$EXPORT_DIR/ZoomTown.ipa"

GENERATE_CMD=(xcodegen generate)
VALIDATE_CMD=(python3 "$IOS_DIR/scripts/validate-metadata.py")

ARCHIVE_CMD=(
    xcodebuild archive
    -project "$PROJECT_PATH"
    -scheme "$SCHEME"
    -configuration Release
    -destination "generic/platform=iOS"
    -archivePath "$ARCHIVE_PATH"
    -allowProvisioningUpdates
    DEVELOPMENT_TEAM="$TEAM_ID"
)

if [[ -n "$BUILD_NUMBER" ]]; then
    ARCHIVE_CMD+=(CURRENT_PROJECT_VERSION="$BUILD_NUMBER")
fi

EXPORT_CMD=(
    xcodebuild
    -exportArchive
    -archivePath "$ARCHIVE_PATH"
    -exportPath "$EXPORT_DIR"
    -exportOptionsPlist "$EXPORT_OPTIONS_USED"
    -allowProvisioningUpdates
)

# --- Metadata and project checks (no Xcode yet) ---------------------------

printf 'Zoom Town archive\n'
printf '  team      %s\n' "$TEAM_ID"
printf '  bundle    %s\n' "$BUNDLE_ID"
printf '  project   %s\n' "$PROJECT_PATH"
printf '  scheme    %s\n' "$SCHEME"
printf '  archive   %s\n' "$ARCHIVE_PATH"
printf '  export    %s\n' "$EXPORT_DIR"
printf '  ipa       %s\n' "$IPA_PATH"
if [[ "$EXPORT_OPTIONS_USED" == "$RESOLVED_EXPORT_OPTIONS" ]]; then
    printf '  options   %s (generated with teamID=%s)\n' "$EXPORT_OPTIONS_USED" "$TEAM_ID"
else
    printf '  options   %s\n' "$EXPORT_OPTIONS"
fi
if [[ -n "$BUILD_NUMBER" ]]; then
    printf '  build     %s (override)\n' "$BUILD_NUMBER"
else
    printf '  build     project default\n'
fi
printf '  audio     %s clips\n' "$AUDIO_COUNT"
printf '\n'

printf '==> Validating the App Store packet\n'
"${VALIDATE_CMD[@]}"

if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '\nDry run: no Xcode archive or export commands were executed.\n'
    if [[ ! -d "$PROJECT_PATH" ]]; then
        printf 'The Xcode project is not present yet; a real run generates it first.\n'
    fi
    if [[ "$EXPORT_OPTIONS_USED" == "$RESOLVED_EXPORT_OPTIONS" ]]; then
        printf 'The resolved export options plist is written during a real run.\n'
    fi
    printf '\nWould run, from %s:\n' "$IOS_DIR"
    quote_cmd "${GENERATE_CMD[@]}"
    printf '\nWould run:\n'
    quote_cmd "${VALIDATE_CMD[@]}"
    printf '\nWould run:\n'
    quote_cmd "${ARCHIVE_CMD[@]}"
    printf '\nWould run:\n'
    quote_cmd "${EXPORT_CMD[@]}"
    exit 0
fi

# --- Build -----------------------------------------------------------------

command -v xcodegen >/dev/null 2>&1 || die "xcodegen is not installed. Install it with 'brew install xcodegen'."
command -v xcodebuild >/dev/null 2>&1 || die "xcodebuild is not available. Install Xcode and select it with xcode-select."

printf '\n==> Generating the Xcode project\n'
(cd "$IOS_DIR" && "${GENERATE_CMD[@]}")

[[ -f "$PROJECT_PATH/project.pbxproj" ]] || die "Xcode project is incomplete: $PROJECT_PATH/project.pbxproj is missing."
SCHEME_PATH="$PROJECT_PATH/xcshareddata/xcschemes/$SCHEME.xcscheme"
[[ -f "$SCHEME_PATH" ]] || die "Scheme '$SCHEME' not found in $PROJECT_PATH."

# xcodebuild refuses to reuse an existing archive, and a stale export folder
# can hide a failed export. Both live under the gitignored ios/build tree.
rm -rf -- "$ARCHIVE_PATH" "$EXPORT_DIR"
rm -f -- "$RESOLVED_EXPORT_OPTIONS"

printf '\n==> Archiving (Release, generic iOS device)\n'
"${ARCHIVE_CMD[@]}"

if [[ "$EXPORT_OPTIONS_USED" == "$RESOLVED_EXPORT_OPTIONS" ]]; then
    printf '\n==> Writing export options for team %s\n' "$TEAM_ID"
    mkdir -p "$IOS_DIR/build"
    cp "$EXPORT_OPTIONS" "$RESOLVED_EXPORT_OPTIONS"
    /usr/libexec/PlistBuddy -c "Set :teamID $TEAM_ID" "$RESOLVED_EXPORT_OPTIONS" >/dev/null
    RESOLVED_TEAM="$(/usr/libexec/PlistBuddy -c 'Print :teamID' "$RESOLVED_EXPORT_OPTIONS")"
    [[ "$RESOLVED_TEAM" == "$TEAM_ID" ]] || die "Failed to write teamID $TEAM_ID into $RESOLVED_EXPORT_OPTIONS"
    plutil -lint "$RESOLVED_EXPORT_OPTIONS" >/dev/null || die "Generated export options are not a valid plist: $RESOLVED_EXPORT_OPTIONS"
fi

printf '\n==> Exporting the App Store IPA\n'
"${EXPORT_CMD[@]}"

# Xcode names the IPA after the app's display name ("Zoom Town.ipa").
# Normalize it to the stable path the upload guide expects.
EXPORTED_IPA="$(find "$EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print -quit)"
[[ -n "$EXPORTED_IPA" ]] || die "Export finished without an .ipa in $EXPORT_DIR."
if [[ "$EXPORTED_IPA" != "$IPA_PATH" ]]; then
    mv "$EXPORTED_IPA" "$IPA_PATH"
fi

[[ -f "$IPA_PATH" ]] || die "Export finished but $IPA_PATH is missing. Check the xcodebuild output above."

printf '\nDone: %s\n' "$IPA_PATH"
printf 'Next: upload with the signed-in Xcode account path in ios/scripts/upload.md, then follow ios/AppStore/CHECKLIST.md.\n'
