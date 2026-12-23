#!/usr/bin/env python3
"""Validate the Zoom Town App Store packet and release inputs.

Checks the hard character limits, required files, the store manifest, the
StoreKit and Game Center ids, the screenshots, the icon and the signing inputs.
Prints one row per locale and reports every invalid field before exiting non-zero.

Usage: ./scripts/validate-metadata.py
"""

from __future__ import annotations

import json
import plistlib
import re
import shutil
import struct
import subprocess
import sys
from pathlib import Path

IOS_DIR = Path(__file__).resolve().parent.parent
APPSTORE = IOS_DIR / "AppStore"
METADATA = APPSTORE / "metadata"
PROJECT_SPEC = IOS_DIR / "project.yml"
EXPORT_OPTIONS = IOS_DIR / "ExportOptions.plist"
INFO_PLIST = IOS_DIR / "ZoomTown" / "Resources" / "Info.plist"
ENTITLEMENTS = IOS_DIR / "ZoomTown" / "Resources" / "ZoomTown.entitlements"
PRIVACY_MANIFEST = IOS_DIR / "ZoomTown" / "Resources" / "PrivacyInfo.xcprivacy"
STOREKIT = IOS_DIR / "ZoomTown" / "Resources" / "ZoomTown.storekit"
ACHIEVEMENT_SOURCE = IOS_DIR / "ZoomTown" / "Services" / "AchievementCatalog.swift"
APP_ICON = IOS_DIR / "ZoomTown" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"
APP_ICON_CONTENTS = APP_ICON.parent / "Contents.json"
APP_ICON_SOURCE = APPSTORE / "icon" / "zoom-town-icon.svg"

LOCALES = ("en-US", "it")
NAME = "Zoom Town"
STORE_NAMES = {
    "en-US": "Zoom Town: Toy Kart Racing",
    "it": "Zoom Town: Gare di Kart",
}
BUNDLE_ID = "com.aiu-media.zoomtown"
TEAM_ID = "V3YLAFRD23"
VERSION = "1.0.0"
BUILD = "3"
IAP_ID = "com.aiu_media.zoomtown.full"
LEADERBOARD_ID = "zoomtown.beststars"
ACHIEVEMENT_IDS = (
    "zt.first_race",
    "zt.eight_balloons",
    "zt.three_stars",
    "zt.snow_day",
    "zt.snow_perfect",
    "zt.snowplow_rider",
    "zt.trophy",
)
PRIVACY_URL = "https://aiu-media.com/zoom-town/privacy"
SUPPORT_URL = "https://aiu-media.com/zoom-town/support"
LIMITS = {
    "name": 30,
    "subtitle": 30,
    "keywords": 100,
    "promotional_text": 170,
    "description": 4000,
    "release_notes": 4000,
}
REQUIRED = (
    "name",
    "subtitle",
    "description",
    "keywords",
    "promotional_text",
    "release_notes",
    "support_url",
    "privacy_url",
)
SCREENSHOT_NAMES = (
    "01-snow-town-garage.png",
    "02-snow-town-race.png",
    "03-sunny-town-race.png",
    "04-results.png",
    "05-trophy.png",
    "06-profiles.png",
    "07-full-game.png",
)
ANALYTICS_MARKERS = (
    "FirebaseAnalytics",
    "firebase_analytics",
    "GoogleAnalytics",
    "AdMob",
    "AppLovin",
    "Amplitude",
    "Mixpanel",
    "Sentry",
    "Adjust",
    "AppsFlyer",
    "FacebookSDK",
    "FBSDK",
)
PREVIEWS_DIR = APPSTORE / "previews"
PREVIEW_LOCALES = ("en", "it")
PREVIEW_MIN_SECONDS = 15.0
PREVIEW_MAX_SECONDS = 30.0
PREVIEW_SPECS = (
    ("masters", "1320x2868", [f"iphone-6.9-{lang}.mp4" for lang in PREVIEW_LOCALES]),
    (
        "store",
        "886x1920",
        [f"iphone-store-886x1920-{lang}.mp4" for lang in PREVIEW_LOCALES],
    ),
)

errors: list[str] = []
warnings: list[str] = []


def fail(message: str) -> None:
    errors.append(message)


