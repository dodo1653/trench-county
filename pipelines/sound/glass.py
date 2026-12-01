# Glass sounds, take 3 (2026-10-19). Take 2 still sounded goofy with an "uncanny echo" after the break: a fake slap
# reflection, shards bouncing in an even rhythm and long pure pings. Take 3 is dry (a tight room only), the shards
# land once each at random over a shorter fall, and the fracture is mostly crunchy noise with the ringing underneath.
# (take 2:) the glass breaking sounded goofy; make it realistic and violent.
# Modelled on how glass actually breaks rather than filtered noise pings:
#   impact   a hard, sharp crack (broadband click) with the pane's body: a low thump as it flexes and a mid crunch
#   fracture a dense burst of hundreds of fracture grains in the first ~0.3 s; each grain is a shard ringing at its own
#            inharmonic plate modes (1, 1.47, 2.75, 3.17, 4.6, 5.9 x f0) with a tiny click, plus a granular crackle
#   fall     shards raining down and hitting the ground: rings with longer decays, some bouncing two or three times,
#            thinning out over ~2 s
#   room     a short outdoor reflection / tail so it sits in the street
# Sheet "glass" (mono wav + regions): shatter_big (car glass, shop windows, crashes), shatter_small (single panes),
# bullet_glass (a round through glass: crack + spider-web crackle + crumbs).
# usage: thumbenv python -I glass.py      -> out/glass.wav, out/glass.json, out/listen_glass_*.mp3
import os, json, subprocess, shutil
import numpy as np
from scipy import signal

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
os.makedirs(OUT, exist_ok=True)
MODES = np.array([1.0, 1.47, 2.75, 3.17, 4.6, 5.9])


def hp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, "high", fs=SR, output="sos"), x)
def lp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, "low", fs=SR, output="sos"), x)
def bp(x, lo, hi, o=2): return signal.sosfilt(signal.butter(o, [lo, hi], "band", fs=SR, output="sos"), x)


def grain(rng, f0, decay, n_modes=4, click=0.35):
    """one shard ringing: a few inharmonic plate modes, higher ones dying faster, and a tiny contact click"""
    L = int(SR * min(0.35, decay * 6 + 0.01))
    t = np.arange(L) / SR
    y = np.zeros(L)
    picks = rng.choice(len(MODES), size=n_modes, replace=False)
    for k in picks:
        f = f0 * MODES[k] * rng.uniform(0.97, 1.03)
        if f > SR * 0.45:
            continue
        a = rng.uniform(0.3, 1.0) / (1 + 0.35 * k)
        y += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (decay / (1 + 0.25 * k)))
    y *= np.minimum(1, t / 0.0003)
    c = int(SR * 0.0015)
    y[:c] += click * rng.standard_normal(c) * np.exp(-np.arange(c) / (SR * 0.0003))
    return y


def place(dst, src, at, gain=1.0):
    i = int(at * SR)
    if i >= len(dst):
        return
    n = min(len(src), len(dst) - i)
    dst[i:i + n] += src[:n] * gain


def room(x, seconds=0.7, wet=0.16, damp=5200, seed=3):
    rng = np.random.default_rng(seed)
    L = int(SR * seconds)
    ir = rng.standard_normal(L) * np.exp(-np.arange(L) / (SR * seconds / 6.5))
    ir = lp(ir, damp)
    ir[: int(SR * 0.012)] = 0                                # a moment before the first reflections
    ir /= np.sqrt((ir ** 2).sum())
    w = signal.fftconvolve(x, ir)[: len(x)]
    return x + w * wet


def impact(rng, length, violence=1.0):
    x = np.zeros(int(SR * length))
    # the crack: a very short broadband snap
    n = int(SR * 0.006)
    snap = rng.standard_normal(n) * np.exp(-np.arange(n) / (SR * 0.0011))
    place(x, hp(snap, 1200), 0, 1.4 * violence)
    # the pane's body: a low thump as it gives, and a mid crunch
    t = np.arange(int(SR * 0.18)) / SR
    thump = np.sin(2 * np.pi * (150 - 260 * t) * t) * np.exp(-t / 0.03)
    place(x, thump, 0.0005, 0.9 * violence)
    crunch = bp(rng.standard_normal(int(SR * 0.3)), 450, 3800) * np.exp(-np.arange(int(SR * 0.3)) / (SR * 0.06))
    place(x, crunch, 0.001, 1.5 * violence)
    return x


