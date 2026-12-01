# Audition clips (2026-10-19): Roblox's own licensed sound library (Pro Sound Effects, creator "ProSoundEffects") for
# the guns, reloads, equips, impacts and glass. Each clip is exactly what the game would play: the Roblox asset, a
# playback region, and a playback speed where noted (pitch). Only levelled to the same peak so they compare fairly;
# no compression, no clipping. Nothing goes into the game until the user picks.
# usage: thumbenv python -I audition.py <dir with the downloaded <assetId>.wav files>
import os, sys, subprocess, shutil, json
import numpy as np
from scipy.io import wavfile
from scipy import signal

SR = 44100
SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "audition")
os.makedirs(OUT, exist_ok=True)
# code: (assetId, start, stop, speed, what)
CLIPS = {
    "AK1": (9116337694, 0, 2.0, 1.0, "AK-47 single shot, close"),
    "AK2": (9116343332, 0, 2.0, 1.0, "AK-47 single shot, close, a little drier"),
    "AK3": (9116337319, 0, 2.0, 1.0, "AK-47 single shot, close, longer echo"),
    "AK4": (9116340968, 0, 2.0, 1.0, "AK-47 single shot, medium distance"),
    "M4_1": (9113198012, 0, 1.8, 1.0, "M4A1 carbine single shot"),
    "M4_2": (9113188670, 0, 1.8, 1.0, "M4A1 carbine single shot, bigger low end"),
    "M4_3": (9116335036, 0, 1.8, 1.0, "CAR-16 (.223) single shot"),
    "MP5_1": (9116335315, 0, 1.5, 1.12, "CAR-16 shot pitched up (lighter, SMG-like)"),
    "MP5_2": (9116343332, 0, 1.5, 1.15, "AK shot pitched up (lighter, SMG-like)"),
    "GLOCK1": (9117402631, 0, 1.4, 1.0, ".45 pistol single shot"),
    "GLOCK2": (9117397547, 0, 1.4, 1.0, ".45 pistol single shot, take 2"),
    "GLOCK3": (9117402631, 0, 1.4, 1.12, ".45 pistol shot pitched up (snappier, 9 mm-like)"),
    "M60_1": (9116343091, 0, 2.2, 0.9, "AK shot, medium distance, pitched down (heavier)"),
    "M60_2": (9116337319, 0, 2.2, 0.88, "AK shot, close, pitched down (heavier)"),
    "RELOAD_AK1": (9116348009, 0, 2.02, 1.0, "AK-47 clip handling / loading"),
    "RELOAD_AK2": (9116348209, 0, 2.37, 1.0, "AK-47 clip handling / loading, take 2"),
    "RELOAD_M4_1": (9116342002, 0, 2.1, 1.0, "rifle ratchet / slide / mag"),
    "RELOAD_M4_2": (9116347612, 0, 1.26, 1.0, "AK clip handling, short"),
    "RELOAD_MP5": (9116344869, 0, 1.97, 1.0, "MP40 SMG cocking and loading"),
    "RELOAD_M60_1": (9116340785, 0, 4.4, 1.0, "loading an ammo belt into a machine gun, cover clamped shut"),
    "RELOAD_M60_2": (9116338538, 0, 1.73, 1.0, "ammo belt loading, short"),
    "RELOAD_GLOCK1": (9113104509, 0, 1.27, 1.0, "pistol magazine eject / insert / slide"),
    "RELOAD_GLOCK2": (9117396464, 0, 1.14, 1.0, "pistol clip loading"),
    "EQUIP_1": (9114702116, 0, 1.26, 1.0, "gun grab, hard (pistol handle)"),
    "EQUIP_2": (9116362481, 0, 1.25, 1.0, "machine gun movement / handling"),
    "EQUIP_3": (9117396968, 0, 0.92, 1.0, "9 mm pistol handling / grab"),
    "HIT_METAL1": (9118168612, 0.17, 1.4, 1.0, "bullet ricochet off metal (cars)"),
    "HIT_METAL2": (9118168962, 0.17, 1.4, 1.0, "bullet ricochet off metal, take 2"),
    "HIT_METAL3": (9118168943, 0.17, 1.4, 1.0, "bullet ricochet off metal, take 3"),
    "HIT_WALL": (9113632114, 0, 0.96, 1.0, "bullet into a wall"),
    "HIT_GLASS1": (9113631722, 0, 0.76, 1.0, "bullet through glass"),
    "HIT_GLASS2": (9113631914, 0, 0.75, 1.0, "bullet through glass, take 2"),
    "GLASS1": (9114590269, 0.25, 2.05, 1.0, "glass break / crash / shatter with debris"),
    "GLASS2": (9114591567, 0, 1.22, 1.0, "glass break, hits and bounces, debris"),
    "GLASS3": (9114592102, 0.65, 2.21, 1.0, "glass break, bigger, debris"),
    "GLASS4": (9114604477, 0, 2.72, 1.0, "glass drop / break / shatter"),
}
ff = shutil.which("ffmpeg")
index = []
for code, (aid, a, b, speed, what) in CLIPS.items():
    sr, x = wavfile.read(os.path.join(SRC, f"{aid}.wav"))
    x = x.astype(float) / 32768
    y = x[int(a * SR):int(b * SR)]
    if speed != 1.0:                                        # PlaybackSpeed: faster + higher, like Roblox does it
        n = int(len(y) / speed)
        y = signal.resample(y, n)
    f = int(SR * 0.02)
    y[-f:] *= np.linspace(1, 0, f)
    y = y / (np.abs(y).max() + 1e-9) * 0.89                 # same peak for a fair comparison (-1 dB)
    p = os.path.join(OUT, f"_{code}.wav")
    wavfile.write(p, SR, (y * 32767).astype(np.int16))
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", p, "-q:a", "2", os.path.join(OUT, f"{code}.mp3")], check=True)
    os.remove(p)
    index.append({"code": code, "asset": aid, "region": [a, b], "speed": speed, "what": what})
json.dump(index, open(os.path.join(OUT, "index.json"), "w"), indent=1)
print("wrote", len(index), "clips to", OUT)
