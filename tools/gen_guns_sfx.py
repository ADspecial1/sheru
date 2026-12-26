"""Gun sounds, synthesised (no samples). ~/Tools/parler-venv/bin/python tools/gen_guns_sfx.py -> assets/audio/sfx/*.ogg"""
import os, sys
import numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_audio import SR, bp, lp, hp, noise, env, t_, sine_sweep
O = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/audio/sfx")
def shot(sec, crack, body, thump, tail, bright):
    n = int(sec * SR); x = hp(noise(n), 1500) * env(n, .0004, crack, 5) * bright + bp(noise(n), 180, 2600) * env(n, .0008, body, 4) * 1.5 + lp(noise(n), 700) * env(n, .004, tail, 4) * .9
    x += sine_sweep(thump, 38, sec, 14)[:n] * env(n, .001, body * 1.6, 4) * 1.3; return np.tanh(x * 2.2)
def clicks(sec, ts):
    x = np.zeros(int(sec * SR))
    for t, f, g in ts: c = bp(noise(int(.05 * SR)), f * .7, f * 1.5) * env(int(.05 * SR), .0004, .014, 5) * g; i = int(t * SR); x[i:i + len(c)] += c[:len(x) - i]
    return x
def zap(sec): t = t_(sec); return np.tanh((np.sign(np.sin(2 * np.pi * (900 - 2600 * t) * t)) * .5 + hp(noise(len(t)), 2500) * .7 + np.sin(2 * np.pi * 70 * t)) * env(len(t), .0006, .05, 4) * 2)
def launch(sec): n = int(sec * SR); return np.tanh(shot(sec, .02, .09, 90, .3, .5) * .9 + bp(noise(n), 300, 1800) * env(n, .05, .45, 3) * 1.4)
S = {"shot_pistol": shot(.45, .012, .045, 170, .16, 1.0), "shot_revolver": shot(.7, .016, .08, 130, .28, .95), "shot_shotgun": shot(.85, .02, .12, 95, .34, .8), "shot_smg": shot(.26, .009, .03, 190, .08, 1.0),
     "shot_sniper": shot(1.3, .022, .1, 120, .6, 1.2), "shot_bolt": zap(.2), "shot_launcher": launch(1.0), "gun_reload": clicks(.75, [(.02, 1800, 1), (.3, 1300, .8), (.33, 2600, .5), (.62, 2200, 1.1)]), "gun_empty": clicks(.1, [(.005, 3000, 1)])}
for k, x in S.items():
    x = x / np.abs(x).max() * .82; f = int(.01 * SR); x[-f:] *= np.linspace(1, 0, f); sf.write(f"{O}/{k}.ogg", x.astype("float32"), SR, format="OGG", subtype="VORBIS"); print(k, round(len(x) / SR, 2))
