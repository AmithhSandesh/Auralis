#!/bin/zsh
set -eu
cd "${0:A:h}"
ROOT="$PWD"
BUILD_ROOT="${AURALIS_BUILD_ROOT:-${TMPDIR:-/tmp}/auralis-build-2.3.1}"
CACHE="${AURALIS_BUILD_CACHE:-${TMPDIR:-/tmp}/auralis-module-cache}"
mkdir -p "$BUILD_ROOT/Input" "$BUILD_ROOT/Libs" "$CACHE"
ditto --norsrc --noextattr "$ROOT/Source" "$BUILD_ROOT/Input/Source"
ditto --norsrc --noextattr "$ROOT/Vendor" "$BUILD_ROOT/Input/Vendor"
YAMS="$BUILD_ROOT/Input/Vendor/Yams/Sources"
for source in "$YAMS"/CYaml/src/*.c; do
    xcrun clang -target arm64-apple-macos14.0 -O2 -DYAML_DECLARE_STATIC -I "$YAMS/CYaml/include" -c "$source" -o "$BUILD_ROOT/Libs/$(basename "$source" .c).o"
done
ar rcs "$BUILD_ROOT/Libs/libCYaml.a" "$BUILD_ROOT"/Libs/*.o
xcrun swiftc -swift-version 5 -O -parse-as-library -D SWIFT_PACKAGE -emit-library -static -emit-module -module-name Yams -module-cache-path "$CACHE" -target arm64-apple-macosx14.0 -I "$YAMS/CYaml/include" -Xcc -DYAML_DECLARE_STATIC "$YAMS"/Yams/*.swift -o "$BUILD_ROOT/Libs/libYams.a" -emit-module-path "$BUILD_ROOT/Libs/Yams.swiftmodule"
APP="$BUILD_ROOT/Auralis.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun swiftc -swift-version 5 -O -parse-as-library -module-cache-path "$CACHE" -target arm64-apple-macosx14.0 -I "$BUILD_ROOT/Libs" -I "$YAMS/CYaml/include" -L "$BUILD_ROOT/Libs" -lYams -lCYaml "$BUILD_ROOT"/Input/Source/*.swift -o "$APP/Contents/MacOS/Auralis"
xcrun swiftc -swift-version 5 -O -parse-as-library -module-cache-path "$CACHE" -target arm64-apple-macosx14.0 "$BUILD_ROOT"/Input/Source/Helpers/AutomationHelper.swift -o "$APP/Contents/MacOS/AuralisAutomation"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/AppIcon.icns" "$APP/Contents/Resources/"
cp "$ROOT/Vendor/Yams/LICENSE" "$APP/Contents/Resources/Yams-LICENSE.txt"
cp "$ROOT/Vendor/Yams/libyaml-LICENSE.txt" "$APP/Contents/Resources/libyaml-LICENSE.txt"
xattr -cr "$APP"
if [[ -n "${AURALIS_SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$AURALIS_SIGN_IDENTITY" "$APP/Contents/MacOS/AuralisAutomation"
    codesign --force --options runtime --timestamp --entitlements "$ROOT/Entitlements.plist" --sign "$AURALIS_SIGN_IDENTITY" "$APP"
else
    codesign --force --sign - --identifier local.auralis.automation "$APP/Contents/MacOS/AuralisAutomation"
    codesign --force --sign - --identifier local.auralis.desktop "$APP"
fi
codesign --verify --deep --strict "$APP"
"$APP/Contents/MacOS/Auralis" --self-test
"$APP/Contents/MacOS/Auralis" --lookup-tests
"$APP/Contents/MacOS/Auralis" --capture-tests
ditto --norsrc --noextattr "$APP" "$ROOT/Auralis.app"
printf '\nBuilt and verified: %s\n' "$ROOT/Auralis.app"
