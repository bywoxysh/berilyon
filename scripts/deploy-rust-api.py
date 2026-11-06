#!/usr/bin/env python3
"""Install a validated Rust binary into the existing API service with rollback.

The database URL is passed to pg_dump through environment variables, never argv.
A complete private database dump and previous service override are retained.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import time
from urllib.parse import urlsplit, unquote
from urllib.request import urlopen


def env_file(path):
    result = {}
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith('#'):
            continue
        if line.startswith('export '):
            line = line[7:]
        key, separator, value = line.partition('=')
        if not separator:
            raise RuntimeError('Invalid environment file')
        values = shlex.split(value, comments=True)
        if len(values) > 1:
            raise RuntimeError('Expected literal environment values')
        result[key.strip()] = values[0] if values else ''
    return result


def health(base):
    with urlopen(base + '/health/ready', timeout=5) as response:
        value = json.load(response)
    if value.get('status') != 'ok' or value.get('runtime') != 'rust':
        raise RuntimeError('Expected ready Rust API')
    return value


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', required=True, type=Path)
    parser.add_argument('--active-root', required=True, type=Path)
    parser.add_argument('--pg-dump', required=True, type=Path)
    parser.add_argument('--candidate-origin', default='http://127.0.0.1:3108')
    options = parser.parse_args()
    root = options.active_root.resolve()
    binary = options.binary.resolve()
    health(options.candidate_origin)
    values = env_file(root / '.env')
    database = urlsplit(values['DATABASE_URL'])
    if database.scheme not in ('postgres', 'postgresql'):
        raise RuntimeError('Unexpected database URL')
    stamp = str(time.time_ns())
    release = root / '.runtime/rust-api/releases' / stamp
    release.mkdir(parents=True, mode=0o700)
    shutil.copy2(binary, release / 'qubecord-api')
    (release / 'qubecord-api').chmod(0o700)
    digest = hashlib.sha256(binary.read_bytes()).hexdigest()
    (release / 'sha256.txt').write_text(digest + '\n')
    backup = root / '.runtime/backups' / ('before-rust-' + stamp + '.dump')
    backup.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    pg_env = dict(os.environ, PGHOST=database.hostname or '127.0.0.1',
                  PGPORT=str(database.port or 5432),
                  PGUSER=unquote(database.username or ''),
                  PGPASSWORD=unquote(database.password or ''),
                  PGDATABASE=unquote(database.path.lstrip('/')))
    run(str(options.pg_dump), '--format=custom', '--file', str(backup), env=pg_env)
    backup.chmod(0o600)
    if backup.stat().st_size < 100:
        raise RuntimeError('Database backup is incomplete')
    override = Path.home() / '.config/systemd/user/qubecord-next-api.service.d/rust.conf'
    override.parent.mkdir(parents=True, exist_ok=True)
    previous = override.read_bytes() if override.exists() else None
    if previous is not None:
        (release / 'previous-override.conf').write_bytes(previous)
    unit = f'''[Service]
ExecStart=
ExecStart="{release / 'qubecord-api'}"
Environment="QUBECORD_ENV_FILE={root / '.env'}"
Environment="QUBECORD_ROOT={root}"
Environment="RUST_PORT=3106"
Environment="RUST_WORKERS=1"
TimeoutStopSec=30
'''
    override.write_text(unit)
    try:
        run('systemctl', '--user', 'daemon-reload')
        run('systemctl', '--user', 'restart', 'qubecord-next-api')
        for attempt in range(20):
            try:
                value = health('http://127.0.0.1:3106')
                break
            except Exception:
                if attempt == 19:
                    raise
                time.sleep(.5)
    except Exception:
        if previous is None:
            override.unlink()
        else:
            override.write_bytes(previous)
        run('systemctl', '--user', 'daemon-reload')
        run('systemctl', '--user', 'restart', 'qubecord-next-api')
        raise
    (release / 'deployment.json').write_text(json.dumps({
        'sha256': digest, 'backup': str(backup), 'runtime': value['runtime'],
        'previousOverride': previous is not None,
    }, indent=2) + '\n')
    print('Rust API activated; private database backup and rollback service retained.')
    print('Binary SHA-256:', digest)


if __name__ == '__main__':
    main()
