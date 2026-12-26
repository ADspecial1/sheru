# Hindi voice-over with AI4Bharat Indic Parler-TTS (Apache-2.0, free for commercial use; gated: accept terms on HF + `hf auth login`).
# Run: ~/Tools/parler-venv/bin/python tools/gen_voices_parler.py [ids…]   → assets/audio/vo/<id>.ogg
# Replaces the Piper placeholders (tools/gen_voices.py keeps the master LINES list + FX chain).
import os, sys
import numpy as np
import soundfile as sf
import torch
from scipy import signal

sys.path.insert(0, os.path.dirname(__file__))
from gen_voices import LINES, process, resample  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/audio/vo")

# New lines (free roam story + PAISA BARSAAT). Our own writing.
LINES.update({
    "sheru_paisa": ("sheru", "बारिश देखी है? अब नोटों की बारिश देख! दब जा, दब जा... करोड़ करोड़ के नीचे!"),
    "rana_welcome": ("rana", "आ गया मेरा शेर! घर की रौनक लौट आई।"),
    "fam_rana_start": ("rana", "आ गया मेरा शेर! लिमो निकाल, गार्ड्स साथ ले... आज शहर देखेगा सिंह ख़ानदान का शेर कौन है।"),
    "fam_rana_win": ("rana", "शाबाश, बेटा। यह शहर तेरा है... बस इसे संभाल के रखना।"),
    "fam_vikrant_start": ("vikrant", "रेस लगाएगा, छोटे? गैराज से सोने की बिजली उठा... देखते हैं कौन तेज़ है।"),
    "fam_vikrant_win": ("vikrant", "हम्म... आज तू जीता, शेरू। अगली बार देखेंगे।"),
    "fam_vikrant_fail": ("vikrant", "हा हा! अभी भी बच्चा है तू। फिर आना।"),
    "raat_k1": ("karan", "आओ विक्रांत भाई। माल तैयार है... बस आपका इशारा चाहिए।"),
    "raat_v1": ("vikrant", "अभी नहीं। पापा का फ़ैसला आने दे। फिर देखेंगे ताज किसका है।"),
    "raat_k2": ("karan", "और शेरू? वो रास्ते में आया तो?"),
    "raat_v2": ("vikrant", "शेरू मेरा भाई है। उससे दूर रहना, करण। समझा?"),
    "raat_k3": ("karan", "भाई... हा हा। देखते हैं कब तक।"),
    "party_r1": ("rana", "आज मेरा जन्मदिन है... और आज एक फ़ैसला भी होगा।"),
    "party_r2": ("rana", "सिंह निवास का अगला सरदार वही बनेगा जिसकी दहाड़ सबसे बुलंद हो।"),
    "party_v1": ("vikrant", "तो हो जाए, छोटे? देखते हैं किसकी दहाड़ में दम है।"),
    "party_rwin": ("rana", "जो लायक होगा, ताज उसका... आज मेरा शेर जीता।"),
    "party_rlose": ("rana", "विक्रांत की दहाड़ बुलंद थी... पर ताज सिर्फ़ दहाड़ से नहीं मिलता।"),
    "party_vwin": ("vikrant", "...मुबारक हो, भाई।"),
    "party_vlose": ("vikrant", "देखा, छोटे? अभी सीख।"),
    "party_meera": ("meera", "अब अपना हक़ ख़ुद ले, विक्रांत।"),
    # v0.14: street life, Dubey Cars, built-in story "Sheher Ka Sultan" (st_*)
    "gang_panga": ("rhino", "तेरी इतनी हिम्मत? मारो इसे!"),
    "gang_khatam": ("sheru", "अगली बार सोच समझ के पंगा लेना।"),
    "cop_ruk": ("cop", "रुक जा! पुलिस! भागने की कोशिश मत करना!"),
    "cop_pakda": ("cop", "पकड़ लिया! चल, थाने चल।"),
    "cop_azaad": ("cop", "जा, आज़ाद है। शरीफ़ बन के रहना।"),
    "dealer_hi": ("leopard", "आइए शेरू भाई! दुबे कार्स में आपका स्वागत है।"),
    "car_bought": ("leopard", "मुबारक हो! अब ये गाड़ी आपकी है।"),
    "pool_party": ("sheru", "पार्टी शुरू! आज सिंह निवास में धमाल होगा!"),
    "st_s1": ("sheru", "आज कुछ नया चाहिए। कुछ तेज़। कुछ सोना।"),
    "st_s2": ("leopard", "आइए शेरू भाई! शहर की सबसे तेज़ गाड़ियाँ यहीं मिलती हैं।"),
    "st_s3": ("leopard", "पहले टेस्ट ड्राइव। ताज टावर तक जाके दिखाओ!"),
    "st_s4": ("sheru", "गाड़ी अच्छी है। पर शेर की रफ़्तार अलग होती है।"),
    "st_s5": ("leopard", "शेरू भाई, गीदड़ गैंग मेरी दुकान से हफ़्ता माँगती है!"),
    "st_s6": ("sheru", "इस शहर में हफ़्ता सिर्फ़ शेर की इज़्ज़त का चलता है।"),
    "st_s7": ("sheru", "आज की कहानी ख़त्म। कल नई कहानी।"),
    # v0.15: Zara (snow leopard, teen-safe)
    "zara_hi": ("zara", "हाय! तुम ही हो वो मशहूर शेरू? सुना है शहर तुमसे डरता है... मुझे तो नहीं लगता।"),
    "zara_t1": ("zara", "अच्छा जी? बातें तो बड़ी मीठी करते हो।"),
    "zara_t2": ("zara", "हम्म... ये सूट तुम पर अच्छा लगता है।"),
    "zara_t3": ("zara", "बस बस, ज़्यादा तारीफ़ मत करो, शर्मा जाऊँगी।"),
    "zara_gift": ("zara", "वाह! ये मेरे लिए? थैंक यू, शेरू!"),
    "zara_drive": ("zara", "चलो लंबी ड्राइव पर! पर ध्यान से चलाना, हीरो।"),
    "zara_dinner": ("zara", "सिंह निवास में डिनर? वाह, आज तो शाही शाम है।"),
    "zara_dance": ("zara", "पूल पार्टी! चलो, डांस करते हैं!"),
    "zara_taaj": ("zara", "ताज टावर से शहर की रोशनी देखनी है... चलोगे?"),
    "zara_date_end": ("zara", "आज का दिन बहुत अच्छा था। थैंक यू, शेरू।"),
    "zara_jealous": ("zara", "तुम आजकल मुझे भूल गए हो, शेरू!"),
    "zara_paisa": ("zara", "शो-ऑफ़! पर मानना पड़ेगा, स्टाइल तो है।"),
    "zara_stunt": ("zara", "वाह! क्या जंप था!"),
    "zara_follow": ("zara", "चलो, आज मैं तुम्हारे साथ घूमूँगी।"),
    "zara_bye": ("zara", "ठीक है, बाद में मिलते हैं!"),
    # v0.17: turf wars
    "turf_start": ("sheru", "आज से ये इलाका शेर का है! आ जाओ सब के सब!"),
    "turf_boss": ("rhino", "मेरे इलाके में घुसने की हिम्मत? अब देख तेरा क्या हाल करता हूँ!"),
    "turf_win": ("sheru", "झंडा गाड़ दो! ये अड्डा अब सिंह निवास का है।"),
    "turf_attack": ("sheru", "मेरे अड्डे पर हमला? अभी आता हूँ!"),
    "turf_lost": ("sheru", "अड्डा हाथ से गया... पर शेर वापस आएगा।"),
    "sultan": ("narrator", "पूरा शहर अब एक ही नाम लेता है... शेरू! शहर का सुल्तान!"),
})

