#!/usr/bin/env python3
"""Maintain a separate IP manifest without changing the domain update feed."""
import base64
import fcntl
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ACTIVE = ROOT
RUN = ACTIVE / '.runtime'
PUBLIC = Path('/var/www/html/berilyon-client/flutter-updates/preview/windows-x64')


def main():
    if not (RUN / 'published-flutter.json').exists():
        print('No published Berilyon Windows release yet.')
        return
    with (RUN / 'release.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        metadata = json.loads((RUN / 'published-flutter.json').read_text())
        config = json.loads((ROOT / 'scripts/windows/update-preview.json').read_text())
        installer = PUBLIC / f"Berilyon-Flutter-Preview-{metadata['version']}.{metadata['build']}-win-x64-Setup.exe"
        with tempfile.TemporaryDirectory(dir=RUN) as directory:
            output = Path(directory) / 'latest-ip.json'
            subprocess.run([
                str(RUN / 'bin/node'), str(ROOT / 'scripts/flutter-update-release.mjs'),
                'sign', '--private-key', str(Path.home() / '.local/share/berilyon-signing/preview-2026-10.pem'),
                '--public-key', config['publicKey'], '--key-id', config['keyId'],
                '--installer', str(installer), '--channel', 'preview',
                '--version', metadata['version'], '--build', str(metadata['build']),
                '--base-url', config['feed'].rsplit('/', 1)[0] + '/', '--output', str(output),
            ], check=True)
            envelope = json.loads(output.read_text())
            payload = json.loads(base64.b64decode(envelope['payload']))
            if payload['sha256'] != metadata['sha256']:
                raise ValueError('Published installer hash changed')
            destination = PUBLIC / 'latest-ip.json'
            staging = destination.with_suffix('.json.new')
            staging.write_text(output.read_text())
            staging.chmod(0o644)
            staging.replace(destination)
            print('Separate signed IP update manifest renewed.')


if __name__ == '__main__':
    main()
