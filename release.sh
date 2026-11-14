#!/bin/zsh
set -eu
cd "${0:A:h}"
: "${AURALIS_SIGN_IDENTITY:?Set a valid Developer ID Application identity in your keychain}"
: "${AURALIS_NOTARY_PROFILE:?Set a notarytool keychain profile name; do not put passwords in this script}"
./build.sh
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/auralis-release.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
ditto --norsrc --noextattr Auralis.app "$STAGE/Auralis.app"
cp README.md LICENSE.txt "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname 'Auralis 2.3.1' -srcfolder "$STAGE" -ov -format UDZO Auralis-2.3.1-Notarized.dmg
xcrun notarytool submit Auralis-2.3.1-Notarized.dmg --keychain-profile "$AURALIS_NOTARY_PROFILE" --wait
xcrun stapler staple Auralis-2.3.1-Notarized.dmg
xcrun stapler validate Auralis-2.3.1-Notarized.dmg
spctl --assess --type execute --verbose=2 Auralis.app
printf '\nNotarized disk image created. Publish through your configured distribution channel.\n'
