#!/usr/bin/env bash
# Run once with sudo on the QubeCord server. No application DB changes.
set -euo pipefail
if [[ $EUID -ne 0 ]]; then
  echo 'Bu betik nginx sertifikasını yüklemek için sudo ile çalıştırılmalı.' >&2
  exit 1
fi
ip=78.186.241.146
certroot=/etc/letsencrypt-qubecord-ip
certbot=/opt/qubecord-certbot/bin/certbot
config=/etc/nginx/conf.d/qubecord-ip.conf
webroot=/var/www/html
if [[ ! -x "$certbot" ]]; then
  /usr/bin/python3 -m venv /opt/qubecord-certbot
  /opt/qubecord-certbot/bin/pip install --disable-pip-version-check certbot==5.10.0
fi
"$certbot" certonly --non-interactive --agree-tos --register-unsafely-without-email \
  --required-profile shortlived --webroot --webroot-path "$webroot" \
  --ip-address "$ip" --cert-name qubecord-ip \
  --config-dir "$certroot" --work-dir /var/lib/letsencrypt-qubecord-ip \
  --logs-dir /var/log/letsencrypt-qubecord-ip
backup=''
if [[ -f "$config" ]]; then
  backup="${config}.backup-$(date -u +%Y%m%dT%H%M%SZ)"
  cp -p -- "$config" "$backup"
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
    listen 443 ssl;
    listen [::]:443 ssl;
    server_name $ip;
    ssl_certificate $certroot/live/qubecord-ip/fullchain.pem;
    ssl_certificate_key $certroot/live/qubecord-ip/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    server_tokens off;
    root $webroot;
    add_header X-Content-Type-Options nosniff always;
    add_header Referrer-Policy no-referrer always;
    location = /qubecord-client/next/service.json {
        default_type application/json;
        add_header Cache-Control "no-store" always;
        try_files \$uri =404;
    }
    location /qubecord-client/next/ {
        index index.html;
        add_header Cache-Control "no-store" always;
        try_files \$uri \$uri/ =404;
    }
    location = /qubecord-client/flutter-updates/preview/windows-x64/latest.json {
        alias $webroot/qubecord-client/flutter-updates/preview/windows-x64/latest-ip.json;
        default_type application/json;
        add_header Cache-Control "no-store" always;
    }
    location /qubecord-client/flutter-updates/ {
        add_header Cache-Control "no-store" always;
        try_files \$uri =404;
    }
    location = / { return 302 /qubecord-client/next/; }
    location / { return 404; }
}
NGINX
chmod 644 "${config}.new"
mv -- "${config}.new" "$config"
if ! /usr/sbin/nginx -t; then
  if [[ -n "$backup" ]]; then cp -p -- "$backup" "$config"; else mv -- "$config" "${config}.failed"; fi
  echo 'nginx kontrolü başarısız; önceki yapılandırma korundu.' >&2
  exit 1
fi
systemctl reload nginx
cat > /etc/systemd/system/qubecord-ip-cert-renew.service <<'UNIT'
[Unit]
Description=Renew QubeCord IP HTTPS certificate
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
ExecStart=/opt/qubecord-certbot/bin/certbot renew --quiet --no-random-sleep-on-renew --config-dir /etc/letsencrypt-qubecord-ip --work-dir /var/lib/letsencrypt-qubecord-ip --logs-dir /var/log/letsencrypt-qubecord-ip --deploy-hook "/usr/sbin/nginx -t && /usr/bin/systemctl reload nginx"
UNIT
cat > /etc/systemd/system/qubecord-ip-cert-renew.timer <<'UNIT'
[Unit]
Description=Check QubeCord short-lived IP certificate every six hours
[Timer]
OnBootSec=10min
OnUnitActiveSec=6h
RandomizedDelaySec=5min
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now qubecord-ip-cert-renew.timer
curl --fail --silent --show-error --resolve "$ip:443:127.0.0.1" \
  "https://$ip/qubecord-client/next/service.json"
printf '\nIP HTTPS kurulumu ve sertifika yenileme zamanlayıcısı hazır.\n'
