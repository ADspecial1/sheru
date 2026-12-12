# Hindi ATC radio lines for SHER-1 at SHERU INTERNATIONAL AIRPORT (plane.gd). Cast "atc" (gen_voices_parler.py),
# then a radio band-pass:  ~/Tools/parler-venv/bin/python tools/gen_voices_parler.py atc_taxi atc_takeoff atc_land atc_butter
#   then: ~/Tools/parler-venv/bin/python tools/vo_air.py   (radio band-pass on every atc_* clip, once per take)
HI = {
    "atc_taxi": ("atc", "शेर-वन, टावर से बात हो रही है। रनवे ज़ीरो-नाइन तक टैक्सी कीजिए।"),
    "atc_takeoff": ("atc", "शेर-वन, रनवे साफ़ है। टेक-ऑफ़ क्लियर। हैप्पी जर्नी, शेरू भाई।"),
    "atc_land": ("atc", "शेर-वन, लैंडिंग क्लियर। घर में स्वागत है, शेरू भाई।"),
    "atc_butter": ("atc", "वाह शेरू भाई! मक्खन जैसी लैंडिंग!"),
    "atc_airborne": ("atc", "शेर-वन, आप हवा में हैं। गियर ऊपर, खुला आसमान आपका है।"),
    "atc_hard": ("atc", "शेर-वन, ये लैंडिंग थी या धमाका? टीम भेज रहे हैं, आप ठीक हैं।"),
    "atc_stall": ("atc", "शेर-वन, स्टॉल! नाक नीचे, थ्रॉटल पूरा!"),
}


def radio(path):
    """Band-pass 350-3200 Hz + soft compression: makes a clean Parler take sound like a tower radio."""
    import numpy as np, soundfile as sf
    from scipy.signal import butter, sosfilt
    x, sr = sf.read(path)
    x = sosfilt(butter(4, [350, 3200], btype="band", fs=sr, output="sos"), x)
    x = np.tanh(x / (np.max(np.abs(x)) + 1e-9) * 2.2) / np.tanh(2.2) * 0.9   # squash peaks, like a radio limiter
    sf.write(path, x.astype(np.float32), sr, format="OGG", subtype="VORBIS")


if __name__ == "__main__":   # ~/Tools/parler-venv/bin/python tools/vo_air.py  -> radio pass on every atc_* clip (run once per take)
    import os
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "vo")
    import sys
    for k in [a for a in sys.argv[1:]] or HI:   # ids to treat (default: all; each take only once)
        radio(os.path.join(root, k + ".ogg"))
        print("[vo_air] radio", k)
