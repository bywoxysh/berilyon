#!/usr/bin/env python3
"""Send a matching web/native build through the existing restricted SSH receiver.

The server validates checksums and signs the update manifest. No GitHub release
write token is needed. Deploy credentials are read only from the Actions secret.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile


def main():
    root = Path(__file__).resolve().parents[1]
    web = root / 'apps/flutter/build/web'
    version = json.loads((web / 'version.json').read_text())
    metadata = {'version': version['version'], 'build': int(version['build_number']),
                'commit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip()}
    name = f"Berilyon-Flutter-Preview-{metadata['version']}.{metadata['build']}-win-x64-Setup.exe"
    windows = root / 'dist-release/flutter/windows/preview' / f"{metadata['version']}.{metadata['build']}"
    if not (windows / name).is_file() or not (windows / 'SHA256SUMS.txt').is_file():
        raise SystemExit('Matching Windows installer/checksum missing.')
    raw = os.environ.get('DEPLOY_CONFIG', '')
    if not raw:
        raise SystemExit('Repository deploy configuration is unavailable.')
    config = json.loads(raw)
    if not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9.-]*', config['host']):
        raise SystemExit('Invalid deployment host.')
    if not re.fullmatch(r'[a-z_][a-z0-9_-]*', config['user']):
        raise SystemExit('Invalid deployment user.')
    port = int(config['port'])
    if not 1 <= port <= 65535 or not config['privateKey'] or not config['knownHosts']:
        raise SystemExit('Incomplete deployment configuration.')
    os.umask(0o077)
    with tempfile.TemporaryDirectory(prefix='berilyon-release-') as temporary:
        work = Path(temporary)
        archive = work / 'release.zip'
        with zipfile.ZipFile(archive, 'w', compression=zipfile.ZIP_DEFLATED) as bundle:
            bundle.writestr('release.json', json.dumps(metadata))
            bundle.write(windows / name, 'windows/' + name)
            bundle.write(windows / 'SHA256SUMS.txt', 'windows/SHA256SUMS.txt')
            for path in web.rglob('*'):
                if path.is_file():
                    bundle.write(path, 'web/' + path.relative_to(web).as_posix())
        key, known = work / 'deploy-key', work / 'known-hosts'
        try:
            key.write_text(config['privateKey'])
            known.write_text(config['knownHosts'])
            with archive.open('rb') as data:
                subprocess.run(['ssh', '-T', '-i', str(key), '-p', str(port),
                    '-o', 'BatchMode=yes', '-o', 'StrictHostKeyChecking=yes',
                    '-o', 'UserKnownHostsFile=' + str(known), '-o', 'ConnectTimeout=20',
                    config['user'] + '@' + config['host']], stdin=data, check=True)
        finally:
            key.unlink(missing_ok=True)
            known.unlink(missing_ok=True)


if __name__ == '__main__':
    main()
