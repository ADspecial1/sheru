extends Node
## Zindagi: the money game that keeps the open world going after the gangs.
## - Cash is saved (Game.cash); new players start with ₹3 lakh: guns, cars and businesses are earned by playing.
## - KHEL KI KAMAI: every 10 minutes of real play pays, more each time in one sitting; a new day in a row pays too.
## - Businesses: buy once, earn every minute (also while the game is closed, up to 2 h; 2× with an ad).
## - AMEER LIST: 10 tycoons ranked by net worth (cash + cars + businesses); overtake them to reach #1.

const CarScript := preload("res://scripts/car.gd")
const START_CASH := 300000
const PLAY_SECS := 600.0
const PLAY_PAY := 10000          # × 1..6: the longer he plays in one sitting
const DAY_PAY := [25000, 50000, 75000, 100000, 150000, 200000, 300000]   # day 1..7 in a row
const OFFLINE_CAP_MIN := 120.0
## id: [name, price, income per minute, world position, area hint]
const BUSINESSES := {
	"chai":   ["SINGH CHAI (5 STALLS)", 5000000, 12500, Vector3(-60, 0, 20), "Tea stalls around the city"],
	"wash":   ["SHERU CAR WASH", 20000000, 50000, Vector3(140, 0, 20), "Next to Dubey Cars"],
	"cafe":   ["SHERU BEACH CAFE", 50000000, 125000, Vector3(-60, 0, 502), "Sheru Beach"],
	"office": ["TAAJ TOWER OFFICES", 200000000, 500000, Vector3(80, 0, -60), "Taaj Tower"],
	"resort": ["SONE KA TAPU RESORT", 500000000, 1250000, Vector3(1100, 0, -60), "Golden Island (across the bridge)"],
	"lodge":  ["PINE HILLS LODGE", 300000000, 750000, Vector3(-60, 0, -1880), "Pine Lake (north bridge)"],
	"fort_hotel": ["SAND FORT HERITAGE HOTEL", 1000000000, 2500000, Vector3(-1690, 0, 0), "Sand Fort (west bridge)"],
	"shipping": ["HARBOUR SHIPPING CO.", 5000000000, 10000000, Vector3(-200, 0, 1420), "Harbour City (south bridge)"],
}
## The rich list: [name, net worth]. Original characters.
const TYCOONS := [["CHHOTA SETH", 5000000], ["LOMDI LAL", 20000000], ["BHALU BUILDER", 60000000],
	["DUBEY SETH", 150000000], ["GAINDA GROUP", 400000000], ["KARAN KAPOOR", 900000000],
	["TAAJ GROUP", 2000000000], ["VIKRANT SINGH", 5000000000], ["BADE SARKAR", 12000000000], ["SAMUNDAR SAMRAT", 30000000000],
	["NAAGRAJ", 80000000000], ["BHALU SARDAR", 250000000000]]   # G10 rivals: Shapua's snake, then the bear (₹25,000 Cr, #1)

var fr
var offline_earned := 0
var _save_t := 0.0
var _income_t := 0.0
var _rank := -1
## Testing only: launch with `-- --rich` for endless money (not saved). Never on by default.
var RICH: bool = "--rich" in Game.args()
const RICH_CASH := 1000000000000   # ₹1 lakh crore


func setup(freeroam) -> void:
	fr = freeroam
	if Game.cash < 0:   # first run of the money game
		Game.cash = START_CASH if Game.roam_done.is_empty() and Game.garage.is_empty() else 20000000
	fr.money = Game.cash
	if RICH:
		fr.money = RICH_CASH
	# offline business income since the last session
	var now := Time.get_unix_time_from_system()
	if Game.last_seen > 0 and income_per_min() > 0:
		var mins := minf((now - Game.last_seen) / 60.0, OFFLINE_CAP_MIN)
		offline_earned = int(mins * income_per_min())
		if offline_earned > 0:
			fr.money += offline_earned
			fr.controls.offline_amt = offline_earned
	Game.last_seen = now
	_rank = rank()
	_day_pay()


var _play_t := 0.0
var _still_t := 0.0
var _sec := 0.0
var _play_at := Vector3.ZERO
var _sitting := 0


## A new day: pay, more for every day in a row (day 7 and later: the top amount).
func _day_pay() -> void:
	var today := int(Time.get_unix_time_from_system() / 86400.0)
	var last := int(Game.social.get("day", 0))
	if today <= last or "--auto" in Game.args():
		return
	var streak: int = int(Game.social.get("streak", 0)) + 1 if today == last + 1 else 1
	Game.social["day"] = today
	Game.social["streak"] = streak
	var amt: int = DAY_PAY[mini(streak, DAY_PAY.size()) - 1]
	fr.money += amt
	Cloud.ga("daily_bonus", {"streak": streak})
	get_tree().create_timer(6.0).timeout.connect(func():
		fr.controls.banner("DAY %d BONUS" % streak, "+₹%s  •  COME BACK TOMORROW FOR MORE" % _fmt(amt), 3.5))


