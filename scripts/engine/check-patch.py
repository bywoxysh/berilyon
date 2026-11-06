#!/usr/bin/env python3
"""Verify the pinned engine patch applies and reverses without changing the SDK."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('flutter_checkout', type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parent
lock = json.loads((root / 'engine-lock.json').read_text())
checkout = args.flutter_checkout.resolve()
assert (checkout / 'bin/internal/engine.version').read_text().strip() == lock['engineRevision']
revision = subprocess.check_output(['git', '-C', str(checkout), 'rev-parse', 'HEAD'], text=True).strip()
assert revision == lock['frameworkRevision'], 'Wrong SDK source revision'
relative = Path('engine/src/flutter/shell/platform/windows/egl/manager.cc')
with tempfile.TemporaryDirectory(prefix='qc-engine-patch-') as directory:
    stage = Path(directory)
    target = stage / relative
    target.parent.mkdir(parents=True)
    shutil.copyfile(checkout / relative, target)
    original = target.read_bytes()
    patch = str(root / 'windows-software-rendering.patch')
    subprocess.run(['git', 'apply', '--check', patch], cwd=stage, check=True)
    subprocess.run(['git', 'apply', patch], cwd=stage, check=True)
    subprocess.run(['git', 'apply', '--reverse', patch], cwd=stage, check=True)
    assert target.read_bytes() == original
print('Pinned engine patch applies and reverses cleanly; SDK was not modified.')
