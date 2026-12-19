# Temple bell (mandir ghanti) for bazaar.gd HAVELI GALI: inharmonic bell partials with long decays + a short strike.
#   ~/Tools/parler-venv/bin/python tools/make_bell.py   -> assets/audio/sfx/temple_bell.ogg
import os
import numpy as np, soundfile as sf

SR = 44100
t = np.arange(int(SR * 3.2)) / SR
f0 = 880.0
# (ratio, amplitude, decay seconds): hum, prime, tierce, quint, nominal + upper partials (classic bell spectrum)
PARTIALS = [(0.5, 0.35, 2.8), (1.0, 0.6, 2.2), (1.19, 0.4, 1.6), (1.5, 0.25, 1.2), (2.0, 0.5, 1.4), (2.51, 0.2, 0.8),
            (2.66, 0.18, 0.7), (3.01, 0.15, 0.5), (4.1, 0.1, 0.3)]
x = np.zeros_like(t)
for r, a, d in PARTIALS:
    x += a * np.sin(2 * np.pi * f0 * r * t + r) * np.exp(-t / d) * (1 + 0.04 * np.sin(2 * np.pi * 3.1 * t))   # slight beat
x += np.random.default_rng(3).normal(0, 1, t.size) * np.exp(-t / 0.012) * 0.3   # metal strike
x = x / np.max(np.abs(x)) * 0.85
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx", "temple_bell.ogg")
sf.write(out, x.astype(np.float32), SR, format="OGG", subtype="VORBIS")
print("bell ->", os.path.normpath(out), "%.1fs" % (t.size / SR))