## Only real play counts: standing still for a minute stops the clock.
func _play_pay(delta: float) -> void:
	var at: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	_still_t = 0.0 if at.distance_to(_play_at) > 2.0 else _still_t + delta
	if _still_t == 0.0:
		_play_at = at
	if _still_t > 60.0:
		return
	_play_t += delta
	_sec += delta
	if _sec >= 1.0:
		_sec -= 1.0
		Game.play_s += 1
	if _play_t >= PLAY_SECS:
		_play_t = 0.0
		_sitting = mini(_sitting + 1, 6)
		fr.money += PLAY_PAY * _sitting
		fr.controls.banner("KHEL KI KAMAI", "+₹%s FOR PLAYING  •  THE NEXT ONE IS BIGGER" % _fmt(PLAY_PAY * _sitting), 3.0)
		Audio.sfx("coin", 0.0)


func income_per_min() -> int:
	var n := 0
	for id in Game.business:
		n += BUSINESSES[id][2]
	return n


func net_worth() -> int:
	var cars := 0
	for k in Game.garage:
		cars += int(CarScript.KINDS.get(k, {}).get("price", 0))
	var biz := 0
	for id in Game.business:
		biz += BUSINESSES[id][1]
	return int(fr.money) + cars + biz


## How many tycoons Sheru has overtaken (0..10).
func rank() -> int:
	var nw := net_worth()
	var n := 0
	for t in TYCOONS:
		if nw > t[1]:
			n += 1
	return n


func next_rival() -> Array:
	var r := rank()
	return TYCOONS[r] if r < TYCOONS.size() else []


func buy_business(id: String) -> bool:
	var b: Array = BUSINESSES[id]
	if Game.business.has(id) or fr.money < b[1]:
		fr.controls.notify("PAISE KAM HAIN!" if fr.money < b[1] else "ALREADY YOURS", 2.0)
		return false
	fr.money -= b[1]
	Game.business.append(id)
	Game.save_game()
	fr.controls.banner(b[0], "NOW YOUR BUSINESS  •  +₹%s / MINUTE" % _fmt(b[2]), 3.0)
	Audio.sfx("coin", 0.0)
	Audio.voice("car_bought", false)
	Cloud.track("biz_bought")
	return true


## Rewarded ad: the offline earnings again.
func double_offline() -> void:
	var amt := offline_earned
	Ads.show_rewarded(func():
		fr.money += amt
		fr.controls.notify("EARNINGS DOUBLED!  +₹%s" % _fmt(amt), 2.5)
		Audio.sfx("coin", 0.0))
	offline_earned = 0
	fr.controls.offline_amt = 0


func _process(delta: float) -> void:
	if fr == null:
		return
	# business income every minute
	var ipm := income_per_min()
	if ipm > 0:
		_income_t += delta
		if _income_t >= 60.0:
			_income_t = 0.0
			fr.money += ipm
			fr.controls.add_floater("BUSINESS INCOME  +₹%s" % _fmt(ipm), Color(0.5, 1, 0.6))
	_play_pay(delta)
	fr.money = maxi(0, int(fr.money))   # a fine can only take what he has (below zero, the next start looked like a new player: free money)
	# save cash a few times a minute (every money change goes through fr.money)
	_save_t += delta
	if _save_t >= 5.0:
		_save_t = 0.0
		Game.last_seen = Time.get_unix_time_from_system()
		if RICH:   # test money: topped up, never saved (Game.cash keeps the real balance)
			fr.money = maxi(int(fr.money), RICH_CASH)
		elif int(fr.money) != Game.cash:
			Game.cash = int(fr.money)
			Game.save_game()
		var r := rank()
		if r > _rank and _rank >= 0:   # overtook a tycoon
			var beaten: Array = TYCOONS[r - 1]
			fr.controls.banner("#%d  RICH LIST" % (TYCOONS.size() - r + 1), "YOU ARE NOW RICHER THAN %s!" % beaten[0], 3.5)
			Audio.sfx("coin", 0.0)
			Cloud.track("rich_rank_up")
			if r == TYCOONS.size():
				fr.controls.notify("RICHEST IN THE CITY: SHERU!", 4.0)
		_rank = r
	fr.controls.networth = net_worth()


static func _fmt(n: int) -> String:
	if n >= 10000000:
		return "%s CR" % (str(snappedf(n / 10000000.0, 0.01)).trim_suffix(".0"))
	if n >= 100000:
		return "%s LAKH" % (str(snappedf(n / 100000.0, 0.1)).trim_suffix(".0"))
	return str(n)
