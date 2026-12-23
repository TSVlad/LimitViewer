#!/bin/bash
#
# Builds a DMG with a Release build of LimitViewer signed ad hoc.
# An ad-hoc signature needs no Apple developer account, but it is not notarized:
# after a download, macOS blocks the first launch until the person allows the app
# in System Settings > Privacy & Security > Open Anyway.
#
#   scripts/build-dmg.sh [xcodebuild build settings ...]
#
# The result is build/LimitViewer-<version>.dmg. Next to it stays build/LimitViewer.xcarchive,
# the app with its dSYM, which decodes crash reports. Delete build/ to start over.
# Extra arguments go to xcodebuild last, so they override its build settings,
# for example MARKETING_VERSION=2.0.

set -euo pipefail

cd "$(dirname "$0")/.."

usage() {
    echo "Usage: scripts/build-dmg.sh [xcodebuild build settings ...]"
    echo "Builds build/LimitViewer-<version>.dmg with an ad-hoc signed Release build."
    echo "The full build log of the last run is in build/build-dmg.log."
}

fail() {
    echo "error: $*" >&2
    exit 1
}

if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    usage
    exit 0
fi

APP_NAME=LimitViewer
BUILD_DIR=build
ARCHIVE="$BUILD_DIR/$APP_NAME.xcarchive"
APP="$ARCHIVE/Products/Applications/$APP_NAME.app"
LOG="$BUILD_DIR/build-dmg.log"

mkdir -p "$BUILD_DIR"

# 1. Build.
#
# archive, not build: the archived app is stripped, and its signature has no
# com.apple.security.get-task-allow, the entitlement that lets a debugger attach
# to the app. A plain build gets it even in Release.
# -derivedDataPath: build into a folder of its own. Without it, xcodebuild builds
# into Xcode's DerivedData and replaces the bundle of the instance started from Xcode.
# CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=: sign ad hoc. With the project's team,
# every codesign started from the shell brings up a keychain dialog.
#
# Only warnings, errors and the result are shown; the full log goes to $LOG.
echo "Building $APP_NAME (Release, ad-hoc signature) ..."
if ! xcodebuild archive -project "$APP_NAME.xcodeproj" -scheme "$APP_NAME" \
        -configuration Release -destination 'generic/platform=macOS' \
        -archivePath "$ARCHIVE" -derivedDataPath "$BUILD_DIR/DerivedData" \
        CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
        "$@" 2>&1 | tee "$LOG" | grep --line-buffered -E '(warning|error):|\*\* (ARCHIVE|BUILD)'; then
    fail "Build failed. The full log is in $LOG"
fi

# 2. Check the signature: valid, ad hoc, and without the debugging entitlement.
codesign --verify --strict "$APP" || fail "the signature of $APP is not valid"
SIGNATURE=$(codesign -dv "$APP" 2>&1)
[[ $SIGNATURE == *"Signature=adhoc"* ]] || fail "$APP is not signed ad hoc:
$SIGNATURE"
ENTITLEMENTS=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null)
[[ $ENTITLEMENTS != *get-task-allow* ]] || fail "a debugger can attach to $APP (get-task-allow):
$ENTITLEMENTS"

VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
ARCHS=$(lipo -archs "$APP/Contents/MacOS/$APP_NAME")
DMG="$BUILD_DIR/$APP_NAME-$VERSION.dmg"

# 3. Pack the DMG: the app and a link to /Applications, to drag it onto.
# The temporary folder is removed on every exit.
STAGE=$(mktemp -d)
MOUNT="$STAGE/volume"
MOUNTED=
cleanup() {
    if [ -n "$MOUNTED" ]; then
        hdiutil detach "$MOUNTED" -quiet || true
    fi
    rm -rf "$STAGE"
}
trap cleanup EXIT

ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$STAGE" -format UDZO "$DMG"

# 4. Mount the DMG and verify the app inside it: that is what other people get.
mkdir "$MOUNT"
MOUNTED="$MOUNT"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$MOUNT" "$DMG"
codesign --verify --strict --verbose=2 "$MOUNT/$APP_NAME.app"
hdiutil detach "$MOUNT" -quiet
MOUNTED=

echo "$APP_NAME $VERSION ($ARCHS), ad hoc: $DMG ($(du -h "$DMG" | cut -f1))"
echo "Not notarized: on another Mac, macOS blocks the first launch until the app is allowed in System Settings > Privacy & Security."
