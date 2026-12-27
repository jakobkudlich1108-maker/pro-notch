#!/bin/zsh
# Baut „Pro Notch.app“ mit den Command Line Tools (kein Xcode nötig).
set -e
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
cd "$(dirname "$0")"
APP="Pro Notch.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Icon/AppIcon.icns "$APP/Contents/Resources/"
rm -rf "$APP/Contents/Resources/Notes"
cp -R Notes "$APP/Contents/Resources/"
cp Info.plist "$APP/Contents/"
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 Sources/*.swift -o "$APP/Contents/MacOS/Pro Notch"
# Feste Signatur, damit macOS Updates als dieselbe App erkennt und Freigaben behält.
# Der Schlüssel liegt nur im Schlüsselbund des Entwicklers; ohne ihn wird ad hoc signiert.
IDENTITY="77CB6BD5CEA1D49CDFDCFEB9CBE0333B305D4E0D"
if ! security find-identity -p codesigning | grep -q "$IDENTITY"; then
  echo "Hinweis: Zertifikat „Pro Notch Signing“ fehlt, signiere ad hoc." >&2
  IDENTITY="-"
fi
codesign --force --timestamp=none --sign "$IDENTITY" "$APP"
