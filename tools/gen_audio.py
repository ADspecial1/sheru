"""Procedurally synthesise all SFX + music for Sheru (no third-party samples).
Run:  python tools/gen_audio.py   -> writes WAVs to tools/out/, then convert_audio.sh makes OGGs in assets/audio.
"""
import os
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1947)


def t_(sec):
    return np.arange(int(sec * SR)) / SR


def env(n, a=0.002, d=0.1, curve=4.0):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4)) * np.exp(-curve * np.maximum(0, t - a) / max(d, 1e-4))
    return e


def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), min(hi / (SR / 2), 0.99)], btype="band")
    return signal.lfilter(b, a, x)


def lp(x, f, order=2):
    b, a = signal.butter(order, min(f / (SR / 2), 0.99), btype="low")
    return signal.lfilter(b, a, x)


def hp(x, f, order=2):
    b, a = signal.butter(order, f / (SR / 2), btype="high")
    return signal.lfilter(b, a, x)


def noise(n):
    return rng.uniform(-1, 1, n)


def sine_sweep(f0, f1, sec, curve=6.0):
    t = t_(sec)
    f = f1 + (f0 - f1) * np.exp(-curve * t / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def saw(freq_arr):
    ph = np.cumsum(freq_arr) / SR
    return 2.0 * (ph - np.floor(ph + 0.5))


def reverb(x, sec=1.2, mix=0.25, decay=5.0):
    n = int(sec * SR)
    ir = noise(n) * np.exp(-decay * np.arange(n) / n)
    ir = lp(ir, 5000)
    wet = signal.fftconvolve(x, ir)
    wet /= np.max(np.abs(wet)) + 1e-9
    out = np.zeros(len(wet))
    out[: len(x)] += x
    out += wet * mix * np.max(np.abs(x))
    return out


def norm(x, peak=0.9):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def soft(x, drive=2.0):
    return np.tanh(x * drive) / np.tanh(drive)


def save(name, x, sr=SR):
    x = norm(x)
    wavfile.write(os.path.join(OUT, name + ".wav"), sr, (x * 32767).astype(np.int16))
    print("wrote", name, f"{len(x)/sr:.2f}s")


# ------------------------------------------------------------------ SFX

def sfx_hit_light():
    n = int(0.18 * SR)
    thump = sine_sweep(180, 70, 0.18, 8) * env(n, 0.001, 0.05)
    crack = bp(noise(n), 900, 4000) * env(n, 0.0005, 0.02, 6)
    return soft(thump * 1.0 + crack * 0.7, 2.5)


def sfx_hit_heavy():
    n = int(0.35 * SR)
    thump = sine_sweep(140, 45, 0.35, 5) * env(n, 0.001, 0.12)
    crunch = bp(noise(n), 300, 2500) * env(n, 0.001, 0.05, 5)
    snap = hp(noise(n), 3000) * env(n, 0.0005, 0.01, 8)
    return reverb(soft(thump * 1.2 + crunch * 0.8 + snap * 0.4, 3.0), 0.4, 0.15)


def sfx_whoosh(sec=0.22, lo=300, hi=2200):
    n = int(sec * SR)
    x = noise(n)
    out = np.zeros(n)
    seg = 512
    for i in range(0, n, seg):
        k = i / n
        f = lo + (hi - lo) * np.sin(np.pi * k)
        out[i:i + seg] = bp(x[i:i + seg], max(80, f * 0.6), f * 1.4)[: len(out[i:i + seg])]
    e = np.sin(np.pi * np.arange(n) / n) ** 1.5
    return out * e


def sfx_block():
    n = int(0.4 * SR)
    t = t_(0.4)
    partials = [(520, 1.0), (1337, 0.6), (2210, 0.45), (3460, 0.3), (4980, 0.2)]
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * (8 + f / 400)) for f, a in partials)
    click = hp(noise(n), 2000) * env(n, 0.0005, 0.008, 8)
    return x + click * 0.5


def sfx_ko():
    n = int(1.2 * SR)
    boom = sine_sweep(110, 32, 1.2, 4) * env(n, 0.002, 0.5, 3)
    rumble = lp(noise(n), 200) * env(n, 0.01, 0.6, 3)
    crack = bp(noise(n), 500, 5000) * env(n, 0.001, 0.04, 6)
    return reverb(soft(boom * 1.4 + rumble * 0.8 + crack * 0.6, 2.5), 1.5, 0.35)