def fracture(rng, x, n, span, fmin, fmax, gain, t0=0.0):
    """the burst: grain density falls off fast after the impact; each grain is mostly a gritty noise tick with a short
    ring under it (pure rings alone sound like chimes)"""
    for _ in range(n):
        at = t0 + rng.exponential(span)
        f0 = np.exp(rng.uniform(np.log(fmin), np.log(fmax)))
        decay = rng.uniform(0.004, 0.018)
        g = gain * rng.lognormal(0, 0.5) * np.exp(-(at - t0) / (span * 3))
        place(x, grain(rng, f0, decay, rng.integers(3, 6)), at, g * 0.55)
        m = int(SR * rng.uniform(0.004, 0.012))
        tick = bp(rng.standard_normal(m), f0 * 0.5, min(f0 * 2.2, 16000)) * np.exp(-np.arange(m) / (SR * 0.002))
        place(x, tick, at, g * 1.6)
    # granular crackle under it: noise chopped by a fast random envelope
    L = int(SR * (span * 5))
    env = np.zeros(L)
    for _ in range(int(n * 1.5)):
        i = int(min(L - 1, rng.exponential(span) * SR))
        env[i] += rng.uniform(0.3, 1.0)
    env = signal.lfilter([1.0], [1.0, -np.exp(-1 / (SR * 0.0025))], env)
    crackle = hp(rng.standard_normal(L), 2500) * env * np.exp(-np.arange(L) / (SR * span * 2))
    place(x, crackle, t0, gain * 0.5)


def fall(rng, x, n, start, end, fmin, fmax, gain):
    """shards landing: rings that last longer, some bouncing, thinning out"""
    for _ in range(n):
        at = start + (end - start) * rng.random() ** 1.6
        f0 = np.exp(rng.uniform(np.log(fmin), np.log(fmax)))
        g = gain * rng.lognormal(0, 0.45) * (1 - 0.7 * (at - start) / (end - start))
        decay = rng.uniform(0.02, 0.09)
        place(x, grain(rng, f0, decay * 0.5, rng.integers(2, 4), click=1.2), at, g)      # one landing, short and gritty
        n = int(SR * 0.01)
        place(x, hp(rng.standard_normal(n), 2500) * np.exp(-np.arange(n) / (SR * 0.0015)), at, g * 1.4)


def finish(x, drive=1.0, peak=0.95):
    if drive > 1:
        x = np.tanh(x / np.abs(x).max() * drive) / np.tanh(drive)
    x = hp(x, 70)
    f = int(SR * 0.08)
    x[-f:] *= np.linspace(1, 0, f) ** 2
    return x / np.abs(x).max() * peak


def shatter_big(seed=11):
    rng = np.random.default_rng(seed)
    x = impact(rng, 1.6, 1.0)
    fracture(rng, x, 380, 0.05, 900, 9000, 0.16, 0.002)
    fracture(rng, x, 110, 0.1, 2000, 10000, 0.08, 0.04)         # the pane keeps letting go
    fall(rng, x, 45, 0.2, 1.3, 1800, 8000, 0.06)
    return finish(room(x, 0.3, 0.08), drive=2.0)


def shatter_small(seed=21):
    rng = np.random.default_rng(seed)
    x = impact(rng, 1.2, 0.8)
    fracture(rng, x, 220, 0.04, 1200, 9500, 0.15, 0.002)
    fall(rng, x, 28, 0.15, 1.0, 2200, 9000, 0.055)
    return finish(room(x, 0.25, 0.07), drive=1.7)


def bullet_glass(seed=31):
    """a round through glass: a hard crack, a short spider-web crackle as it crazes, a few crumbs"""
    rng = np.random.default_rng(seed)
    x = np.zeros(int(SR * 0.75))
    n = int(SR * 0.004)
    snap = rng.standard_normal(n) * np.exp(-np.arange(n) / (SR * 0.0008))
    place(x, hp(snap, 1800), 0, 1.5)
    t = np.arange(int(SR * 0.06)) / SR
    place(x, np.sin(2 * np.pi * 420 * t) * np.exp(-t / 0.008), 0, 0.5)
    fracture(rng, x, 70, 0.018, 2500, 9500, 0.12, 0.001)        # crazing
    fall(rng, x, 6, 0.05, 0.45, 3000, 10000, 0.04)
    return finish(room(x, 0.2, 0.06), drive=1.6, peak=0.9)


items = [("shatter_big", shatter_big()), ("shatter_small", shatter_small()), ("bullet_glass", bullet_glass())]
gap = 0.25
total = sum(len(d) for _, d in items) / SR + gap * len(items) + 0.1
sheet = np.zeros(int(SR * total))
regions, t = {}, 0.05
for name, d in items:
    place(sheet, d, t)
    regions[name] = {"start": round(t, 4), "stop": round(t + len(d) / SR, 4)}
    t += len(d) / SR + gap
from scipy.io import wavfile
wavfile.write(os.path.join(OUT, "glass.wav"), SR, (np.clip(sheet, -1, 1) * 32767).astype(np.int16))
json.dump({"regions": regions}, open(os.path.join(OUT, "glass.json"), "w"))
ff = shutil.which("ffmpeg")
if ff:
    for name, d in items:
        p = os.path.join(OUT, f"_g_{name}.wav")
        wavfile.write(p, SR, (np.clip(d, -1, 1) * 32767).astype(np.int16))
        subprocess.run([ff, "-y", "-loglevel", "error", "-i", p, "-q:a", "2", os.path.join(OUT, f"listen_glass_{name}.mp3")])
        os.remove(p)
print(json.dumps(regions))
