extends SceneTree
## Live check against the real Firebase project: guest play, cloud saves, security rules,
## two email accounts that each keep their own progress, unique leaderboard names (with
## the weekly limit and the name filter), the leaderboards, then deletes every test
## account again. The local account and save files are backed up and restored, so the
## desktop's state is untouched.
## Run: Godot --headless --path . -s res://tests/account_live_test.gd

const FILES := ["user://account.cfg", "user://save.cfg"]

var _started := false
var _fail := 0
var acc: Node
var save: Node


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _fetch(url: String, token := "") -> Dictionary:
	var h := ["Authorization: Bearer " + token] if token != "" else []
	return await acc._http(url, HTTPClient.METHOD_GET, "", h)


func _name_owner(key: String) -> String:
	var r: Dictionary = await _fetch("%s/names/%s" % [acc._base_url(), key])
	if r.code != 200:
		return ""
	return String(r.data.get("fields", {}).get("uid", {}).get("stringValue", ""))


func _board_row(uid: String) -> Dictionary:
	var board: Dictionary = await acc.top_scores("inks")
	for row in board.rows:
		if row.uid == uid:
			return row
	return {}


func _run() -> void:
	acc = root.get_node("Account")
	save = root.get_node("Save")
	var backups := {}
	for f in FILES:
		backups[f] = FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()
	acc.message.connect(func(t: String) -> void: print("   message: ", t))
	_check(acc.configured(), "Firebase config is filled in")
	acc.age_band = "teen"
	acc.provider = ""
	save.reset_progress()
	var tag := str(randi_range(10000, 99999))
	var name_a := "Tester %s" % tag
	var name_b2 := "Tester %sB" % tag

	# ---- Guest
	await acc.play_as_guest()
	_check(acc.provider == "anon" and acc.uid != "", "guest sign-up gives an online guest account")
	var guest_uid: String = acc.uid
	await acc.play_as_guest()
	_check(acc.uid == guest_uid, "tapping 'play as guest' again keeps the same guest account")
	save.total_drops = 40
	save.set_player_name(name_a, "", 0)
	await acc.sync()
	var token: String = await acc._fresh_token()
	var r: Dictionary = await _fetch(acc._doc_url(), token)
	_check(r.code == 200 and String(r.data.get("fields", {}).get("save", {}).get("stringValue", "")).contains("levels"),
		"guest cloud save reads back from Firestore")
	var other: Dictionary = await _fetch(acc._doc_url().replace(guest_uid, "someone-else"), token)
	_check(other.code == 403, "rules block reading another player's save (got %d)" % other.code)
	r = await _fetch(acc._doc_url("scores"))
	_check(r.code == 404, "guests don't get a leaderboard entry (got %d)" % r.code)
	var guest_claim: String = await acc._claim(token, "Guest Squatter %s" % tag, false)
	_check(guest_claim == "denied", "rules stop guests from reserving names (%s)" % guest_claim)

	# ---- Account A: guest progress and typed name join it
	var stamp := Time.get_unix_time_from_system() as int
	var mail_a := "inkbound.test.a.%d@example.com" % stamp
	var mail_b := "inkbound.test.b.%d@example.com" % stamp
	var pass_a := "test-pass-%d" % randi()
	var pass_b := "test-pass-%d" % randi()
	var ok: bool = await acc.sign_up_email(mail_a, pass_a)
	_check(ok and acc.provider == "email" and acc.uid != guest_uid, "email sign-up replaces the guest")
	_check(save.total_drops == 40, "guest progress carries into the first account (%d)" % save.total_drops)
	var uid_a: String = acc.uid
	_check(save.player_name() == name_a and await _name_owner(NameFilter.key(name_a)) == uid_a,
		"A reserves the name typed as a guest (%s)" % save.player_name())
	save.total_drops = 777
	save.best = 55
	save.level_stars = {1: 3, 2: 2}
	await acc.push_now()
	var row_a: Dictionary = await _board_row(uid_a)
	_check(not row_a.is_empty() and int(row_a.value) == 777 and String(row_a.name) == name_a,
		"A is on the inks leaderboard as %s" % row_a.get("name", "?"))
	var rank: int = await acc.my_rank("inks", 777)
	_check(rank >= 1, "rank on the inks board works (#%d)" % rank)

	# ---- Sign out clears the phone
	await acc.sign_out()
	_check(acc.provider == "local" and save.total_drops == 0 and save.level_stars.is_empty() and save.custom_name == "",
		"signing out clears the phone's progress and name")

	# ---- Account B: wants A's name, gets a numbered one
	save.set_player_name(name_a, "", 0)
	ok = await acc.sign_up_email(mail_b, pass_b)
	var uid_b: String = acc.uid
	_check(ok and save.total_drops == 0 and save.best == 0, "a different account does NOT get A's progress")
	_check(save.player_name() != name_a and save.player_name().begins_with("Tester") and save.claimed_key != "",
		"B can't have A's name and gets %s instead" % save.player_name())
	var b_auto: String = save.player_name()

	# ---- Renaming
	_check(await acc.rename(name_a) == "Someone already has that name. Try another!", "B can't rename to A's name")
	_check(await acc.rename("tester " + tag) != "", "names are unique ignoring case and spaces")
	_check(await acc.rename("Sh1t Lord") == "Please pick a different name.", "the filter catches l33t swearing")
	_check(await acc.rename("Admin Inky") == "That name is reserved.", "staff-looking names are refused")
	_check(await acc.rename("ab") != "", "too-short names are refused")
	var first: String = await acc.rename(name_b2)
	_check(first == "" and save.player_name() == name_b2, "B's first rename is free (%s)" % (first if first != "" else name_b2))
	_check(await _name_owner(NameFilter.key(b_auto)) == "", "B's old name is free again")
	_check(await _name_owner(NameFilter.key(name_b2)) == uid_b, "B's new name is reserved for B")
	_check((await acc.rename("Tester %sC" % tag)).begins_with("You can change your name again in 7 days"),
		"a second rename the same week waits (in the game)")
	save.renamed_at = 0
	_check(await acc.rename("Tester %sC" % tag) == "You can only change your name once a week.",
		"a second rename the same week is refused by the server too")
	save.renamed_at = int(Time.get_unix_time_from_system())
	token = await acc._fresh_token()
	var docs := "projects/%s/databases/(default)/documents/" % acc._project
	var cheat := {"writes": [{"update": {"name": docs + "scores/" + uid_b,
		"fields": {"name": {"stringValue": "!! rude !!"}}}, "updateMask": {"fieldPaths": ["name"]}}]}
	r = await acc._http(acc._base_url() + ":commit", HTTPClient.METHOD_POST, JSON.stringify(cheat),
		["Authorization: Bearer " + token, "Content-Type: application/json"])
	_check(r.code == 403, "rules refuse a name written straight to the leaderboard (got %d)" % r.code)
	save.total_drops = 5
	await acc.push_now()
	var row_b: Dictionary = await _board_row(uid_b)
	_check(not row_b.is_empty() and String(row_b.name) == name_b2, "B is on the board as %s" % row_b.get("name", "?"))

	# ---- Back to A
	await acc.sign_out()
	ok = await acc.sign_in_email(mail_a, pass_a)
	_check(ok and acc.uid == uid_a and save.total_drops == 777 and save.player_name() == name_a,
		"A gets its own progress and name back (%d inks, %s)" % [save.total_drops, save.player_name()])
	ok = await acc.sign_in_email(mail_b, pass_b)
	_check(ok and acc.uid == uid_b and save.total_drops == 5 and save.player_name() == name_b2,
		"switching A -> B shows B's progress and name")

	# ---- Clean up
	var deleted_b: bool = await acc.delete_account()
	ok = await acc.sign_in_email(mail_a, pass_a)
	var deleted_a: bool = ok and await acc.delete_account()
	_check(deleted_a and deleted_b and acc.provider == "local", "both test accounts deleted")
	_check(await _name_owner(NameFilter.key(name_a)) == "" and await _name_owner(NameFilter.key(name_b2)) == "",
		"their names are free again")
	var board: Dictionary = await acc.top_scores("inks")
	var gone := true
	for row in board.rows:
		gone = gone and not row.uid in [uid_a, uid_b, guest_uid]
	_check(gone, "deleted accounts leave the leaderboard")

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
