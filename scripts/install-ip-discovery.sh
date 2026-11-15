#!/usr/bin/env bash
# Run once with sudo on the Berilyon server. No application DB changes.
set -Eeuo pipefail
if [[ $EUID -ne 0 ]]; then
  echo 'Bu betik nginx sertifikasını yüklemek için sudo ile çalıştırılmalı.' >&2
  exit 1
fi
ip=78.186.241.146
certroot=/etc/letsencrypt-berilyon-ip
certbot=/opt/berilyon-certbot/bin/certbot
config=/etc/nginx/conf.d/berilyon-ip.conf
webroot=/var/www/html
if [[ ! -x "$certbot" ]]; then
  /usr/bin/python3 -m venv /opt/berilyon-certbot
  /opt/berilyon-certbot/bin/pip install --disable-pip-version-check certbot==5.10.0
fi
"$certbot" certonly --non-interactive --agree-tos --register-unsafely-without-email \
  --required-profile shortlived --webroot --webroot-path "$webroot" \
  --ip-address "$ip" --cert-name berilyon-ip \
  --config-dir "$certroot" --work-dir /var/lib/letsencrypt-berilyon-ip \
  --logs-dir /var/log/letsencrypt-berilyon-ip
# Read only explicit former-installation paths, then archive them on success.
script_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$script_root/legacy-server-paths.sh"
retired=/etc/berilyon/retired
install -d -m 700 "$retired"
legacy_nginx_backup=''
default_site=/etc/nginx/sites-available/default
default_site_backup=''
backup=''
config_written=0
if [[ -f "$config" ]]; then
  backup="${config}.backup-$(date -u +%Y%m%dT%H%M%SZ)"
  cp -p -- "$config" "$backup"
fi
rollback_ip_install() {
  code=$?
  trap - ERR
  set +e
  if [[ -n "$backup" ]]; then cp -p -- "$backup" "$config";
  elif [[ $config_written == 1 && -f "$config" ]]; then mv -- "$config" "${config}.failed"; fi
  if [[ -n "$default_site_backup" && -f "$default_site_backup" ]]; then cp -p -- "$default_site_backup" "$default_site"; fi
  if [[ -n "$legacy_nginx_backup" && -f "$legacy_nginx_backup" ]]; then mv -- "$legacy_nginx_backup" "$legacy_nginx"; fi
  /usr/sbin/nginx -t && systemctl reload nginx
  echo 'IP kurulumu tamamlanamadı; önceki nginx ve sertifika yenileme işleri korundu.' >&2
  exit "$code"
}
trap rollback_ip_install ERR
if [[ -f "$legacy_nginx" ]]; then
  legacy_nginx_backup="$retired/legacy-ip-$(date -u +%Y%m%dT%H%M%SZ).conf"
  mv -- "$legacy_nginx" "$legacy_nginx_backup"
fi
if [[ -f "$default_site" ]]; then
  default_site_backup="$retired/default-site-$(date -u +%Y%m%dT%H%M%SZ).conf"
  cp -p -- "$default_site" "$default_site_backup"
  # IP TLS clients may omit DNS SNI. Retain the existing HTTP routing while
  # assigning the candidate IP certificate as the TLS default.
  /usr/bin/python3 - "$default_site" <<'PYDEFAULT'
from pathlib import Path
import re,sys
p=Path(sys.argv[1])
s=p.read_text()
s=re.sub(r'(?m)^([ \t]*listen[ \t]+(?:\[::\]:)?443[^;\n]*?)\bdefault_server\b',r'\1',s)
p.write_text(s)
PYDEFAULT
fi
cat > "${config}.new" <<NGINX
# Temporary IP entry point. Application traffic uses the existing HTTPS tunnel.
server {
    listen 80;
    listen [::]:80;
    server_name $ip;
    location ^~ /.well-known/acme-challenge/ { root $webroot; try_files \$uri =404; }
    location / { return 301 https://$ip\$request_uri; }
}
server {
    listen 443 ssl default_server;
    listen [::]:443 ssl default_server;
    server_name $ip;
    ssl_certificate $certroot/live/berilyon-ip/fullchain.pem;
    ssl_certificate_key $certroot/live/berilyon-ip/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    server_tokens off;
    root $webroot;
    add_header X-Content-Type-Options nosniff always;
    add_header Referrer-Policy no-referrer always;
    location = /berilyon-client/next/service.json {
        default_type application/json;
        add_header Cache-Control "no-store" always;
        try_files \$uri =404;
    }
    location /berilyon-client/next/ {
        index index.html;
        add_header Cache-Control "no-store" always;
        try_files \$uri \$uri/ =404;
    }
    location = /berilyon-client/flutter-updates/preview/windows-x64/latest.json {
        alias $webroot/berilyon-client/flutter-updates/preview/windows-x64/latest-ip.json;
        default_type application/json;
        add_header Cache-Control "no-store" always;
    }
    location /berilyon-client/flutter-updates/ {
        add_header Cache-Control "no-store" always;
        try_files \$uri =404;
    }
    location = / { return 302 /berilyon-client/next/; }
    location / { return 404; }
}
NGINX
chmod 644 "${config}.new"
mv -- "${config}.new" "$config"
config_written=1
/usr/sbin/nginx -t
systemctl reload nginx
# Confirm the candidate certificate/discovery before enabling its renewer.
# Existing renewal units and their certificate/tool directories stay intact;
# retire them separately only after external Windows/WAN and renewal acceptance.
curl --fail --silent --show-error --resolve "$ip:443:127.0.0.1" \
  "https://$ip/berilyon-client/next/service.json"
cat > /etc/systemd/system/berilyon-ip-cert-renew.service <<'UNIT'
[Unit]
Description=Renew Berilyon IP HTTPS certificate
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
ExecStart=/opt/berilyon-certbot/bin/certbot renew --quiet --no-random-sleep-on-renew --config-dir /etc/letsencrypt-berilyon-ip --work-dir /var/lib/letsencrypt-berilyon-ip --logs-dir /var/log/letsencrypt-berilyon-ip --deploy-hook "/usr/sbin/nginx -t && /usr/bin/systemctl reload nginx"
UNIT
cat > /etc/systemd/system/berilyon-ip-cert-renew.timer <<'UNIT'
[Unit]
Description=Check Berilyon short-lived IP certificate every six hours
[Timer]
OnBootSec=10min
OnUnitActiveSec=6h
RandomizedDelaySec=5min
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now berilyon-ip-cert-renew.timer
trap - ERR
printf '\nIP HTTPS kuruldu; eski sertifika yenileme işleri korundu. WAN/Windows kabulünü ayrıca tamamlayın.\n'
