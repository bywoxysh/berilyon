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


def release_fingerprint(stage):
    # Bind the Windows package, source metadata and every web asset together.
    # ZIP timestamps/compression may vary when the same release is retried.
    digest = hashlib.sha256()
    for file in sorted(stage.rglob('*')):
        if not file.is_file() or file == stage / 'bundle.zip':
            continue
        name = file.relative_to(stage).as_posix().encode()
        with file.open('rb') as binary:
            checksum = hashlib.file_digest(binary, 'sha256').digest()
        digest.update(len(name).to_bytes(8, 'big'))
        digest.update(name)
        digest.update(checksum)
    return digest.hexdigest()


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
            fingerprint = release_fingerprint(stage)
            state = RUN / 'published-flutter.json'
            journal = RUN / 'flutter-publication.json'
            preview = load_module('berilyon_preview', ROOT / 'scripts/preview.py')
            prior = json.loads(state.read_text()) if state.exists() else None
            pending = json.loads(journal.read_text()) if journal.exists() else None
            if pending and prior and pending['releaseFingerprint'] == prior.get('releaseFingerprint'):
                # The final state write may have succeeded just before a crash
                # while recording the last journal checkpoint.
                pending['phase'] = 'complete'
                preview.atomic(journal, json.dumps(pending) + '\n')
            if prior and metadata['build'] <= prior['build']:
                if (metadata['build'] == prior['build'] and
                        prior.get('releaseFingerprint') == fingerprint):
                    print(f"Preview build {metadata['build']} was already published; artifacts unchanged.")
                    return
                raise ValueError('Increase the build number before publishing.')
            destination = PUBLIC / installer.name
            if destination.exists() or destination.is_symlink():
                if not destination.is_file() or destination.is_symlink():
                    raise ValueError('Installer destination must be a regular file.')
                with destination.open('rb') as binary:
                    if hashlib.file_digest(binary, 'sha256').hexdigest() != digest:
                        raise ValueError('Installer already exists with a different checksum; releases are immutable.')
            if pending and pending['phase'] != 'complete':
                if pending['releaseFingerprint'] != fingerprint:
                    raise ValueError('A different release is incomplete; retry its original bundle first.')
            else:
                pending = {**metadata, 'sha256': digest,
                           'releaseFingerprint': fingerprint, 'phase': 'prepared'}
                preview.atomic(journal, json.dumps(pending) + '\n')

            def checkpoint(phase):
                pending['phase'] = phase
                preview.atomic(journal, json.dumps(pending) + '\n')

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
            if destination.exists() or destination.is_symlink():
                if not destination.is_file() or destination.is_symlink():
                    raise ValueError('Installer destination must be a regular file.')
                with destination.open('rb') as binary:
                    existing_digest = hashlib.file_digest(binary, 'sha256').hexdigest()
                if existing_digest != digest:
                    raise ValueError('Installer already exists with a different checksum; releases are immutable.')
            else:
                # Never expose a truncated installer if the copy is interrupted.
                temporary = PUBLIC / ('.' + installer.name + '.new')
                try:
                    shutil.copy2(installer, temporary)
                    temporary.chmod(0o644)
                    temporary.replace(destination)
                finally:
                    temporary.unlink(missing_ok=True)
            destination.chmod(0o644)
            if pending['phase'] == 'prepared':
                checkpoint('installer')
            # Failures leave durable, hash-bound progress. A retry either repeats
            # the same web activation or resumes after it; never remove an asset
            # that an already activated feed may reference.
            if pending['phase'] == 'installer':
                deploy = load_module('berilyon_deploy', ROOT / 'scripts/deploy-flutter-web.py')
                deploy.main(stage / 'web')
                checkpoint('web')
            preview.atomic(PUBLIC / 'latest.json', manifest.read_text(), 0o644)
            checkpoint('manifest')
            preview.atomic(state, json.dumps({**metadata, 'sha256': digest,
                           'releaseFingerprint': fingerprint}) + '\n')
            checkpoint('complete')
            print(f"Published web and signed Windows Preview build {metadata['build']}.")


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        print(f'Release rejected: {error}', file=sys.stderr)
        raise SystemExit(1)
