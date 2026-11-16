#!/usr/bin/env python3
"""Deploy an already tested Flutter web bundle to this host's preview proxy.

Keeps previous bundles, switches a symlink atomically, and restores routing
if validation/reload fails. Does not restart the API or touch user data.
"""
import importlib.util
import os
import shutil
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUN = ROOT / '.runtime'
BUILD = ROOT / 'apps/flutter/build/web'


def main(build=BUILD):
    build = Path(build).resolve()
    for name in ('index.html', 'flutter_bootstrap.js', 'main.dart.js',
                 'assets/AssetManifest.bin.json', 'canvaskit/canvaskit.wasm'):
        if not (build / name).is_file():
            raise SystemExit(f'Build bundle is incomplete: {name}')
    if list(build.rglob('*.map')):
        raise SystemExit('Public bundle must not contain source maps.')
    if '<base href="/flutter/">' not in (build / 'index.html').read_text():
        raise SystemExit('Build the Flutter candidate with --base-href /flutter/.')
    spec = importlib.util.spec_from_file_location('berilyon_preview', ROOT / 'scripts/preview.py')
    preview = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preview)
    release = RUN / 'flutter-web-releases' / str(time.time_ns())
    shutil.copytree(build, release)
    current = RUN / 'flutter-web-current'
    if current.exists() and not current.is_symlink():
        raise SystemExit('Expected flutter-web-current to be a symlink.')
    previous = os.readlink(current) if current.is_symlink() else None
    conf = RUN / 'web.conf'
    previous_conf = conf.read_text()
    backup = release.parent / (release.name + '-previous-web.conf')
    backup.write_text(previous_conf)
    backup.chmod(0o600)
    temporary = RUN / 'flutter-web-current.new'
    temporary.symlink_to(release, target_is_directory=True)
    temporary.replace(current)
    try:
        preview.atomic(conf, preview.web_config())
        command = ['/usr/sbin/nginx', '-p', str(RUN), '-c', str(conf)]
        subprocess.run(command + ['-t'], check=True)
        subprocess.run(command + ['-s', 'reload'], check=True)
    except Exception:
        preview.atomic(conf, previous_conf)
        if previous is None:
            current.unlink()
        else:
            temporary.symlink_to(previous, target_is_directory=True)
            temporary.replace(current)
        subprocess.run(command + ['-s', 'reload'], check=False)
        raise
    url = (RUN / 'public-url.txt').read_text().strip()
    if not url.startswith('https://'):
        raise SystemExit('Preview origin must use HTTPS.')
    entry = preview.PUBLIC / 'index.html'
    if entry.exists():
        shutil.copy2(entry, release.parent / (release.name + '-previous-entry.html'))
    preview.atomic(entry, preview.entry_page(url), 0o644)
    print(f'Flutter web bundle activated: {release.name}')
    print('Previous bundle/config retained; API and accounts unchanged.')


if __name__ == '__main__':
    main()
