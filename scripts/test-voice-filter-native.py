#!/usr/bin/env python3
"""Build/run the production DSP on Linux with ASan/UBSan; no microphone needed."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / 'apps/flutter/windows/audio'
RNN = ROOT / 'apps/flutter/third_party/rnnoise'
with tempfile.TemporaryDirectory(prefix='qubecord-voice-test-') as temporary:
    build = Path(temporary)
    flags = ['-O1', '-g', '-fsanitize=address,undefined', '-fno-omit-frame-pointer']
    objects = []
    for name in ('denoise', 'rnn', 'pitch', 'kiss_fft', 'celt_lpc', 'nnet', 'nnet_default', 'parse_lpcnet_weights', 'rnnoise_data', 'rnnoise_tables'):
        obj = build / f'{name}.o'
        subprocess.run([os.environ.get('CC', 'gcc'), *flags, '-I'+str(RNN / 'include'), '-I'+str(RNN / 'src'), '-c', str(RNN / 'src' / f'{name}.c'), '-o', str(obj)], check=True)
        objects.append(str(obj))
    test = build / 'voice-test'
    subprocess.run([os.environ.get('CXX', 'g++'), *flags, '-std=c++17', '-I'+str(AUDIO), '-I'+str(RNN / 'include'), str(AUDIO / 'tests/voice_denoiser_test.cpp'), *objects, '-lm', '-o', str(test)], check=True)
    subprocess.run([str(test)], check=True)
