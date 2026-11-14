#!/bin/zsh
set -eu
cd "${0:A:h}"
APP="$PWD/Auralis.app"
CACHE="${AURALIS_BUILD_CACHE:-${TMPDIR:-/tmp}/auralis-module-cache}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$CACHE"
xcrun swiftc -swift-version 5 -O -parse-as-library -module-cache-path "$CACHE" -target arm64-apple-macosx14.0 Source/*.swift -o "$APP/Contents/MacOS/Auralis"
cp Info.plist "$APP/Contents/Info.plist"
if [[ -f AppIcon.icns ]]; then cp AppIcon.icns "$APP/Contents/Resources/"; fi
xattr -cr "$APP"
codesign --force --sign - --identifier local.auralis.desktop "$APP"
"$APP/Contents/MacOS/Auralis" --self-test
"$APP/Contents/MacOS/Auralis" --lookup-tests
printf '\nBuilt: %s\n' "$APP"
