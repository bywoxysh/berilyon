#!/usr/bin/env python3
"""Restricted SSH entrypoint: read a release ZIP on stdin and publish web/Windows.

Install only with an authorized_keys forced command, no shell/forwarding/PTY.
Signing key stays on this host. Never execute scripts supplied in the archive.
"""
import fcntl
import hashlib
import importlib.util
import json
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUN = ROOT / '.runtime'
PUBLIC = Path('/var/www/html/berilyon-client/flutter-updates/preview/windows-x64')
KEY = Path.home() / '.local/share/berilyon-signing/preview-2026-10.pem'
MAX_BYTES = 800 * 1024 * 1024


def validate_archive(archive, target):
    with zipfile.ZipFile(archive) as bundle:
        infos = bundle.infolist()
        names = [item.filename for item in infos]
        if len(names) != len(set(names)) or len(names) > 10000:
            raise ValueError('Duplicate or excessive archive entries.')
        if sum(i.file_size for i in infos) > MAX_BYTES:
            raise ValueError('Expanded release exceeds limit.')
        for item in infos:
            path = Path(item.filename)
            if path.is_absolute() or '..' in path.parts or '\\' in item.filename:
                raise ValueError('Unsafe archive path.')
            if stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError('Archive links are forbidden.')
            if item.filename != 'release.json' and path.parts[0] not in ('web', 'windows'):
                raise ValueError('Unexpected release content.')
            if path.suffix == '.map':
                raise ValueError('Source maps cannot be published.')
        bundle.extractall(target)
    metadata = json.loads((target / 'release.json').read_text())
    if not re.fullmatch(r'\d+\.\d+\.\d+', metadata['version']):
        raise ValueError('Invalid version.')
    if type(metadata['build']) is not int or not 1 <= metadata['build'] <= 65535:
        raise ValueError('Invalid build.')
    if not re.fullmatch(r'[a-f0-9]{40}', metadata['commit']):
        raise ValueError('Invalid source commit.')
    web_version = json.loads((target / 'web/version.json').read_text())
    if web_version['version'] != metadata['version'] or int(web_version['build_number']) != metadata['build']:
        raise ValueError('Web and Windows release versions differ.')
    name = f"Berilyon-Flutter-Preview-{metadata['version']}.{metadata['build']}-win-x64-Setup.exe"
    installer = target / 'windows' / name
    with installer.open('rb') as binary:
        if binary.read(2) != b'MZ':
            raise ValueError('Invalid installer.')
    with installer.open('rb') as binary:
        digest = hashlib.file_digest(binary, 'sha256').hexdigest()
    sums = (target / 'windows/SHA256SUMS.txt').read_text()
    if f'{digest}  {name}' not in sums.splitlines():
        raise ValueError('Installer checksum mismatch.')
    return metadata, installer, digest


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main():
    RUN.mkdir(exist_ok=True)
    with (RUN / 'release.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        with tempfile.TemporaryDirectory(prefix='release-', dir=RUN) as temporary:
            stage = Path(temporary)
            archive = stage / 'bundle.zip'
            size = 0
            with archive.open('wb') as output:
                while chunk := sys.stdin.buffer.read(1024 * 1024):
                    size += len(chunk)
                    if size > MAX_BYTES:
                        raise ValueError('Release upload exceeds limit.')
                    output.write(chunk)
            metadata, installer, digest = validate_archive(archive, stage)
            state = RUN / 'published-flutter.json'
            if state.exists():
                prior = json.loads(state.read_text())
                if metadata['build'] <= prior['build']:
                    raise ValueError('Increase the build number before publishing.')
            config = json.loads((ROOT / 'scripts/windows/update-preview.json').read_text())
            manifest = stage / 'latest.json'
            subprocess.run([str(ROOT / '.runtime/bin/node'), str(ROOT / 'scripts/flutter-update-release.mjs'),
                'sign', '--private-key', str(KEY), '--public-key', config['publicKey'],
                '--key-id', config['keyId'], '--installer', str(installer), '--channel', 'preview',
                '--version', metadata['version'], '--build', str(metadata['build']),
                '--base-url', config['feed'].rsplit('/', 1)[0] + '/', '--output', str(manifest)], check=True)
            PUBLIC.mkdir(parents=True, exist_ok=True)
            for directory in [PUBLIC, *list(PUBLIC.parents)[:3]]:
                directory.chmod(0o755)
            destination = PUBLIC / installer.name
            if destination.exists():
                raise ValueError('Installer already exists; releases are immutable.')
            shutil.copy2(installer, destination)
            destination.chmod(0o644)
            # Activate web only after both artifacts and the signature validate.
            deploy = load_module('berilyon_deploy', ROOT / 'scripts/deploy-flutter-web.py')
            try:
                deploy.main(stage / 'web')
            except Exception:
                # This file was created by this attempt and is not in the feed yet.
                destination.unlink()
                raise
            preview = load_module('berilyon_preview', ROOT / 'scripts/preview.py')
            preview.atomic(PUBLIC / 'latest.json', manifest.read_text(), 0o644)
            preview.atomic(state, json.dumps({**metadata, 'sha256': digest}) + '\n')
            print(f"Published web and signed Windows Preview build {metadata['build']}.")


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        print(f'Release rejected: {error}', file=sys.stderr)
        raise SystemExit(1)
