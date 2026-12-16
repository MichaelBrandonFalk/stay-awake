#!/usr/bin/env python3
"""Build a native Apple Silicon app and optional DMG; VERSION is authoritative."""
import argparse, os, pathlib, plistlib, re, shutil, subprocess, struct
ROOT = pathlib.Path(__file__).resolve().parents[1]
def run(*args): subprocess.run([str(x) for x in args], check=True, cwd=ROOT)
def build(dmg=True):
    version = (ROOT / 'VERSION').read_text().strip()
    if not re.fullmatch(r'(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)', version):
        raise ValueError('VERSION must be numeric MAJOR.MINOR.PATCH')
    out = ROOT / 'build'; out.mkdir(exist_ok=True)
    app = out / 'Stay Awake.app'
    if app.exists(): shutil.rmtree(app)
    contents = app / 'Contents'
    for folder in ['MacOS', 'Resources']: (contents / folder).mkdir(parents=True)
    cache = out / 'module-cache'; cache.mkdir(exist_ok=True)
    run('swiftc', '-module-cache-path', cache, '-target', 'arm64-apple-macos13.0', '-O', ROOT / 'Sources/main.swift', '-o', contents / 'MacOS/StayAwake', '-framework', 'AppKit', '-framework', 'SwiftUI', '-framework', 'IOKit', '-framework', 'ServiceManagement')
    icon = ROOT / 'assets/stay-awake.png'
    run('swift', '-module-cache-path', cache, ROOT / 'scripts/icon.swift', icon)
    iconset = out / 'StayAwake.iconset'; iconset.mkdir(exist_ok=True)
    for size in [16, 32, 128, 256, 512]:
        for scale in [1, 2]:
            run('sips', '-z', size * scale, size * scale, icon, '--out', iconset / f'icon_{size}x{size}{"@2x" if scale == 2 else ""}.png')
    chunks = []
    for kind, name in [('icp4', 'icon_16x16.png'), ('icp5', 'icon_32x32.png'), ('icp6', 'icon_32x32@2x.png'), ('ic07', 'icon_128x128.png'), ('ic08', 'icon_256x256.png'), ('ic09', 'icon_512x512.png'), ('ic10', 'icon_512x512@2x.png')]:
        data = (iconset / name).read_bytes()
        chunks.append(kind.encode() + struct.pack('>I', len(data) + 8) + data)
    payload = b''.join(chunks)
    (contents / 'Resources/StayAwake.icns').write_bytes(b'icns' + struct.pack('>I', len(payload) + 8) + payload)
    info = dict(CFBundleIdentifier='com.michaelbrandonfalk.stay-awake', CFBundleName='Stay Awake', CFBundleDisplayName='Stay Awake', CFBundleExecutable='StayAwake', CFBundlePackageType='APPL', CFBundleShortVersionString=version, CFBundleVersion=version, CFBundleIconFile='StayAwake', LSMinimumSystemVersion='13.0', NSHighResolutionCapable=True, NSPrincipalClass='NSApplication', NSHumanReadableCopyright='Copyright © 2026 Michael Brandon Falk')
    (contents / 'Info.plist').write_bytes(plistlib.dumps(info))
    identity = os.environ.get('SIGNING_IDENTITY', '-')
    run('codesign', '--force', '--options', 'runtime', '--sign', identity, *(['--timestamp'] if identity != '-' else []), app)
    run('codesign', '--verify', '--strict', app)
    run(contents / 'MacOS/StayAwake', '--self-test')
    if dmg:
        stage = out / 'dmg-stage'
        if stage.exists(): shutil.rmtree(stage)
        stage.mkdir(); shutil.copytree(app, stage / app.name, symlinks=True)
        (stage / 'Applications').symlink_to('/Applications')
        (stage / 'Install.txt').write_text('Drag Stay Awake to Applications. To upgrade, quit Stay Awake and replace the existing app. Preferences are preserved.\n')
        installer = out / f'Stay-Awake-{version}-macos-arm64.dmg'
        run('hdiutil', 'create', '-volname', 'Stay Awake', '-srcfolder', stage, '-ov', '-format', 'UDZO', installer)
        run('hdiutil', 'verify', installer)
        print(installer)
    return app
if __name__ == '__main__':
    parser = argparse.ArgumentParser(); parser.add_argument('--app-only', action='store_true')
    build(not parser.parse_args().app_only)
