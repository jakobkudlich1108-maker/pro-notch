#!/bin/zsh
# Erzeugt Icon/AppIcon.icns und Icon/AppIcon.png aus make-icon.swift.
set -e
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
cd "$(dirname "$0")"
TMP=$(mktemp -d)
mkdir "$TMP/AppIcon.iconset"
swiftc make-icon.swift -o "$TMP/make-icon"
"$TMP/make-icon" "$TMP/AppIcon.iconset"
iconutil -c icns "$TMP/AppIcon.iconset" -o AppIcon.icns
cp "$TMP/AppIcon.iconset/icon_512x512@2x.png" AppIcon.png
rm -r "$TMP"
