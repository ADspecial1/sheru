class_name Campaign
## Chapter 1: BADLA KI SHURUAAT — 6 stages, troops get stronger, two bosses.
## Enemy stats: hp, dmg (multiplier), speed (m/s), ai {aggr, block, react, combo, kick, dodge}

const KINDS := {
	"hyena":   {"fur": Color(0.62, 0.55, 0.42), "suit": Color(0.2, 0.22, 0.18), "accent": Color(0.7, 0.6, 0.1)},
	"jackal":  {"fur": Color(0.78, 0.6, 0.38), "suit": Color(0.35, 0.15, 0.12), "accent": Color(0.9, 0.9, 0.9)},
	"rhino":   {"fur": Color(0.55, 0.55, 0.58), "suit": Color(0.15, 0.2, 0.3), "accent": Color(0.9, 0.5, 0.1)},
	"karan":   {"fur": Color(0.5, 0.45, 0.35), "suit": Color(0.08, 0.08, 0.08), "accent": Color(0.85, 0.1, 0.1)},
	"leopard": {"fur": Color(0.95, 0.78, 0.35), "suit": Color(0.1, 0.1, 0.12), "accent": Color(1.0, 0.78, 0.25)},
	"tiger":   {"fur": Color(0.95, 0.5, 0.12), "suit": Color(0.92, 0.92, 0.95), "accent": Color(0.1, 0.1, 0.1)},
}

const STAGES := [
	{
		"title": "GALI KE KUTTE",
		"arena": "street_night",
		"pre": "Bade Sarkar ki chita abhi thandi bhi nahi hui... aur Karan ke hyenas Old Rudrapur ki galiyon mein hafta vasool rahe hain. Sheru akela nikla hai. Pehle in chhote kutton ko sabak sikhao.",
		"reward": 400,
		"enemies": [
			{"kind": "hyena", "name": "HYENA GUNDA", "hp": 55, "dmg": 0.55, "speed": 2.6, "ai": {"aggr": 0.25, "block": 0.05, "react": 0.2, "combo": 0.0, "kick": 0.15, "dodge": 0.0}},
			{"kind": "hyena", "name": "HYENA GUNDA", "hp": 60, "dmg": 0.6, "speed": 2.7, "ai": {"aggr": 0.3, "block": 0.1, "react": 0.25, "combo": 0.1, "kick": 0.2, "dodge": 0.0}},
			{"kind": "hyena", "name": "HYENA CHAMCHA", "hp": 70, "dmg": 0.65, "speed": 2.8, "ai": {"aggr": 0.35, "block": 0.15, "react": 0.3, "combo": 0.15, "kick": 0.25, "dodge": 0.05}},
		],
	},
	{
		"title": "JACKAL GANG",
		"arena": "market",
		"pre": "Hyenas bhaag gaye — par khabar Jackal Gang tak pahunch gayi. Yeh chalaak hain, tez hain, aur peeche se vaar karte hain. Sabzi mandi mein inka adda hai.",
		"reward": 650,
		"enemies": [
			{"kind": "jackal", "name": "JACKAL CHOR", "hp": 70, "dmg": 0.7, "speed": 3.4, "ai": {"aggr": 0.4, "block": 0.15, "react": 0.4, "combo": 0.2, "kick": 0.3, "dodge": 0.15}},
			{"kind": "jackal", "name": "JACKAL CHOR", "hp": 75, "dmg": 0.75, "speed": 3.5, "ai": {"aggr": 0.45, "block": 0.2, "react": 0.45, "combo": 0.25, "kick": 0.3, "dodge": 0.2}},
			{"kind": "jackal", "name": "JACKAL SARDAR", "hp": 95, "dmg": 0.85, "speed": 3.6, "ai": {"aggr": 0.5, "block": 0.25, "react": 0.5, "combo": 0.35, "kick": 0.35, "dodge": 0.25}},
		],
	},
	{
		"title": "GODOWN KE HAATHI",
		"arena": "warehouse",
		"pre": "Jackal Sardar ne naam ugla: 'Karan ka maal Industrial Zone ke godown mein hai.' Wahan pehra dete hain Rhino bouncers — dheere, par ek ghoonsa haddi tod de.",
		"reward": 900,
		"enemies": [
			{"kind": "rhino", "name": "RHINO BOUNCER", "hp": 140, "dmg": 1.2, "speed": 2.0, "ai": {"aggr": 0.35, "block": 0.3, "react": 0.35, "combo": 0.1, "kick": 0.4, "dodge": 0.0}},
			{"kind": "rhino", "name": "RHINO BOUNCER", "hp": 160, "dmg": 1.3, "speed": 2.1, "ai": {"aggr": 0.4, "block": 0.35, "react": 0.4, "combo": 0.15, "kick": 0.45, "dodge": 0.0}},
		],
	},
	{
		"title": "BOSS: KARAN — HYENA KING",
		"arena": "warehouse",
		"pre": "Godown ke andar, paison ke dher par baitha hai Karan. Wahi hyena jisne Bade Sarkar par peeche se vaar kiya tha. 'Tera baap bhi aise hi ghoorta tha, Sheru... phir gira.' BADLA.",
		"reward": 1500,
		"boss": true,
		"enemies": [
			{"kind": "karan", "base": "hyena", "name": "KARAN", "hp": 230, "dmg": 1.0, "speed": 3.6, "ai": {"aggr": 0.6, "block": 0.4, "react": 0.6, "combo": 0.5, "kick": 0.35, "dodge": 0.25}},
		],
	},
	{
		"title": "CHEETAH SQUAD",
		"arena": "mansion_gate",
		"pre": "Karan ne marte marte sach bataya: 'Hukum... Singh Niwas se aaya tha.' Sheru ghar pahuncha. Gate par Vikrant ke private Leopard Elite khade hain. Bhai ne apni fauj bula li hai.",
		"reward": 1800,
		"enemies": [
			{"kind": "leopard", "name": "LEOPARD ELITE", "hp": 150, "dmg": 1.05, "speed": 4.0, "ai": {"aggr": 0.6, "block": 0.45, "react": 0.65, "combo": 0.45, "kick": 0.4, "dodge": 0.35}},
			{"kind": "leopard", "name": "LEOPARD ELITE", "hp": 165, "dmg": 1.1, "speed": 4.1, "ai": {"aggr": 0.65, "block": 0.5, "react": 0.7, "combo": 0.5, "kick": 0.4, "dodge": 0.4}},
		],
	},
	{
		"title": "FINAL: VIKRANT — KHOON KA BHAI",
		"arena": "mansion_night",
		"pre": "Singh Niwas ke aangan mein, Papa ki tasveer ke saamne, Vikrant khada hai. 'Tu mera bhai tha, Sheru... par taaj sirf ek ke sar pe hoga.' Ek hi khoon. Ek hi ghar. Aaj faisla hoga.",
		"reward": 3000,
		"boss": true,
		"final": true,
		"enemies": [
			{"kind": "tiger", "name": "VIKRANT", "hp": 280, "dmg": 1.0, "speed": 3.9, "ai": {"aggr": 0.65, "block": 0.55, "react": 0.75, "combo": 0.55, "kick": 0.4, "dodge": 0.35}, "rage_phase": true},
		],
	},
]

const ENDING := "Vikrant zameen par hai. Sheru ka panja hawa mein ruk jaata hai... Papa ki awaaz: 'Ghar bacha lena, sher.' Sheru haath neeche karta hai. 'Aaj nahi, bhai. Pehle sach.' — Par andhere mein Meera Devi muskura rahi thi... CHAPTER 2 JALD AA RAHA HAI."
