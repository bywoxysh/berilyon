#!/usr/bin/env python3
"""Exercise the real ATL CMake helper with synthetic toolsets; not a Windows build."""
import argparse
from pathlib import Path
import subprocess
import tempfile

REPO = Path(__file__).resolve().parents[2]
MODULE = REPO / 'apps/flutter/windows/cmake/BerilyonAtl.cmake'


def run_case(cmake, root, name, arch='x64', missing=None, active_version='14.51.36231',
             files_version=None, msvc=True, build=False):
    case = root / name
    source = case / 'source'
    source.mkdir(parents=True)
    tools = case / 'VS with spaces/VC/Tools/MSVC'
    active = tools / active_version
    compiler = active / 'bin/Hostx64' / arch / 'cl.exe'
    compiler.parent.mkdir(parents=True)
    compiler.touch()
    installed = tools / (files_version or active_version)
    for relative in ('include/atlstr.h', 'include/atlbase.h', f'lib/{arch}/atls.lib'):
        if relative != missing:
            file = installed / 'atlmfc' / relative
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text('#define BERILYON_ATL_FIXTURE 42\n')
    (source / 'storage.cpp').write_text('#include <atlstr.h>\nstatic_assert(BERILYON_ATL_FIXTURE == 42);\n')
    (source / 'other.cpp').write_text('int unrelated() { return 0; }\n')
    (source / 'CMakeLists.txt').write_text('''cmake_minimum_required(VERSION 3.14)
project(AtlConfigurationFixture LANGUAGES CXX)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
add_library(storage STATIC storage.cpp)
add_library(unrelated STATIC other.cpp)
set(real_compiler "${CMAKE_CXX_COMPILER}")
set(real_msvc "${MSVC}")
set(CMAKE_CXX_COMPILER "${FAKE_COMPILER}")
set(MSVC "${FAKE_MSVC}")
include("${ATL_MODULE}")
berilyon_configure_atl(storage)
set(CMAKE_CXX_COMPILER "${real_compiler}")
set(MSVC "${real_msvc}")
get_target_property(storage_include storage INCLUDE_DIRECTORIES)
get_target_property(storage_lib storage LINK_DIRECTORIES)
get_target_property(storage_interface storage INTERFACE_INCLUDE_DIRECTORIES)
get_target_property(unrelated_include unrelated INCLUDE_DIRECTORIES)
file(WRITE "${CMAKE_BINARY_DIR}/properties.txt"
  "${storage_include}\\n${storage_lib}\\n${storage_interface}\\n${unrelated_include}\\n")
''')
    command = [cmake, '-S', str(source), '-B', str(case / 'build'),
               '-DATL_MODULE=' + MODULE.as_posix(), '-DFAKE_COMPILER=' + compiler.as_posix(),
               '-DFAKE_MSVC=' + ('TRUE' if msvc else 'FALSE')]
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if missing or files_version or arch == 'unexpected':
        assert result.returncode != 0, (name, result.stdout)
        assert ('ATL for the active MSVC toolset is missing' in result.stdout or
                'Cannot resolve ATL for MSVC compiler' in result.stdout), result.stdout
        # The error must identify the actual compiler, not an installed alternative.
        assert active_version in result.stdout, result.stdout
    else:
        assert result.returncode == 0, (name, result.stdout)
        properties = (case / 'build/properties.txt').read_text().splitlines()
        if msvc:
            assert properties[0] == (active / 'atlmfc/include').as_posix(), properties
            assert properties[1] == (active / f'atlmfc/lib/{arch}').as_posix(), properties
            assert properties[2:] == ['storage_interface-NOTFOUND', 'unrelated_include-NOTFOUND'], properties
        else:
            assert properties == ['storage_include-NOTFOUND', 'storage_lib-NOTFOUND',
                                  'storage_interface-NOTFOUND', 'unrelated_include-NOTFOUND'], properties
        if build:
            subprocess.run([cmake, '--build', str(case / 'build')], check=True,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print('PASS', name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--cmake', default='cmake')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='berilyon-atl-config-') as folder:
        root = Path(folder)
        run_case(args.cmake, root, 'active-x64', build=True)
        run_case(args.cmake, root, 'vs2022-x64', active_version='14.44.35207', build=True)
        run_case(args.cmake, root, 'active-x86', arch='x86')
        run_case(args.cmake, root, 'active-arm64', arch='arm64')
        run_case(args.cmake, root, 'missing-header', missing='include/atlstr.h')
        run_case(args.cmake, root, 'missing-library', missing='lib/x64/atls.lib')
        run_case(args.cmake, root, 'another-toolset-does-not-count', files_version='14.44.35207')
        run_case(args.cmake, root, 'unknown-compiler-layout', arch='unexpected')
        run_case(args.cmake, root, 'non-msvc-unchanged', msvc=False)
    print('ATL CMake configuration checks passed; Windows MSVC execution remains unverified.')


if __name__ == '__main__':
    main()
