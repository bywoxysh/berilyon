#!/usr/bin/env python3
"""Generate Berilyon's original notification tones using only sine waves.

No sampled or third-party audio. Output is mono 16-bit PCM WAV at 22050 Hz.
Run from any directory; generated files are bundled by Flutter.
"""
import math
from pathlib import Path
import struct
import wave

OUTPUT = Path(__file__).resolve().parents[1] / 'apps/flutter/assets/audio/notifications'
RATE = 22050
PATTERNS = {
    'message': [(660, .13), (880, .20)],
    'incomingCall': [(523.25, .18), (659.25, .18), (783.99, .30), (0, 1.3)],
    'outgoingCall': [(440, .6), (0, 2.4)],
    'callJoined': [(440, .12), (554.37, .12), (659.25, .22)],
    'callLeft': [(659.25, .12), (554.37, .12), (440, .22)],
}
STYLES = {'classic': (1, .33), 'soft': (.75, .23), 'bright': (1.25, .30)}


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for style, (pitch, gain) in STYLES.items():
        for cue, notes in PATTERNS.items():
            samples = []
            for frequency, duration in notes:
                count = round(RATE * duration)
                for index in range(count):
                    t = index / RATE
                    # Smooth both edges to prevent clicks; a fading second harmonic.
                    envelope = min(1, t / .015, (duration - t) / .04) * math.exp(-2.8 * t)
                    phase = 2 * math.pi * frequency * pitch * t
                    signal = (math.sin(phase) + .15 * math.sin(2 * phase)) / 1.15 if frequency else 0
                    samples.append(round(32767 * gain * envelope * signal))
                samples.extend([0] * round(.035 * RATE))
            with wave.open(str(OUTPUT / f'{style}-{cue}.wav'), 'wb') as output:
                output.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
                output.writeframes(struct.pack(f'<{len(samples)}h', *samples))


if __name__ == '__main__':
    main()
