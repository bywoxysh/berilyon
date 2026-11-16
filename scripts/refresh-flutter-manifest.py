#!/usr/bin/env python3
"""Renew an already published release manifest without changing its build/hash."""
import base64
import fcntl
import importlib.util
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUN = ROOT / '.runtime'


def main():
    state = RUN / 'published-flutter.json'
    if not state.exists():
        print('No published Flutter release to renew.')
        return
    with (RUN / 'release.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        metadata = json.loads(state.read_text())
        config = json.loads((ROOT / 'scripts/windows/update-preview.json').read_text())
        public = Path('/var/www/html/berilyon-client/flutter-updates/preview/windows-x64')
        installer = public / f"Berilyon-Flutter-Preview-{metadata['version']}.{metadata['build']}-win-x64-Setup.exe"
        with tempfile.TemporaryDirectory(dir=RUN) as temporary:
            output = Path(temporary) / 'latest.json'
            subprocess.run([str(ROOT / '.runtime/bin/node'), str(ROOT / 'scripts/flutter-update-release.mjs'),
                'sign', '--private-key', str(Path.home() / '.local/share/berilyon-signing/preview-2026-10.pem'),
                '--public-key', config['publicKey'], '--key-id', config['keyId'],
                '--installer', str(installer), '--channel', 'preview', '--version', metadata['version'],
                '--build', str(metadata['build']), '--base-url', config['feed'].rsplit('/', 1)[0] + '/',
                '--output', str(output)], check=True)
            envelope = json.loads(output.read_text())
            payload = json.loads(base64.b64decode(envelope['payload']))
            if payload['sha256'] != metadata['sha256']:
                raise ValueError('Published installer hash changed; refusing manifest renewal.')
            spec = importlib.util.spec_from_file_location('preview', ROOT / 'scripts/preview.py')
            preview = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(preview)
            preview.atomic(public / 'latest.json', output.read_text(), 0o644)
            print('Existing Flutter release manifest renewed.')


if __name__ == '__main__':
    main()