def sfx_roar(sec=1.9, base=95.0):
    n = int(sec * SR)
    t = t_(sec)
    k = t / sec
    contour = base * (0.75 + 0.55 * np.sin(np.pi * np.clip(k * 1.15, 0, 1)) ** 0.7)
    jitter = 1 + 0.04 * lp(noise(n), 18) * 8
    vib = 1 + 0.03 * np.sin(2 * np.pi * 6.5 * t)
    f = contour * jitter * vib
    src = saw(f) + 0.5 * saw(f * 1.004) + 0.3 * saw(f * 0.5)
    growl = 0.65 + 0.35 * np.sin(2 * np.pi * 28 * t + 3 * lp(noise(n), 40))
    src *= growl
    # vocal tract formants (open-mouth "aaa" -> "ooo")
    f1 = bp(src, 500, 900) * 1.0
    f2 = bp(src, 1000, 1500) * 0.6
    f3 = bp(src, 2300, 3200) * 0.25
    breath = bp(noise(n), 300, 3000) * 0.55
    x = (f1 + f2 + f3 + lp(src, 400) * 0.8 + breath)
    a = np.minimum(1, t / 0.12) * np.clip((sec - t) / 0.6, 0, 1) ** 1.3
    x = soft(x * a, 3.5)
    return reverb(x, 1.3, 0.3)


def sfx_coin():
    t = t_(0.35)
    x = np.zeros(len(t))
    for i, f in enumerate([1318.5, 1975.5]):
        st = int(i * 0.07 * SR)
        tt = t[: len(t) - st]
        tone = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt)) * np.exp(-tt * 10)
        x[st:] += tone
    return x


def sfx_click():
    n = int(0.06 * SR)
    t = t_(0.06)
    return np.sin(2 * np.pi * 1800 * t) * np.exp(-t * 90) + bp(noise(n), 2000, 6000) * env(n, 0.0002, 0.004, 8) * 0.5


def sfx_hyena_laugh():
    out = np.zeros(int(1.3 * SR))
    for i in range(6):
        st = int((0.05 + i * 0.17) * SR)
        sec = 0.12
        tt = t_(sec)
        f = (620 - i * 25) * (1 + 0.25 * np.sin(np.pi * tt / sec))
        v = saw(f) * np.sin(np.pi * tt / sec) ** 2
        v = bp(v, 700, 2600) + bp(v, 2600, 4000) * 0.3
        out[st:st + len(v)] += v
    return reverb(out, 0.6, 0.15)


def sfx_engine_loop(sec=2.0):
    # seamless loop: frequencies are integer multiples of 1/sec
    t = t_(sec)
    f0 = 30.0  # 60 cycles in 2s -> seamless
    x = np.zeros(len(t))
    for h, a in [(1, 1.0), (2, 0.6), (3, 0.45), (4, 0.25), (6, 0.15)]:
        x += a * np.sign(np.sin(2 * np.pi * f0 * h * t)) * 0.3 + a * np.sin(2 * np.pi * f0 * h * t)
    am = 0.8 + 0.2 * np.sin(2 * np.pi * 15 * t)  # 30 cycles
    return lp(x * am, 900, 1)


def sfx_heli_loop(sec=2.0):
    # rotor: noise thump at the blade-pass rate (18 Hz = 36 cycles in 2 s, seamless) + low turbine whine
    t = t_(sec)
    ph = (t * 18.0) % 1.0
    thump = lp(noise(len(t)), 260, 2) * np.exp(-ph * 9.0) * 1.6
    body = np.sin(2 * np.pi * 36.0 * t) * (0.5 + 0.5 * np.exp(-ph * 6.0)) * 0.5
    whine = np.sin(2 * np.pi * 1200.0 * t) * 0.04 + np.sin(2 * np.pi * 2400.0 * t) * 0.015
    return lp(thump + body, 1400, 1) + whine


def sfx_engine_rattle(sec=2.0):
    # cheap junk car: rough low firing (24 Hz, uneven) + loose metal clanks (short ringing bursts)
    t = t_(sec)
    x = np.zeros(len(t))
    for h, a in [(1, 1.0), (2, 0.7), (3, 0.5), (5, 0.3)]:
        x += a * np.sign(np.sin(2 * np.pi * 24.0 * h * t + 0.3 * np.sin(2 * np.pi * 3.0 * t)))
    x = lp(x, 700, 2) * 0.5 + lp(noise(len(t)), 300, 2) * 0.4
    for k in range(int(sec * 9)):   # clank: 2-3 kHz ringing metal, 9 per second, random level
        st = int((k / 9.0 + rng.uniform(0, 0.05)) * SR)
        n = int(0.05 * SR)
        if st + n >= len(t):
            break
        f = rng.uniform(1800, 3200)
        x[st:st + n] += np.sin(2 * np.pi * f * np.arange(n) / SR) * np.exp(-np.arange(n) / SR * 90) * rng.uniform(0.2, 0.6)
    return x


