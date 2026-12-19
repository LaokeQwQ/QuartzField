#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-0.2.0-beta.1}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]] || exit 2
swift scripts/sign-policy.swift --verify
swift build -c release --arch arm64
binary="$(swift build -c release --arch arm64 --show-bin-path)/QuartzField"
mkdir -p dist
app="dist/QuartzField.app"
if [[ -e "$app" ]]; then
    old="$(mktemp -d .build/previous.XXXXXXXX)"
    mv "$app" "$old/bundle"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/QuartzField"
cp edge/public/v2/policy.json "$app/Contents/Resources/"
# Remove linker object paths before sealing the bundle.
codesign --remove-signature "$app/Contents/MacOS/QuartzField" 2>/dev/null || true
strip -S -x "$app/Contents/MacOS/QuartzField"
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
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string><string>ja</string></array>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --timestamp=none --sign - "$app"
codesign --verify --strict --deep "$app"
if [[ -z "${QF_LOCAL_MEDIA:-}" ]]; then
    python3 scripts/audit-release.py "$app"
fi
if [[ ! -x .build/dmg-tools/bin/dmgbuild ]]; then
    python3 -m venv .build/dmg-tools
fi
.build/dmg-tools/bin/python -m pip --disable-pip-version-check install --require-hashes --only-binary=:all: -q -r packaging/requirements.txt
archive="QuartzField-$version-arm64.dmg"
work="$(mktemp -d .build/dmg.XXXXXXXX)"
.build/dmg-tools/bin/dmgbuild -s packaging/layout.py "QuartzField" "$work/$archive"
hdiutil verify -quiet "$work/$archive"
mv "$work/$archive" "dist/$archive"
rmdir "$work"
(cd dist && shasum -a 256 "$archive" > "$archive.sha256")
