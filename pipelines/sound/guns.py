# Gun sounds, take 2 (2026-10-19, user: remake the AK and the other guns to sound like the real thing, real reloads and
# equips instead of the goofy ones). Built from the physics of a shot rather than filtered noise:
#   blast    a Friedlander pressure pulse (instant rise, fast decay, a negative phase) plus the broadband roar of the
#            gas, shaped per calibre: long, low and chunky for 7.62 (AKM, M60), short and cracking for 5.56 / 9 mm
#   body     the low "weight" of the expanding gas (a falling 60-150 Hz thump)
#   action   the bolt / slide cycling a few ms later: modal metal (damped inharmonic partials) plus a contact click;
#            the AKM's heavy carrier clank, the M4's buffer-spring ping, the M60's belt links
#   tail     a diffuse, rolling outdoor decay (dense noise reverberation, low-passed), never discrete echoes
#   drive    a little clipping, as a real recording at that level
# Reloads and equips are sequences of real handling events (mag release, mag out, insert and seat, charging handle /
# slide, sling and cloth, holster leather). Sheet "guns2" with the same region names the game already uses; bandage /
# medkit are carried over from the old sheet (out/guns.wav).
# usage: thumbenv python -I guns.py   -> out/guns2.wav, out/guns2.json, out/listen_gun_*.mp3
import os, json, subprocess, shutil
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")


def hp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, "high", fs=SR, output="sos"), x)
def lp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, "low", fs=SR, output="sos"), x)
def bp(x, lo, hi, o=2): return signal.sosfilt(signal.butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def T(sec): return np.arange(int(SR * sec)) / SR


def place(dst, src, at, gain=1.0):
    i = int(at * SR)
    if i >= len(dst) or i < 0: return
    n = min(len(src), len(dst) - i)
    dst[i:i + n] += src[:n] * gain


def friedlander(Tp, length=0.03, neg=0.35):
    """a blast wave: instant rise, decays through zero into a shallow negative phase"""
    t = T(length)
    p = (1 - t / Tp) * np.exp(-1.8 * t / Tp)
    p[t > Tp] *= neg + (1 - neg) * np.exp(-(t[t > Tp] - Tp) / (Tp * 3))
    return p


def metal(rng, f0, decay, n=6, spread=5.0, click=0.6, length=None):
    """a struck steel part: damped inharmonic partials (higher ones die faster) and a contact click"""
    L = length or min(0.6, decay * 6)
    t = T(L)
    y = np.zeros_like(t)
    ratios = np.sort(np.concatenate([[1.0], rng.uniform(1.4, spread, n - 1)]))
    for k, r in enumerate(ratios):
        f = f0 * r
        if f > SR * 0.45: continue
        y += rng.uniform(0.4, 1.0) / (1 + 0.5 * k) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (decay / (1 + 0.3 * k)))
    c = int(SR * 0.002)
    y[:c] += click * hp(rng.standard_normal(c), 2000) * np.exp(-np.arange(c) / (SR * 0.0004))
    return y * np.minimum(1, t / 0.0002)


def slide(rng, dur, lo, hi, rough=0.6, shape="flat"):
    """metal or polymer sliding: band noise with stick-slip roughness"""
    t = T(dur)
    n = bp(rng.standard_normal(len(t)), lo, hi)
    stick = np.abs(lp(rng.standard_normal(len(t)), 90))
    stick /= stick.max() + 1e-9
    env = np.minimum(1, t / 0.008) * np.minimum(1, (dur - t) / 0.01)
    if shape == "rise": env *= 0.4 + 0.6 * t / dur
    return n * env * ((1 - rough) + rough * stick)


def cloth(rng, dur, level=1.0):
    t = T(dur)
    n = bp(rng.standard_normal(len(t)), 250, 4500)
    mod = np.abs(lp(rng.standard_normal(len(t)), 14)); mod /= mod.max() + 1e-9
    return n * mod * np.sin(np.pi * t / dur) ** 0.6 * level


def thump(f0, decay, length=0.25, sweep=1.4):
    t = T(length)
    ph = 2 * np.pi * np.cumsum(f0 * (1 + (sweep - 1) * np.exp(-t / (decay * 0.5)))) / SR
    return np.sin(ph) * np.exp(-t / decay) * np.minimum(1, t / 0.0008)


