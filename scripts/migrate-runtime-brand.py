#!/usr/bin/env python3
"""Move a tested deployment to Berilyon, preserving database identities and data.

Runtime secrets and backups stay outside git. PostgreSQL role/database renames
are transactional; table renames are performed by the tested API migration.
"""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import time
from urllib.parse import urlsplit, urlunsplit, unquote, quote
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
RUN = ROOT / '.runtime'
TOOLS = ROOT / '.tools'
UNIT = Path.home() / '.config/systemd/user'


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def run(*args):
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def atom(path, value, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    stage = path.with_name(path.name + '.new')
    stage.write_text(value)
    stage.chmod(mode)
    stage.replace(path)


def pgenv(values, database=None, user=None, password=None):
    url = urlsplit(values['DATABASE_URL'])
    return dict(os.environ, PGHOST=url.hostname, PGPORT=str(url.port or 5432),
                PGDATABASE=database or unquote(url.path.lstrip('/')),
                PGUSER=user or unquote(url.username),
                PGPASSWORD=password if password is not None else unquote(url.password or ''))


def sql(binary, values, statement, **options):
    result = subprocess.run([str(binary), '-X', '-q', '-t', '-A', '-v', 'ON_ERROR_STOP=1'],
                            input=statement, text=True, capture_output=True,
                            env=pgenv(values, **options))
    if result.returncode:
        raise RuntimeError('Database operation failed; sensitive diagnostics withheld')
    return result.stdout.strip()


def ident(value):
    return '"' + value.replace('"', '""') + '"'


def literal(value):
    return "'" + value.replace("'", "''") + "'"


def inventory(binary, values, prefix):
    result = {}
    for table, order in [('people','id'), ('messages','id'), ('files','id'), ('conversations','id')]:
        name = ident(prefix + '_' + table)
        statement = f"select count(*)::text || ':' || md5(coalesce(string_agg(to_jsonb(t)::text,'' order by {order}),'')) from {name} t"
        result[table] = sql(binary, values, statement)
    return result


def health():
    with urlopen('http://127.0.0.1:5182/health/ready', timeout=5) as response:
        data = json.load(response)
    if data.get('status') != 'ok' or data.get('runtime') != 'rust':
        raise RuntimeError('New deployment is not ready')


def change_identity(binary, values, target_user, target_database):
    url = urlsplit(values['DATABASE_URL'])
    current_user, current_database = unquote(url.username), unquote(url.path.lstrip('/'))
    temporary = 'berilyon_migrator_' + secrets.token_hex(6)
    password = secrets.token_hex(24)
    sql(binary, values, f'CREATE ROLE {ident(temporary)} LOGIN SUPERUSER PASSWORD {literal(password)}', database='postgres')
    try:
        statement = (f'BEGIN; ALTER ROLE {ident(current_user)} RENAME TO {ident(target_user)}; '
                     f'ALTER ROLE {ident(target_user)} PASSWORD {literal(unquote(url.password or ""))}; '
                     f'ALTER DATABASE {ident(current_database)} RENAME TO {ident(target_database)}; COMMIT;')
        sql(binary, values, statement, database='postgres', user=temporary, password=password)
    finally:
        # The temporary connection can remove its role after a successful rename
        # using the now-renamed original superuser. Never print either password.
        new = dict(values)
        new['DATABASE_URL'] = urlunsplit((url.scheme,
            f'{quote(target_user)}:{quote(unquote(url.password or ""), safe="")}@{url.hostname}:{url.port or 5432}',
            '/' + target_database, url.query, ''))
        try:
            sql(binary, new, f'DROP ROLE {ident(temporary)}', database='postgres')
        except RuntimeError:
            sql(binary, values, f'DROP ROLE {ident(temporary)}', database='postgres')
    return new


def unit(name, command, environment='', after=''):
    atom(UNIT / f'berilyon-next-{name}.service', f'''[Unit]
Description=Berilyon {name}
After={after}
[Service]
Type=simple
WorkingDirectory={ROOT}
ExecStart={command}
{environment}
Restart=always
RestartSec=5
UMask=0077
NoNewPrivileges=true
LimitNOFILE=65536
TimeoutStopSec=30
[Install]
WantedBy=default.target
''')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--legacy-root', required=True, type=Path)
    parser.add_argument('--legacy-prefix', required=True)
    options = parser.parse_args()
    oldroot, prefix = options.legacy_root.resolve(), options.legacy_prefix
    if not prefix.isalnum() or not (ROOT / 'services/api-rust/target/release/berilyon-api').is_file():
        raise RuntimeError('Expected tested build and a valid legacy prefix')
    if (RUN / 'brand-migration-complete.json').exists():
        raise RuntimeError('Runtime was already migrated')
    helper = load('berilyon_deploy', ROOT / 'scripts/deploy-rust-api.py')
    old = helper.env_file(oldroot / '.env')
    oldtools = oldroot.parent / '.tools'
    pg = oldtools / 'next-infra/usr/lib/postgresql/18/bin'
    psql = pg / 'psql'
    active = sql(psql, old, f"select count(*) from {ident('qc_calls')} where state<>'ended'")
    if active != '0':
        raise RuntimeError('An active call exists; migrate after it ends')
    before = inventory(psql, old, 'qc')
    RUN.mkdir(mode=0o700, exist_ok=True)
    TOOLS.mkdir(mode=0o700, exist_ok=True)
    stamp = str(time.time_ns())
    backup = RUN / 'backups' / f'before-brand-{stamp}.dump'
    backup.parent.mkdir(mode=0o700, exist_ok=True)
    result = subprocess.run([str(pg / 'pg_dump'), '--format=custom', '--file', str(backup)],
                            env=pgenv(old), capture_output=True)
    backup.chmod(0o600)
    if result.returncode or backup.stat().st_size < 100:
        raise RuntimeError('Private database backup failed')
    print('Private backup created; account/message/file inventory captured.', flush=True)
    for source, target in [(oldtools/'next-infra',TOOLS/'infra'),(oldtools/'next-media',TOOLS/'media')]:
        if target.exists():
            target.rename(RUN / f"prepared-{target.name}-{stamp}")
        shutil.copytree(source, target, symlinks=True)
    shutil.copy2(oldtools/'cloudflared', TOOLS/'cloudflared')
    (RUN/'bin').mkdir(exist_ok=True)
    shutil.copy2(oldroot/'.runtime/bin/node',RUN/'bin/node')
    signing = Path.home()/'.local/share'
    shutil.copytree(signing/f'{prefix}-signing',signing/'berilyon-signing',dirs_exist_ok=True)
    release = RUN/'rust-api/releases'/stamp
    release.mkdir(parents=True, mode=0o700)
    shutil.copy2(ROOT/'services/api-rust/target/release/berilyon-api',release/'berilyon-api')
    web = RUN/'flutter-web-releases'/stamp
    shutil.copytree(ROOT/'apps/flutter/build/web',web)
    (RUN/'flutter-web-current').symlink_to(web)
    for directory in ['pgsocket','nginx-body','nginx-proxy']:
        (RUN/directory).mkdir(mode=0o700, exist_ok=True)
    # New cache credentials are independent of the retired cache process.
    cache_password = secrets.token_hex(32)
    atom(RUN/'valkey.conf',f'''bind 127.0.0.1
port 16379
protected-mode yes
requirepass {cache_password}
dir {RUN}
pidfile {RUN}/valkey.pid
logfile {RUN}/valkey.log
daemonize no
save ""
appendonly no
maxmemory 128mb
maxmemory-policy noeviction
''')
    atom(RUN/'livekit.yaml',(oldroot/'.runtime/livekit.yaml').read_text().replace(old['LIVEKIT_API_KEY'],'berilyon-media'))
    preview = load('berilyon_preview',ROOT/'scripts/preview.py')
    atom(RUN/'web.conf',preview.web_config())
    new_units = [f'berilyon-next-{name}' for name in ['postgres','valkey','media','api','web','tunnel']]
    old_units = [f'{prefix}-next-{name}' for name in ['postgres','valkey','media','api','web','tunnel']]
    unit('postgres',f'"{TOOLS}/infra/usr/lib/postgresql/18/bin/postgres" -D "{RUN}/postgres" -h 127.0.0.1 -p 15432 -k "{RUN}/pgsocket"')
    unit('valkey',f'"{TOOLS}/infra/usr/bin/valkey-server" "{RUN}/valkey.conf" --daemonize no')
    unit('media',f'"{TOOLS}/media/livekit-server" --config "{RUN}/livekit.yaml"')
    unit('api',f'"{release}/berilyon-api"',f'Environment="BERILYON_ENV_FILE={ROOT}/.env"\nEnvironment="BERILYON_ROOT={ROOT}"\nEnvironment="RUST_PORT=3106"', 'berilyon-next-postgres.service berilyon-next-valkey.service')
    unit('web',f'/usr/sbin/nginx -p "{RUN}" -c "{RUN}/web.conf" -g "daemon off;"','', 'berilyon-next-api.service')
    unit('tunnel',f'/usr/bin/python3 "{ROOT}/scripts/preview.py" tunnel','','berilyon-next-web.service')
    moved = switched = False
    new = None
    try:
        for name in [f'{prefix}-flutter-manifest.timer',f'{prefix}-ip-manifest.timer']:
            subprocess.run(['systemctl','--user','disable','--now',name],capture_output=True)
        for name in reversed(old_units[1:]):
            run('systemctl','--user','stop',name)
        # No client process can write during the identity/schema transition.
        if inventory(psql,old,'qc') != before:
            raise RuntimeError('Data changed during preflight; rerun with a fresh inventory')
        new = change_identity(psql,old,'berilyon','berilyon')
        switched = True
        new['LIVEKIT_API_KEY'] = 'berilyon-media'
        new['VALKEY_URL'] = f'redis://:{cache_password}@127.0.0.1:16379'
        atom(ROOT/'.env',''.join(f'{key}={value}\n' for key,value in new.items()))
        run('systemctl','--user','stop',old_units[0])
        (oldroot/'.runtime/postgres').rename(RUN/'postgres')
        moved = True
        run('systemctl','--user','daemon-reload')
        run('systemctl','--user','start',*new_units[:3])
        # Let PostgreSQL bind before the API runs its atomic object migration.
        newpsql = TOOLS/'infra/usr/lib/postgresql/18/bin/psql'
        for _ in range(40):
            try:
                sql(newpsql,new,'select 1'); break
            except RuntimeError: time.sleep(.25)
        else: raise RuntimeError('PostgreSQL did not become ready')
        run('systemctl','--user','start',*new_units[3:5])
        for _ in range(60):
            try: health(); break
            except Exception: time.sleep(.5)
        else: raise RuntimeError('Berilyon API did not become ready')
        if inventory(newpsql,new,'berilyon') != before:
            raise RuntimeError('Data inventory differs after the transition')
        run('systemctl','--user','start',new_units[5])
        # Wait for the tunnel to write its HTTPS discovery entry and reload API.
        discovery=Path('/var/www/html/berilyon-client/next/service.json')
        for _ in range(80):
            if discovery.exists(): break
            time.sleep(.5)
        else: raise RuntimeError('Berilyon HTTPS discovery was not published')
        run('systemctl','--user','enable',*new_units)
        run('systemctl','--user','disable',*old_units)
        atom(RUN/'brand-migration-complete.json',json.dumps({'backup':str(backup),'source':str(oldroot),'dataVerified':True,'timestamp':stamp})+'\n')
        print('Berilyon services activated; accounts, message contents and file bytes verified unchanged.',flush=True)
    except Exception:
        for name in reversed(new_units):
            subprocess.run(['systemctl','--user','stop',name],capture_output=True)
        if moved:
            (RUN/'postgres').rename(oldroot/'.runtime/postgres')
        run('systemctl','--user','start',old_units[0])
        if switched:
            for _ in range(40):
                try: sql(psql,new,'select 1'); break
                except RuntimeError: time.sleep(.25)
            reverse=(ROOT/'services/api-rust/migrations/000_legacy_brand.sql').read_text()
            reverse=reverse.replace('qc:' ,'__legacy_colon__').replace('berilyon:', 'qc:').replace('__legacy_colon__','berilyon:')
            reverse=reverse.replace('qc_','__legacy__').replace('berilyon_','qc_').replace('__legacy__','berilyon_')
            reverse=reverse.replace("left(c.relname,3)","left(c.relname,9)").replace("left(c.conname,3)","left(c.conname,9)").replace("left(t.tgname,3)","left(t.tgname,9)").replace("left(p.proname,3)","left(p.proname,9)").replace('substr(entry.relname,4)','substr(entry.relname,10)').replace('substr(entry.conname,4)','substr(entry.conname,10)').replace('substr(entry.tgname,4)','substr(entry.tgname,10)').replace('substr(entry.proname,4)','substr(entry.proname,10)')
            sql(psql,new,reverse)
            oldurl=urlsplit(old['DATABASE_URL'])
            change_identity(psql,new,unquote(oldurl.username),unquote(oldurl.path.lstrip('/')))
        run('systemctl','--user','start',*old_units[1:])
        print('Migration failed; previous runtime restored. Sensitive details withheld.',flush=True)
        raise SystemExit(1)


if __name__ == '__main__':
    main()
