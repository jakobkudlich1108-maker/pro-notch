#!/bin/zsh
# Baut die App und verpackt sie als dist/Pro-Notch-<Version>.dmg zum Hochladen.
set -e
cd "$(dirname "$0")"
# Mit --no-build wird die schon gebaute App verpackt.
[[ "$1" == "--no-build" ]] || ./build.sh
# Ohne feste Signatur müssten alle ihre Freigaben neu erteilen.
if codesign -dv "Pro Notch.app" 2>&1 | grep -q "Signature=adhoc"; then
  echo "Abbruch: Zertifikat „Pro Notch Signing“ fehlt im Schlüsselbund." >&2
  exit 1
fi
VERSION=$(plutil -extract CFBundleShortVersionString raw Info.plist)
TMP=$(mktemp -d)
ditto "Pro Notch.app" "$TMP/Pro Notch.app"
ln -s /Applications "$TMP/Applications"
mkdir -p dist
hdiutil create -quiet -ov -volname "Pro Notch" -srcfolder "$TMP" -format UDZO "dist/Pro-Notch-$VERSION.dmg"
rm -r "$TMP"
echo "Fertig: dist/Pro-Notch-$VERSION.dmg"

# Ablage aller Versionen neben dem Projekt, falls es den Ordner gibt.
ARCHIVE="../Pro Notch Versionen"
if [[ -d "$ARCHIVE" ]]; then
  DIR="$ARCHIVE/$VERSION"
  mkdir -p "$DIR"
  cp "dist/Pro-Notch-$VERSION.dmg" "$DIR/"
  rm -rf "$DIR/Code"
  mkdir "$DIR/Code"
  cp -R Icon Notes Sources Info.plist README.md CHANGELOG.md build.sh release.sh "$DIR/Code/"
  # Den Text für GitHub nur beim ersten Mal anlegen, damit eigene Änderungen bleiben.
  if [[ ! -e "$DIR/Release-Text.md" ]]; then
    { awk -v v="## $VERSION" '$0 == v {on=1; next} /^## / {on=0} on' CHANGELOG.md | sed 's/^### /## /' | sed '/./,$!d'
      print '## How to update\nQuit Pro Notch, download the DMG below and drag Pro Notch into Applications. Choose "Replace". Your settings are kept.\n'
      print 'This version is not notarized by Apple. If macOS blocks it, go to System Settings → Privacy & Security and click "Open Anyway".'
    } > "$DIR/Release-Text.md"
  fi
  echo "Abgelegt: $DIR"
fi
