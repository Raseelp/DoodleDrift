"""Copies the rendered engine loops (tools/engines/make_engines.py) into the game, as sounds/engines/<car>/
idle.wav, on_<rpm>.wav (full throttle) and off_<rpm>.wav (throttle shut), and lays the Polestar's electric motor
whine over its loops (a hybrid: the motor's whine rising with speed, a faint inverter tone above it, the petrol
engine a little quieter). Usage:

    python tools/engines/install_sounds.py <path to doodle_render> [cars]
"""
import glob
import json
import os
import shutil
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, '..', '..', 'sounds', 'engines'))


def seamless_tone(n, sr, f, amp):
    """A tone that fits a whole number of cycles into n samples, so the loop stays seamless."""
    cycles = max(1, round(f * n / sr))
    t = np.arange(n) / n
    return amp * np.sin(2 * np.pi * cycles * t)


def hybrid(x, sr, rpm):
    n = len(x)
    motor = (rpm / 60.0) * 7.0  # the motor's whine: its pole passing, geared to the wheels
    w = seamless_tone(n, sr, motor, 0.05) + seamless_tone(n, sr, motor * 2.0, 0.02) + seamless_tone(n, sr, 6800.0, 0.004)
    return x * 0.7 + w * (0.4 + 0.6 * min(1.0, rpm / 6000.0))


def main(render):
    os.makedirs(GAME, exist_ok=True)
    for car in sys.argv[2:] or ['evo', 's14', 'r34', 'polestar', 'mustang', 'shelby', 'datsun', 'pickup', 'buggy']:
        src = glob.glob(os.path.join(render, car, '*', 'manifest.json'))[0]
        m = json.load(open(src))
        base = os.path.dirname(src)
        dst = os.path.join(GAME, car)
        os.makedirs(dst, exist_ok=True)
        info = {'rpm': [], 'idle_rpm': m['engine']['idleRpm']}
        for c in m['clips']:
            name = c['name']
            if name == 'idle':
                out = 'idle.wav'
            elif name.startswith('onload_'):
                out = 'on_%d.wav' % int(name[7:12])
                info['rpm'].append(int(name[7:12]))
            elif name.startswith('offload_'):
                out = 'off_%d.wav' % int(name[8:13])
            else:
                continue
            sr, x = wavfile.read(os.path.join(base, c['files']['wav']))
            x = x.astype(np.float64) / 32768.0
            if car in ('evo',):  # a gentle roll-off above 9 kHz: the last of the turbo's air hiss
                x = sosfiltfilt(butter(2, 9000, btype='low', fs=sr, output='sos'), x)
            if car == 'polestar':
                rpm = float(c['rpm']['mean']) if isinstance(c.get('rpm'), dict) else 1000.0
                x = hybrid(x, sr, rpm)
            # levelled: the game raises the volume with the revs itself, as it did with its one loop; off the
            # throttle a little quieter (overrun), idle in between
            target = -10.0 if out.startswith('on_') else (-16.0 if out.startswith('off_') else -14.0)
            level = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
            x = x * 10 ** ((target - level) / 20.0)
            x = np.clip(x, -1.0, 1.0)
            wavfile.write(os.path.join(dst, out), sr, (x * 32767).astype(np.int16))
        info['rpm'].sort()
        print(car, len(os.listdir(dst)), 'files', info['rpm'])


if __name__ == '__main__':
    main(sys.argv[1])
