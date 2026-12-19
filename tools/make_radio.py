# G3 SHER FM: original radio music, fully synthesised here (numpy), so it is ours: no samples, no licences.
#   ~/Tools/parler-venv/bin/python tools/make_radio.py        → assets/audio/radio/<station>_<n>.ogg + jingle.ogg
# Stations: filmi (dhol + brass/shehnai + harmonium), bhangra (dhol chaal + tumbi + bass), lofi chai (soft kit + keys
# + vinyl). Each track = seeded melody on an Indian scale, phrase form A A B A, ~45 s, mono 22.05 kHz OGG.
import os
import numpy as np
import soundfile as sf

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "radio")


def t_(sec):
    return np.arange(int(sec * SR)) / SR


def env(n, a=0.005, d=0.2, s=0.0, r=0.05, hold=None):
    """ADSR-ish envelope of n samples (decay to sustain s, release at the end)."""
    e = np.ones(n)
    ai = max(1, int(a * SR))
    e[:ai] = np.linspace(0, 1, ai)
    k = np.arange(n - ai) / SR
    e[ai:] = s + (1 - s) * np.exp(-k / max(d, 1e-4))
    ri = min(n, max(1, int(r * SR)))
    e[-ri:] *= np.linspace(1, 0, ri)
    return e


def lowpass(x, cut):
    a = np.exp(-2 * np.pi * cut / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):   # one-pole; fine for these lengths
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def hz(semi, root):
    return root * 2 ** (semi / 12)


# ---------------------------------------------------------------- instruments (return a short array)
def dhol_bass(rng):
    t = t_(0.35)
    f = 50 + 90 * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.002, 0.12) * 0.9


def dhol_slap(rng):
    t = t_(0.12)
    n = rng.standard_normal(len(t))
    tone = np.sin(2 * np.pi * 420 * t) * 0.5
    return (np.diff(n, prepend=0) * 0.35 + tone) * env(len(t), 0.001, 0.03) * 0.6


def tabla_na(rng, f=780):
    t = t_(0.3)
    x = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.7 * t)
    return x * env(len(t), 0.001, 0.07) * 0.35


def chimta(rng):
    t = t_(0.08)
    n = np.diff(rng.standard_normal(len(t)), prepend=0)
    bell = np.sin(2 * np.pi * 3100 * t) * 0.3
    return (n * 0.25 + bell) * env(len(t), 0.001, 0.02) * 0.35


def lofi_kick(rng):
    t = t_(0.3)
    f = 45 + 60 * np.exp(-t / 0.03)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.003, 0.1) * 0.7


def lofi_snare(rng):
    t = t_(0.2)
    return lowpass(rng.standard_normal(len(t)), 3000) * env(len(t), 0.002, 0.05) * 0.4


def saw(f, t, detune=0.0):
    ph = (f * (1 + detune)) * t
    return 2 * (ph - np.floor(ph + 0.5))


def brass(f, dur, rng):
    t = t_(dur)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    x = saw(f * vib, t) + saw(f * vib, t, 0.004) * 0.7
    return lowpass(x, 1800) * env(len(t), 0.03, 0.4, 0.6, 0.06) * 0.22


