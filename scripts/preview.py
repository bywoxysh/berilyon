#!/usr/bin/env python3
"""Independent beta HTTPS preview. Restarts its own services, never the prototype."""
import json
import html
import os
import re
import signal
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUN = ROOT / '.runtime'
UNIT = Path.home() / '.config/systemd/user'
PUBLIC = Path('/var/www/html/berilyon-client/next')

def atomic(path, text, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    stage = path.with_name(path.name + '.new')
    stage.write_text(text)
    stage.chmod(mode)
    stage.replace(path)

def configure(url):
    PUBLIC.mkdir(parents=True, exist_ok=True)
    PUBLIC.parent.chmod(0o755)
    PUBLIC.chmod(0o755)
    env = ROOT / '.env'
    value = env.read_text()
    changes = {'PUBLIC_ORIGIN':url, 'LIVEKIT_URL':url.replace('https:', 'wss:')+'/media', 'AUTH_MODE':'password'}
    for key, item in changes.items():
        value, count = re.subn(r'^'+key+r'=.*$', key+'='+item, value, flags=re.M)
        if not count: value += '\n'+key+'='+item+'\n'
    atomic(env, value)
    subprocess.run(['systemctl','--user','restart','berilyon-next-api'],check=True)
    atomic(PUBLIC/'service.json', json.dumps({'schemaVersion':1,'appUrl':url,'testPreview':True})+'\n',0o644)
    # The stable entry page follows discovery when the preview tunnel changes.
    if (RUN/'flutter-web-current/index.html').is_file():
        atomic(PUBLIC/'index.html', entry_page(url), 0o644)
    atomic(RUN/'public-url.txt',url+'\n')

def entry_page(url):
    safe = html.escape(url, quote=True)
    return f'''<!doctype html><html lang="tr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="0;url={safe}/flutter/">
<title>Berilyon</title></head><body>
<p><a href="{safe}/flutter/">Berilyon uygulamasını aç</a></p>
<p>Web ve masaüstü ortak Flutter arayüzünü kullanır.</p></body></html>'''

def tunnel():
    binary = ROOT/'.tools/cloudflared'
    child = subprocess.Popen([str(binary),'tunnel','--url','http://127.0.0.1:5182','--http-host-header','localhost','--no-autoupdate'],stderr=subprocess.STDOUT,stdout=subprocess.PIPE,text=True)
    def stop(_sig,_frame): child.terminate()
    signal.signal(signal.SIGTERM,stop)
    try:
        for line in child.stdout:
            # Never log request URLs or credentials; cloudflared startup only.
            print(line.rstrip(),flush=True)
            match=re.search(r'https://[a-z0-9-]+\.trycloudflare\.com',line)
            if match: configure(match[0])
        return child.wait()
    finally:
        if child.poll() is None: child.terminate();child.wait(timeout=10)

def web_config():
    return f'''pid {RUN}/web.pid;
error_log {RUN}/web-error.log warn;
worker_processes 1;
worker_rlimit_nofile 65536;
events {{ worker_connections 32768; }}
http {{
  access_log off;
  include /etc/nginx/mime.types;
  default_type application/octet-stream;
  client_body_temp_path {RUN}/nginx-body 1 2;
  proxy_temp_path {RUN}/nginx-proxy 1 2;
  map $http_upgrade $berilyon_connection {{ default upgrade; '' close; }}
  map $http_cf_connecting_ip $berilyon_address {{ default $http_cf_connecting_ip; '' $remote_addr; }}
  server {{
    listen 127.0.0.1:5182;
    server_name localhost;
    absolute_redirect off;
    client_max_body_size 16m;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection $berilyon_connection;
    proxy_set_header X-Forwarded-For $berilyon_address;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header Host $host;
    proxy_read_timeout 90s;
    proxy_buffering off;
    proxy_request_buffering off;
    location = / {{ return 302 /flutter/; }}
    location = /berilyon-client/next/service.json {{
      alias {PUBLIC}/service.json;
      default_type application/json;
      add_header Cache-Control "no-store" always;
      add_header X-Content-Type-Options "nosniff" always;
    }}
    location /berilyon-client/flutter-updates/preview/windows-x64/ {{
      alias /var/www/html/berilyon-client/flutter-updates/preview/windows-x64/;
      autoindex off;
      add_header X-Content-Type-Options "nosniff" always;
    }}
    location ~ ^/(home|friends|groups|chat/[^/]+|group/[^/]+|invite/[^/]+)$ {{
      return 302 "/flutter/#$uri";
    }}
    location = /reference/ {{
      root {ROOT}/packages/web/dist;
      try_files /index.html =503;
      add_header Cache-Control "no-store" always;
      add_header X-Content-Type-Options "nosniff" always;
      add_header Referrer-Policy "same-origin" always;
      add_header Content-Security-Policy "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' https: wss:; worker-src 'self' blob:; object-src 'none'; frame-ancestors 'none'; base-uri 'none'" always;
    }}
    location ~ ^/ui/assets/([a-zA-Z0-9_-]+[.](?:js|css|woff2|png|svg|ico))$ {{
      alias {RUN}/web-assets/$1;
      types {{ application/javascript js; text/css css; font/woff2 woff2; image/png png; image/svg+xml svg; image/x-icon ico; }}
      add_header Cache-Control "public, max-age=31536000, immutable";
      add_header X-Content-Type-Options "nosniff" always;
    }}
    location /media/ {{ proxy_pass http://127.0.0.1:7980/; }}
    location /v1/ {{ proxy_pass http://127.0.0.1:3106; }}
    location /health/ {{ proxy_pass http://127.0.0.1:3106; }}
    location /flutter/ {{
      alias {RUN}/flutter-web-current/;
      try_files $uri $uri/ /flutter/index.html;
      add_header Cache-Control "no-store" always;
      add_header X-Content-Type-Options "nosniff" always;
      add_header Referrer-Policy "same-origin" always;
      add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; font-src 'self' data: https://fonts.gstatic.com; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' https: wss:; worker-src 'self' blob:; object-src 'none'; frame-ancestors 'none'; base-uri 'self'" always;
    }}
    location / {{ proxy_pass http://127.0.0.1:3106; }}
  }}
}}
'''

def install():
    RUN.mkdir(mode=0o700,exist_ok=True)
    for name in ('nginx-body','nginx-proxy'): (RUN/name).mkdir(mode=0o700,exist_ok=True)
    atomic(RUN/'web.conf',web_config())
    subprocess.run(['/usr/sbin/nginx','-t','-p',str(RUN),'-c',str(RUN/'web.conf')],check=True)
    UNIT.mkdir(parents=True,exist_ok=True)
    units={
      'web':f'/usr/sbin/nginx -p {RUN} -c {RUN}/web.conf -g "daemon off;"',
      'tunnel':f'/usr/bin/python3 {Path(__file__).resolve()} tunnel',
    }
    for name,command in units.items():
        atomic(UNIT/f'berilyon-next-{name}.service',f'''[Unit]
Description=Berilyon independent beta {name}
After=berilyon-next-api.service
[Service]
Type=simple
WorkingDirectory={ROOT}
ExecStart={command}
Restart=always
RestartSec=5
UMask=0077
NoNewPrivileges=true
LimitNOFILE=65536
[Install]
WantedBy=default.target
''')
    subprocess.run(['systemctl','--user','daemon-reload'],check=True)
    subprocess.run(['systemctl','--user','enable','--now','berilyon-next-web','berilyon-next-tunnel'],check=True)
    print('Independent preview services enabled. The approved HTTPS URL is in .runtime/public-url.txt.')

if __name__=='__main__':
    if len(sys.argv)!=2 or sys.argv[1] not in ('install','tunnel'): raise SystemExit('Usage: preview.py install|tunnel')
    if sys.argv[1]=='install': install()
    else: raise SystemExit(tunnel())