def read_text(path: Path, label: str) -> str:
    if not path.is_file():
        fail(f"{label}: missing {path.relative_to(IOS_DIR)}")
        return ""
    value = path.read_text(encoding="utf-8").strip()
    if not value:
        fail(f"{label}: {path.relative_to(IOS_DIR)} is empty")
    return value


def png_info(path: Path, label: str) -> tuple[int, int, int] | None:
    if not path.is_file():
        fail(f"{label}: missing {path.relative_to(IOS_DIR)}")
        return None
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail(f"{label}: {path.relative_to(IOS_DIR)} is not a PNG")
        return None
    if data[12:16] != b"IHDR":
        fail(f"{label}: {path.relative_to(IOS_DIR)} has no IHDR header")
        return None
    width, height = struct.unpack(">II", data[16:24])
    color_type = data[25]
    return width, height, color_type


def plist(path: Path, label: str) -> dict:
    if not path.is_file():
        fail(f"{label}: missing {path.relative_to(IOS_DIR)}")
        return {}
    try:
        with path.open("rb") as handle:
            value = plistlib.load(handle)
    except Exception as error:  # noqa: BLE001 - report any malformed plist
        fail(f"{label}: {path.relative_to(IOS_DIR)} is not a valid plist: {error}")
        return {}
    if not isinstance(value, dict):
        fail(f"{label}: {path.relative_to(IOS_DIR)} is not a dictionary")
        return {}
    return value


def project_values() -> tuple[str, str, str]:
    if not PROJECT_SPEC.is_file():
        fail("project.yml is missing")
        return "", "", ""

    spec = PROJECT_SPEC.read_text(encoding="utf-8")
    bundle_match = re.search(r"^\s*PRODUCT_BUNDLE_IDENTIFIER:\s*['\"]?([^'\"\s]+)", spec, re.M)
    team_match = re.search(r"^\s*DEVELOPMENT_TEAM:\s*['\"]?([^'\"\s]+)", spec, re.M)
    version_match = re.search(r"^\s*MARKETING_VERSION:\s*['\"]?([^'\"\s]+)", spec, re.M)
    build_match = re.search(r"^\s*CURRENT_PROJECT_VERSION:\s*['\"]?([^'\"\s]+)", spec, re.M)
    return (
        bundle_match.group(1) if bundle_match else "",
        team_match.group(1) if team_match else "",
        (version_match.group(1) if version_match else "") + "|" + (build_match.group(1) if build_match else ""),
    )


def check_metadata() -> list[tuple[str, dict[str, int]]]:
    rows: list[tuple[str, dict[str, int]]] = []

    if not METADATA.is_dir():
        fail(f"missing metadata directory: {METADATA.relative_to(IOS_DIR)}")
        return rows

    for locale in LOCALES:
        folder = METADATA / locale
        if not folder.is_dir():
            fail(f"{locale}: missing directory {folder.relative_to(IOS_DIR)}")
            continue

        counts: dict[str, int] = {}
        for field in REQUIRED:
            text = read_text(folder / f"{field}.txt", locale)
            if not text:
                continue

            counts[field] = len(text)
            limit = LIMITS.get(field)
            if limit is not None and len(text) > limit:
                fail(f"{locale}: {field}.txt is {len(text)} characters, limit is {limit}")
            if "\n" in text and field != "description":
                fail(f"{locale}: {field}.txt must be a single line")
            if field == "description":
                paragraphs = len([p for p in text.split("\n\n") if p.strip()])
                if not 3 <= paragraphs <= 5:
                    fail(f"{locale}: description has {paragraphs} paragraphs, expected 3-5")
                if re.search(r"(?:\$|EUR|€|USD)\s?\d", text, re.I) or "2.99" in text:
                    fail(f"{locale}: description contains a price")
            if field == "keywords":
                words = text.split(",")
                if any(" " in word for word in words):
                    fail(f"{locale}: keywords.txt must not contain spaces after commas")
                if any(not word for word in words):
                    fail(f"{locale}: keywords.txt has an empty keyword")
                lowered = [word.lower() for word in words]
                if len(lowered) != len(set(lowered)):
                    fail(f"{locale}: keywords.txt has a duplicate keyword")
            if field in {"support_url", "privacy_url"}:
                if not text.startswith("https://"):
                    fail(f"{locale}: {field}.txt is not an https URL")
                expected = PRIVACY_URL if field == "privacy_url" else SUPPORT_URL
                if text != expected:
                    fail(f"{locale}: {field}.txt must be {expected}")

        name = (folder / "name.txt").read_text(encoding="utf-8").strip() if (folder / "name.txt").is_file() else ""
        expected_store_name = STORE_NAMES[locale]
        if name and name != expected_store_name:
            fail(f"{locale}: name.txt must be the App Store listing name '{expected_store_name}'")

        rows.append((locale, counts))

    # fastlane deliver reads review information from metadata/review_information,
    # not from a locale folder.
    review_notes = METADATA / "review_information" / "notes.txt"
    notes = read_text(review_notes, "review notes")
    if notes:
        for needle in (IAP_ID, LEADERBOARD_ID, "2.99", "Family Sharing", *ACHIEVEMENT_IDS):
            if needle not in notes:
                fail(f"review notes do not mention {needle}")
        if "no ads" not in notes.lower():
            fail("review notes must state that the app has no ads")
        if "no analytics" not in notes.lower():
            fail("review notes must state that the app has no analytics")

    return rows


