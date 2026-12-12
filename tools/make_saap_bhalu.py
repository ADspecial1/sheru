"""Act 2 'SAAP AUR BHALU' story pack → stories/saap_bhalu.json + Hindi voice lines (tools/vo_saap_bhalu.py).
English = on-screen subtitles; Hindi = voice (gen_voices_parler.py). Voice keys sp_saap_bhalu_<mission>_<step>.
Run: python3 tools/make_saap_bhalu.py"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = lambda who, en, hi, cast=None: {"do": "say", "who": who, "text": en, "_hi": hi, "_cast": cast or who.lower()}

M = [
 {"title": "Gaon Ki Pukaar", "hint": "Shapua Gaon, south-east", "reward": 2000000, "steps": [
   {"do": "wait", "secs": 0.1},   # the village already has its own Sarpanch at the chaupal (villages.gd)
   S("SHERU", "A letter from Shapua Gaon... the farmers are asking for help.", "शापुआ गाँव से चिट्ठी आई है... किसान मदद माँग रहे हैं।", "sheru"),
   {"do": "drive", "text": "Get a car"},
   {"do": "goto", "place": "SHAPUA CHAUPAL", "text": "Drive to the chaupal in Shapua Gaon"},
   S("SARPANCH JI", "Sheru beta, Naagraj and his Saap Gang have poisoned our village. Hafta from every farmer, our harvest stolen!", "शेरू बेटा, नागराज और उसकी साँप गैंग ने हमारे गाँव में ज़हर घोल दिया है। हर किसान से हफ़्ता, हमारी फ़सल लूट ली!", "sarpanch"),
   S("SARPANCH JI", "Nobody dares to stand against him. His bite has no cure.", "उसके ख़िलाफ़ कोई खड़ा नहीं होता। उसके डसने का कोई इलाज नहीं।", "sarpanch"),
   S("SHERU", "From today Shapua is under the lion's protection. Naagraj will pay for every grain.", "आज से शापुआ शेर की हिफ़ाज़त में है। नागराज हर दाने का हिसाब देगा।", "sheru"),
 ]},
 {"title": "Saap Ka Bil", "hint": "Shapua Talab at night", "reward": 3000000, "steps": [
   {"do": "night"},
   {"do": "goto", "place": "SHAPUA TALAB", "text": "The Saap Gang hides by Shapua Talab. Go there"},
   S("SHERU", "Hiding in the reeds like worms. Come out!", "सरकंडों में कीड़ों की तरह छुपे हो। बाहर निकलो!", "sheru"),
   {"do": "brawl", "place": "SHAPUA TALAB", "count": 5, "kind": "naag", "boss": "naag", "boss_name": "SAAP SIPAHI", "boss_hp": 5},
   {"do": "npc", "kind": "naag", "name": "NAAGRAJ", "place": "SHAPUA TALAB"},
   S("NAAGRAJ", "Ssss... you beat my little ones, lion. But a snake always comes back. Always.", "स्स्स... मेरे छोटों को हरा दिया, शेर। पर साँप हमेशा लौटता है। हमेशा।", "naag"),
   S("NAAGRAJ", "Bhalu Sardar and I will share your crown. Half each!", "भालू सरदार और मैं तेरा ताज बाँट लेंगे। आधा आधा!", "naag"),
   S("SHERU", "Two thieves can never share. Let's see how long your friendship lasts.", "दो चोर कभी बाँट नहीं सकते। देखते हैं तुम्हारी दोस्ती कितनी देर चलती है।", "sheru"),
   {"do": "day"},
 ]},
 {"title": "Bhalu Ka Ilaaka", "hint": "Bhalu Gaon mela, far east", "reward": 3000000, "steps": [
   {"do": "npc", "kind": "bhalu", "name": "BHALU SARDAR", "place": "BHALU MELA"},
   {"do": "drive", "text": "Get a car"},
   {"do": "goto", "place": "BHALU MELA", "text": "Drive east to the mela in Bhalu Gaon"},
   S("BHALU SARDAR", "A city lion in my forest? You have guts. Or no brain.", "मेरे जंगल में शहर का शेर? हिम्मत है तुझमें। या दिमाग़ नहीं है।", "bhalu"),
   S("SHERU", "I came to warn you. Naagraj says Bhalu Gaon will be his next. He calls you his pet bear.", "मैं तुझे आगाह करने आया हूँ। नागराज कहता है भालू गाँव अगला उसका होगा। तुझे अपना पालतू भालू बोलता है।", "sheru"),
   S("BHALU SARDAR", "PET?! That rope of a snake... I will tie him in a knot!", "पालतू?! वो रस्सी जैसा साँप... उसकी गाँठ बाँध दूँगा!", "bhalu"),
   S("BHALU SARDAR", "But don't think we are friends, lion. Bhalu bows to nobody.", "पर ये मत सोच कि हम दोस्त हैं, शेर। भालू किसी के आगे नहीं झुकता।", "bhalu"),
 ]},
 {"title": "Shahad Ki Chori", "hint": "Shahad Ghar, Bhalu Gaon", "reward": 4000000, "steps": [
   {"do": "sunset"},
   S("SHERU", "Naagraj is angry now. He will hit Bhalu where it hurts... the honey farm.", "नागराज अब गुस्से में है। वो भालू को वहीं मारेगा जहाँ दर्द हो... शहद घर।", "sheru"),
   {"do": "goto", "place": "SHAHAD GHAR", "text": "Get to the honey farm before the Saap Gang"},
   {"do": "brawl", "place": "SHAHAD GHAR", "count": 6, "kind": "naag", "boss": "naag", "boss_name": "SAAP SARDAR", "boss_hp": 6},
   {"do": "npc", "kind": "bhalu", "name": "BHALU SARDAR", "place": "SHAHAD GHAR"},
   S("BHALU SARDAR", "You saved my honey... from that snake. Hmm.", "तूने मेरा शहद बचाया... उस साँप से। हम्म।", "bhalu"),
   S("BHALU SARDAR", "Respect, lion. But in Bhalu Gaon only the strongest leads. Akhada. Tomorrow. You and me.", "इज़्ज़त है, शेर। पर भालू गाँव में सरदार वही जो सबसे ताक़तवर। अखाड़ा। कल। तू और मैं।", "bhalu"),
 ]},
 {"title": "Akhada Ka Dangal", "hint": "Jumbo Ka Akhada, Bhalu Gaon", "reward": 5000000, "steps": [
   {"do": "day"},
   {"do": "goto", "place": "JUMBO KA AKHADA", "text": "Go to the akhada in Bhalu Gaon"},
   S("BHALU SARDAR", "First my boys. Then me. Nobody has ever stood after my hug!", "पहले मेरे लड़के। फिर मैं। मेरी झप्पी के बाद आज तक कोई खड़ा नहीं हुआ!", "bhalu"),
   {"do": "brawl", "place": "JUMBO KA AKHADA", "count": 5, "kind": "bhalu", "boss": "bhalu", "boss_name": "BHALU SARDAR", "boss_hp": 9},
   {"do": "npc", "kind": "bhalu", "name": "BHALU SARDAR", "place": "JUMBO KA AKHADA"},
   S("BHALU SARDAR", "Haha... first time Bhalu is on the ground. You are a real king, Sheru.", "हाहा... पहली बार भालू ज़मीन पर है। तू असली राजा है, शेरू।", "bhalu"),
   S("BHALU SARDAR", "Bhalu Gaon stands with you. Now let's finish that snake together.", "भालू गाँव तेरे साथ है। अब उस साँप को मिलकर ख़त्म करते हैं।", "bhalu"),
   S("SHERU", "Lion and bear together. Naagraj, your time is up.", "शेर और भालू एक साथ। नागराज, तेरा वक़्त ख़त्म।", "sheru"),
 ]},
 {"title": "Naagraj Ka Ant", "hint": "Shapua Chaupal at night", "reward": 10000000, "steps": [
   {"do": "night"},
   {"do": "drive", "text": "Get a car"},
   {"do": "goto", "place": "SHAPUA CHAUPAL", "text": "Naagraj has taken the chaupal. End this"},
   S("NAAGRAJ", "Ssss... so the bear licks the lion's paws now? Then both of you will taste my poison!", "स्स्स... तो अब भालू शेर के पंजे चाटता है? तो दोनों मेरा ज़हर चखोगे!", "naag"),
   S("SHERU", "Your poison only works on the scared. Shapua is not scared any more.", "तेरा ज़हर सिर्फ़ डरपोकों पर चलता है। शापुआ अब नहीं डरता।", "sheru"),
   {"do": "brawl", "place": "SHAPUA CHAUPAL", "count": 7, "kind": "naag", "boss": "naag", "boss_name": "NAAGRAJ", "boss_hp": 12},
   {"do": "fireworks", "place": "SHAPUA CHAUPAL"},
   {"do": "wait", "secs": 0.1},   # the village already has its own Sarpanch at the chaupal (villages.gd)
   S("SARPANCH JI", "The snake is gone! Shapua is free! Sheru, you are our king!", "साँप चला गया! शापुआ आज़ाद है! शेरू, तुम हमारे राजा हो!", "sarpanch"),
   S("SHERU", "From the city to the forest... one jungle, one king.", "शहर से जंगल तक... एक जंगल, एक राजा।", "sheru"),
   {"do": "money", "amount": 5000000},
 ]},
]
hi = {}
for mi, m in enumerate(M):
    for si, s in enumerate(m["steps"]):
        if s.get("do") == "say":
            key = "sp_saap_bhalu_%d_%d" % (mi, si)
            s["voice"] = key
            hi[key] = (s.pop("_cast"), s.pop("_hi"))
json.dump({"title": "Saap Aur Bhalu", "missions": M}, open(os.path.join(ROOT, "stories/saap_bhalu.json"), "w"), ensure_ascii=False, indent=2)
with open(os.path.join(ROOT, "tools/vo_saap_bhalu.py"), "w") as f:
    f.write("# Hindi voice text for stories/saap_bhalu.json (generated by make_saap_bhalu.py)\nHI = {\n")
    for k, v in hi.items(): f.write(" %r: %r,\n" % (k, v))
    f.write("}\n")
print(len(M), "missions", len(hi), "voice lines")
