"""Synth rain loop (our own, no licence) -> assets/audio/sfx/rain_loop.ogg.  uv run --with numpy --with soundfile python tools/make_rain.py"""
import numpy as np, soundfile as sf
SR, SEC, X = 22050, 8, 1
rng = np.random.default_rng(7)
n = SR * (SEC + X)
f = np.fft.rfftfreq(n, 1 / SR)
spec = np.fft.rfft(rng.normal(size=n))
hiss = np.fft.irfft(spec * np.exp(-((f - 2600) / 2600) ** 2), n)
body = np.fft.irfft(spec[::-1] * np.exp(-((f - 350) / 300) ** 2), n)
y = hiss / hiss.std() * 0.10 + body / body.std() * 0.05
for _ in range(900):   # single drops
    i = rng.integers(0, n - 500); k = np.arange(400)
    y[i:i + 400] += rng.uniform(0.02, 0.10) * np.sin(2 * np.pi * rng.uniform(900, 3200) * k / SR) * np.exp(-k / 45)
x = SR * X; w = np.sqrt(np.linspace(0, 1, x))   # equal-power crossfade: tail into head = seamless loop
out = y[:SR * SEC].copy(); out[:x] = out[:x] * w + y[SR * SEC:] * w[::-1]
out *= 0.7 / np.abs(out).max()
sf.write("assets/audio/sfx/rain_loop.ogg", out, SR, format="OGG", subtype="VORBIS")
print("ok seam", abs(out[0] - out[-1]), "peak", np.abs(out).max())