def shehnai(f, dur, rng):
    t = t_(dur)
    vib = 1 + 0.012 * np.sin(2 * np.pi * 6.2 * t) * np.clip(t / 0.15, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    x = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.45 * np.sin(3 * ph) + 0.3 * np.sin(5 * ph)
    return x * env(len(t), 0.04, 0.5, 0.7, 0.05) * 0.14


def tumbi(f, dur, rng):   # Karplus-Strong pluck: the bhangra one-string twang
    n = int(dur * SR)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = 0.5 * (buf[i % p] + buf[(i + 1) % p]) * 0.996
    return out * 0.35


def keys(f, dur, rng):   # lo-fi electric piano (FM bell)
    t = t_(dur)
    mod = np.sin(2 * np.pi * f * 2 * t) * 1.2 * np.exp(-t / 0.4)
    x = np.sin(2 * np.pi * f * t + mod)
    return x * env(len(t), 0.005, 0.8, 0.15, 0.1) * 0.25


def pad(freqs, dur, rng, cut=1200, amt=0.06):   # harmonium-ish chord
    t = t_(dur)
    x = sum(saw(f, t) + saw(f, t, 0.003) for f in freqs)
    return lowpass(x, cut) * env(len(t), 0.15, 2.0, 0.8, 0.2) * amt


def bass(f, dur, rng):
    t = t_(dur)
    x = np.sin(2 * np.pi * f * t) + 0.3 * saw(f, t)
    return lowpass(x, 500) * env(len(t), 0.005, 0.3, 0.5, 0.04) * 0.45


# ---------------------------------------------------------------- composer
SCALES = {
    "kafi": [0, 2, 3, 5, 7, 9, 10],        # bhangra / folk
    "bilawal": [0, 2, 4, 5, 7, 9, 11],     # bright filmi major
    "khamaj": [0, 2, 4, 5, 7, 9, 10],      # lo-fi, mellow
}


def phrase(rng, scale, bars, steps_per_bar, density):
    """Melody steps: list of (step, len_steps, scale_degree) on a gentle random walk."""
    notes = []
    deg = 7
    s = 0
    total = bars * steps_per_bar
    while s < total:
        ln = rng.choice([1, 2, 2, 3, 4]) if rng.random() < density else rng.choice([2, 4])
        deg = int(np.clip(deg + rng.choice([-2, -1, -1, 0, 1, 1, 2]), 3, 13))
        if rng.random() < density:
            notes.append((s, min(ln, total - s), deg))
        s += ln
    if notes:   # phrase ends on the tonic
        st, ln, _ = notes[-1]
        notes[-1] = (st, ln, 7)
    return notes


def deg_semi(scale, deg):
    return 12 * (deg // 7) + scale[deg % 7] - 12


def place(buf, x, at):
    i = int(at * SR)
    if i >= len(buf):
        return
    n = min(len(x), len(buf) - i)
    buf[i:i + n] += x[:n]


def song(style, seed, secs=46.0):
    rng = np.random.default_rng(seed)
    cfg = {
        "filmi":   {"bpm": 104, "scale": "bilawal", "root": 261.6, "lead": [brass, shehnai], "dens": 0.75},
        "bhangra": {"bpm": 128, "scale": "kafi", "root": 293.7, "lead": [tumbi], "dens": 0.85},
        "lofi":    {"bpm": 78, "scale": "khamaj", "root": 220.0, "lead": [keys], "dens": 0.55},
    }[style]
    bpm = cfg["bpm"]
    beat = 60.0 / bpm
    step = beat / 4               # 16th notes
    scale = SCALES[cfg["scale"]]
    root = cfg["root"]
    bar = beat * 4
    nbars = int(secs / bar)
    buf = np.zeros(int((nbars * bar + 2.0) * SR))
    # chords: I - IV - V - I style progression in scale degrees, 2 bars each
    prog = [[0, 2, 4], [3, 5, 7], [4, 6, 8], [0, 2, 4]] if style != "lofi" else [[1, 3, 5], [4, 6, 8], [0, 2, 4], [5, 7, 9]]
    a = phrase(rng, scale, 4, 16, cfg["dens"])
    b = phrase(rng, scale, 4, 16, cfg["dens"])
    form = [a, a, b, a]
    lead = cfg["lead"][seed % len(cfg["lead"])]
    for bi in range(nbars):
        t0 = bi * bar
        intro = bi < 2
        # drums
        for s16 in range(16):
            at = t0 + s16 * step + (step * 0.18 if style == "lofi" and s16 % 2 else 0)   # lo-fi swing
            if style == "bhangra":   # dhol chaal: DHA . . dhin . DHA dhin .
                if s16 in (0, 6, 10):
                    place(buf, dhol_bass(rng), at)
                if s16 in (3, 4, 8, 12, 14):
                    place(buf, dhol_slap(rng), at)
                if s16 % 2 == 0 and not intro:
                    place(buf, chimta(rng), at)
            elif style == "filmi":
                if s16 in (0, 7, 10):
                    place(buf, dhol_bass(rng), at)
                if s16 in (4, 12):
                    place(buf, dhol_slap(rng), at)
                if s16 in (2, 6, 9, 14) and not intro:
                    place(buf, tabla_na(rng, 760 if s16 % 4 else 900), at)
            else:
                if s16 in (0, 10):
                    place(buf, lofi_kick(rng), at)
                if s16 in (4, 12):
                    place(buf, lofi_snare(rng), at)
                if s16 % 2 == 0:
                    place(buf, chimta(rng) * 0.4, at)
        # harmony + bass
        ch = prog[(bi // 2) % len(prog)]
        freqs = [hz(deg_semi(scale, d), root) for d in ch]
        if bi % 2 == 0:
            place(buf, pad(freqs, bar * 2, rng, 900 if style == "lofi" else 1400, 0.05 if style == "bhangra" else 0.07), t0)
        bf = hz(deg_semi(scale, ch[0]) - 24, root)
        for q in range(4):
            if style == "bhangra" or q in (0, 2):
                place(buf, bass(bf, beat * (0.9 if style == "bhangra" else 1.8), rng), t0 + q * beat)
        # melody (after the 2-bar intro), phrase form A A B A over 4-bar blocks
        if not intro:
            ph = form[((bi - 2) // 4) % len(form)]
            for st, ln, dg in ph:
                if (st // 16) == (bi - 2) % 4:
                    f = hz(deg_semi(scale, dg), root)
                    place(buf, lead(f, ln * step * 1.05 + 0.05, rng), t0 + (st % 16) * step)
    if style == "lofi":   # vinyl crackle + warm lowpass
        cr = (rng.random(len(buf)) < 0.0007) * rng.uniform(-0.25, 0.25, len(buf))
        buf = lowpass(buf, 3500) + cr + rng.standard_normal(len(buf)) * 0.004
    # master: fade in/out, soft clip, normalise to -1 dBFS
    fi = int(0.4 * SR)
    fo = int(2.0 * SR)
    buf[:fi] *= np.linspace(0, 1, fi)
    buf[-fo:] *= np.linspace(1, 0, fo)
    buf = np.tanh(buf * 1.4)
    return (buf / max(1e-6, np.abs(buf).max()) * 0.89).astype(np.float32)


def jingle():   # "SHER FM" station sting: rising brass triad + dhol hit
    rng = np.random.default_rng(7)
    buf = np.zeros(int(2.0 * SR))
    for i, s in enumerate([0, 4, 7, 12]):
        place(buf, brass(hz(s, 261.6), 0.5 if i < 3 else 1.2, rng) * 2.5, i * 0.14)
    place(buf, dhol_bass(rng) * 1.2, 0.42)
    place(buf, dhol_slap(rng), 0.42)
    buf[-int(0.3 * SR):] *= np.linspace(1, 0, int(0.3 * SR))
    return (np.tanh(buf * 1.3) * 0.85).astype(np.float32)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jobs = [("filmi", 1), ("filmi", 2), ("bhangra", 3), ("bhangra", 4), ("lofi", 5), ("lofi", 6)]
    for i, (st, seed) in enumerate(jobs):
        x = song(st, seed)
        p = os.path.join(OUT, "%s_%d.ogg" % (st, seed % 2 + 1))
        sf.write(p, x, SR, format="OGG", subtype="VORBIS")
        print("RADIO", p, "%.1fs" % (len(x) / SR), "%d KB" % (os.path.getsize(p) // 1024), flush=True)
    sf.write(os.path.join(OUT, "jingle.ogg"), jingle(), SR, format="OGG", subtype="VORBIS")
    print("RADIO jingle done")
