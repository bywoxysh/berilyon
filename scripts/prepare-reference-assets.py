#!/usr/bin/env python3
"""Preserve the existing reference build while changing first-party brand names.

Only the asset graph referenced by its entry HTML is copied. Archived unused
bundles, maps and credentials are excluded. Third-party code is not regenerated.
"""
import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def current_names(text):
    for old,new in [('QubeCord','Berilyon'),('qubecord','berilyon'),('QUBECORD','BERILYON'),('Berliyon','Berilyon'),('berliyon','berilyon')]:
        text=text.replace(old,new)
    return re.sub(r'\bqc(?=[_:\-])','berilyon',text)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--legacy-root',required=True,type=Path)
    args=parser.parse_args()
    old=args.legacy_root
    entry=(old/'packages/web/dist/index.html').read_text()
    assets=old/'.runtime/web-assets'
    files={p.name:p for p in assets.iterdir() if p.is_file() and p.suffix in ['.js','.css','.woff2','.png','.svg','.ico']}
    pending=re.findall(r'[A-Za-z0-9_-]+\.(?:js|css|woff2|png|svg|ico)',entry)
    seen=set()
    destination=ROOT/'.runtime/web-assets'
    destination.mkdir(parents=True,exist_ok=True)
    while pending:
        name=pending.pop()
        if name in seen or name not in files:continue
        seen.add(name)
        source=files[name]
        data=source.read_bytes()
        if source.suffix in ['.js','.css','.svg']:
            text=data.decode()
            pending.extend(re.findall(r'[A-Za-z0-9_-]+\.(?:js|css|woff2|png|svg|ico)',text))
            data=current_names(text).encode()
        (destination/current_names(name)).write_bytes(data)
    target=ROOT/'packages/web/dist/index.html'
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_text(current_names(entry))
    print(f'Reference HTML and {len(seen)} referenced assets prepared.')


if __name__=='__main__':main()
