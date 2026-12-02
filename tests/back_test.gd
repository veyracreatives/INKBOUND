extends SceneTree
## Android back on the home screen: closes whichever panel is open (leaderboard, profile,
## daily, stickers, shop...) instead of quitting; with nothing open the first press only
## shows "Press back again to exit".
## Run: Godot --path . --resolution 450x975 -s res://tests/back_test.gd

var frame := 0
var menu: Node
var failures: Array[String] = []
var quit_called := false


func _initialize() -> void:
	menu = (load("res://scenes/menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)


func _back() -> void:
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _process(_d: float) -> bool:
	frame += 1
	if frame != 30:
		return false
	menu.account_panel.visible = false
	for p in [["leaderboard", menu.board_panel], ["profile card", menu.profile_card], ["daily page", menu.daily_panel],
			["sticker book", menu.sticker_panel]]:
		var panel: Control = p[1]
		panel.visible = true
		_back()
		if panel.visible:
			failures.append("back didn't close the " + String(p[0]))
	# Nothing open: the first press must only warn, not quit.
	_back()
	if not menu.toast.visible or menu.toast.text != "Press back again to exit":
		failures.append("first back on the home screen should say 'Press back again to exit'")
	if menu.is_queued_for_deletion() or not menu.is_inside_tree():
		failures.append("the home screen went away")
	for f in failures:
		print("FAIL: ", f)
	print("RESULT: ", "PASS" if failures.is_empty() else "FAIL")
	return true
