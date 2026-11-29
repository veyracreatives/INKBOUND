extends SceneTree
## Checks the shop rules: wallet, buying, equipping, cloud merges and sign-out reset.
## The local save file is backed up and restored.
## Run: Godot --headless --path . -s res://tests/shop_test.gd

const PATH := "user://save.cfg"

var _fail := 0
var _started := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _run() -> void:
	var save: Node = root.get_node("Save")
	var backup := FileAccess.get_file_as_bytes(PATH) if FileAccess.file_exists(PATH) else PackedByteArray()
	save.reset_progress()
	save.total_drops = 300
	_check(save.ink_balance() == 300, "wallet starts at the inks collected")
	_check(save.owns("inky_blue") and save.owns("ribbon_pink") and save.owns("track_blue"), "free looks are owned")
	_check(not save.buy("inky_charcoal"), "can't buy what you can't afford")
	_check(save.buy("inky_cherry"), "buying an affordable look works")
	_check(save.ink_balance() == 150 and save.total_drops == 300, "buying spends from the wallet, not the lifetime total")
	_check(save.equipped_id("inky") == "inky_cherry", "a bought look is put on")
	_check(not save.buy("inky_cherry"), "can't buy the same look twice")
	save.equip("inky_blue")
	_check(save.equipped_id("inky") == "inky_blue", "equipping an owned look works")
	save.equip("track_rainbow")
	_check(save.equipped_id("track") == "track_blue", "can't equip a look you don't own")
	save.merge_cloud({"owned": ["track_lime"], "spent": 100, "total_drops": 300})
	_check(save.owns("track_lime") and save.owns("inky_cherry") and save.spent == 150, "cloud merge keeps purchases from both sides")
	var d: Dictionary = save.to_cloud()
	_check(d.has("owned") and d.has("equipped") and d.has("spent"), "purchases are saved to the cloud")
	save.total_drops = 100000
	_check(not save.buy("track_rainbow") and not save.owns("track_rainbow"), "shimmering looks can't be bought with ink")
	save.grant("track_rainbow")
	_check(save.owns("track_rainbow") and save.equipped_id("track") == "track_rainbow", "a paid look from Google Play is added and put on")
	save.total_drops = 300
	save.spent = 0
	save.bonus_drops = 0
	save.vip = true
	save.record_fail(10)
	_check(save.total_drops == 310 and save.ink_balance() == 320, "VIP doubles ink for the wallet only")
	save.vip = false
	save.record_fail(10)
	_check(save.ink_balance() == 330, "no bonus without VIP")
	save.reset_progress()
	_check(save.ink_balance() == 0 and not save.owns("inky_cherry") and save.equipped_id("inky") == "inky_blue",
		"signing out clears the account's purchases from the phone")
	if backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	else:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	print("RESULT: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	quit(0 if _fail == 0 else 1)
