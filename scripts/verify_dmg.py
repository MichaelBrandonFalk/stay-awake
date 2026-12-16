#!/usr/bin/env python3
"""Mount the finished installer and test a fresh copy and upgrade from its contents."""
import pathlib, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[1]
version = (ROOT / 'VERSION').read_text().strip()
dmg = ROOT / 'build' / f'Stay-Awake-{version}-macos-arm64.dmg'
subprocess.run(['hdiutil', 'verify', str(dmg)], check=True)
with tempfile.TemporaryDirectory(prefix='stay-awake-mount-') as mount:
    subprocess.run(['hdiutil', 'attach', '-readonly', '-nobrowse', '-mountpoint', mount, str(dmg)], check=True)
    try:
        assert (pathlib.Path(mount) / 'Applications').is_symlink()
        subprocess.run([sys.executable, str(ROOT / 'scripts/verify.py'), str(pathlib.Path(mount) / 'Stay Awake.app')], check=True)
    finally:
        subprocess.run(['hdiutil', 'detach', mount], check=True)
