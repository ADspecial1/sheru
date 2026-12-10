extends Node
## Real-money purchases (Google Play Billing via the SheruBilling Android plugin). Autoload "Shop".
## STARTER PACK (₹10, one-time): 3 car cards; each card unlocks any Dubey Cars showroom car the player picks.
## No random rewards (no loot boxes): the game is rated 13+. Off-Android, debug builds grant it at once for tests.
## Play Console: create in-app product STARTER_ID (one-time, ₹10, active) before release.

signal changed   # cards / pack state or price updated (UI redraws)

const STARTER_ID := "starter_pack_3"
const CARDS_PER_PACK := 3
var price := "₹10"   # replaced by Google Play's localized price once known
var _b: Object = null


func _ready() -> void:
	if Engine.has_singleton("SheruBilling"):
		_b = Engine.get_singleton("SheruBilling")
		_b.connect("product", _on_product, CONNECT_DEFERRED)
		_b.connect("purchased", _on_purchased, CONNECT_DEFERRED)
		_b.connect("failed", _on_failed, CONNECT_DEFERRED)
		_b.start(PackedStringArray([STARTER_ID]))


func can_buy_starter() -> bool:
	return not Game.starter_pack


func buy_starter() -> void:
	if Game.starter_pack:
		return
	if _b:
		_b.buy(STARTER_ID)
	elif OS.is_debug_build():   # desktop / no plugin: test grant
		_on_purchased(STARTER_ID)


## Spend one card; true if there was one.
func use_card() -> bool:
	if Game.cards <= 0:
		return false
	Game.cards -= 1
	Game.save_game()
	changed.emit()
	return true


func _on_product(id: String, p: String) -> void:
	if id == STARTER_ID and p != "":
		price = p
		changed.emit()


func _on_purchased(id: String) -> void:
	if id != STARTER_ID or Game.starter_pack:   # restore of an already-granted pack: nothing to add
		return
	Game.starter_pack = true
	Game.cards += CARDS_PER_PACK
	Game.save_game()
	print("[Shop] starter pack granted: %d cards" % Game.cards)
	changed.emit()


func _on_failed(msg: String) -> void:
	print("[Shop] billing: %s" % msg)