def sfx_engine_v8(sec=2.0):
    # deep muscle rumble: 20 Hz firing, strong lows, burbly loping AM (loops: whole cycles)
    t = t_(sec)
    x = np.zeros(len(t))
    for h, a in [(1, 1.0), (2, 0.8), (3, 0.4), (4, 0.35), (8, 0.15)]:
        x += a * np.sin(2 * np.pi * 20.0 * h * t)
    am = 0.75 + 0.25 * np.sign(np.sin(2 * np.pi * 5.0 * t))
    return lp(np.tanh(x * 1.5) * am, 600, 2) + lp(noise(len(t)), 200, 2) * 0.15


def sfx_engine_super(sec=2.0):
    # high-revving supercar scream: 55 Hz base, bright harmonics
    t = t_(sec)
    x = np.zeros(len(t))
    for h, a in [(1, 0.6), (2, 1.0), (3, 0.7), (4, 0.5), (6, 0.35), (8, 0.2)]:
        x += a * np.sin(2 * np.pi * 55.0 * h * t)
    x = np.tanh(x * 1.2) * (0.9 + 0.1 * np.sin(2 * np.pi * 30 * t))
    return lp(x, 2500, 2) + hp(noise(len(t)), 3000) * 0.05


def sfx_engine_jet(sec=2.0):
    # turbine: rising whine tones + roaring filtered noise
    t = t_(sec)
    whine = np.sin(2 * np.pi * 900.0 * t) * 0.25 + np.sin(2 * np.pi * 1800.0 * t) * 0.12 + np.sin(2 * np.pi * 2700.0 * t) * 0.06
    roar = bp(noise(len(t)), 150, 1200) * 1.2
    return whine + roar


def sfx_whoosh_big():
    return sfx_whoosh(0.35, 200, 1500)


# ------------------------------------------------------------------ MUSIC

BHAIRAV = [0, 1, 4, 5, 7, 8, 11, 12, 13, 16]  # semitones from Sa


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def drum_dha(sec=0.5):
    n = int(sec * SR)
    return sine_sweep(110, 55, sec, 7) * env(n, 0.001, 0.22) + lp(noise(n), 400) * env(n, 0.001, 0.04, 6) * 0.4


def drum_ta(sec=0.25):
    n = int(sec * SR)
    t = t_(sec)
    tone = (np.sin(2 * np.pi * 420 * t) + 0.5 * np.sin(2 * np.pi * 840 * t * 1.01)) * np.exp(-t * 28)
    return tone + bp(noise(n), 1500, 6000) * env(n, 0.0005, 0.015, 6) * 0.6


def tabla_na(sec=0.3, f=560):
    t = t_(sec)
    return (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.0 * t) + 0.25 * np.sin(2 * np.pi * f * 3.0 * t)) * np.exp(-t * 16)


def tabla_ge(sec=0.4):
    t = t_(sec)
    f = 95 + 40 * np.exp(-t * 12)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)


def shehnai(freq, sec):
    t = t_(sec)
    vib = 1 + 0.012 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    src = saw(freq * vib)
    x = bp(src, freq * 0.9, freq * 4.5) + bp(src, 1100, 1800) * 0.5 + bp(src, 2500, 3300) * 0.3
    a = np.minimum(1, t / 0.03) * np.clip((sec - t) / 0.06, 0, 1)
    return soft(x * a, 1.5)


def bansuri(freq, sec):
    t = t_(sec)
    vib = 1 + 0.008 * np.sin(2 * np.pi * 5 * t) * np.clip(t / 0.3, 0, 1)
    ph = 2 * np.pi * np.cumsum(freq * vib) / SR
    x = np.sin(ph) + 0.15 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
    breath = bp(noise(len(t)), freq * 0.8, freq * 3) * 0.12
    a = np.minimum(1, t / 0.08) * np.clip((sec - t) / 0.15, 0, 1)
    return (x + breath) * a


def place(buf, x, at, gain=1.0):
    st = int(at * SR)
    end = min(len(buf), st + len(x))
    if st < len(buf):
        buf[st:end] += x[: end - st] * gain


