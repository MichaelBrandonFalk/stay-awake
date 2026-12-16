#!/usr/bin/env python3
"""Generate Pages only after downloading and hashing the PUBLIC release asset."""
import hashlib, json, pathlib, re, shutil, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[1]
version = (ROOT / 'VERSION').read_text().strip()
assert re.fullmatch(r'(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)', version)
filename = f'Stay-Awake-{version}-macos-arm64.dmg'
url = f'https://github.com/MichaelBrandonFalk/stay-awake/releases/download/v{version}/{filename}'
local = ROOT / 'build' / filename
expected = hashlib.sha256(local.read_bytes()).hexdigest()
with urllib.request.urlopen(url, timeout=120) as response:
    digest = hashlib.sha256()
    while block := response.read(1024 * 1024): digest.update(block)
assert digest.hexdigest() == expected, 'Public asset differs from final local installer'
manifest = {'schemaVersion': 1, 'appId': 'stay-awake', 'name': 'Stay Awake', 'downloads': [{'version': version, 'os': 'macos', 'arch': 'arm64', 'format': 'dmg', 'url': url, 'sha256': expected}]}
out = ROOT / 'build/site'; out.mkdir(parents=True, exist_ok=True)
(out / 'sweet-suite-release.json').write_text(json.dumps(manifest, indent=2) + '\n')
shutil.copy(ROOT / 'assets/stay-awake.png', out / 'stay-awake.png')
(out / 'index.html').write_text((ROOT / 'site/index.html').read_text().replace('{{VERSION}}', version).replace('{{DOWNLOAD_URL}}', url).replace('{{SHA256}}', expected))
print('Verified public installer; generated landing page and manifest')
