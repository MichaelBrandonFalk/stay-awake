#!/usr/bin/env python3
"""Check actual bundle metadata, architecture, native assertions, and replacement installs."""
import pathlib, plistlib, shutil, subprocess, tempfile, uuid, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
def run(*args): return subprocess.run([str(x) for x in args], check=True, capture_output=True, text=True).stdout
def verify(app, expected):
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    assert info['CFBundleIdentifier'] == 'com.michaelbrandonfalk.stay-awake'
    assert info['CFBundleName'] == info['CFBundleDisplayName'] == 'Stay Awake'
    assert info['CFBundleVersion'] == info['CFBundleShortVersionString'] == expected
    exe = app / 'Contents/MacOS/StayAwake'
    assert run('lipo', '-archs', exe).strip() == 'arm64'
    run('codesign', '--verify', '--strict', app)
    assert f'VERSION: {expected}' in run(exe, '--self-test')
    return exe
if __name__ == '__main__':
    version = (ROOT / 'VERSION').read_text().strip()
    source = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'build/Stay Awake.app'
    verify(source, version)
    print(run(source / 'Contents/MacOS/StayAwake', '--model-test').strip())
    suite = 'com.michaelbrandonfalk.stay-awake.test.' + str(uuid.uuid4())
    with tempfile.TemporaryDirectory(prefix='stay-awake-install-') as folder:
        installed = pathlib.Path(folder) / 'Applications/Stay Awake.app'
        installed.parent.mkdir()
        shutil.copytree(source, installed, symlinks=True)
        exe = verify(installed, version)
        run(exe, '--preferences-test', suite, 'write')
        try:
            # A separate older-version fixture exercises an actual version increase.
            info_path = installed / 'Contents/Info.plist'
            info = plistlib.loads(info_path.read_bytes())
            info['CFBundleVersion'] = info['CFBundleShortVersionString'] = '0.0.0'
            info_path.write_bytes(plistlib.dumps(info))
            run('codesign', '--force', '--sign', '-', installed)
            verify(installed, '0.0.0')
            # Finder/Sweet Suite replace the bundle, never its preferences domain.
            shutil.rmtree(installed)
            shutil.copytree(source, installed, symlinks=True)
            exe = verify(installed, version)
            run(exe, '--preferences-test', suite, 'read')
            print(f'PASS: fresh bundle installation; 0.0.0 fixture → {version}; executable launch; preferences preserved')
        finally: run(exe, '--preferences-test', suite, 'clear')