def diffuse(x, seconds, cutoff, wet, rng, start=0.012):
    """a dense, smooth reverberant tail (no discrete repeats): exponentially decaying noise, darkening as it goes"""
    L = int(SR * seconds)
    t = np.arange(L) / SR
    ir = rng.standard_normal(L) * np.exp(-t / (seconds / 6.9))
    lo = lp(ir, cutoff); hi_ = lp(ir, cutoff * 0.35)
    mixk = np.clip(t / seconds * 2.5, 0, 1)
    ir = lo * (1 - mixk) + hi_ * mixk                       # the tail loses its top end as it dies
    ir[: int(SR * start)] *= np.linspace(0, 1, int(SR * start)) ** 2
    ir /= np.sqrt((ir ** 2).sum()) + 1e-9
    return x + signal.fftconvolve(x, ir)[: len(x)] * wet


def finish(x, peak, drive=1.0, hp_f=35):
    x = hp(x, hp_f)
    if drive > 1:
        x = np.tanh(x / (np.abs(x).max() + 1e-9) * drive) / np.tanh(drive)
    f = int(SR * 0.05)
    x[-f:] *= np.linspace(1, 0, f) ** 2
    return x / (np.abs(x).max() + 1e-9) * peak


# ---------------------------------------------------------------- shots
def shot(seed, length, Tp, roar_tau, roar_lo, roar_hi, body_f, body_tau, body_gain, crack, mech, tail_s, tail_cut, tail_wet,
         drive, peak):
    rng = np.random.default_rng(seed)
    x = np.zeros(int(SR * length))
    place(x, friedlander(Tp / 1000.0), 0, 1.0)                              # the pressure wave
    t = T(0.25)
    roar = bp(rng.standard_normal(len(t)), roar_lo, roar_hi) * np.exp(-t / (roar_tau / 1000.0)) * np.minimum(1, t / 0.0003)
    place(x, roar, 0, 1.6)                                                  # the gas roar
    if crack:
        c = int(SR * 0.0012)
        place(x, hp(rng.standard_normal(c) * np.exp(-np.arange(c) / (SR * 0.00025)), 4500), 0, crack)   # supersonic snap
    place(x, thump(body_f, body_tau / 1000.0, 0.35), 0.0003, body_gain)      # the weight
    for at, part, g in mech(rng):                                           # the action
        place(x, part, at, g)
    # clip the dry shot only (a hot recording of the blast), then lay the rolling tail under it: clipping after the
    # tail squashed it up to nearly the level of the shot (a long boom instead of a bang)
    x = hp(x, 35)
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * drive) / np.tanh(drive)
    tail = diffuse(x, tail_s, tail_cut, 1.0, rng) - x
    tail = hp(tail, 90)
    x = x + tail * tail_wet
    return finish(x, peak, 1.0)


def mech_ak(rng):
    return [(0.022, metal(rng, 1350, 0.03, 7, 4.5, 0.9), 0.32),             # the carrier slamming back
            (0.058, metal(rng, 980, 0.045, 6, 3.8, 1.0), 0.38),             # ...and home: the AK's heavy clank
            (0.06, thump(260, 0.012, 0.05, 1.2), 0.18)]


def mech_m4(rng):
    t = T(0.18)
    ping = (np.sin(2 * np.pi * 780 * t) + 0.5 * np.sin(2 * np.pi * 1990 * t)) * np.exp(-t / 0.05) * np.minimum(1, t / 0.004)
    return [(0.018, metal(rng, 2100, 0.018, 6, 4.0, 0.8), 0.22),
            (0.045, metal(rng, 1700, 0.025, 6, 4.0, 0.7), 0.22),
            (0.03, ping, 0.05)]                                             # the buffer spring


def mech_mp5(rng):
    return [(0.016, metal(rng, 1900, 0.02, 6, 4.0, 0.9), 0.3), (0.04, metal(rng, 1450, 0.028, 5, 3.5, 0.8), 0.28)]


def mech_glock(rng):
    return [(0.012, metal(rng, 2600, 0.014, 6, 4.0, 1.0), 0.28), (0.032, metal(rng, 2200, 0.02, 5, 3.6, 0.9), 0.3)]


