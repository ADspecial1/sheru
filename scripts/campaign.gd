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
	"panther": {"fur": Color(0.05, 0.05, 0.06), "suit": Color(0.2, 0.05, 0.3), "accent": Color(1.0, 0.78, 0.25)},
	"meera":   {"fur": Color(0.05, 0.05, 0.06), "suit": Color(0.5, 0.02, 0.05), "accent": Color(1.0, 0.78, 0.25)},
}

const STAGES := [
	{
		"title": "GALI KE KUTTE",
		"after": ["HYENA CHAMCHA", "\"We only collect, Sheru... the Jackals keep the money!\""],
		"arena": "street_night",
		"pre": "Rana Singh's ashes are barely cold... and Karan's hyenas are already squeezing protection money out of Old Rudrapur. Sheru walks out alone. First, teach these street dogs a lesson.",
		"reward": 400,
		"enemies": [
			{"kind": "hyena", "name": "HYENA GUNDA", "hp": 55, "dmg": 0.55, "speed": 2.6, "ai": {"aggr": 0.25, "block": 0.05, "react": 0.2, "combo": 0.0, "kick": 0.15, "dodge": 0.0}},
			{"kind": "hyena", "name": "HYENA GUNDA", "hp": 60, "dmg": 0.6, "speed": 2.7, "ai": {"aggr": 0.3, "block": 0.1, "react": 0.25, "combo": 0.1, "kick": 0.2, "dodge": 0.0}},
			{"kind": "hyena", "name": "HYENA CHAMCHA", "hp": 70, "dmg": 0.65, "speed": 2.8, "ai": {"aggr": 0.35, "block": 0.15, "react": 0.3, "combo": 0.15, "kick": 0.25, "dodge": 0.05}},
		],
	},
	{
		"title": "JACKAL GANG",
		"after": ["JACKAL SARDAR", "\"Karan's goods... the warehouse... rhinos guard it!\""],
		"arena": "market",
		"pre": "The hyenas ran, but word reached the Jackal Gang. They are sly, fast, and they strike from behind. Their hideout is in the vegetable market.",
		"reward": 650,
		"enemies": [
			{"kind": "jackal", "name": "JACKAL CHOR", "hp": 70, "dmg": 0.7, "speed": 3.4, "ai": {"aggr": 0.4, "block": 0.15, "react": 0.4, "combo": 0.2, "kick": 0.3, "dodge": 0.15}},
			{"kind": "jackal", "name": "JACKAL CHOR", "hp": 75, "dmg": 0.75, "speed": 3.5, "ai": {"aggr": 0.45, "block": 0.2, "react": 0.45, "combo": 0.25, "kick": 0.3, "dodge": 0.2}},
			{"kind": "jackal", "name": "JACKAL SARDAR", "hp": 95, "dmg": 0.85, "speed": 3.6, "ai": {"aggr": 0.5, "block": 0.25, "react": 0.5, "combo": 0.35, "kick": 0.35, "dodge": 0.25}},
		],
	},
	{
		"title": "GODOWN KE HAATHI",
		"after": ["RHINO BOUNCER", "\"Boss Karan is inside. He is waiting for you.\""],
		"arena": "warehouse",
		"pre": "The Jackal Chief talked: 'Karan's goods are in the Industrial Zone warehouse.' Rhino bouncers guard it. Slow, but one punch breaks bones.",
		"reward": 900,
		"enemies": [
			{"kind": "rhino", "name": "RHINO BOUNCER", "hp": 140, "dmg": 1.2, "speed": 2.0, "ai": {"aggr": 0.35, "block": 0.3, "react": 0.35, "combo": 0.1, "kick": 0.4, "dodge": 0.0}},
			{"kind": "rhino", "name": "RHINO BOUNCER", "hp": 160, "dmg": 1.3, "speed": 2.1, "ai": {"aggr": 0.4, "block": 0.35, "react": 0.4, "combo": 0.15, "kick": 0.45, "dodge": 0.0}},
		],
	},
	{
		"title": "BOSS: KARAN — HYENA KING", "after": ["KARAN", "\"I only held the knife. The order came from your own house.\""], "taunt": "\"Karan! Aaj tera hisaab hoga!\"",
		"arena": "warehouse",
		"pre": "Inside the warehouse, Karan sits on a pile of cash. The same hyena who stabbed Rana Singh in the back. 'Your father stared at me like that too, Sheru... then he fell.' REVENGE.",
		"reward": 1500,
		"boss": true,
		"enemies": [
			{"kind": "karan", "base": "hyena", "name": "KARAN", "hp": 230, "dmg": 1.0, "speed": 3.6, "ai": {"aggr": 0.6, "block": 0.4, "react": 0.6, "combo": 0.5, "kick": 0.35, "dodge": 0.25}},
		],
	},
	{
		"title": "CHEETAH SQUAD",
		"after": ["LEOPARD ELITE", "\"Your brother is in the courtyard. He said: let Sheru come.\""],
		"arena": "mansion_gate",
		"pre": "With his last breath Karan told the truth: 'The order... came from Singh Mansion.' Sheru goes home. Vikrant's private Leopard Elite guard the gate. His brother has called in his army.",
		"reward": 1800,
		"enemies": [
			{"kind": "leopard", "name": "LEOPARD ELITE", "hp": 150, "dmg": 1.05, "speed": 4.0, "ai": {"aggr": 0.6, "block": 0.45, "react": 0.65, "combo": 0.45, "kick": 0.4, "dodge": 0.35}},
			{"kind": "leopard", "name": "LEOPARD ELITE", "hp": 165, "dmg": 1.1, "speed": 4.1, "ai": {"aggr": 0.65, "block": 0.5, "react": 0.7, "combo": 0.5, "kick": 0.4, "dodge": 0.4}},
		],
	},
	{
		"title": "FINAL: VIKRANT — KHOON KA BHAI", "after": ["VIKRANT", "\"Enough, brother... hear the truth first.\""], "taunt": "\"Aaja Vikrant... tujhe batata hoon!\"",
		"arena": "mansion_night",
		"pre": "In the courtyard of Singh Mansion, before their father's portrait, stands Vikrant. 'You were my brother, Sheru... but only one of us can wear the crown.' One blood. One house. Tonight it ends.",
		"reward": 3000,
		"boss": true,
		"chapter_end": true,
		"enemies": [
			{"kind": "tiger", "name": "VIKRANT", "hp": 280, "dmg": 1.0, "speed": 3.9, "ai": {"aggr": 0.65, "block": 0.55, "react": 0.75, "combo": 0.55, "kick": 0.4, "dodge": 0.35}, "rage_phase": true},
		],
	},
	# ---------------- CHAPTER 2: THE REAL ENEMY
	{
		"chapter": 2,
		"title": "PANTHER SHADOWS",
		"after": ["PANTHER BLADE", "\"The Queen's gold pays Bhairav. The harbour is his.\""],
		"arena": "harbour_night",
		"pre": "Two brothers, one oath: Meera Devi pays for Papa. Vikrant tracks her gold to Harbour City, where black panthers slip out of the shadows. Her private army has arrived. 'Call me once in every round, bhai,' says Vikrant. 'I will come.'",
		"reward": 2200,
		"enemies": [
			{"kind": "panther", "name": "PANTHER SCOUT", "hp": 150, "dmg": 1.05, "speed": 4.3, "ai": {"aggr": 0.6, "block": 0.4, "react": 0.7, "combo": 0.45, "kick": 0.45, "dodge": 0.45}},
			{"kind": "panther", "name": "PANTHER SCOUT", "hp": 160, "dmg": 1.1, "speed": 4.4, "ai": {"aggr": 0.65, "block": 0.45, "react": 0.7, "combo": 0.5, "kick": 0.45, "dodge": 0.45}},
			{"kind": "panther", "name": "PANTHER BLADE", "hp": 185, "dmg": 1.15, "speed": 4.5, "ai": {"aggr": 0.7, "block": 0.5, "react": 0.75, "combo": 0.55, "kick": 0.5, "dodge": 0.5}},
		],
	},
	{
		"chapter": 2,
		"title": "BOSS: THE SMUGGLER KING", "after": ["BHAIRAV", "\"The ledger... the Sand Fort... she is taking everything!\""], "taunt": "\"Bhairav, tera maal aur tu, dono doobenge!\"",
		"arena": "harbour_night",
		"pre": "Behind the panthers stands Bhairav, a giant rhino who runs every crate in and out of Harbour City. Meera pays him in gold. 'The lion's son? Meera said you'd come crying for your daddy.'",
		"reward": 3000,
		"boss": true,
		"enemies": [
			{"kind": "rhino", "name": "BHAIRAV", "hp": 360, "dmg": 1.45, "speed": 2.6, "ai": {"aggr": 0.6, "block": 0.55, "react": 0.6, "combo": 0.35, "kick": 0.55, "dodge": 0.1}, "rage_phase": true, "rage_text": ["BHAIRAV IS FURIOUS", "\"I'll sink you with the cargo!\""]},
		],
	},
	{
		"chapter": 2,
		"title": "DESERT RAIDERS",
		"after": ["PANTHER CAPTAIN", "\"Shamsher stands at the gate. No one passes him.\""],
		"arena": "fort_desert",
		"pre": "Bhairav's ledger points west: Meera is stripping the Sand Fort of the Singh family gold. Jackal raiders on the dunes stand between Sheru and his father's treasure.",
		"reward": 2600,
		"enemies": [
			{"kind": "jackal", "name": "DUNE RAIDER", "hp": 170, "dmg": 1.15, "speed": 4.6, "ai": {"aggr": 0.7, "block": 0.45, "react": 0.75, "combo": 0.55, "kick": 0.5, "dodge": 0.55}},
			{"kind": "jackal", "name": "DUNE RAIDER", "hp": 180, "dmg": 1.2, "speed": 4.7, "ai": {"aggr": 0.72, "block": 0.5, "react": 0.78, "combo": 0.6, "kick": 0.5, "dodge": 0.55}},
			{"kind": "panther", "name": "PANTHER CAPTAIN", "hp": 210, "dmg": 1.25, "speed": 4.6, "ai": {"aggr": 0.75, "block": 0.55, "react": 0.8, "combo": 0.6, "kick": 0.5, "dodge": 0.5}},
		],
	},
	{
		"chapter": 2,
		"title": "BOSS: GUARDIAN OF THE FORT", "after": ["SHAMSHER", "\"You fight like your father. Go north, before she does.\""], "taunt": "\"Shamsher, sher se panga mat le!\"",
		"arena": "fort_desert",
		"pre": "At the fort gate waits Shamsher, Meera's champion, a golden leopard who never lost a duel. 'Turn back, little lion. Your father's gold already belongs to the Queen.'",
		"reward": 3600,
		"boss": true,
		"enemies": [
			{"kind": "leopard", "name": "SHAMSHER", "hp": 330, "dmg": 1.3, "speed": 4.8, "ai": {"aggr": 0.75, "block": 0.65, "react": 0.85, "combo": 0.65, "kick": 0.55, "dodge": 0.55}, "rage_phase": true, "rage_text": ["SHAMSHER UNLEASHED", "\"No one has ever beaten me!\""]},
		],
	},
	{
		"chapter": 2,
		"title": "PINE HILLS AMBUSH",
		"after": ["PANTHER ELITE", "\"She sits on your father's throne... waiting.\""],
		"arena": "pine_forest",
		"pre": "With the gold safe, Sheru heads north, but Meera knew he would. Her elite panthers drop from the pine trees. Vikrant has held the ridge all night, alone. 'You took your time, bhai. Leave some for me.'",
		"reward": 3200,
		"enemies": [
			{"kind": "panther", "name": "PANTHER ELITE", "hp": 210, "dmg": 1.3, "speed": 4.8, "ai": {"aggr": 0.75, "block": 0.6, "react": 0.85, "combo": 0.65, "kick": 0.55, "dodge": 0.6}},
			{"kind": "panther", "name": "PANTHER ELITE", "hp": 220, "dmg": 1.35, "speed": 4.9, "ai": {"aggr": 0.78, "block": 0.6, "react": 0.85, "combo": 0.7, "kick": 0.55, "dodge": 0.6}},
			{"kind": "panther", "name": "PANTHER ELITE", "hp": 235, "dmg": 1.4, "speed": 5.0, "ai": {"aggr": 0.8, "block": 0.65, "react": 0.88, "combo": 0.7, "kick": 0.6, "dodge": 0.6}},
		],
	},
	{
		"chapter": 2,
		"title": "FINAL: MEERA DEVI — PANTHER QUEEN", "taunt": "\"Meera Devi... Papa ka badla, aaj!\"",
		"arena": "throne_room",
		"pre": "Side by side, the brothers storm Singh Mansion, where Meera Devi sits on Papa's throne. 'You two were always so easy to turn against each other. Tonight the Panther Queen takes the crown for good.'",
		"reward": 6000,
		"boss": true,
		"final": true,
		"enemies": [
			{"kind": "meera", "name": "MEERA DEVI", "hp": 420, "dmg": 1.4, "speed": 5.0, "ai": {"aggr": 0.8, "block": 0.7, "react": 0.9, "combo": 0.75, "kick": 0.6, "dodge": 0.65}, "rage_phase": true, "rage_text": ["THE PANTHER QUEEN RISES", "\"This crown was always mine!\""]},
		],
	},
]

const CHAPTERS := {1: "CHAPTER 1  •  BADLA KI SHURUAAT", 2: "CHAPTER 2  •  THE REAL ENEMY"}

const ENDING := "Meera Devi falls, and her panther army scatters into the night. The brothers stand together under Papa's portrait. Vikrant kneels: 'The crown is yours, Sheru.' Sheru pulls him up. 'It's ours, bhai. Singh Mansion has one family again.' But far across the sea, a ship with black sails turns towards the island... CHAPTER 3 COMING SOON."
