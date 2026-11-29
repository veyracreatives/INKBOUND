extends SceneTree
## Live check against the real Firebase project: guest sign-up, cloud save, security rules,
## switching between two email accounts (each keeps its own progress), sign-out clearing
## the phone, the leaderboards, then deletes every test account again.
## The local account and save files are backed up and restored, so the desktop's state
## is untouched.
## Run: Godot --headless --path . -s res://tests/account_live_test.gd

const FILES := ["user://account.cfg", "user://save.cfg"]

var _started := false
var _fail := 0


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
	var acc: Node = root.get_node("Account")
	var save: Node = root.get_node("Save")
	var backups := {}
	for f in FILES:
		backups[f] = FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()
	acc.message.connect(func(t: String) -> void: print("   message: ", t))
	_check(acc.configured(), "Firebase config is filled in")
	acc.age_band = "teen"
	acc.provider = ""
	save.reset_progress()

	# Guest.
	await acc.play_as_guest()
	_check(acc.provider == "anon" and acc.uid != "", "guest sign-up gives an online guest account")
	var guest_uid: String = acc.uid
	save.total_drops = 40
	await acc.sync()
	var token: String = await acc._fresh_token()
	var r: Dictionary = await acc._http(acc._doc_url(), HTTPClient.METHOD_GET, "", ["Authorization: Bearer " + token])
	var has_save: bool = r.code == 200 and String(r.data.get("fields", {}).get("save", {}).get("stringValue", "")).contains("levels")
	_check(has_save, "cloud save reads back from Firestore")
	var other: Dictionary = await acc._http(acc._doc_url().replace(guest_uid, "someone-else"), HTTPClient.METHOD_GET, "",
		["Authorization: Bearer " + token])
	_check(other.code == 403, "rules block reading another player's save (got %d)" % other.code)
	var bad: Dictionary = await acc._http(acc._doc_url("scores"), HTTPClient.METHOD_PATCH,
		JSON.stringify({"fields": {"name": {"stringValue": "anything I like"}, "inks": {"integerValue": "5"}}}),
		["Authorization: Bearer " + token, "Content-Type: application/json"])
	_check(bad.code == 403, "rules refuse a leaderboard entry with a typed name (got %d)" % bad.code)

	# Account A: guest progress joins it.
	var stamp := Time.get_unix_time_from_system() as int
	var mail_a := "inkbound.test.a.%d@example.com" % stamp
	var mail_b := "inkbound.test.b.%d@example.com" % stamp
	var pass_a := "test-pass-%d" % randi()
	var pass_b := "test-pass-%d" % randi()
	var ok: bool = await acc.sign_up_email(mail_a, pass_a)
	_check(ok and acc.provider == "email" and acc.uid != guest_uid, "email sign-up replaces the guest")
	_check(save.total_drops == 40, "guest progress carries into the first account (%d)" % save.total_drops)
	var uid_a: String = acc.uid
	save.total_drops = 777
	save.best = 55
	save.level_stars = {1: 3, 2: 2}
	await acc.push_now()
	var board: Dictionary = await acc.top_scores("inks")
	var row_a := {}
	for row in board.rows:
		if row.uid == uid_a:
			row_a = row
	_check(board.ok and not row_a.is_empty() and int(row_a.value) == 777, "account A shows on the inks leaderboard")
	_check(not row_a.is_empty() and String(row_a.name) == save.player_name(), "leaderboard shows A's two-word name (%s)" % row_a.get("name", "?"))
	var rank: int = await acc.my_rank("inks", 777)
	_check(rank >= 1, "rank on the inks board works (#%d)" % rank)

	# Sign out clears the phone.
	await acc.sign_out()
	_check(acc.provider == "local" and save.total_drops == 0 and save.level_stars.is_empty(),
		"signing out clears the phone's progress")

	# Account B starts fresh.
	ok = await acc.sign_up_email(mail_b, pass_b)
	_check(ok and save.total_drops == 0 and save.best == 0, "a different account does NOT get A's progress")
	save.total_drops = 5
	await acc.push_now()
	var uid_b: String = acc.uid

	# Back to A: A's own progress returns.
	await acc.sign_out()
	ok = await acc.sign_in_email(mail_a, pass_a)
	_check(ok and acc.uid == uid_a, "signing back in to A works")
	_check(save.total_drops == 777 and save.best == 55 and save.stars_for(1) == 3, "A gets its own progress back (%d inks)" % save.total_drops)

	# Switching straight from A to B (signed-in, no sign-out) also keeps them apart.
	ok = await acc.sign_in_email(mail_b, pass_b)
	_check(ok and acc.uid == uid_b and save.total_drops == 5, "switching A -> B shows B's progress (%d inks)" % save.total_drops)

	# Clean up: delete B, then A.
	var deleted_b: bool = await acc.delete_account()
	ok = await acc.sign_in_email(mail_a, pass_a)
	var deleted_a: bool = ok and await acc.delete_account()
	_check(deleted_a and deleted_b and acc.provider == "local", "both test accounts deleted")
	board = await acc.top_scores("inks")
	var gone := true
	for row in board.rows:
		gone = gone and row.uid != uid_a and row.uid != uid_b and row.uid != guest_uid
	_check(gone, "deleted and upgraded-guest accounts leave the leaderboard")

	for f in FILES:
		var data: PackedByteArray = backups[f]
		if data.is_empty():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
		else:
			var fh := FileAccess.open(f, FileAccess.WRITE)
			fh.store_buffer(data)
			fh.close()
	print("RESULT: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	quit(0 if _fail == 0 else 1)
