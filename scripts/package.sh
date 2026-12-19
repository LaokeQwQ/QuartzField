#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-0.1.0-beta.1}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]] || exit 2
swift build -c release --arch arm64
binary="$(swift build -c release --arch arm64 --show-bin-path)/QuartzField"
mkdir -p dist
app="dist/QuartzField.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/QuartzField"
cp Marks/*.png "$app/Contents/Resources/"
if [[ -n "${QF_LOCAL_MEDIA:-}" ]]; then
    cp "$QF_LOCAL_MEDIA"/{Field.mp4,Field.webp,bilibili.png,official.png} "$app/Contents/Resources/"
fi
mkdir -p .build/AppIcon.iconset
for n in 16 32 128 256 512; do
    sips -z "$n" "$n" Marks/Icon.png --out ".build/AppIcon.iconset/icon_${n}x${n}.png" >/dev/null
    sips -z "$((2*n))" "$((2*n))" Marks/Icon.png --out ".build/AppIcon.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.LaokeQwQ.QuartzField</string>
<key>CFBundleExecutable</key><string>QuartzField</string>
<key>CFBundleName</key><string>QuartzField</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>${GITHUB_RUN_NUMBER:-1}</string>
<key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --timestamp=none --sign - "$app"
codesign --verify --strict --deep "$app"
cd dist
archive="QuartzField-$version-arm64.zip"
ditto -c -k --sequesterRsrc --keepParent QuartzField.app "$archive"
shasum -a 256 "$archive" > "$archive.sha256"