def mech_m60(rng):
    out = [(0.03, metal(rng, 900, 0.05, 7, 4.2, 1.0), 0.36), (0.07, thump(200, 0.015, 0.06, 1.2), 0.2)]
    for k in range(4):                                                      # belt links shaking
        out.append((0.045 + k * 0.022 + rng.uniform(0, 0.01), metal(rng, rng.uniform(2600, 3800), 0.012, 4, 3.0, 0.6), 0.1))
    return out


# ---------------------------------------------------------------- handling
def handling_room(x, rng):
    return diffuse(x, 0.25, 6000, 0.08, rng, start=0.004)


def reload_rifle():
    rng = np.random.default_rng(301)
    x = np.zeros(int(SR * 1.9))
    place(x, metal(rng, 3200, 0.008, 4, 3.0, 0.9), 0.05, 0.5)              # mag release
    place(x, slide(rng, 0.12, 900, 5000, 0.7), 0.1, 0.35)                   # mag out of the well
    place(x, metal(rng, 1500, 0.02, 5, 3.0, 0.4), 0.2, 0.18)                # its lips knock the well
    place(x, cloth(rng, 0.35, 0.18), 0.32)                                  # into the pouch, a fresh one out
    place(x, slide(rng, 0.09, 700, 4200, 0.6, "rise"), 0.8, 0.35)           # the new mag going in
    place(x, metal(rng, 1100, 0.03, 6, 3.5, 1.0), 0.89, 0.6)                # ...seated: clack
    place(x, thump(170, 0.02, 0.08, 1.2), 0.89, 0.35)
    place(x, metal(rng, 2900, 0.006, 3, 2.5, 0.8), 0.905, 0.3)              # the catch snapping over
    place(x, slide(rng, 0.11, 1200, 6500, 0.75, "rise"), 1.28, 0.42)        # charging handle back
    place(x, metal(rng, 1900, 0.012, 4, 3.0, 0.7), 1.39, 0.3)
    place(x, slide(rng, 0.035, 1500, 7000, 0.6), 1.5, 0.35)                 # let go: the carrier runs home
    place(x, metal(rng, 1000, 0.05, 7, 4.2, 1.0), 1.535, 0.9)               # slam
    place(x, thump(140, 0.025, 0.1, 1.2), 1.535, 0.4)
    return finish(handling_room(x, rng), 0.85, 1.3, 60)


def reload_pistol():
    rng = np.random.default_rng(311)
    x = np.zeros(int(SR * 1.5))
    place(x, metal(rng, 3600, 0.006, 4, 3.0, 0.9), 0.04, 0.45)              # mag release button
    place(x, slide(rng, 0.08, 1000, 6000, 0.6), 0.08, 0.3)                  # mag drops out
    place(x, cloth(rng, 0.25, 0.14), 0.25)
    place(x, slide(rng, 0.07, 900, 5000, 0.6, "rise"), 0.62, 0.3)           # new mag in
    place(x, metal(rng, 1700, 0.02, 5, 3.4, 1.0), 0.69, 0.55)               # seated
    place(x, thump(220, 0.015, 0.06, 1.2), 0.69, 0.25)
    place(x, slide(rng, 0.09, 1500, 7500, 0.7, "rise"), 1.0, 0.4)           # slide racked back
    place(x, metal(rng, 2200, 0.01, 4, 3.0, 0.7), 1.09, 0.3)
    place(x, metal(rng, 1500, 0.035, 6, 4.0, 1.0), 1.16, 0.85)              # and slammed home
    return finish(handling_room(x, rng), 0.85, 1.3, 60)


def dry():
    rng = np.random.default_rng(321)
    x = np.zeros(int(SR * 0.4))
    place(x, metal(rng, 2800, 0.01, 5, 3.5, 1.0), 0.01, 1.0)                # the striker / hammer falls on nothing
    place(x, metal(rng, 4200, 0.004, 3, 2.0, 0.6), 0.03, 0.3)
    return finish(handling_room(x, rng), 0.7, 1.2, 80)