def check_manifest(rows: list[tuple[str, dict[str, int]]]) -> dict:
    path = METADATA / "app.json"
    if not path.is_file():
        fail("metadata/app.json is missing")
        return {}
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        fail(f"metadata/app.json is not valid JSON: {error}")
        return {}

    app = manifest.get("app", {})
    store = manifest.get("store", {})
    if app.get("name") != NAME:
        fail(f"app.json app.name must be '{NAME}'")
    if app.get("store_names") != STORE_NAMES:
        fail(f"app.json app.store_names must be {STORE_NAMES}")
    if app.get("bundle_id") != BUNDLE_ID:
        fail(f"app.json app.bundle_id must be {BUNDLE_ID}")
    if app.get("team_id") != TEAM_ID:
        fail(f"app.json app.team_id must be {TEAM_ID}")
    if app.get("version") != VERSION:
        fail(f"app.json app.version must be {VERSION}")
    if str(app.get("build")) != BUILD:
        fail(f"app.json app.build must be {BUILD}")
    if app.get("primary_locale") != "en-US":
        fail("app.json app.primary_locale must be en-US")
    if sorted(app.get("locales", [])) != sorted(LOCALES):
        fail(f"app.json app.locales must be {list(LOCALES)}")
    if app.get("devices") != "iPhone" or app.get("orientation") != "portrait":
        fail("app.json must declare an iPhone portrait app")
    if not app.get("sku"):
        fail("app.json app.sku must not be empty")

    categories = store.get("categories", {})
    if categories.get("primary") != "Games" or categories.get("primary_subcategory") != "Racing":
        fail("app.json categories must be Games > Racing")
    if categories.get("secondary") != "Family":
        fail("app.json secondary category must be Family")
    if store.get("age_rating") != "4+":
        fail("app.json age rating must be 4+")
    if store.get("download_price_usd") != "0.00":
        fail("app.json download price must be 0.00 (free with IAP)")
    if store.get("pricing_model") != "free-with-iap":
        fail("app.json pricing model must be free-with-iap")
    if store.get("family_sharing") is not True:
        fail("app.json store.family_sharing must be true")
    urls = store.get("urls", {})
    if urls.get("privacy") != PRIVACY_URL:
        fail(f"app.json privacy URL must be {PRIVACY_URL}")
    if urls.get("support") != SUPPORT_URL:
        fail(f"app.json support URL must be {SUPPORT_URL}")

    purchases = manifest.get("in_app_purchases", [])
    if len(purchases) != 1:
        fail("app.json must describe exactly one in-app purchase")
    else:
        purchase = purchases[0]
        if purchase.get("product_id") != IAP_ID:
            fail(f"app.json IAP id must be {IAP_ID}")
        if purchase.get("type") != "NonConsumable":
            fail("app.json IAP type must be NonConsumable")
        if purchase.get("price_usd") != "2.99":
            fail("app.json IAP price must be 2.99")
        if purchase.get("family_sharing") is not True:
            fail("app.json IAP must have Family Sharing enabled")
        for locale in LOCALES:
            if not purchase.get("display_name", {}).get(locale):
                fail(f"app.json IAP display_name is missing {locale}")
            if not purchase.get("description", {}).get(locale):
                fail(f"app.json IAP description is missing {locale}")

    game_center = manifest.get("game_center", {})
    leaderboard = game_center.get("leaderboard", {})
    if leaderboard.get("id") != LEADERBOARD_ID:
        fail(f"app.json leaderboard id must be {LEADERBOARD_ID}")
    if leaderboard.get("score_range") != [0, 3]:
        fail("app.json leaderboard score_range must be [0, 3]")
    achievements = game_center.get("achievements", [])
    ids = [entry.get("id") for entry in achievements]
    if tuple(ids) != ACHIEVEMENT_IDS:
        fail(f"app.json achievements must be the seven ids in order: {', '.join(ACHIEVEMENT_IDS)}")
    if len(set(ids)) != len(ids):
        fail("app.json achievement ids must be unique")
    for entry in achievements:
        if not isinstance(entry.get("points"), int) or not 1 <= entry["points"] <= 100:
            fail(f"app.json achievement {entry.get('id')} needs 1-100 points")
        for locale in LOCALES:
            if not entry.get("title", {}).get(locale):
                fail(f"app.json achievement {entry.get('id')} is missing a {locale} title")
            if not entry.get("description", {}).get(locale):
                fail(f"app.json achievement {entry.get('id')} is missing a {locale} description")
    total = sum(entry.get("points", 0) for entry in achievements if isinstance(entry.get("points"), int))
    if total != 100:
        fail(f"app.json achievement points total {total}, expected 100")

    icloud = manifest.get("icloud", {})
    if icloud.get("enabled") is not True or icloud.get("key") != "zoomtown.save.v1":
        fail("app.json must declare iCloud with key zoomtown.save.v1")

    privacy = manifest.get("privacy", {})
    for key in ("tracking", "analytics", "ads", "accounts", "backend"):
        if privacy.get(key) is not False:
            fail(f"app.json privacy.{key} must be false")
    if privacy.get("collected_data") != []:
        fail("app.json privacy.collected_data must be empty")

    review = manifest.get("review", {})
    notes_path = review.get("notes", "")
    if not notes_path or not (METADATA / notes_path).is_file():
        fail(f"app.json review.notes must point at an existing file under metadata/: {notes_path}")

    for locale, counts in rows:
        expected_name = STORE_NAMES[locale]
        if counts.get("name", 0) != len(expected_name):
            warnings.append(
                f"{locale}: name length {counts.get('name', 0)} differs from '{expected_name}'"
            )

    return manifest


