#!/usr/bin/env python3
"""Verify the real generated toolchain is read with Flutter-style explicit -G.

Linux cannot instantiate a VS generator. The Unix generator must reject the
selected VS instance, proving CMake consumed it before compiler detection.
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

REPO = Path(__file__).resolve().parents[2]
INSTANCE = 'C:/VS with spaces/Community'


def quote_ps(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--cmake', default='cmake')
    parser.add_argument('--powershell', default='pwsh')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='berilyon-cmake-instance-') as temporary:
        root = Path(temporary)
        source = root / 'source'
        source.mkdir()
        (source / 'CMakeLists.txt').write_text('cmake_minimum_required(VERSION 3.21)\nproject(SelectionProof LANGUAGES CXX)\n')
        command = ('. ' + quote_ps(REPO / 'DERLE-WINDOWS.ps1') +
                   '; Set-CMakeInstanceToolchain -Tools ' + quote_ps(root / 'tools') +
                   ' -InstallationPath ' + quote_ps(INSTANCE))
        subprocess.run([args.powershell, '-NoProfile', '-Command', command], check=True,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        files = list((root / 'tools/cmake').glob('*.cmake'))
        assert len(files) == 1
        toolchain = files[0]
        env = os.environ.copy()
        env.pop('CMAKE_TOOLCHAIN_FILE', None)
        env['CMAKE_GENERATOR'] = 'Unix Makefiles'
        env['CMAKE_GENERATOR_INSTANCE'] = INSTANCE

        def configure(name, extra=()):
            folder = root / name
            result = subprocess.run([args.cmake, '-S', str(source), '-B', str(folder),
                                     '-G', 'Unix Makefiles', *extra], env=env, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            cache = (folder / 'CMakeCache.txt').read_text()
            return result, cache

        result, cache = configure('environment-only')
        assert result.returncode == 0, result.stdout
        assert 'CMAKE_GENERATOR_INSTANCE:INTERNAL=\n' in cache, cache
        print('PASS reproduced ignored INSTANCE environment with explicit -G')

        env['CMAKE_TOOLCHAIN_FILE'] = str(toolchain)
        result, cache = configure('toolchain')
        assert result.returncode != 0, result.stdout
        assert 'does not support instance specification' in result.stdout, result.stdout
        assert INSTANCE in result.stdout, result.stdout
        assert 'CMAKE_GENERATOR_INSTANCE:INTERNAL=' + INSTANCE + '\n' in cache, cache
        print('PASS real toolchain initializes instance before generator/compiler detection')

        existing = 'C:/existing-instance'
        result, cache = configure('preserve-existing', ['-DCMAKE_GENERATOR_INSTANCE=' + existing])
        assert result.returncode != 0 and existing in result.stdout, result.stdout
        assert 'CMAKE_GENERATOR_INSTANCE:' in cache and '=' + existing + '\n' in cache, cache
        assert '=' + INSTANCE + '\n' not in cache, cache
        print('PASS nonempty existing instance is never overwritten')
    print('Real CMake selection checks passed; Windows VS compilation is not tested here.')


if __name__ == '__main__':
    main()