# Voice per character: Parler description (named Hindi speakers keep identity stable), pitch factor, FX.
CAST = {
    "sheru": ("Rohit speaks with a confident, energetic and swaggering tone at a moderate pace, with a slightly deep voice. The recording is very clear and close-up with no background noise.", 0.97, None),
    "rana": ("Aman speaks slowly in a deep, low-pitched, warm and authoritative voice, like an old king. The recording is very clear and close-up with no background noise.", 0.9, "verb"),
    "vikrant": ("Aman speaks in a cold, calm and controlled voice with a hint of menace, at a moderate pace. The recording is very clear and close-up with no background noise.", 1.0, None),
    "karan": ("Rohit speaks in a sly, mocking and slightly nasal voice, quickly. The recording is very clear and close-up with no background noise.", 1.08, "sly"),
    "meera": ("Divya speaks softly in a low, slow, whispering and calculating voice. The recording is very clear and close-up with no background noise.", 0.97, "verb"),
    "narrator": ("Aman speaks slowly in a deep, dramatic and expressive voice, like a film trailer narrator. The recording is very clear with no background noise.", 0.95, "verb"),
    "announcer": ("Rohit shouts loudly and excitedly in a high-energy voice, fast. The recording is very clear with no background noise.", 1.0, "announcer"),
    "hyena": ("Rohit speaks in a cackling, mocking, high-pitched voice, quickly.", 1.15, "sly"),
    "jackal": ("Rohit speaks in a quick, sneaky and taunting voice.", 1.1, "sly"),
    "rhino": ("Aman speaks in a very deep, slow, heavy and angry voice.", 0.85, None),
    "leopard": ("Aman speaks in a sharp, cold and disciplined voice, like a soldier.", 1.0, None),
    "zara": ("Divya speaks in a sweet, soft, cute and playful young voice with a smile, slightly high-pitched, at a moderate pace. The recording is very clear and close-up with no background noise.", 1.05, None),
    "chota": ("Divya speaks in a cheerful, cute, high-pitched and excited voice, like a small boy, quickly. The recording is very clear and close-up with no background noise.", 1.18, None),
    "naag": ("Rohit speaks slowly in a hissing, sly, cold and menacing voice, stretching the s sounds. The recording is very clear and close-up with no background noise.", 1.04, "sly"),
    "bhalu": ("Aman speaks in a very deep, rough, booming and loud voice, like a big gangster boss. The recording is very clear and close-up with no background noise.", 0.82, None),
    "sarpanch": ("Aman speaks slowly in an old, warm, worried and pleading voice, like a village elder. The recording is very clear and close-up with no background noise.", 0.93, None),
    "sheru_rage": ("Rohit shouts in a very aggressive, bold, deep and powerful voice, angry and fast, like an action film hero, speaking very fast with rapid-fire delivery. The recording is very clear and close-up with no background noise.", 0.93, None),
    "cop": ("Aman speaks loudly in a stern, commanding voice, like a police inspector. The recording is very clear with no background noise.", 0.95, None),
    "atc": ("Aman speaks calmly and clearly in a professional, steady voice at a moderate pace, like an air traffic controller on the radio. The recording is very clear with no background noise.", 1.0, None),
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
    from vo_hindi import HI as _HI   # Hindi text for the newer keys
    LINES.update(_HI)
    from vo_saap_bhalu import HI as _SB   # Act 2: Saap Aur Bhalu
    LINES.update(_SB)
    from vo_villages import HI as _VG   # Shapua / Bhalu Gaon villagers
    LINES.update(_VG)
    from vo_paisa import HI as _PA   # cash throw lines
    LINES.update(_PA)
    from vo_intro import HI as _IN   # app-start intro rage line
    LINES.update(_IN)
    from vo_air import HI as _AIR   # SHER-1 airport ATC radio lines
    LINES.update(_AIR)
    from vo_g15 import HI as _G15, CAST as _G15C   # G15 batch: rivals/hospital/story + stores + police
    LINES.update(_G15)
    CAST.update(_G15C)
    if "--g15" in sys.argv:   # only the G15 ids, and never overwrite a file that already exists
        only = set(_G15)
    from vo_radio import HI as _RAD, CAST as _RADC   # G3 SHER FM: RJ + talk/ads
    LINES.update(_RAD)
    CAST.update(_RADC)
    if "--radio" in sys.argv:
        only = set(_RAD)
    from vo_h2 import H2   # Chota Sheru, the truce scene, BHAI call
    LINES.update(H2)
    if "--en" in sys.argv:   # English voice set (tools/vo_english.py)
        from vo_english import EN
        LINES.clear()
        LINES.update(EN)
    os.makedirs(OUT, exist_ok=True)
    for key, (who, text) in LINES.items():
        if only and key not in only:
            continue
        if ("--g15" in sys.argv or "--radio" in sys.argv) and os.path.exists(os.path.join(OUT, key + ".ogg")):
            print("SKIP (exists)", key, flush=True)
            continue
        desc, pitch, fx = CAST.get(who, CAST["sheru"])
        x = None
        for attempt in range(3):   # very short lines sometimes come back empty: retry with another seed
            torch.manual_seed(7 + attempt * 11)
            d = dtok(desc, return_tensors="pt").to(dev)
            p = tok(text if attempt == 0 else text + " ...", return_tensors="pt").to(dev)
            with torch.no_grad():
                audio = model.generate(input_ids=d.input_ids, attention_mask=d.attention_mask,
                                       prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask)
            y = np.atleast_1d(audio.cpu().numpy().squeeze().astype(np.float64))
            if y.size > sr * 0.25:
                x = y
                break
        if x is None:
            print("FAIL", key, flush=True)
            continue
        # trim silence, pitch, FX, normalise (-1 dBFS peak)
        nz = np.where(np.abs(x) > 0.01)[0]
        if len(nz):
            x = x[max(0, nz[0] - int(0.05 * sr)): nz[-1] + int(0.15 * sr)]
        if pitch != 1.0:
            x = resample(x, pitch)
        x = process(x, sr, fx)
        x = x / (np.max(np.abs(x)) + 1e-9) * 0.89
        sf.write(os.path.join(OUT, key + ".ogg"), x.astype(np.float32), sr, format="OGG", subtype="VORBIS")
        print("VO", key, who, "%.1fs" % (len(x) / sr), flush=True)


if __name__ == "__main__":
    main()