def check_signing() -> None:
    bundle, team, version = project_values()
    if bundle != BUNDLE_ID:
        fail(f"project.yml bundle id is '{bundle}', expected {BUNDLE_ID}")
    if team != TEAM_ID:
        fail(f"project.yml team id is '{team}', expected {TEAM_ID}")
    expected_version = f"{VERSION}|{BUILD}"
    if version != expected_version:
        fail(f"project.yml version/build is '{version}', expected {expected_version}")

    options = plist(EXPORT_OPTIONS, "ExportOptions.plist")
    if options.get("method") != "app-store-connect":
        fail("ExportOptions.plist method must be app-store-connect")
    if options.get("signingStyle") != "automatic":
        fail("ExportOptions.plist signingStyle must be automatic")
    if options.get("teamID") != TEAM_ID:
        fail(f"ExportOptions.plist teamID must be {TEAM_ID}")
    if options.get("uploadSymbols") is not True:
        fail("ExportOptions.plist must upload symbols")
    if options.get("manageAppVersionAndBuildNumber") is not False:
        fail("ExportOptions.plist must not manage the version/build number")

    info = plist(INFO_PLIST, "Info.plist")
    if info.get("CFBundleDisplayName") != NAME:
        fail(f"Info.plist CFBundleDisplayName must be {NAME}")
    if info.get("ITSAppUsesNonExemptEncryption") is not False:
        fail("Info.plist ITSAppUsesNonExemptEncryption must be false")
    if info.get("UISupportedInterfaceOrientations") != ["UIInterfaceOrientationPortrait"]:
        fail("Info.plist must support portrait only")
    if info.get("UIRequiresFullScreen") is not True:
        fail("Info.plist must require full screen")

    entitlements = plist(ENTITLEMENTS, "ZoomTown.entitlements")
    if entitlements.get("com.apple.developer.game-center") is not True:
        fail("entitlements must enable Game Center")
    ubiquity = entitlements.get("com.apple.developer.ubiquity-kvstore-identifier", "")
    if not str(ubiquity).endswith(BUNDLE_ID):
        fail(f"entitlements iCloud key must end with {BUNDLE_ID}")

    manifest = plist(PRIVACY_MANIFEST, "PrivacyInfo.xcprivacy")
    if manifest.get("NSPrivacyTracking") is not False:
        fail("PrivacyInfo.xcprivacy must declare no tracking")
    if manifest.get("NSPrivacyCollectedDataTypes") != []:
        fail("PrivacyInfo.xcprivacy must declare no collected data")
    if manifest.get("NSPrivacyTrackingDomains") != []:
        fail("PrivacyInfo.xcprivacy must declare no tracking domains")

    accessed = manifest.get("NSPrivacyAccessedAPITypes", [])
    if not isinstance(accessed, list):
        fail("PrivacyInfo.xcprivacy NSPrivacyAccessedAPITypes must be an array")
    else:
        for entry in accessed:
            if not entry.get("NSPrivacyAccessedAPIType") or not entry.get("NSPrivacyAccessedAPITypeReasons"):
                fail("PrivacyInfo.xcprivacy has an accessed API entry without a type or reason")
        defaults_entries = [
            entry for entry in accessed
            if entry.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
        ]
        if not defaults_entries:
            fail("PrivacyInfo.xcprivacy must declare the UserDefaults required-reason API")
        elif "CA92.1" not in defaults_entries[0].get("NSPrivacyAccessedAPITypeReasons", []):
            fail("PrivacyInfo.xcprivacy UserDefaults reason must be CA92.1")


