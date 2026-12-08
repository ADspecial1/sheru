"""Generate Hindi voice lines with Piper TTS (offline).

PLACEHOLDER VOICES: the Piper Hindi models are CC BY-NC-SA (non-commercial).
Replace with real voice actors / commercially licensed TTS before any monetised release.

Run with the piper venv python:
  C:/Users/aswan/Tools/piper-venv/Scripts/python tools/gen_voices.py
"""
import os
import subprocess
import sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

HERE = os.path.dirname(__file__)
OUT = os.path.join(HERE, "out", "vo")
os.makedirs(OUT, exist_ok=True)
VOICES = "C:/Users/aswan/Tools/piper-voices"
PIPER = os.path.join(os.path.dirname(sys.executable), "piper.exe")

# character -> (model, pitch factor <1 = deeper, speed (length scale), fx)
CAST = {
    "sheru":    ("rohan", 0.93, 1.0, ""),
    "rana":     ("pratham", 0.84, 1.15, ""),
    "karan":    ("pratham", 1.06, 0.95, "sly"),
    "vikrant":  ("rohan", 0.86, 1.05, "verb"),
    "narrator": ("pratham", 0.9, 1.1, "verb"),
    "announcer": ("rohan", 0.8, 0.9, "announcer"),
    "hyena":    ("pratham", 1.15, 0.9, "sly"),
    "jackal":   ("rohan", 1.08, 0.9, ""),
    "rhino":    ("pratham", 0.72, 1.1, ""),
    "leopard":  ("rohan", 1.0, 0.95, ""),
}

LINES = {
    # --- intro cinematic
    "cut_narr": ("narrator", "हर बड़े घर की एक कहानी होती है... कुछ पैसों से बनते हैं, कुछ खून से।"),
    "cut_rana1": ("rana", "शेरू... यह ताज सिर्फ़ ताक़त से नहीं, ईमान से पहना जाता है।"),
    "cut_sheru1": ("sheru", "आप हो ना, पापा। मुझे किस बात का डर?"),
    "cut_karan1": ("karan", "बड़े सरकार... आपका वक़्त ख़त्म हुआ।"),
    "cut_rana2": ("rana", "सिंह निवास में घुसे हो? हिम्मत तो देखो!"),
    "cut_sheru2": ("sheru", "पापा! पीछे!"),
    "cut_karan2": ("karan", "पीछे देखना भूल गए, बड़े सरकार।"),
    "cut_rana3": ("rana", "घर... बचा लेना... मेरे शेर।"),
    "cut_sheru3": ("sheru", "बदला!"),
    # --- announcer
    "ann_lado": ("announcer", "लड़ो!"),
    "ann_ko": ("announcer", "नॉकआउट!"),
    "ann_boss": ("announcer", "बॉस फ़ाइट!"),
    "ann_next": ("announcer", "अगला दुश्मन!"),
    "ann_win": ("announcer", "जीत गए!"),
    "ann_lose": ("announcer", "हार गए।"),
    "ann_passed": ("announcer", "मिशन पूरा!"),
    # --- sheru barks
    "sheru_le": ("sheru", "ले!"),
    "sheru_hat": ("sheru", "चल हट!"),
    "sheru_bas": ("sheru", "बस इतना ही?"),
    "sheru_roar": ("sheru", "अब देख शेर की दहाड़!"),
    "sheru_win": ("sheru", "पापा... यह आपके लिए।"),
    "sheru_lose": ("sheru", "अभी... ख़त्म नहीं हुआ।"),
    # --- enemy intros
    "hyena_intro": ("hyena", "हे हे हे... आजा शेरू!"),
    "jackal_intro": ("jackal", "पकड़ के दिखा, शेरू!"),
    "rhino_intro": ("rhino", "तुझे कुचल दूँगा!"),
    "karan_intro": ("karan", "तेरा बाप भी ऐसे ही घूरता था... फिर गिरा।"),
    "leopard_intro": ("leopard", "विक्रांत भैया का हुक्म है। आगे नहीं जाएगा।"),
    "vikrant_intro": ("vikrant", "तू मेरा भाई था, शेरू... पर ताज सिर्फ़ एक के सर पे होगा।"),
    "vikrant_rage": ("vikrant", "ताज सिर्फ़ मेरे सर पे होगा!"),
    # --- free roam
    "vik_greet": ("vikrant", "पहले शहर घूम ले, शेरू। फिर बात करेंगे।"),
    "vik_roar": ("vikrant", "दहाड़ से ताज नहीं मिलता, शेरू।"),
    "vik_back": ("vikrant", "वापस आ गया, शेरू? अब सब कुछ बदलेगा।"),
    "sheru_shabash": ("announcer", "शाबाश, शेर!"),
    "sheru_stunt": ("announcer", "क्या स्टंट है!"),
    # --- MK-style match flow
    "ann_round1": ("announcer", "पहला राउंड!"),
    "ann_round2": ("announcer", "दूसरा राउंड!"),
    "ann_round3": ("announcer", "आख़िरी राउंड!"),
    "ann_khatam": ("announcer", "ख़त्म करो!"),
    "ann_faisla": ("announcer", "शेर का फ़ैसला!"),
    "ann_timeup": ("announcer", "समय ख़त्म!"),
    "ann_bedaag": ("announcer", "बेदाग़ जीत!"),
    "ann_sheru_jeeta": ("announcer", "शेरू जीता!"),
}


