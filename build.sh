#!/bin/zsh
# Baut „Pro Notch.app“ mit den Command Line Tools (kein Xcode nötig).
set -e
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
cd "$(dirname "$0")"
APP="Pro Notch.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Icon/AppIcon.icns "$APP/Contents/Resources/"
cp Info.plist "$APP/Contents/"
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 Sources/*.swift -o "$APP/Contents/MacOS/Pro Notch"
codesign --force --sign - "$APP"
