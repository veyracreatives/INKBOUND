class_name Admin
extends RefCounted
## Admin (tester) mode, switched on by redeeming a secret code on the daily page.
## While it's on: Inky can't die, ink never runs out, every level, boss and shop look is
## open, and nothing played counts - no best distances, stars, XP, missions, stickers or
## leaderboard entries - so the real save stays exactly as it was. It's turned off from
## the bar on the home screen.
##
## Only a SHA-256 hash of the code is kept here, so the code can't be read out of the game.

const CODE_HASH := "08c135df29286bbe502abf97ee58e8b462f105c18f60ca983db96b236b9e9591"


static func _save() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Save") if tree != null else null


static func on() -> bool:
	var s := _save()
	return s != null and bool(s.admin)


## True (and admin mode turned on) when the code is right.
static func redeem(code: String) -> bool:
	if code.strip_edges().sha256_text() != CODE_HASH:
		return false
	_save().set_admin(true)
	return true


static func turn_off() -> void:
	_save().set_admin(false)
