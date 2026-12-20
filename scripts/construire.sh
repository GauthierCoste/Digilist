#!/bin/bash
# Fabrique dist/Digilist.app et son archive zip.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="1.0.1"
APP="dist/Digilist.app"

swift build -c release --product Digilist -Xswiftc -gnone
PROGRAMME="$(swift build -c release --show-bin-path)/Digilist"

rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PROGRAMME" "$APP/Contents/MacOS/Digilist"
strip -x "$APP/Contents/MacOS/Digilist"
cp icone/Digilist.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>fr.digilekker.digilist</string>
  <key>CFBundleName</key><string>Digilist</string>
  <key>CFBundleExecutable</key><string>Digilist</string>
  <key>CFBundleIconFile</key><string>Digilist</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleDevelopmentRegion</key><string>fr</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>LSMultipleInstancesProhibited</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Info.plist"
xattr -cr "$APP"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
# Sans ces options, l'archive contient des fichiers ._ qui invalident la signature après unzip.
ditto -c -k --norsrc --noextattr --keepParent "$APP" "dist/Digilist-$VERSION.zip"
echo "Fabriqué : $APP et dist/Digilist-$VERSION.zip"
