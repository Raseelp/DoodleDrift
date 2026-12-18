"""Each car's engine starting (the starter cranking, then it catching), cut from Engine Simulator's `startup`
clip into sounds/engines/<car>/start.wav. Render first, from the sim's folder (the 4G63 needs a touch of throttle
to catch, as a real one often does):

    engine-sim-export --script assets/engines/doodle/<car>.mr --out ../doodle_start/<car> --clips startup
        --formats wav --wav-bits 16 --listener behind --normalize file --starter-rpm 250 [--crank-throttle 0.15]

then: python tools/engines/install_starts.py <path to doodle_start> [cars]

The sim cranks for 2 to 3.5 s before it catches: only the last of it is kept (CRANK_S before the catch, the
moment the revs pass 450 rpm), and a little after, so the game's own engine can take over with a blip of revs.
"""
import csv
import glob
import os
import sys

import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, '..', '..', 'sounds', 'engines'))
CRANK_S = 0.75  # cranking kept before it catches (drift.gd START_CATCH)
AFTER_S = 0.7   # kept after it catches, fading out under the game's engine


def main(src):
    for car in sys.argv[2:] or ['evo', 's14', 'r34', 'polestar', 'mustang', 'shelby', 'datsun', 'pickup', 'buggy']:
        found = glob.glob(os.path.join(src, car, '*', 'telemetry', 'startup.csv'))
        if not found:
            found = glob.glob(os.path.join(src, car + '_*', '*', 'telemetry', 'startup.csv'))
        tel = found[0]
        base = os.path.dirname(os.path.dirname(tel))
        catch = next(float(r['time_s']) for r in csv.DictReader(open(tel)) if float(r['rpm']) > 450.0)
        sr, x = wavfile.read(os.path.join(base, 'wav', 'startup.wav'))
        x = x.astype(np.float64) / 32768.0
        a = int((catch - CRANK_S) * sr)
        b = int((catch + AFTER_S) * sr)
        y = x[a:b].copy()
        fi = int(0.04 * sr)
        fo = int(0.3 * sr)
        y[:fi] *= np.linspace(0.0, 1.0, fi)
        y[-fo:] *= np.linspace(1.0, 0.0, fo) ** 1.5
        rms = np.sqrt(np.mean(y[:int((CRANK_S + 0.3) * sr)] ** 2))
        y *= 10 ** (-14.0 / 20.0) / (rms + 1e-12)  # (as loud as the idle loops)
        y = np.clip(y, -1.0, 1.0)
        wavfile.write(os.path.join(GAME, car, 'start.wav'), sr, (y * 32767).astype(np.int16))
        print(car, 'catch at %.2f s, kept %.2f s' % (catch, len(y) / sr))


if __name__ == '__main__':
    main(sys.argv[1])
