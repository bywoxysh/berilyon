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


if __name__ == '__main__':
    unittest.main()
