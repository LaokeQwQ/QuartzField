#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
image="$1"
mount="$(mktemp -d "$PWD/.build/verify.XXXXXXXX")"
hdiutil verify -quiet "$image"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$image"
trap 'hdiutil detach -quiet "$mount"; rmdir "$mount"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
test -f "$mount/.DS_Store"
app="$mount/QuartzField.app"
codesign --verify --strict --deep "$app"
lipo "$app/Contents/MacOS/QuartzField" -verify_arch arm64
if [[ -z "${QF_LOCAL_MEDIA:-}" ]]; then
    python3 scripts/audit-release.py "$app"
fi
python3 - "$mount" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
for f in root.rglob('*'):
    if f.is_symlink():
        if f.name != "Applications":
            raise SystemExit("Unexpected link in disk image")
        continue
    if f.is_file():
        data=f.read_bytes()
        if any(s in data for s in (b'/Users/',b'auth_key=',b'github_pat_',b'xwechat_files/',b'PRIVATE KEY-----')):
            raise SystemExit("Review disk image file " + f.name)
print("Verified disk layout, app signature, architecture and privacy.")
PY
