#!/bin/zsh
# Baut die App und verpackt sie als dist/Pro-Notch-<Version>.dmg zum Hochladen.
set -e
cd "$(dirname "$0")"
./build.sh
VERSION=$(plutil -extract CFBundleShortVersionString raw Info.plist)
TMP=$(mktemp -d)
ditto "Pro Notch.app" "$TMP/Pro Notch.app"
ln -s /Applications "$TMP/Applications"
mkdir -p dist
hdiutil create -quiet -ov -volname "Pro Notch" -srcfolder "$TMP" -format UDZO "dist/Pro-Notch-$VERSION.dmg"
rm -r "$TMP"
echo "Fertig: dist/Pro-Notch-$VERSION.dmg"
