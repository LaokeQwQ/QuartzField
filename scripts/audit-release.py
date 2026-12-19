"""Check the exact public app inventory, policy and three README navigation links."""
from pathlib import Path
import plistlib
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
app = Path(sys.argv[1])
allowed = {
    'Contents/Info.plist', 'Contents/MacOS/QuartzField', 'Contents/_CodeSignature/CodeResources',
    'Contents/Resources/A.png', 'Contents/Resources/Icon.png', 'Contents/Resources/AppIcon.icns',
    'Contents/Resources/policy.json'
}

def require(condition, reason):
    if not condition:
        raise SystemExit(reason)

for file in app.rglob('*'):
    require(not file.is_symlink(), 'Unexpected symlink in app')
inventory = {str(f.relative_to(app)) for f in app.rglob('*') if f.is_file()}
require(inventory == allowed, 'Unexpected public app inventory')
for name in allowed:
    data = (app / name).read_bytes()
    for marker in [b'/Users/', b'xwechat_files/', b'auth_key=', b'BEGIN PRIVATE KEY', b'github_pat_']:
        require(marker not in data, 'Review potentially private data in ' + name)
info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
require(info['CFBundleDevelopmentRegion'] == 'en', 'Wrong default language')
require(set(info['CFBundleLocalizations']) == {'en','zh-Hans','ja'}, 'Missing app language')
require((app / 'Contents/Resources/policy.json').read_bytes() == (root / 'edge/public/v2/policy.json').read_bytes(), 'Policy mismatch')
for path in ('README.md','README.zh-CN.md','README.ja.md'):
    doc = (root / path).read_text()
    for asset in ('README.md','README.zh-CN.md','README.ja.md','Marks/Icon.png','docs/maintenance.md'):
        require(asset in doc and (root / asset).is_file(), 'Missing reference in ' + path)
subprocess.run(['codesign','--verify','--strict','--deep',str(app)],check=True)
print('Public inventory, privacy checks, policy, languages and signature passed.')
