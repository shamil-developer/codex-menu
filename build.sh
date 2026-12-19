#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${CODEX_MENU_OUTPUT_DIR:-dist}/Codex Menu.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/app-bundle/module-cache
/usr/bin/plutil -lint Resources/Info.plist
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp LICENSE "$app/Contents/Resources/LICENSE"
for translations in Sources/CodexMenuCore/Localizations/*.lproj; do
  /usr/bin/plutil -lint "$translations/Localizable.strings"
  cp -R "$translations" "$app/Contents/Resources/"
done
for arch in arm64 x86_64; do
  xcrun swiftc -parse-as-library -O -module-cache-path "$PWD/.build/app-bundle/module-cache" \
    -target "$arch-apple-macos13.0" Sources/CodexMenuCore/*.swift Sources/CodexMenu/*.swift \
    -o ".build/app-bundle/CodexMenu-$arch"
done
xcrun lipo -create .build/app-bundle/CodexMenu-arm64 .build/app-bundle/CodexMenu-x86_64 \
  -output "$app/Contents/MacOS/CodexMenu"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "Built: $app"