def music_fight():
    bpm = 138
    beat = 60 / bpm
    bars = 16
    total = bars * 4 * beat
    buf = np.zeros(int(total * SR) + SR)
    sa = 50  # D3
    # Dhol pattern per bar (8th notes): D=dha, t=ta, .=rest
    pat = ["D.tDt.t.", "D.tD.ttt"]
    for bar in range(bars):
        p = pat[bar % 2] if bar % 8 != 7 else "DtDtDttt"
        for i, ch in enumerate(p):
            at = (bar * 4 + i * 0.5) * beat
            if ch == "D":
                place(buf, drum_dha(), at, 1.0)
            elif ch == "t":
                place(buf, drum_ta(), at, 0.55)
        # bass drone pulses on Sa / Pa
        for q in range(4):
            note = sa - 12 if (bar // 2) % 2 == 0 else sa - 12 + (7 if q % 2 else 0)
            f = midi_hz(note)
            tt = t_(beat * 0.9)
            bass = (saw(np.full(len(tt), f)) * 0.6 + np.sin(2 * np.pi * f * tt)) * np.exp(-tt * 3)
            place(buf, lp(bass, 500), (bar * 4 + q) * beat, 0.35)
    # Shehnai riff from bar 4, Bhairav phrases
    riff = [(0, 1), (1, 0.5), (4, 0.5), (5, 1), (4, 0.5), (1, 0.5), (0, 2),
            (7, 1), (8, 0.5), (7, 0.5), (5, 1), (4, 1), (1, 0.5), (4, 0.5), (0, 2)]
    for rep in range(3):
        at_beat = 16 + rep * 16
        for semi, dur in riff:
            f = midi_hz(sa + 12 + semi)
            place(buf, shehnai(f, dur * beat * 0.95), at_beat * beat, 0.32)
            at_beat += dur
    mix = buf[: int(total * SR)]
    return soft(mix * 0.9, 1.3)


def music_menu():
    bpm = 72
    beat = 60 / bpm
    bars = 12
    total = bars * 4 * beat
    n = int(total * SR)
    buf = np.zeros(n + SR)
    sa = 48  # C3
    t = t_(total)
    # Tanpura drone: Pa, Sa', Sa', Sa
    drone = np.zeros(n)
    for semi, a in [(7, 0.5), (12, 0.6), (12, 0.6), (0, 0.9)]:
        f = midi_hz(sa + semi)
        drone += a * (saw(np.full(n, f)) * 0.4 + np.sin(2 * np.pi * f * t)) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.25 * t + semi))
    drone = lp(drone, 1500) + bp(drone, 2500, 4500) * 0.15  # jawari shimmer
    buf[:n] += drone * 0.22
    # Sparse tabla (keherwa-ish)
    for bar in range(bars):
        for i, ch in enumerate("G.n.G.nn"):
            at = (bar * 4 + i * 0.5) * beat
            if bar < 2:
                continue
            if ch == "G":
                place(buf, tabla_ge(), at, 0.55)
            elif ch == "n":
                place(buf, tabla_na(), at, 0.35)
    # Bansuri melody
    mel = [(12, 2), (11, 1), (8, 1), (7, 3), (5, 1), (4, 2), (1, 1), (4, 1), (5, 4),
           (7, 2), (8, 1), (11, 1), (12, 3), (13, 1), (12, 2), (8, 2), (7, 4)]
    at_beat = 8
    for semi, dur in mel:
        f = midi_hz(sa + 12 + semi)
        place(buf, bansuri(f, dur * beat * 0.98), at_beat * beat, 0.3)
        at_beat += dur
    mix = buf[:n]
    # loop-friendly fade at edges
    fade = int(0.05 * SR)
    mix[:fade] *= np.linspace(0, 1, fade)
    mix[-fade:] *= np.linspace(1, 0, fade)
    return reverb(mix, 1.5, 0.2)[:n]


if __name__ == "__main__":
    save("hit_light", sfx_hit_light())
    save("hit_heavy", sfx_hit_heavy())
    save("whoosh", sfx_whoosh())
    save("whoosh_big", sfx_whoosh_big())
    save("block", sfx_block())
    save("ko", sfx_ko())
    save("roar", sfx_roar())
    save("roar_small", sfx_roar(1.1, 120.0))
    save("coin", sfx_coin())
    save("click", sfx_click())
    save("hyena_laugh", sfx_hyena_laugh())
    save("engine_loop", sfx_engine_loop())
    save("heli_loop", sfx_heli_loop())
    for k in ("rattle", "v8", "super", "jet"):
        save("engine_" + k, globals()["sfx_engine_" + k]())
    save("music_fight", music_fight())
    save("music_menu", music_menu())
