#!/usr/bin/env python3
"""Run destructive fault/load tests exclusively against disposable local services."""
import argparse
import json
import importlib.util
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--infra-root', type=Path, required=True, help='extracted PostgreSQL/Valkey usr directory')
p.add_argument('--users', type=int, default=10000)
p.add_argument('--seconds', type=int, default=120)
a = p.parse_args()
if not 1 <= a.users <= 10000 or not 60 <= a.seconds <= 1800:
    p.error('users 1..10000 and seconds 60..1800 required')

def port():
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        return s.getsockname()[1]

runtime = ROOT / '.runtime' / 'capacity'
runtime.mkdir(parents=True, exist_ok=True)
work = Path(tempfile.mkdtemp(prefix='isolated-', dir=runtime))
os.chmod(work, 0o700)
pg = a.infra_root / 'lib/postgresql/18/bin'
cargo = str(Path.home() / '.cargo/bin/cargo')
manifest = str(ROOT / 'services/api-rust/Cargo.toml')
processes = []
logs = []
started = time.time()
try:
    subprocess.run([str(pg/'initdb'), '-D', str(work/'postgres'), '-L', str(a.infra_root/'share/postgresql/18'), '-A', 'trust', '--locale=C', '--encoding=UTF8'], check=True, stdout=subprocess.DEVNULL)
    dbport, cacheport = port(), port()
    for name, cmd in [
        ('postgres', [str(pg/'postgres'), '-D', str(work/'postgres'), '-h', '127.0.0.1', '-p', str(dbport), '-k', str(work), '-c', 'shared_buffers=64MB', '-c', 'max_connections=40']),
        ('valkey', [str(a.infra_root/'bin/valkey-server'), '--bind', '127.0.0.1', '--port', str(cacheport), '--save', '', '--appendonly', 'no', '--maxmemory', '512mb', '--maxmemory-policy', 'noeviction', '--maxclients', '12000']),
    ]:
        log = open(work/f'{name}.log', 'w')
        logs.append(log)
        processes.append(subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT))
    for target in [dbport, cacheport]:
        for _ in range(100):
            try:
                with socket.create_connection(('127.0.0.1', target), timeout=.2):
                    break
            except OSError:
                time.sleep(.1)
        else:
            raise RuntimeError('isolated service did not start; inspect private runtime logs')
    apiport, proxyport = port(), port()
    spec = importlib.util.spec_from_file_location('capacity_preview', ROOT/'scripts/preview.py')
    preview = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(preview)
    preview.RUN = work
    for name in ('nginx-body', 'nginx-proxy'):
        (work/name).mkdir()
    proxyconfig = preview.web_config().replace('127.0.0.1:5182', f'127.0.0.1:{proxyport}').replace('127.0.0.1:3106', f'127.0.0.1:{apiport}')
    (work/'web.conf').write_text(proxyconfig)
    subprocess.run(['/usr/sbin/nginx','-t','-p',str(work),'-c',str(work/'web.conf')],check=True)
    proxylog = open(work/'nginx.log', 'w')
    logs.append(proxylog)
    processes.append(subprocess.Popen(['/usr/sbin/nginx','-p',str(work),'-c',str(work/'web.conf'),'-g','daemon off;'],stdout=proxylog,stderr=subprocess.STDOUT))
    envfile = work/'test.env'
    envfile.write_text(f'DATABASE_URL=postgresql://{os.environ["USER"]}@127.0.0.1:{dbport}/postgres\nVALKEY_URL=redis://127.0.0.1:{cacheport}/\nPUBLIC_ORIGIN=https://qubezone.com\nAUTH_MODE=password\n')
    os.chmod(envfile, 0o600)
    env = {**os.environ, 'BERILYON_ENV_FILE': str(envfile), 'BERILYON_CAPACITY_ISOLATED': '1', 'CAPACITY_USERS': str(a.users), 'CAPACITY_SECONDS': str(a.seconds), 'CAPACITY_REPORT': str(work/'report.json'), 'CAPACITY_API_BINARY': str(ROOT/'services/api-rust/target/release/berilyon-api'), 'CAPACITY_API_PORT': str(apiport), 'CAPACITY_PROXY_PORT': str(proxyport)}
    # Deliberately never read the production .env or its services.
    subprocess.run([cargo, 'build', '--locked', '--release', '--manifest-path', manifest], cwd=ROOT, env=env, check=True)
    subprocess.run([cargo, 'test', '--locked', '--release', '--manifest-path', manifest, '--lib', '--test', 'api', '--', '--include-ignored'], cwd=ROOT, env=env, check=True)
    subprocess.run([cargo, 'test', '--locked', '--release', '--manifest-path', manifest, '--test', 'capacity', '--', '--include-ignored', '--nocapture'], cwd=ROOT, env=env, check=True)
    print(f'Capacity report: {work / "report.json"}', flush=True)
finally:
    for child in reversed(processes):
        child.terminate()
    for child in reversed(processes):
        try:
            child.wait(timeout=15)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()
    for log in logs:
        log.close()
    # Keep measurements/logs, remove disposable database files and env file.
    shutil.rmtree(work/'postgres', ignore_errors=True)
    (work/'test.env').unlink(missing_ok=True)
    (work/'run.json').write_text(json.dumps({'users': a.users, 'seconds': a.seconds, 'elapsedSeconds': round(time.time()-started, 2)}))