def equip_rifle():
    rng = np.random.default_rng(331)
    x = np.zeros(int(SR * 1.2))
    place(x, cloth(rng, 0.4, 0.5), 0.0)                                     # off the shoulder
    for k in range(3):                                                      # the sling swivel jingling
        place(x, metal(rng, rng.uniform(2400, 3600), 0.02, 4, 2.6, 0.5), 0.12 + k * 0.07 + rng.uniform(0, 0.02), 0.18)
    place(x, thump(150, 0.03, 0.12, 1.2), 0.42, 0.35)                       # into the hands
    place(x, slide(rng, 0.05, 400, 2500, 0.5), 0.42, 0.2)
    place(x, metal(rng, 1300, 0.03, 6, 3.5, 0.8), 0.47, 0.35)               # the receiver knocks as it settles
    place(x, metal(rng, 3100, 0.006, 3, 2.5, 0.7), 0.7, 0.2)                # thumb on the selector
    return finish(handling_room(x, rng), 0.75, 1.2, 60)


def equip_pistol():
    rng = np.random.default_rng(341)
    x = np.zeros(int(SR * 1.0))
    place(x, slide(rng, 0.16, 300, 2600, 0.8, "rise"), 0.02, 0.35)          # out of the leather holster
    place(x, cloth(rng, 0.2, 0.2), 0.0)
    place(x, thump(200, 0.02, 0.08, 1.2), 0.2, 0.3)                         # gripped
    place(x, metal(rng, 2400, 0.012, 5, 3.2, 0.7), 0.24, 0.28)
    return finish(handling_room(x, rng), 0.7, 1.2, 60)


def equip_item():
    rng = np.random.default_rng(351)
    x = np.zeros(int(SR * 0.6))
    place(x, cloth(rng, 0.35, 0.6), 0.0)
    place(x, thump(260, 0.015, 0.05, 1.1), 0.3, 0.15)
    return finish(handling_room(x, rng), 0.55, 1.1, 80)


items = [
    ("glock17", shot(11, 1.3, 0.45, 4.0, 400, 9500, 140, 30, 0.55, 0.0, mech_glock, 0.8, 2600, 0.22, 2.2, 0.95)),
    ("mp5", shot(12, 1.1, 0.5, 5.0, 350, 8000, 125, 35, 0.6, 0.0, mech_mp5, 0.7, 2400, 0.2, 2.0, 0.92)),
    ("akm", shot(13, 2.0, 0.95, 8.0, 250, 6500, 90, 45, 0.85, 0.25, mech_ak, 1.5, 1700, 0.28, 2.8, 0.98)),
    ("m4a1", shot(14, 1.8, 0.7, 5.5, 300, 9500, 105, 38, 0.7, 0.45, mech_m4, 1.3, 2100, 0.26, 2.6, 0.97)),
    ("m60", shot(15, 2.4, 1.15, 9.5, 200, 5500, 75, 60, 0.95, 0.3, mech_m60, 1.9, 1400, 0.32, 3.0, 0.99)),
    ("reload_rifle", reload_rifle()),
    ("reload_pistol", reload_pistol()),
    ("dry", dry()),
    ("equip", equip_rifle()),
]
# bandage / medkit: the old ones, cut from the old sheet
old = json.load(open(os.path.join(OUT, "sprites.json")))["guns"]["regions"]
sr0, oldwav = wavfile.read(os.path.join(OUT, "guns.wav"))
oldwav = oldwav.astype(float) / 32768
for name in ("bandage", "medkit"):
    r = old[name]
    items.append((name, oldwav[int(r["start"] * SR):int(r["stop"] * SR)].copy()))
items += [("equip_rifle", equip_rifle()), ("equip_pistol", equip_pistol()), ("equip_item", equip_item())]

gap = 0.25
total = sum(len(d) for _, d in items) / SR + gap * len(items) + 0.1
sheet = np.zeros(int(SR * total))
regions, t = {}, 0.05
for name, d in items:
    place(sheet, d, t)
    regions[name] = {"start": round(t, 4), "stop": round(t + len(d) / SR, 4)}
    t += len(d) / SR + gap
wavfile.write(os.path.join(OUT, "guns2.wav"), SR, (np.clip(sheet, -1, 1) * 32767).astype(np.int16))
json.dump({"regions": regions}, open(os.path.join(OUT, "guns2.json"), "w"))
ff = shutil.which("ffmpeg")
if ff:
    for name, d in items:
        p = os.path.join(OUT, f"_tmp_{name}.wav")
        wavfile.write(p, SR, (np.clip(d, -1, 1) * 32767).astype(np.int16))
        subprocess.run([ff, "-y", "-loglevel", "error", "-i", p, "-q:a", "2", os.path.join(OUT, f"listen_gun_{name}.mp3")])
        os.remove(p)
print(json.dumps(regions))
