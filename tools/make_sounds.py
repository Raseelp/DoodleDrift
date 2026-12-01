"""The garage's sounds, synthesised (original, no licence needed): python tools/make_sounds.py
Writes 22050 Hz mono 16-bit WAVs into sounds/. Each is built from noise and tones, shaped by filters and envelopes.
"""
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io import wavfile
import os

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', 'sounds')
rng = np.random.default_rng(7)


def t_of(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype='band', fs=SR, output='sos'), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, btype='low', fs=SR, output='sos'), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, btype='high', fs=SR, output='sos'), x)


def sweep_bp(x, f0, f1, width=0.6, steps=64):
    """noise through a band-pass whose centre moves from f0 to f1 (log), block by block, crossfaded"""
    n = len(x)
    out = np.zeros(n)
    edges = np.linspace(0, n, steps + 1).astype(int)
    for i in range(steps):
        a, b = edges[i], edges[i + 1]
        u = (a + b) / 2 / n
        fc = f0 * (f1 / f0) ** u
        seg = bp(x[max(0, a - 256):b], fc * (1 - width / 2), min(fc * (1 + width / 2), SR / 2 - 100))
        out[a:b] = seg[-(b - a):]
    return out


def env(n, attack, release, shape=1.0):
    e = np.ones(n)
    a = int(SR * attack)
    r = int(SR * release)
    if a > 0:
        e[:a] = np.linspace(0, 1, a) ** shape
    if r > 0:
        e[-r:] *= np.linspace(1, 0, r) ** shape
    return e


def norm(x, peak=0.85):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def save(name, x, peak=0.85):
    x = norm(x, peak)
    wavfile.write(os.path.join(OUT, name), SR, (x * 32767).astype(np.int16))
    print('wrote', name, '%.2f s' % (len(x) / SR))


# into the studio: air rising (the camera sweeping down to the car), then a soft low thump as the lamp takes
def studio_in():
    sec = 1.5
    w = sweep_bp(noise(sec), 250, 2400, 0.9)
    w *= env(len(w), 0.9, 0.5, 1.6)
    t = t_of(0.6)
    thump = np.sin(2 * np.pi * (70 * t - 40 * t * t)) * np.exp(-t * 9) * 1.2
    thump += lp(noise(0.6), 300) * np.exp(-t * 14) * 0.5
    out = np.zeros(int(SR * 1.8))
    out[:len(w)] += w * 0.8
    at = int(SR * 1.05)
    out[at:at + len(thump)] += thump
    save('studio_in.wav', out, 0.8)


# out of it: the air falling away
def studio_out():
    sec = 1.2
    w = sweep_bp(noise(sec), 2000, 220, 0.9)
    w *= env(len(w), 0.12, 0.8, 1.4)
    save('studio_out.wav', w, 0.7)


# a car changing: a quick pass-by whoosh, its pitch dropping as it goes (a touch of Doppler)
def swoosh():
    sec = 0.55
    x = noise(sec)
    w = sweep_bp(x, 3200, 500, 1.0)
    e = np.exp(-((t_of(sec) - 0.17) / 0.11) ** 2)
    save('swoosh.wav', w * e, 0.8)


# tyres locking as a car brakes in: a squeal with a little wobble, fading as it stops
def screech():
    sec = 0.7
    t = t_of(sec)
    f = 2100 - 500 * t / sec + 60 * np.sin(2 * np.pi * 23 * t)
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.4 * np.sin(2 * np.pi * np.cumsum(f * 1.98) / SR)
    rough = bp(noise(sec), 1500, 4000) * 0.7
    x = (tone * 0.6 + rough) * env(len(t), 0.03, 0.35, 1.2) * (1 - 0.5 * t / sec)
    save('screech.wav', x, 0.6)


# a short tyre chirp: a car pulling away hard
def chirp():
    sec = 0.28
    t = t_of(sec)
    f = 1900 + 300 * t / sec
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR)
    x = (tone * 0.5 + bp(noise(sec), 1200, 3800) * 0.8) * env(len(t), 0.01, 0.18, 1.0)
    save('chirp.wav', x, 0.6)