def resample(x, factor):
    """Pitch-shift by factor (>1 higher) via resampling (changes duration by 1/factor)."""
    n = int(len(x) / factor)
    return signal.resample(x, n)


def reverb(x, sr, sec=0.8, mix=0.18):
    n = int(sec * sr)
    rng = np.random.default_rng(7)
    ir = rng.uniform(-1, 1, n) * np.exp(-5 * np.arange(n) / n)
    wet = signal.fftconvolve(x, ir)
    wet /= np.max(np.abs(wet)) + 1e-9
    out = np.zeros(len(wet))
    out[: len(x)] += x
    out += wet * mix * np.max(np.abs(x))
    return out


def process(x, sr, fx):
    if fx == "announcer":
        x = np.tanh(x * 2.5) / np.tanh(2.5)
        b, a = signal.butter(2, [150 / (sr / 2), 5000 / (sr / 2)], btype="band")
        x = signal.lfilter(b, a, x)
        x = reverb(x, sr, 1.4, 0.35)
    elif fx == "verb":
        x = reverb(x, sr, 0.9, 0.2)
    elif fx == "sly":
        x = reverb(x, sr, 0.5, 0.1)
    return x


def main():
    only = set(sys.argv[1:])
    for key, (who, text) in LINES.items():
        if only and key not in only:
            continue
        model, pitch, speed, fx = CAST[who]
        raw = os.path.join(OUT, key + "_raw.wav")
        # synthesise slower/faster so the pitch shift keeps natural tempo
        length_scale = speed * pitch
        cmd = [PIPER, "-m", f"{VOICES}/hi_IN-{model}-medium.onnx", "-f", raw, "--length-scale", f"{length_scale:.3f}"]
        subprocess.run(cmd, input=text.encode("utf-8"), check=True, capture_output=True, env={**os.environ, "PYTHONUTF8": "1", "PYTHONIOENCODING": "utf-8"})
        sr, x = wavfile.read(raw)
        x = x.astype(np.float64) / 32768.0
        x = resample(x, pitch)
        x = process(x, sr, fx)
        x = x / (np.max(np.abs(x)) + 1e-9) * 0.92
        wavfile.write(os.path.join(OUT, key + ".wav"), sr, (x * 32767).astype(np.int16))
        os.remove(raw)
        print(f"{key:16s} {who:9s} {len(x)/sr:.2f}s")


if __name__ == "__main__":
    main()
