# Real recorded weapon / impact / glass sounds (2026-10-19, user: the synthesized guns, reloads, impacts and glass
# sounded bad and nothing like the guns; use real recordings, royalty-free; make the guns LOUD). Every source is CC0
# (see rbxfun-assets/CREDITS.md):
#   gunshots   The Free Firearm Sound Library (CC0, opengameart.org/content/the-free-firearm-sound-library), close mics:
#              AK-47 C_28P, AR-15 / M4 D_32P, Walther PPQ 9 mm X_39P (Glock), Carl Gustav M45 9 mm SMG G_31P (MP5),
#              Mosin-Nagant 7.62x54R M_21P (M60: same class of full-power 7.62 round)
#   handling   freesound.org CC0: AK-47 unload / reload 674742 and cocking 675008, M16 full reload 725397
#              (serøutōnin--deprivəd), AK47 chambering 142892 (ceremonialchapstick), Glock 19 slide 393734
#              (jackthemurray), 1911 reload 396331 and holster 388819 (nioczkus), hammer click 523087 (magnuswaker),
#              opengameart CC0 equipment clicks III (real bolt-action rifle, LFA)
#   impacts    freesound CC0: shooting gallery metal targets 675951 (craigsmith), glass hit impact 396289 (felix.blume)
#   glass      freesound CC0: break-window 448004 (Kneeling), Glass Break 221528 (unfa)
# Shots are cut at the first round, made mono, compressed and limited hot (loud), with the real tail kept.
# Writes out/guns3.wav + json, out/damage2.wav + json (the old tyre / explosion / fire regions carried over), and
# out/glass4.wav + json; listening copies out/listen_real_*.mp3.
# usage: thumbenv python -I real_sfx.py <firearms "Prepared SFX Library" dir> <foley dir with wav/ subfolder>
import os, sys, json, subprocess, shutil
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
LIB, FOLEY = sys.argv[1], os.path.join(sys.argv[2], "wav")


