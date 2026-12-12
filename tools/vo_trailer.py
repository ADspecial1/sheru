# Story trailer (screen "trailer", scripts/trailer.gd): Sheru tells his own story, Hindi, gritty + angry, never cheesy.
# 3 takes per line (different seeds) → art/vo_takes/<id>/take<n>.ogg; the take whose length is the median of the three
# goes to assets/audio/vo/<id>.ogg (an outlier length = babble or a cut-off line). Swap by copying another take over.
#   ~/Tools/parler-venv/bin/python tools/vo_trailer.py [ids…]
import os, sys, shutil
import numpy as np, soundfile as sf, torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_voices_parler import CAST, process, resample  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/audio/vo")
TAKES = os.path.join(ROOT, "art/vo_takes")
CAST["sheru_narr"] = ("Rohit speaks in a deep, intense, gritty and aggressive voice with controlled anger, at a moderate pace, "
                      "like an action film hero telling his story in a trailer. The recording is very clear and close-up with no background noise.", 0.94, None)

HI = {
    "tr_1": ("sheru_narr", "मेरा नाम शेरू सिंह... सिंह निवास का शेर।"),
    "tr_2": ("sheru_narr", "मेरे पापा, बड़े सरकार। पूरा शहर उनके आगे सिर झुकाता था।"),
    "tr_3": ("sheru_narr", "फिर घर में आईं मीरा देवी... और उनका बेटा, विक्रांत।"),
    "tr_4": ("sheru_narr", "एक घर। दो खून। और ताज... सिर्फ़ एक।"),
    "tr_5": ("sheru_narr", "एक रात, करण की हाइना गैंग ने पापा पर हमला किया।"),
    "tr_6": ("sheru_rage", "अब एक-एक को गिराऊँगा! गली से गोदाम तक!"),
    "tr_7": ("sheru_narr", "पर हर रास्ता... मेरे भाई तक जाता था। विक्रांत।"),
    "tr_8": ("sheru_rage", "भाई हो या दुश्मन, आज फ़ैसला होगा!"),
    "tr_9": ("sheru_narr", "और असली दुश्मन... अभी पर्दे के पीछे है।"),
    "tr_10": ("sheru_rage", "खून का ताज... अब मेरा है!"),
    "tr_11": ("sheru_narr", "विक्रांत हारा... और उसने सच उगला। हुक्म मीरा देवी का था।"),
    "tr_12": ("sheru_narr", "फिर आई मीरा की पैंथर फ़ौज। बंदरगाह पर भैरव... रेगिस्तान में शमशेर।"),
    "tr_13": ("sheru_narr", "और जिस भाई से लड़ा... वही अब मेरे साथ खड़ा है।"),
    "tr_14": ("sheru_rage", "मीरा देवी! पापा का बदला, आज!"),
    "tr_15": ("sheru_narr", "पर कहानी यहीं ख़त्म नहीं... समंदर पार से कोई और आ रहा है।"),
}


def main():
    from parler_tts import ParlerTTSForConditionalGeneration
    from transformers import AutoTokenizer
    dev = "mps" if torch.backends.mps.is_available() else "cpu"
    name = "ai4bharat/indic-parler-tts"
    model = ParlerTTSForConditionalGeneration.from_pretrained(name).to(dev)
    tok = AutoTokenizer.from_pretrained(name)
    dtok = AutoTokenizer.from_pretrained(model.config.text_encoder._name_or_path)
    sr = model.config.sampling_rate
    only = set(a for a in sys.argv[1:] if not a.startswith("--"))
    for key, (who, text) in HI.items():
        if only and key not in only:
            continue
        desc, pitch, fx = CAST[who]
        os.makedirs(os.path.join(TAKES, key), exist_ok=True)
        lens = []
        for take in range(3):
            torch.manual_seed(101 + take * 37)
            d = dtok(desc, return_tensors="pt").to(dev)
            p = tok(text, return_tensors="pt").to(dev)
            with torch.no_grad():
                audio = model.generate(input_ids=d.input_ids, attention_mask=d.attention_mask,
                                       prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask)
            x = np.atleast_1d(audio.cpu().numpy().squeeze().astype(np.float64))
            nz = np.where(np.abs(x) > 0.01)[0]
            if len(nz) == 0:
                continue
            x = x[max(0, nz[0] - int(0.05 * sr)): nz[-1] + int(0.15 * sr)]
            if pitch != 1.0:
                x = resample(x, pitch)
            x = process(x, sr, fx)
            x = x / (np.max(np.abs(x)) + 1e-9) * 0.89
            path = os.path.join(TAKES, key, "take%d.ogg" % take)
            sf.write(path, x.astype(np.float32), sr, format="OGG", subtype="VORBIS")
            lens.append((len(x) / sr, path))
        if not lens:
            print("FAIL", key, flush=True)
            continue
        lens.sort()
        pick = lens[len(lens) // 2]
        shutil.copy(pick[1], os.path.join(OUT, key + ".ogg"))
        print("VO", key, who, " ".join("%.1fs" % l for l, _ in lens), "-> " + os.path.basename(pick[1]), flush=True)


if __name__ == "__main__":
    main()