# held to buy: a tone rising with the hatching (pencil scratch underneath), 1.1 s to full
def riser():
    sec = 1.25
    t = t_of(sec)
    u = np.clip(t / 1.1, 0, 1)
    f = 180 * (4.5 ** u)  # 180 Hz up to about 800
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph + 0.4)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * (6 + 10 * u) * t)  # quickening as it fills
    scratch = bp(noise(sec), 2500, 6000) * (0.25 + 0.35 * u) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 9 * t)))
    x = (tone * trem * (0.35 + 0.65 * u) + scratch) * env(len(t), 0.05, 0.08, 1.0)
    save('riser.wav', x, 0.55)


# bought: a till's bright ring and a shower of coin sparkle
def cash():
    sec = 1.4
    t = t_of(sec)
    out = np.zeros(len(t))
    for f0, at, amp in [(1568, 0.0, 1.0), (2093, 0.09, 0.9), (2637, 0.18, 0.7)]:
        a = int(at * SR)
        tt = t[: len(t) - a]
        bell = (np.sin(2 * np.pi * f0 * tt) + 0.4 * np.sin(2 * np.pi * f0 * 2.76 * tt) + 0.2 * np.sin(2 * np.pi * f0 * 5.4 * tt)) * np.exp(-tt * 5.5)
        out[a:] += bell * amp
    for i in range(14):  # coins
        a = int(rng.uniform(0.05, 0.9) * SR)
        n = int(0.09 * SR)
        f = rng.uniform(3800, 6500)
        tt = np.arange(n) / SR
        c = np.sin(2 * np.pi * f * tt) * np.exp(-tt * 55) * rng.uniform(0.15, 0.35)
        out[a:a + n] += c[: len(out) - a]
    save('cash.wav', out, 0.6)


# the crowd at the meet: a short burst of claps and a few whoops
def cheer():
    sec = 2.0
    t = t_of(sec)
    out = np.zeros(len(t))
    shape = np.clip(t / 0.15, 0, 1) * np.exp(-np.maximum(t - 0.5, 0) * 2.2)
    for i in range(240):  # claps: short bright noise bursts, many hands
        at = rng.uniform(0, sec * 0.9)
        a = int(at * SR)
        n = int(0.025 * SR)
        clap = bp(rng.standard_normal(n), rng.uniform(900, 1400), rng.uniform(2600, 4200)) * np.exp(-np.arange(n) / SR * 160)
        k = min(n, len(out) - a)
        out[a:a + k] += clap[:k] * rng.uniform(0.3, 1.0) * shape[a]
    for i in range(4):  # whoops: voices sliding up
        a = int(rng.uniform(0.1, 0.7) * SR)
        n = int(rng.uniform(0.35, 0.55) * SR)
        tt = np.arange(n) / SR
        f = rng.uniform(380, 520) * (1 + 0.9 * (tt / tt[-1]) ** 1.5)
        ph = 2 * np.pi * np.cumsum(f) / SR
        v = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * np.sin(np.pi * tt / tt[-1]) ** 1.5
        v = bp(v + 0.2 * rng.standard_normal(n), 300, 3000)
        k = min(n, len(out) - a)
        out[a:a + k] += v[:k] * 0.18
    out = hp(out, 200)
    save('cheer.wav', out, 0.6)


# a phone camera in the crowd: the shutter's click-clack
def shutter():
    out = np.zeros(int(0.14 * SR))
    for at, f, amp in [(0.0, 3500, 1.0), (0.055, 2600, 0.7)]:
        a = int(at * SR)
        n = int(0.03 * SR)
        k = bp(rng.standard_normal(n), f * 0.6, min(f * 1.6, 9000)) * np.exp(-np.arange(n) / SR * 220)
        out[a:a + n] += k * amp
    save('shutter.wav', out, 0.5)


if __name__ == '__main__':
    # (the others are real recordings now: tools/real_sounds.py; this one has no real counterpart)
    riser()
