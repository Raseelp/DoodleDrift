"""The garage's sound effects from real recordings (BigSoundBank, CC0: sounds/CREDITS.txt), cut, faded and
levelled for the game. Usage:

    python tools/real_sounds.py <folder with 0237.ogg 0019.ogg 0307.ogg 2371.ogg 1796.ogg>

The recordings, from https://bigsoundbank.com/UPLOAD/ogg/<id>.ogg:
  0237 "Shouts and Applauses of Teens #2", 0019 "Applause: 150 People", 0307 "Triggering camera",
  2371 "Screeching Tires #4", 1796 "Whoosh #4". The purchase uses the game's own coin clinks (coin_1/2.ogg).
Writes OGGs into sounds/ (needs ffmpeg on the path).
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.io import wavfile

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', 'sounds'))


def load(path, rate=1.0):
    """Mono at 44.1 kHz; rate < 1 plays it slower and lower (as tape would)."""
    tmp = tempfile.mktemp(suffix='.wav')
    af = 'asetrate=%d,aresample=%d' % (int(SR * rate), SR) if rate != 1.0 else 'aresample=%d' % SR
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', path, '-ac', '1', '-af', af, tmp], check=True)
    sr, x = wavfile.read(tmp)
    os.remove(tmp)
    return x.astype(np.float64) / 32768.0


def cut(x, a, b):
    return x[int(a * SR):int(b * SR)].copy()


def fade(x, fin, fout):
    n = len(x)
    e = np.ones(n)
    i = int(fin * SR)
    o = int(fout * SR)
    if i:
        e[:i] = np.linspace(0, 1, i) ** 1.5
    if o:
        e[-o:] *= np.linspace(1, 0, o) ** 1.5
    return x * e


def level(x, peak=0.9):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def save(name, x):
    tmp = tempfile.mktemp(suffix='.wav')
    wavfile.write(tmp, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '5',
                    os.path.join(OUT, name)], check=True)
    os.remove(tmp)
    print('wrote', name, '%.2f s' % (len(x) / SR))


def main(src):
    p = lambda i: os.path.join(src, i + '.ogg')
    # the crowd: teens shouting "yeah", a bigger applause under them
    teens = fade(cut(load(p('0237')), 0.0, 3.4), 0.02, 0.9)
    clap = fade(cut(load(p('0019')), 0.5, 3.9), 0.15, 1.0)
    save('cheer.ogg', level(teens + clap * 0.45, 0.85))
    # a camera in the crowd
    save('shutter.ogg', level(fade(load(p('0307')), 0.0, 0.05), 0.8))
    # tyres: the car braking in (a second of the steady squeal)
    tyres = load(p('2371'))
    save('screech.ogg', level(fade(cut(tyres, 4.4, 5.5), 0.06, 0.45), 0.8))
    # whooshes: a car changing (as it is), and into / out of the close look (slower, lower, longer)
    save('swoosh.ogg', level(fade(cut(load(p('1796')), 0.08, 0.75), 0.01, 0.2), 0.85))
    save('studio_in.ogg', level(fade(cut(load(p('1796'), 0.55), 0.1, 1.3), 0.05, 0.45), 0.75))
    save('studio_out.ogg', level(fade(cut(load(p('1796'), 0.7), 0.1, 1.05), 0.03, 0.35), 0.7))
    # bought: a shower of the game's own coin clinks
    rng = np.random.default_rng(3)
    coins = [load(os.path.join(OUT, 'coin_1.ogg')), load(os.path.join(OUT, 'coin_2.ogg'))]
    out = np.zeros(int(1.2 * SR))
    for k in range(9):
        c = coins[k % 2] * rng.uniform(0.45, 1.0) * (1.0 - k / 12.0)
        at = int((0.0 if k == 0 else rng.uniform(0.04, 0.75)) * SR)
        m = min(len(c), len(out) - at)
        out[at:at + m] += c[:m]
    save('cash.ogg', level(fade(out, 0.0, 0.3), 0.8))


if __name__ == '__main__':
    main(sys.argv[1])