def check_storekit() -> None:
    if not STOREKIT.is_file():
        fail("ZoomTown.storekit is missing")
        return
    try:
        config = json.loads(STOREKIT.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        fail(f"ZoomTown.storekit is not valid JSON: {error}")
        return

    products = config.get("products", [])
    if len(products) != 1:
        fail("ZoomTown.storekit must contain exactly one product")
        return
    product = products[0]
    if product.get("productID") != IAP_ID:
        fail(f"ZoomTown.storekit product id must be {IAP_ID}")
    if product.get("type") != "NonConsumable":
        fail("ZoomTown.storekit product must be NonConsumable")
    if product.get("familyShareable") is not True:
        fail("ZoomTown.storekit product must be family shareable")
    if product.get("displayPrice") != "2.99":
        fail("ZoomTown.storekit display price must be 2.99")
    if config.get("subscriptionGroups") not in ([], None):
        fail("ZoomTown.storekit must not contain subscriptions")


def check_game_center_source() -> None:
    if not ACHIEVEMENT_SOURCE.is_file():
        fail("AchievementCatalog.swift is missing")
        return
    source = ACHIEVEMENT_SOURCE.read_text(encoding="utf-8")
    found = tuple(re.findall(r'case\s+\w+\s*=\s*"([^"]+)"', source))
    if found != ACHIEVEMENT_IDS:
        fail(f"AchievementCatalog.swift ids are {found}, expected {ACHIEVEMENT_IDS}")
    if f'leaderboardID = "{LEADERBOARD_ID}"' not in source:
        fail(f"AchievementCatalog.swift must declare leaderboardID = {LEADERBOARD_ID}")


def check_screenshots(manifest: dict) -> None:
    specs = manifest.get("screenshots", {})
    if sorted(specs) != ["6.3-inch", "6.5-inch", "6.9-inch"]:
        fail("app.json must describe the 6.3-inch, 6.5-inch and 6.9-inch screenshot sets")

    for size_name, spec in specs.items():
        size_match = re.fullmatch(r"(\d+)x(\d+)", str(spec.get("size", "")))
        if not size_match:
            fail(f"{size_name}: invalid size in app.json")
            continue
        width, height = int(size_match.group(1)), int(size_match.group(2))
        if spec.get("files") != list(SCREENSHOT_NAMES):
            fail(f"{size_name}: app.json files must list the seven screenshot names in order")
        for locale in spec.get("locales", []):
            folder = APPSTORE / "screenshots" / size_name / locale
            if not folder.is_dir():
                fail(f"{size_name}/{locale}: screenshot folder is missing")
                continue
            actual = sorted(path.name for path in folder.glob("*.png"))
            if actual != sorted(SCREENSHOT_NAMES):
                fail(f"{size_name}/{locale}: expected seven named PNGs, found {actual}")
            for name in SCREENSHOT_NAMES:
                info = png_info(folder / name, f"{size_name}/{locale}/{name}")
                if info is None:
                    continue
                actual_width, actual_height, color_type = info
                if (actual_width, actual_height) != (width, height):
                    fail(
                        f"{size_name}/{locale}/{name} is {actual_width}x{actual_height}, "
                        f"expected {width}x{height}"
                    )
                if color_type != 2:
                    fail(
                        f"{size_name}/{locale}/{name} uses PNG colour type {color_type}, "
                        "expected 2 (RGB, no alpha)"
                    )


def check_icon() -> None:
    info = png_info(APP_ICON, "AppIcon-1024.png")
    if info is not None:
        width, height, color_type = info
        if (width, height) != (1024, 1024):
            fail(f"AppIcon-1024.png is {width}x{height}, expected 1024x1024")
        if color_type != 2:
            fail(f"AppIcon-1024.png uses PNG colour type {color_type}, expected 2 (RGB, no alpha)")

    if not APP_ICON_CONTENTS.is_file():
        fail("AppIcon.appiconset/Contents.json is missing")
    else:
        try:
            contents = json.loads(APP_ICON_CONTENTS.read_text(encoding="utf-8"))
        except json.JSONDecodeError as error:
            fail(f"AppIcon.appiconset/Contents.json is not valid JSON: {error}")
            contents = {}
        images = contents.get("images", [])
        if len(images) != 1:
            fail("AppIcon.appiconset/Contents.json must list one 1024x1024 image")
        else:
            image = images[0]
            if image.get("filename") != "AppIcon-1024.png":
                fail("AppIcon.appiconset/Contents.json must reference AppIcon-1024.png")
            if image.get("size") != "1024x1024" or image.get("idiom") != "universal":
                fail("AppIcon.appiconset/Contents.json must declare universal 1024x1024")

    if not APP_ICON_SOURCE.is_file():
        fail("AppStore/icon/zoom-town-icon.svg is missing")


def check_docs() -> None:
    privacy = read_text(APPSTORE / "privacy-policy.md", "privacy policy")
    if privacy:
        for needle in ("Effective date", "Data Not Collected", "Game Center", "iCloud", "children"):
            if needle.lower() not in privacy.lower():
                fail(f"privacy-policy.md does not mention {needle}")
        if PRIVACY_URL not in privacy:
            fail(f"privacy-policy.md must link to {PRIVACY_URL}")

    support = read_text(APPSTORE / "support.md", "support page")
    if support:
        for needle in ("Getting started", "Full game", "Restore", "Game Center", "Privacy"):
            if needle.lower() not in support.lower():
                fail(f"support.md does not mention {needle}")
        if "https://aiu-media.com/en/#contact" not in support:
            fail("support.md must carry the studio contact form URL")

    iap = read_text(APPSTORE / "iap.md", "IAP documentation")
    if iap:
        for needle in (IAP_ID, "2.99", "Family Sharing", "Non-consumable"):
            if needle not in iap:
                fail(f"iap.md does not mention {needle}")

    game_center = read_text(APPSTORE / "game-center.md", "Game Center documentation")
    if game_center:
        for needle in (LEADERBOARD_ID, *ACHIEVEMENT_IDS):
            if needle not in game_center:
                fail(f"game-center.md does not mention {needle}")

    readme = read_text(APPSTORE / "README.md", "App Store README")
    if readme:
        for needle in (PRIVACY_URL, SUPPORT_URL, "TestFlight", "App Store Connect", "must be live"):
            if needle not in readme:
                fail(f"AppStore/README.md does not mention {needle}")

    for path in APPSTORE.rglob("*.p8"):
        fail(f"a private key must never be tracked: {path.relative_to(IOS_DIR)}")
    for path in APPSTORE.rglob("AuthKey_*"):
        fail(f"an App Store Connect key must never be tracked: {path.relative_to(IOS_DIR)}")


def probe_media(path: Path, label: str) -> dict | None:
    ffprobe = shutil.which("ffprobe")
    if not ffprobe:
        fail("ffprobe is required to validate App Previews")
        return None
    try:
        result = subprocess.run(
            [
                ffprobe,
                "-v",
                "error",
                "-print_format",
                "json",
                "-show_format",
                "-show_streams",
                str(path),
            ],
            capture_output=True,
            text=True,
            check=True,
        )
    except (OSError, subprocess.CalledProcessError) as error:
        fail(f"{label}: ffprobe failed ({error})")
        return None
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError as error:
        fail(f"{label}: ffprobe returned invalid JSON ({error})")
        return None


def preview_frame_rate(value: object) -> float:
    text = str(value or "0")
    try:
        if "/" in text:
            numerator, denominator = text.split("/", 1)
            return float(numerator) / float(denominator or 1)
        return float(text)
    except (ValueError, ZeroDivisionError):
        return 0.0


def check_previews(manifest: dict) -> None:
    specs = manifest.get("previews", {})
    if sorted(specs) != sorted(name for name, *_ in PREVIEW_SPECS):
        fail("app.json must describe the App Preview masters and store variants")

    for kind, size, files in PREVIEW_SPECS:
        spec = specs.get(kind, {})
        if spec.get("size") != size:
            fail(f"app.json previews.{kind}.size must be {size}")
        if spec.get("locales") != list(PREVIEW_LOCALES):
            fail(f"app.json previews.{kind}.locales must be {list(PREVIEW_LOCALES)}")
        if spec.get("files") != files:
            fail(f"app.json previews.{kind}.files must list {files}")
        width, height = (int(part) for part in size.split("x"))
        for file_name in files:
            path = PREVIEWS_DIR / file_name
            label = f"preview {file_name}"
            if not path.is_file():
                fail(f"{label}: missing {path.relative_to(IOS_DIR)}")
                continue
            info = probe_media(path, label)
            if info is None:
                continue
            streams = info.get("streams", [])
            videos = [stream for stream in streams if stream.get("codec_type") == "video"]
            audios = [stream for stream in streams if stream.get("codec_type") == "audio"]
            if len(videos) != 1:
                fail(f"{label}: expected one video stream, got {len(videos)}")
            if len(audios) != 1:
                fail(f"{label}: expected one audio stream, got {len(audios)}")
            duration = float(info.get("format", {}).get("duration", 0) or 0)
            if not PREVIEW_MIN_SECONDS <= duration <= PREVIEW_MAX_SECONDS:
                fail(
                    f"{label}: duration {duration:.2f}s outside "
                    f"{PREVIEW_MIN_SECONDS:g}-{PREVIEW_MAX_SECONDS:g}s"
                )
            if videos:
                video = videos[0]
                if video.get("codec_name") != "h264":
                    fail(f"{label}: video codec must be h264, got {video.get('codec_name')!r}")
                if (video.get("width"), video.get("height")) != (width, height):
                    fail(
                        f"{label}: expected {width}x{height}, got "
                        f"{video.get('width')}x{video.get('height')}"
                    )
                if video.get("pix_fmt") != "yuv420p":
                    fail(f"{label}: pixel format must be yuv420p, got {video.get('pix_fmt')!r}")
                for key in ("avg_frame_rate", "r_frame_rate"):
                    if abs(preview_frame_rate(video.get(key)) - 30.0) > 0.1:
                        fail(
                            f"{label}: {key} must be 30 fps, got {video.get(key)!r}"
                        )
                video_duration = float(video.get("duration", duration) or 0)
                if not PREVIEW_MIN_SECONDS <= video_duration <= PREVIEW_MAX_SECONDS:
                    fail(
                        f"{label}: video duration {video_duration:.2f}s outside "
                        f"{PREVIEW_MIN_SECONDS:g}-{PREVIEW_MAX_SECONDS:g}s"
                    )
                if abs(video_duration - duration) > 0.35:
                    fail(
                        f"{label}: video duration {video_duration:.2f}s does not match "
                        f"container {duration:.2f}s"
                    )
            if audios:
                audio = audios[0]
                if audio.get("codec_name") != "aac":
                    fail(f"{label}: audio codec must be aac, got {audio.get('codec_name')!r}")
                if int(audio.get("channels", 0)) != 2:
                    fail(f"{label}: audio must be stereo, got {audio.get('channels')!r} channel(s)")
                if str(audio.get("sample_rate")) != "48000":
                    fail(f"{label}: audio sample rate must be 48000, got {audio.get('sample_rate')!r}")
                audio_duration = float(audio.get("duration", duration) or 0)
                if abs(audio_duration - duration) > 0.35:
                    fail(
                        f"{label}: audio duration {audio_duration:.2f}s does not match "
                        f"container {duration:.2f}s"
                    )

    for lang in PREVIEW_LOCALES:
        timeline_path = PREVIEWS_DIR / f"iphone-6.9-{lang}.timeline.json"
        if not timeline_path.is_file():
            fail(f"preview timeline missing: {timeline_path.relative_to(IOS_DIR)}")
            continue
        try:
            timeline = json.loads(timeline_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as error:
            fail(f"{timeline_path.name}: invalid JSON ({error})")
            continue
        if timeline.get("lang") != lang:
            fail(f"{timeline_path.name}: lang must be {lang}")
        captions = timeline.get("captions", [])
        if len(captions) != 8:
            fail(f"{timeline_path.name}: expected 8 caption cues, got {len(captions)}")
        for index, cue in enumerate(captions):
            png = PREVIEWS_DIR / str(cue.get("png", ""))
            if not cue.get("text") or not png.is_file():
                fail(f"{timeline_path.name}: caption {index + 1} text or PNG is missing")
            start, end = float(cue.get("start", 0)), float(cue.get("end", 0))
            if not 0 <= start < end:
                fail(f"{timeline_path.name}: caption {index + 1} timing is invalid")
            if index and start < float(captions[index - 1].get("end", 0)) - 0.001:
                fail(f"{timeline_path.name}: caption {index + 1} overlaps the previous cue")
        if not timeline.get("audio"):
            fail(f"{timeline_path.name}: audio plan is empty")
        events = {item.get("name") for item in timeline.get("events", [])}
        missing = {"count_3", "count_2", "count_1", "racing", "pop_1", "boost", "finish"} - events
        if missing:
            fail(f"{timeline_path.name}: missing events {sorted(missing)}")

        caption_dir = PREVIEWS_DIR / "captions" / lang
        if not caption_dir.is_dir():
            fail(f"{caption_dir.relative_to(IOS_DIR)}: caption folder is missing")
        elif sorted(path.name for path in caption_dir.glob("*.png")) != sorted(
            Path(cue.get("png", "")).name for cue in captions if cue.get("png")
        ):
            fail(f"{caption_dir.relative_to(IOS_DIR)}: caption PNGs do not match the timeline")


def check_no_sdks() -> None:
    candidates = [PROJECT_SPEC, *list((IOS_DIR / "ZoomTown").rglob("*.swift"))]
    for path in candidates:
        if not path.is_file():
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for marker in ANALYTICS_MARKERS:
            if marker in text:
                fail(f"{path.relative_to(IOS_DIR)} contains a tracking/ad SDK marker: {marker}")


def main() -> int:
    rows = check_metadata()
    manifest = check_manifest(rows)
    check_signing()
    check_storekit()
    check_game_center_source()
    check_screenshots(manifest)
    check_previews(manifest)
    check_icon()
    check_docs()
    check_no_sdks()

    print(f"{'locale':8} {'name':>4} {'subtitle':>8} {'keywords':>8} {'promo':>5} {'desc':>5} {'notes':>5}")
    for locale, counts in rows:
        print(
            f"{locale:8} {counts.get('name', 0):>4} {counts.get('subtitle', 0):>8} "
            f"{counts.get('keywords', 0):>8} {counts.get('promotional_text', 0):>5} "
            f"{counts.get('description', 0):>5} {counts.get('release_notes', 0):>5}"
        )

    if warnings:
        print("\nWarnings", file=sys.stderr)
        for warning in warnings:
            print(f"- {warning}", file=sys.stderr)

    if errors:
        print("\nFAIL", file=sys.stderr)
        for error in errors:
            print(f"- {error}", file=sys.stderr)
        return 1

    print("\nOK: metadata, store manifest, ids, icon and screenshots pass")
    print("OK: 4 App Previews pass (EN/IT masters 1320x2868 + store variants 886x1920)")
    print("Note: the privacy and support URLs must be live before submission.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
