#!/usr/bin/env python3
"""Record Cargo dependencies and preserve bundled crate license notices."""
import json
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
manifest = root / 'services/api-rust/Cargo.toml'
cargo = os.environ.get('CARGO', str(Path.home() / '.cargo/bin/cargo'))
metadata = json.loads(subprocess.check_output([
    cargo, 'metadata', '--locked', '--offline', '--format-version', '1',
    '--filter-platform', 'x86_64-unknown-linux-gnu', '--manifest-path', str(manifest),
]))
packages = sorted((p for p in metadata['packages'] if p.get('source')),
                  key=lambda p: (p['name'], p['version']))
inventory = []
notices = ['Berilyon Rust API — third-party dependency notices\n'
           'Cargo.lock pins the dependency versions. This inventory includes build/test dependencies.\n']
for package in packages:
    inventory.append({key: package.get(key) for key in (
        'name', 'version', 'license', 'license_file', 'repository', 'source')})
    base = Path(package['manifest_path']).parent
    notices.append(f"\n{'=' * 72}\n{package['name']} {package['version']}\n"
                   f"License expression: {package.get('license')}\n")
    candidates = set()
    for pattern in ('LICENSE*', 'LICENCE*', 'COPYING*', 'NOTICE*'):
        candidates.update(p for p in base.glob(pattern) if p.is_file())
    if package.get('license_file'):
        candidate = base / package['license_file']
        if candidate.is_file():
            candidates.add(candidate)
    if not candidates:
        notices.append('See crate distribution and repository for the full license text.\n')
    for candidate in sorted(candidates):
        notices.append(f'\n--- {candidate.name} ---\n' + candidate.read_text(errors='replace') + '\n')
output = manifest.parent
(output / 'THIRD-PARTY-DEPENDENCIES.json').write_text(json.dumps(inventory, indent=2) + '\n')
(output / 'THIRD-PARTY-NOTICES.txt').write_text(''.join(notices))
print(f'Recorded {len(inventory)} Cargo packages and available bundled license notices.')
