#!/usr/bin/env python3
"""Exercise nginx/TLS installer rollback entirely inside a temporary sandbox."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SOURCE = Path(__file__).with_name('install-ip-discovery.sh')


class InstallerRollback(unittest.TestCase):
    def scenario(self, failure, existing=True):
        with tempfile.TemporaryDirectory(prefix='berilyon-ip-install-test-') as directory:
            root = Path(directory)
            script = SOURCE.read_text()
            guard = '''if [[ $EUID -ne 0 ]]; then
  echo 'Bu betik nginx sertifikasını yüklemek için sudo ile çalıştırılmalı.' >&2
  exit 1
fi
'''
            self.assertIn(guard, script)
            script = script.replace(guard, '')
            # All root-owned paths are relocated before executing the copy.
            for prefix in ('/etc/', '/opt/', '/var/'):
                script = script.replace(prefix, str(root) + prefix)
            script = script.replace('/usr/sbin/nginx', str(root/'bin/nginx'))
            (root/'installer.sh').write_text(script)
            (root/'bin').mkdir()
            mocks = {
                'nginx': 'if [[ ${FAIL:-} == nginx && $* == -t ]]; then exit 1; fi',
                'curl': 'if [[ ${FAIL:-} == tls ]]; then exit 1; fi',
                'systemctl': '''echo "$*" >> "$SANDBOX/systemctl.log"
if [[ ${FAIL:-} == reload && $* == 'reload nginx' ]]; then exit 1; fi
if [[ ${FAIL:-} == timer && $* == 'enable --now berilyon-ip-cert-renew.timer' ]]; then exit 1; fi''',
            }
            for name, body in mocks.items():
                file = root/'bin'/name
                file.write_text('#!/usr/bin/env bash\nset -eu\n' + body + '\nexit 0\n')
                file.chmod(0o755)
            certbot = root/'opt/berilyon-certbot/bin/certbot'
            certbot.parent.mkdir(parents=True)
            certbot.write_text('#!/usr/bin/env bash\nexit 0\n')
            certbot.chmod(0o755)
            config = root/'etc/nginx/conf.d/berilyon-ip.conf'
            default = root/'etc/nginx/sites-available/default'
            legacy = root/'etc/nginx/conf.d/legacy-ip.conf'
            timer = root/'etc/systemd/system/legacy-cert.timer'
            for file, text in [(config, 'previous candidate\n'),
                               (default, 'listen 443 ssl default_server;\n'),
                               (legacy, 'previous legacy\n'), (timer, 'keep old renewal\n')]:
                file.parent.mkdir(parents=True, exist_ok=True)
                if file != config or existing:
                    file.write_text(text)
            (root/'legacy-server-paths.sh').write_text(
                f'legacy_nginx="{legacy}"\nlegacy_timer=legacy-cert.timer\nlegacy_service=legacy-cert.service\n')
            environment = {**os.environ, 'PATH': str(root/'bin') + ':' + os.environ['PATH'],
                           'FAIL': failure, 'SANDBOX': str(root)}
            result = subprocess.run(['bash', str(root/'installer.sh')], env=environment,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode == 0, not failure, result.stderr)
            if failure:
                if existing:
                    self.assertEqual(config.read_text(), 'previous candidate\n')
                else:
                    self.assertFalse(config.exists())
                self.assertEqual(default.read_text(), 'listen 443 ssl default_server;\n')
                self.assertEqual(legacy.read_text(), 'previous legacy\n')
            else:
                self.assertIn('default_server', config.read_text())
                self.assertNotIn('default_server', default.read_text())
            self.assertEqual(timer.read_text(), 'keep old renewal\n')
            log = root/'systemctl.log'
            self.assertNotIn('disable', log.read_text() if log.exists() else '')

    def test_success_keeps_previous_certificate_renewal(self):
        self.scenario('')

    def test_missing_candidate_is_removed_on_failure(self):
        for failure in ('nginx', 'reload', 'tls', 'timer'):
            with self.subTest(failure=failure):
                self.scenario(failure, existing=False)

    def test_failures_restore_nginx_and_keep_old_renewal(self):
        for failure in ('nginx', 'reload', 'tls', 'timer'):
            with self.subTest(failure=failure):
                self.scenario(failure)


if __name__ == '__main__':
    unittest.main()
