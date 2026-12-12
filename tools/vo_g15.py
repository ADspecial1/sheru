# G15 Hindi VO batch (one Parler run for every session). NEW ids only; nothing here may reuse an existing id.
#   ~/Tools/parler-venv/bin/python tools/gen_voices_parler.py --g15      → only these ids
# Takes (<id>_1.._3) use slightly different wording so the random pick really sounds different.
# Owners: G10 (rivals/hospital/story) = Graspify; shop_* = store session (stores.gd); pol_* = police session (street.gd).
HI = {
    # ---- G10: saap_bhalu.json additions
    "g10_sb_1": ("naag", "भाग, शेर, भाग! घर तक भाग। मेरे साँप तेरे बिस्तर तक पीछा करेंगे!"),
    "g10_sb_2": ("sheru", "जो भी साँप भेजेगा, नागराज... वो टोकरी में बंद होकर तेरे पास लौटेगा।"),
    "g10_sb_3": ("bhalu", "चारों तरफ़ देख, छोटे शेर। शहद, लकड़ी, ट्रक, सोना। मेरा जंगल एक दिन में उतना कमाता है, जितना तेरे बाप का महल एक साल में।"),
    "g10_sb_4": ("bhalu", "हा! साँप ख़त्म। अब इस जंगल में सिर्फ़ दो राजा हैं, शेरू... और जल्द ही, सिर्फ़ एक।"),
    # ---- G10: stories/bhalu_raj.json (sp_bhalu_raj_<mission>_<step>)
    "sp_bhalu_raj_0_1": ("sheru", "भालू सरदार का न्योता... सोने की थाली पे लिखा है। दिखावा!"),
    "sp_bhalu_raj_0_5": ("bhalu", "फ़ोन खोल, शेर। अमीरों की लिस्ट देख। नंबर वन कौन है? मैं! पच्चीस हज़ार करोड़!"),
    "sp_bhalu_raj_0_6": ("bhalu", "नागराज गया, अब पूरा जंगल मेरा। तेरा ताज टावर मैं ख़रीद रहा हूँ। बोल, कितने में?"),
    "sp_bhalu_raj_0_7": ("sheru", "सिंह निवास और ताज बिकाऊ नहीं हैं, भालू। दुनिया भर के शहद के बदले भी नहीं।"),
    "sp_bhalu_raj_0_8": ("bhalu", "तो मैं हर ट्रक, हर गुंडा, हर सड़क ख़रीद लूँगा... और तेरा ऐसा शिकार करूँगा कि अस्पताल वाले तुझे नाम से पहचानेंगे!"),
    "sp_bhalu_raj_0_11": ("sheru", "पच्चीस हज़ार करोड़, और फिर भी लड़ने दूसरों को भेजता है। ठीक है... खेलते हैं।"),
    "sp_bhalu_raj_1_0": ("sheru", "भालू सेना ने ताज टावर पे क़ब्ज़ा कर लिया! मेरे शहर में?!"),
    "sp_bhalu_raj_1_4": ("bhalu", "हाहा! वो तो मेरी रेज़गारी थी, शेर। इतना तो मैं हर हफ़्ते शहद पे उड़ा देता हूँ।"),
    "sp_bhalu_raj_1_5": ("sheru", "तू अपने पैसे गिनता रह, भालू। मैं तेरे आदमी गिन रहा हूँ।"),
    "sp_bhalu_raj_2_1": ("sheru", "भालू के लकड़ी वाले ट्रक डॉक्स पे उतर रहे हैं... और अंदर लकड़ी नहीं है।"),
    "sp_bhalu_raj_2_4": ("sheru", "ट्रक तो जाल थे... और काफ़िला आ रहा है!"),
    "sp_bhalu_raj_3_0": ("zara", "शेरू जी! भालू के आदमी अस्पताल के बाहर खड़े हैं। पूछ रहे हैं आप यहाँ किससे मिलने आते हैं!"),
    "sp_bhalu_raj_3_5": ("zara", "आपने यहाँ हर मरीज़ को बचा लिया। ध्यान रखिएगा, शेरू जी... हमारे पास एक ही शेर है।"),
    "sp_bhalu_raj_3_6": ("sheru", "आज भालू ने हर हद पार कर दी। कल मैं उसके जंगल में जाऊँगा।"),
    "sp_bhalu_raj_4_3": ("bhalu", "पंजों पे सोना! जंगल में फ़ौज! पच्चीस हज़ार करोड़! और तू सोचता है एक शेर मुझे रोकेगा?!"),
    "sp_bhalu_raj_4_4": ("sheru", "पैसा फ़ौज ख़रीद सकता है, भालू। दिल नहीं।"),
    "sp_bhalu_raj_4_10": ("bhalu", "इतना सारा पैसा... और तुझसे एक जीत भी नहीं ख़रीद पाया।"),
    "sp_bhalu_raj_4_11": ("sheru", "इज़्ज़त ख़रीदी नहीं जाती, भालू। कमाई जाती है। जंगल का राजा एक ही है।"),
    # ---- G10: ambush yells (rivals.gd, random take)
    "rv_bhalu_hunt_1": ("bhalu", "पकड़ो इस शेर को! भालू सरदार का हुक्म है!"),
    "rv_bhalu_hunt_2": ("bhalu", "आज तेरी दहाड़ बंद, शेरू! भालू सेना आ गई!"),
    "rv_bhalu_hunt_3": ("bhalu", "सरदार ने कहा है... शेर को सीधा अस्पताल पहुँचाओ!"),
    "rv_naag_hunt_1": ("naag", "स्स्स... नागराज के साँप आ गए, शेर!"),
    "rv_naag_hunt_2": ("naag", "भाग सकता है तो भाग! हम हर बिल से निकलेंगे!"),
    "rv_naag_hunt_3": ("naag", "घेर लो इसे! नागराज का हुक्म है!"),
    # ---- G10b: hospital (wasted.gd / hospital.gd)
    "hosp_doc_1": ("doctor", "शेरू भाई, एक और घूँसा पड़ता तो आपकी अयाल का हेयरस्टाइल ही बदल जाता! आराम से, शेर।"),
    "hosp_doc_2": ("doctor", "सब ठीक है, भाई। बस ईगो थोड़ा ज़ख़्मी है... वो हमने फ़्री में ठीक कर दिया।"),
    "hosp_doc_3": ("doctor", "इतनी जल्दी वापस? आपके लिए तो वीआईपी बेड रिज़र्व कर देते हैं!"),
    "hosp_dubey": ("leopard", "शेरू भाई का क्लेम? तुरंत पास! दुबे इंश्योरेंस, भाई का भरोसा!"),
    "hosp_nurse_heal": ("zara", "लीजिए शेरू भाई, एकदम फ़िट! अगली बार ध्यान से।"),
    # ---- G1 stores (store session wires them)
    "shop_kapda_hi_1": ("tailor", "आइए शेरू भाई! नया सूट, नया रुतबा!"),
    "shop_kapda_hi_2": ("tailor", "आइए आइए, शेरू भाई! नया सूट... नया रुतबा!"),
    "shop_kapda_buy_1": ("tailor", "ये रंग आप पे जचेगा, भाई! असली कपड़ा, असली शेर!"),
    "shop_kapda_buy_2": ("tailor", "वाह भाई वाह! ये रंग तो आप पे ही जचता है! असली कपड़ा, असली शेर!"),
    "shop_kapda_broke_1": ("tailor", "अरे भाई, पैसे थोड़े कम पड़ गए!"),
    "shop_kapda_broke_2": ("tailor", "अरे अरे भाई... पैसे थोड़े कम पड़ गए!"),
    "shop_khana_hi_1": ("dhaba", "आओ भाई, गरम खाना तैयार है!"),
    "shop_khana_hi_2": ("dhaba", "आओ आओ भाई! गरमा-गरम खाना तैयार है!"),
    "shop_khana_eat_1": ("dhaba", "पेट भर के खाओ, शेरू भाई! शेर को भूखा नहीं रहना चाहिए!"),
    "shop_khana_eat_2": ("dhaba", "खाओ भाई, पेट भर के! शेर भूखा अच्छा नहीं लगता!"),
    "shop_khana_feast_1": ("dhaba", "पूरी शाही दावत! राजा की तरह खाओ!"),
    "shop_khana_feast_2": ("dhaba", "शाही दावत लग गई! आज राजा की तरह खाओ, भाई!"),
    # ---- L14 police (police session wires them via street._say)
    "pol_vik_arrive": ("vikraal", "भाग, शेर, भाग। इस शहर में एक ही क़ानून चलता है... मेरा।"),
    "pol_vik_taunt_1": ("vikraal", "बस इतना ही? मेरी दादी इससे ज़ोर से मारती है।"),
    "pol_vik_taunt_2": ("vikraal", "विकराल से कोई नहीं बचता। कोई नहीं।"),
    "pol_vik_taunt_3": ("vikraal", "आज तेरे बाप का नाम भी तुझे नहीं बचाएगा।"),
    "pol_vik_nobribe": ("vikraal", "अपना पैसा अपने पास रख, शेरू। मुझे तेरी अयाल अपनी दीवार पे चाहिए।"),
    "pol_vik_lockup": ("vikraal", "बंद करो इसे। खाना नहीं। और रिश्वत भी नहीं... मेरे थाने में तो बिल्कुल नहीं।"),
    "pol_haw_bribe_1": ("hawaldar", "चाय-पानी हो गया... हमने तुम्हें देखा ही नहीं, शेरू।"),
    "pol_haw_bribe_2": ("hawaldar", "हें हें... चाय-पानी हो गया। हमने कुछ नहीं देखा, शेरू भाई।"),
    "pol_haw_jail": ("hawaldar", "पाँच लाख... दरवाज़ा तो कभी बंद था ही नहीं, साहब।"),
    "pol_haw_bail": ("hawaldar", "दस लाख... आपके दोस्त की ज़मानत मंज़ूर।"),
    "pol_ballu_help": ("ballu", "शेरू भाई! मुझे यहाँ से निकालो! तोड़ो, खोलो, या हवलदार को पैसे दो!"),
    "pol_ballu_run": ("ballu", "भाई! मुझे पता था तुम आओगे! अब भागो!"),
    "pol_ballu_thanks": ("ballu", "शुक्रिया, भाई! मेरी जान आपकी क़र्ज़दार है।"),
}

# New voices for this batch (added to gen_voices_parler.CAST): description, pitch factor, FX.
CAST = {
    "doctor": ("Aman speaks in a calm, friendly and slightly amused voice, like a witty doctor, at a moderate pace. The recording is very clear and close-up with no background noise.", 1.0, None),
    "tailor": ("Rohit speaks in a smooth, sweet and flattering voice, like an eager shopkeeper, quickly. The recording is very clear and close-up with no background noise.", 1.05, None),
    "dhaba": ("Aman speaks loudly in a warm, hearty and booming voice, like a cheerful dhaba owner. The recording is very clear and close-up with no background noise.", 0.9, None),
    "vikraal": ("Aman speaks slowly in a deep, cold, menacing and controlled voice, like a ruthless police inspector. The recording is very clear and close-up with no background noise.", 0.9, "verb"),
    "hawaldar": ("Rohit speaks in a lazy, sly and comic voice, slightly nasal, like a bribe-loving constable. The recording is very clear and close-up with no background noise.", 1.06, "sly"),
    "ballu": ("Aman speaks loudly in a big, warm, excited and friendly voice, like a giant wrestler buddy. The recording is very clear and close-up with no background noise.", 0.86, None),
}