def load(path):
    sr, x = wavfile.read(path)
    x = x.astype(np.float64)
    x /= 2 ** 31 if np.abs(x).max() > 40000 else 32768.0
    if x.ndim > 1: x = x.mean(axis=1)
    if sr != SR:
        from math import gcd
        g = gcd(SR, sr)
        x = signal.resample_poly(x, SR // g, sr // g)
    return x


def foley(name): return load(os.path.join(FOLEY, name + ".wav"))
def seg(x, a, b): return x[int(a * SR):int(b * SR)].copy()


def fade(x, fin=0.003, fout=0.04):
    x = x.copy(); n1, n2 = int(SR * fin), int(SR * fout)
    if n1: x[:n1] *= np.linspace(0, 1, n1)
    if n2: x[-n2:] *= np.linspace(1, 0, n2) ** 2
    return x


def hp(x, f): return signal.sosfilt(signal.butter(2, f, "high", fs=SR, output="sos"), x)


def compress(x, thresh_db, ratio, attack=0.001, release=0.08):
    """feed-forward compressor on the peak envelope"""
    a, r = np.exp(-1 / (SR * attack)), np.exp(-1 / (SR * release))
    env = np.empty_like(x); e = 0.0
    ax = np.abs(x)
    for i in range(len(x)):
        v = ax[i]
        e = a * e + (1 - a) * v if v > e else r * e + (1 - r) * v
        env[i] = e
    db = 20 * np.log10(env + 1e-9)
    over = np.maximum(db - thresh_db, 0)
    return x * 10 ** (-(over - over / ratio) / 20)


def loud(x, thresh=-20, ratio=4.0, peak=0.98):
    x = x / (np.abs(x).max() + 1e-9)
    x = compress(x, thresh, ratio)
    x = x / (np.abs(x).max() + 1e-9)
    x = np.tanh(x * 1.6) / np.tanh(1.6)              # a soft clip on the very top: louder, still clean
    return x / (np.abs(x).max() + 1e-9) * peak


def first_shot(path, length, pre=0.002):
    x = load(path)
    m = np.abs(x)
    on = int(np.argmax(m > 0.2 * m.max()))
    # stop before the next round if it comes inside the window
    look = m[on + int(SR * 0.25):]
    nxt = np.where(look > 0.35 * m.max())[0]
    end = on + int(SR * length)
    if len(nxt): end = min(end, on + int(SR * 0.25) + nxt[0] - int(SR * 0.03))
    return fade(hp(x[max(0, on - int(SR * pre)):end], 30), 0.0005, min(0.25, (end - on) / SR * 0.3))


def chain(parts, total=None):
    """[(at_seconds, clip, gain)] laid on a timeline"""
    L = total or max(at + len(c) / SR for at, c, _ in parts) + 0.05
    y = np.zeros(int(SR * L))
    for at, c, g in parts:
        i = int(at * SR); n = min(len(c), len(y) - i)
        y[i:i + n] += c[:n] * g
    return y


def norm(x, peak=0.9): return x / (np.abs(x).max() + 1e-9) * peak


P = lambda folder, f: os.path.join(LIB, folder, f)
shots = {
    "akm": loud(first_shot(P("AK-47", "C_28P.wav"), 1.9), -22, 4.5),
    "m4a1": loud(first_shot(P("AR-15", "D_32P.wav"), 1.7), -22, 4.5),
    "glock17": loud(first_shot(P("Walther PPQ", "X_39P.wav"), 1.3), -20, 4.0),
    "mp5": loud(first_shot(P("Carl Gustav M45", "G_31P.wav"), 1.2), -20, 4.0),
    "m60": loud(first_shot(P("Mosin Nagant", "M_21P.wav"), 2.2), -23, 5.0),
}

ak_rl, ak_cock, m16, ak_ch = foley("fs_674742"), foley("fs_675008"), foley("fs_725397"), foley("fs_142892")
glock, m1911, holster, hammer = foley("fs_393734"), foley("fs_396331"), foley("fs_388819"), foley("fs_523087")
clicks = foley("equipment_clicks3")
F = lambda x, a, b, fo=0.04: fade(seg(x, a, b), 0.004, fo)
handling = {
    # AK: the real AK mag out / in, then the AK charging handle (2.4 s reload)
    "reload_akm": chain([(0.0, F(ak_rl, 0.0, 1.45), 1.0), (1.55, F(ak_cock, 0.15, 0.75), 1.0)]),
    # M4: the M16 sequence: mag out, the new mag seated, the bolt released (2.1 s)
    "reload_m4": chain([(0.0, F(m16, 0.15, 0.78), 1.0), (0.7, F(m16, 2.05, 2.75), 1.0), (1.45, F(m16, 3.6, 4.08), 1.0)]),
    # MP5: mag out / in from the M16 and a sharp charging slap (2.0 s)
    "reload_mp5": chain([(0.0, F(m16, 0.15, 0.78), 0.9), (0.65, F(m16, 2.05, 2.75), 0.9), (1.4, F(ak_cock, 4.4, 4.95), 1.0)]),
    # M60: the feed cover thrown open, the belt seated (heavy chambering), the cover slammed, the charge (4.6 s)
    "reload_m60": chain([(0.1, F(clicks, 2.6, 3.2), 1.0), (1.0, F(ak_ch, 8.55, 9.3), 1.0), (2.1, F(clicks, 3.55, 4.05), 1.0),
                         (2.9, F(ak_cock, 0.15, 0.75), 1.0)]),
    # Glock: mag swap, then the slide released home (1.5 s)
    "reload_glock": chain([(0.0, F(m1911, 0.0, 0.9), 1.0), (0.95, F(glock, 3.7, 4.15), 1.0)]),
    "dry": F(hammer, 0.12, 0.55),
    "equip_pistol": F(holster, 0.0, 1.0, 0.08),
    "equip_akm": F(ak_cock, 2.05, 2.75),
    "equip_m4": F(m16, 4.75, 5.35),
    "equip_mp5": F(ak_cock, 4.4, 4.95),
    "equip_m60": F(ak_ch, 8.55, 9.3),
}
handling = {k: norm(v, 0.9) for k, v in handling.items()}

# the old sheet's bandage / medkit / equip_item stay
old = json.load(open(os.path.join(OUT, "sprites.json")))
oldguns = load(os.path.join(OUT, "guns.wav"))
keep = {n: seg(oldguns, old["guns"]["regions"][n]["start"], old["guns"]["regions"][n]["stop"]) for n in ("bandage", "medkit", "equip_item")}

gun_items = list(shots.items()) + [
    ("reload_rifle", handling["reload_akm"]), ("reload_pistol", handling["reload_glock"]),
    ("reload_akm", handling["reload_akm"]), ("reload_m4", handling["reload_m4"]), ("reload_mp5", handling["reload_mp5"]),
    ("reload_m60", handling["reload_m60"]), ("reload_glock", handling["reload_glock"]),
    ("dry", handling["dry"]), ("equip", handling["equip_akm"]), ("equip_rifle", handling["equip_akm"]),
    ("equip_akm", handling["equip_akm"]), ("equip_m4", handling["equip_m4"]), ("equip_mp5", handling["equip_mp5"]),
    ("equip_m60", handling["equip_m60"]), ("equip_pistol", handling["equip_pistol"]),
] + [(n, keep[n]) for n in ("bandage", "medkit", "equip_item")]

# impacts (real rounds on metal targets) and glass
gallery, ghit = foley("fs_675951"), foley("fs_396289")
win_big, win_small = foley("fs_448004"), foley("fs_221528")
impact = {
    "bullet_metal1": norm(F(gallery, 1.6, 2.25, 0.15), 0.95),
    "bullet_metal2": norm(F(gallery, 2.82, 3.45, 0.15), 0.95),
    "bullet_metal3": norm(F(gallery, 5.33, 5.95, 0.15), 0.95),
    "bullet_glass": norm(F(ghit, 0.15, 0.8, 0.15), 0.95),
}
glass = {
    "shatter_big": loud(F(win_big, 0.3, 2.6, 0.4), -18, 3.0, 0.97),
    "shatter_small": loud(F(win_small, 0.3, 1.9, 0.3), -18, 3.0, 0.95),
    "bullet_glass": impact["bullet_glass"],
}
olddmg = load(os.path.join(OUT, "damage.wav"))
dregs = old["damage"]["regions"]
damage_items = [(n, impact[n]) for n in ("bullet_metal1", "bullet_metal2", "bullet_metal3", "bullet_glass")] + \
    [("glass_shatter", glass["shatter_small"])] + \
    [(n, seg(olddmg, dregs[n]["start"], dregs[n]["stop"])) for n in ("tyre_pop", "rim_scrape", "explosion", "fire_loop")]


def sheet(name, items, loops=()):
    gap = 0.25
    total = sum(len(d) for _, d in items) / SR + gap * len(items) + 0.1
    y = np.zeros(int(SR * total))
    regions, t = {}, 0.05
    for n, d in items:
        i = int(t * SR); y[i:i + len(d)] += d
        regions[n] = {"start": round(t, 4), "stop": round(t + len(d) / SR, 4)}
        if n in loops: regions[n]["loop"] = True
        t += len(d) / SR + gap
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (np.clip(y, -1, 1) * 32767).astype(np.int16))
    json.dump({"regions": regions}, open(os.path.join(OUT, name + ".json"), "w"))
    return regions


r1 = sheet("guns3", gun_items)
r2 = sheet("damage2", damage_items, loops=("rim_scrape", "fire_loop"))
r3 = sheet("glass4", list(glass.items()))
ff = shutil.which("ffmpeg")
if ff:
    for n, d in list(shots.items()) + list(handling.items()) + list(impact.items()) + [("glass_" + k, v) for k, v in glass.items()]:
        p = os.path.join(OUT, f"_tmp_{n}.wav")
        wavfile.write(p, SR, (np.clip(d, -1, 1) * 32767).astype(np.int16))
        subprocess.run([ff, "-y", "-loglevel", "error", "-i", p, "-q:a", "2", os.path.join(OUT, f"listen_real_{n}.mp3")])
        os.remove(p)
print(json.dumps({"guns3": r1, "damage2": r2, "glass4": r3}))
