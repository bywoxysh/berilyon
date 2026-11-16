import hashlib
import importlib.util
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

spec = importlib.util.spec_from_file_location('receiver', Path(__file__).with_name('receive-flutter-release.py'))
receiver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(receiver)


class ArchiveValidation(unittest.TestCase):
    def validate(self, extra=None, web_build='4'):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            installer = 'Berilyon-Flutter-Preview-0.1.1.4-win-x64-Setup.exe'
            content = b'MZsynthetic-validator-fixture-only'
            files = {
                'release.json': json.dumps({'version': '0.1.1', 'build': 4, 'commit': 'a' * 40}),
                'web/version.json': json.dumps({'version': '0.1.1', 'build_number': web_build}),
                'windows/' + installer: content,
                'windows/SHA256SUMS.txt': hashlib.sha256(content).hexdigest() + '  ' + installer,
            }
            files.update(extra or {})
            with zipfile.ZipFile(root / 'test.zip', 'w') as bundle:
                for name, data in files.items():
                    bundle.writestr(name, data)
            return receiver.validate_archive(root / 'test.zip', root)[0]

    def test_matching_versions_and_hash(self):
        self.assertEqual(self.validate()['build'], 4)

    def test_path_traversal_is_rejected(self):
        with self.assertRaises(ValueError):
            self.validate({'web/../../escape': 'bad'})

    def test_source_maps_are_rejected(self):
        with self.assertRaises(ValueError):
            self.validate({'web/main.dart.js.map': 'source'})

    def test_mixed_versions_are_rejected(self):
        with self.assertRaises(ValueError):
            self.validate(web_build='3')


class PublicationRecovery(unittest.TestCase):
    def setUp(self):
        from types import SimpleNamespace
        from unittest.mock import patch
        import io
        self.io = io
        self.ns = SimpleNamespace
        self.tmp = tempfile.TemporaryDirectory(prefix='berilyon-receiver-test-')
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.run = self.root/'runtime'
        self.public = self.root/'webroot/berilyon-client/flutter-updates/preview/windows-x64'
        (self.root/'scripts/windows').mkdir(parents=True)
        (self.root/'scripts/windows/update-preview.json').write_text(json.dumps(
            {'publicKey':'synthetic','keyId':'synthetic','feed':'https://synthetic.invalid/latest.json'}))
        self.fail = None
        self.deploys = 0
        self.bundle = self.archive()
        def atomic(path, data, *args):
            kind = 'feed' if path == self.public/'latest.json' else ('state' if path == self.run/'published-flutter.json' else 'journal')
            checkpoint = 'journal_' + json.loads(data)['phase'] if kind == 'journal' else None
            if self.fail == kind or (checkpoint is not None and self.fail == checkpoint):
                self.fail = None
                raise OSError('injected ' + kind + ' failure')
            path.write_text(data)
        def deploy(_):
            self.deploys += 1
            if self.fail == 'web_exit':
                self.fail = None
                raise SystemExit('injected web validation exit')
            if self.fail == 'web':
                self.fail = None
                raise RuntimeError('injected web failure')
        def load(name, _):
            return SimpleNamespace(main=deploy) if name == 'berilyon_deploy' else SimpleNamespace(atomic=atomic)
        def sign(args, **kwargs):
            Path(args[args.index('--output')+1]).write_text('{"syntheticManifest":true}')
        self.patch = patch.multiple(receiver, ROOT=self.root, RUN=self.run,
                                    PUBLIC=self.public, KEY=self.root/'synthetic.key', load_module=load)
        self.patch.start(); self.addCleanup(self.patch.stop)
        self.sign = patch.object(receiver.subprocess, 'run', sign)
        self.sign.start(); self.addCleanup(self.sign.stop)

    def archive(self, build=4, web='same web asset', binary=b'MZsynthetic-fixture-only'):
        name = f'Berilyon-Flutter-Preview-0.1.1.{build}-win-x64-Setup.exe'
        files = {'release.json':json.dumps({'version':'0.1.1','build':build,'commit':'a'*40}),
                 'web/version.json':json.dumps({'version':'0.1.1','build_number':str(build)}),
                 'web/main.dart.js':web, 'windows/'+name:binary,
                 'windows/SHA256SUMS.txt':hashlib.sha256(binary).hexdigest()+'  '+name}
        buffer=self.io.BytesIO()
        with zipfile.ZipFile(buffer,'w') as archive:
            for name, value in files.items(): archive.writestr(name,value)
        return buffer.getvalue()

    def publish(self, bundle=None):
        from unittest.mock import patch
        with patch.object(receiver.sys,'stdin',self.ns(buffer=self.io.BytesIO(bundle or self.bundle))):
            receiver.main()

    def test_failures_are_retryable_at_every_publication_phase(self):
        for point in ['journal','web','feed','state','journal_installer','journal_web','journal_complete']:
            with self.subTest(phase=point):
                self.fail=point
                with self.assertRaises((OSError, RuntimeError)): self.publish()
                self.publish()
                state=json.loads((self.run/'published-flutter.json').read_text())
                self.assertEqual(state['build'],4)
                self.assertEqual(json.loads((self.run/'flutter-publication.json').read_text())['phase'],'complete')
                # Reset only isolated fixture state for the next injection point.
                import shutil
                shutil.rmtree(self.run); shutil.rmtree(self.root/'webroot') if (self.root/'webroot').exists() else None

    def test_web_validation_exit_leaves_a_retryable_release(self):
        self.fail='web_exit'
        with self.assertRaises(SystemExit): self.publish()
        self.publish()
        self.assertEqual(json.loads((self.run/'published-flutter.json').read_text())['build'],4)

    def test_matching_legacy_installer_is_resumed_with_public_file_permissions(self):
        self.public.mkdir(parents=True)
        installer=self.public/'Berilyon-Flutter-Preview-0.1.1.4-win-x64-Setup.exe'
        installer.write_bytes(b'MZsynthetic-fixture-only');installer.chmod(0o600)
        self.publish()
        self.assertEqual(installer.stat().st_mode & 0o777,0o644)

    def test_successful_retry_does_not_reactivate_web(self):
        self.publish(); before=self.deploys; self.publish()
        self.assertEqual(self.deploys,before)

    def test_same_installer_cannot_resume_with_changed_web(self):
        self.fail='feed'
        with self.assertRaises(OSError): self.publish()
        with self.assertRaisesRegex(ValueError,'different release'): self.publish(self.archive(web='changed asset'))
        self.publish()

    def test_new_build_cannot_overwrite_an_incomplete_release(self):
        self.fail='state'
        with self.assertRaises(OSError): self.publish()
        with self.assertRaisesRegex(ValueError,'different release'): self.publish(self.archive(build=5))
        self.publish(); self.publish(self.archive(build=5))

    def test_existing_installer_with_wrong_hash_is_rejected_without_journal(self):
        self.public.mkdir(parents=True)
        (self.public/'Berilyon-Flutter-Preview-0.1.1.4-win-x64-Setup.exe').write_bytes(b'MZdifferent')
        with self.assertRaisesRegex(ValueError,'different checksum'): self.publish()
        self.assertFalse((self.run/'flutter-publication.json').exists())

    def test_state_committed_before_final_checkpoint_can_finish(self):
        self.publish()
        journal=self.run/'flutter-publication.json'
        state=json.loads(journal.read_text());state['phase']='manifest';journal.write_text(json.dumps(state))
        before=self.deploys;self.publish()
        self.assertEqual(self.deploys,before)
        self.assertEqual(json.loads(journal.read_text())['phase'],'complete')


if __name__ == '__main__':
    unittest.main()
