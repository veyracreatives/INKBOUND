extends Node
## Real-money purchases through Google Play (InkBilling Android plugin): the VIP monthly
## subscription and the paid looks (the shimmering ones in the shop).
##
## Google Play is the record of what a player has paid for: on every start (and when
## the game comes back to the front) the game asks Play what's owned, so VIP switches
## off when the subscription ends and paid looks come back after a reinstall.
## Product IDs must match the ones set up in the Play Console (see STORE_SETUP.md).
## With "verify_purchases" on (firebase_config.json), each purchase token is checked by the
## verifyPurchase Cloud Function, and VIP comes from the server's answer.

signal changed
signal message(text: String)

const VIP_ID := "vip_monthly"
const LOOK_PREFIX := "look_"
const MANAGE_URL := "https://play.google.com/store/account/subscriptions?sku=%s&package=%s"

## Product id -> price text from Google Play, in the player's currency ("₹89.00", "$0.99").
var prices := {}
var connected := false
var _billing: Object


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton("InkBilling"):
		_billing = Engine.get_singleton("InkBilling")
		_billing.connect("connected", _on_connected)
		_billing.connect("products", _on_products)
		_billing.connect("purchased", _on_purchased)
		_billing.connect("owned", _on_owned)
		_billing.connect("failed", _on_failed)
		_billing.call("start", ",".join(look_products()), VIP_ID)


## True when Google Play billing works on this device.
func available() -> bool:
	return _billing != null and connected


## Play product ids of all paid looks ("look_inky_rainbow", ...).
func look_products() -> PackedStringArray:
	var out := PackedStringArray()
	for cat in Shop.CATEGORIES:
		for it in Shop.items(cat):
			if Shop.is_money(String(it.id)):
				out.append(LOOK_PREFIX + String(it.id))
	return out


static func product_for(item_id: String) -> String:
	return LOOK_PREFIX + item_id


## Price text for a product, "" when Play hasn't said yet.
func price(product_id: String) -> String:
	return String(prices.get(product_id, ""))


func buy_look(item_id: String) -> void:
	_buy(product_for(item_id))


func buy_vip() -> void:
	_buy(VIP_ID)


## Opens Google Play's page where the player can cancel or change VIP.
func manage_vip() -> void:
	OS.shell_open(MANAGE_URL % [VIP_ID, ProjectSettings.get_setting("application/config/package_name",
		"com.veyra.inkbound")])


func _buy(product_id: String) -> void:
	if not available():
		message.emit("Purchases work in the Google Play version of the game.")
		return
	if price(product_id) == "":
		message.emit("This item isn't in the store yet.")
		return
	_billing.call("buy", product_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and available():
		_billing.call("refresh")


func _on_connected(ok: bool) -> void:
	connected = ok
	changed.emit()


func _on_products(json: String) -> void:
	var list: Variant = JSON.parse_string(json)
	if list is Array:
		for p in list:
			prices[String(p.get("id", ""))] = String(p.get("price", ""))
	changed.emit()


func _on_purchased(product_id: String, token: String) -> void:
	_verify(product_id, token)
	if product_id == VIP_ID:
		Save.set_vip(true)
		message.emit("Welcome to VIP! Double ink and a golden profile are on.")
	elif product_id.begins_with(LOOK_PREFIX):
		Save.grant(product_id.trim_prefix(LOOK_PREFIX))
		message.emit(UiKit.t("Thanks! %s is yours.") % String(Shop.item(product_id.trim_prefix(LOOK_PREFIX)).get("name", "")))
	Music.sfx("buy")
	Save.vibrate(40)
	changed.emit()


## What Play says the player owns right now (on start, resume, and after purchases).
func _on_owned(type: String, json: String) -> void:
	var list: Variant = JSON.parse_string(json)
	var ids := []
	if list is Array:
		for p in list:
			ids.append(String(p.get("id", "")))
			_verify(String(p.get("id", "")), String(p.get("token", "")))
	if type == "subs":
		if not Account.verify_purchases:
			Save.set_vip(VIP_ID in ids)
		elif not VIP_ID in ids:
			Save.set_vip(false)
	else:
		for id in ids:
			if String(id).begins_with(LOOK_PREFIX):
				Save.grant(String(id).trim_prefix(LOOK_PREFIX), false)
	changed.emit()


## Server check of a purchase (when switched on): VIP is whatever the server says.
func _verify(product_id: String, token: String) -> void:
	if token == "" or not Account.verify_purchases:
		return
	var res: Dictionary = await Account.verify_purchase(product_id, token)
	if res.is_empty():
		return
	if product_id == VIP_ID:
		Save.set_vip(bool(res.get("vip", false)))
		changed.emit()


func _on_failed(reason: String) -> void:
	match reason:
		"cancelled":
			return
		"pending":
			message.emit("Your purchase is waiting for approval. It'll appear once it's done.")
		"unavailable":
			message.emit("This item isn't available right now.")
		"offline":
			message.emit("Couldn't reach Google Play. Check your internet and try again.")
		_:
			message.emit("The purchase didn't go through (%s)." % reason)
	changed.emit()
