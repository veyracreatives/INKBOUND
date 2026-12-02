extends Node
## Player accounts and cloud saves, using Firebase (Authentication + Firestore) through
## its web API, so no Firebase plugin is needed.
##
## Three ways to play:
##   guest  - 13+: an anonymous Firebase account (can be upgraded later, nothing lost).
##            Under 13: a purely local guest, nothing leaves the device.
##   google - "Sign in with Google" (Android plugin InkGoogleSignIn gives an ID token).
##   email  - email + password.
##
## Progress on the phone belongs to one account at a time (Save.save_owner). Signing in to the
## account that owns it merges "best of both"; guest progress joins the first account it
## signs in to; another account's progress is replaced by the new account's own save.
## Signing out clears the phone's progress (it is safe online). The save is pushed to
## Firestore (users/<uid>) a few seconds after it changes.
##
## Leaderboards: only Google / email accounts appear (guests can play and save, but
## abandoned guest accounts would leave entries behind forever). Each such account
## reserves one unique name (names/<key> -> uid) and keeps a public entry in
## scores/<uid> (name, avatar, level, inks, endless best). The name can be changed once a
## week; the Firestore rules enforce uniqueness, the format and the weekly limit.
## Firebase settings live in res://services/firebase_config.json (see FIREBASE_SETUP.md).

signal changed
signal message(text: String)

const CONFIG := "res://services/firebase_config.json"
const STATE := "user://account.cfg"
const AUTH := "https://identitytoolkit.googleapis.com/v1/accounts:"
const TOKEN := "https://securetoken.googleapis.com/v1/token?key="
const PUSH_DELAY := 4.0
const ADULT_AGE := 13
const BOARD_SIZE := 10

## "" (not asked yet), "child" (under 13) or "teen" (13 and up). Only the band is kept.
var age_band := ""
## "" (nobody yet), "local" (device-only guest), "anon" (cloud guest), "google", "email".
var provider := ""
var uid := ""
var email := ""
var display_name := ""
var busy := false
var last_sync := 0

var _api_key := ""
var _project := ""
var web_client_id := ""
## When true, purchases are checked by the verifyPurchase Cloud Function and only the
## server sets VIP (see functions/ and STORE_SETUP.md).
var verify_purchases := false
var _region := "asia-south1"
var _refresh_token := ""
var _id_token := ""
var _token_expiry := 0.0
var _push_timer := -1.0
var _cfg := ConfigFile.new()
var _google: Object
var _google_wait := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG)) if FileAccess.file_exists(CONFIG) else null
	if parsed is Dictionary:
		_api_key = String(parsed.get("api_key", ""))
		_project = String(parsed.get("project_id", ""))
		web_client_id = String(parsed.get("web_client_id", ""))
		verify_purchases = bool(parsed.get("verify_purchases", false))
		_region = String(parsed.get("functions_region", "asia-south1"))
	if _cfg.load(STATE) == OK:
		age_band = String(_cfg.get_value("account", "age_band", ""))
		provider = String(_cfg.get_value("account", "provider", ""))
		uid = String(_cfg.get_value("account", "uid", ""))
		email = String(_cfg.get_value("account", "email", ""))
		display_name = String(_cfg.get_value("account", "name", ""))
		_refresh_token = String(_cfg.get_value("account", "refresh", ""))
		last_sync = int(_cfg.get_value("account", "last_sync", 0))
	if Engine.has_singleton("InkGoogleSignIn"):
		_google = Engine.get_singleton("InkGoogleSignIn")
		_google.connect("signed_in", _on_google_token)
		_google.connect("failed", _on_google_failed)
	Save.changed.connect(_schedule_push)
	if is_cloud():
		sync.call_deferred()


# ------------------------------------------------------------------ state

## True once Firebase settings are filled in.
func configured() -> bool:
	return _api_key != "" and _project != ""


func needs_age_check() -> bool:
	return age_band == ""


func is_child() -> bool:
	return age_band == "child"


## True when this player may use online accounts (13+ and Firebase set up).
func can_sign_in() -> bool:
	return age_band == "teen" and configured()


func google_available() -> bool:
	return _google != null and web_client_id != ""


## Signed in with an account that saves to the cloud (cloud guest, Google or email).
func is_cloud() -> bool:
	return provider in ["anon", "google", "email"] and _refresh_token != ""


## Signed in with Google or email: on the leaderboards with a reserved name.
func is_ranked() -> bool:
	return provider in ["google", "email"] and is_cloud()


func is_guest() -> bool:
	return provider in ["", "local", "anon"]


## Short text for the settings screen, e.g. "Guest (this device)" or "you@mail.com".
func label() -> String:
	match provider:
		"google":
			return display_name if display_name != "" else (email if email != "" else "Google account")
		"email":
			return email
		"anon":
			return "Guest (saved online)"
	return "Guest (this device)"


## Stores only whether the player is under 13, never the birth year.
func set_birth_year(year: int) -> void:
	var now := int(Time.get_datetime_dict_from_system()["year"])
	age_band = "child" if now - year < ADULT_AGE else "teen"
	if age_band == "child":
		provider = "local"
	_store()
	changed.emit()


# ------------------------------------------------------------------ sign in / out

## Guest play. 13+ gets an anonymous online account so progress can be upgraded later.
func play_as_guest() -> void:
	if provider == "anon" and is_cloud():
		# Already an online guest: keep that account (a new one would orphan it).
		changed.emit()
		return
	if not can_sign_in():
		provider = "local"
		_store()
		changed.emit()
		return
	var r := await _auth("signUp", {"returnSecureToken": true})
	if r.ok:
		_take_session(r.data, "anon")
		await sync()
	else:
		provider = "local"
		_store()
		changed.emit()


func sign_up_email(mail: String, password: String) -> bool:
	return await _email_session("signUp", mail, password)


func sign_in_email(mail: String, password: String) -> bool:
	return await _email_session("signInWithPassword", mail, password)


func send_password_reset(mail: String) -> bool:
	var r := await _auth("sendOobCode", {"requestType": "PASSWORD_RESET", "email": mail.strip_edges()})
	if r.ok:
		message.emit("Check your inbox for a reset link.")
	return r.ok


## Starts "Sign in with Google" on the phone; finishes in _on_google_token.
func sign_in_google() -> void:
	if not can_sign_in():
		return
	if not google_available():
		message.emit("Google sign-in isn't available on this device yet.")
		return
	_set_busy(true)
	_google_wait = true
	_google.call("signIn", web_client_id)


## Back to a guest on this device. The account's progress is saved online first, then
## cleared from the phone so the next player starts fresh. If it can't be saved (no
## internet), it stays on the phone, still marked as that account's.
func sign_out() -> void:
	var saved := false
	if is_cloud():
		var token := await _fresh_token()
		saved = token != "" and await _push(token)
	if _google != null and provider == "google":
		_google.call("signOut")
	_clear_session()
	provider = "local"
	_store()
	if saved:
		Save.reset_progress()
		message.emit("Signed out. Your progress is safe in your account.")
	else:
		message.emit("Signed out. Sign in again to save your latest progress online.")
	changed.emit()


## Deletes the online account and its cloud save (required by Google Play).
func delete_account() -> bool:
	if not is_cloud():
		return false
	_set_busy(true)
	var token := await _fresh_token()
	if token == "":
		_set_busy(false)
		return false
	var h := ["Authorization: Bearer " + token]
	await _http(_doc_url(), HTTPClient.METHOD_DELETE, "", h)
	await _http(_doc_url("scores"), HTTPClient.METHOD_DELETE, "", h)
	await _http("%s/daily/%s/scores/%s" % [_base_url(), Goals.daily_id(), uid], HTTPClient.METHOD_DELETE, "", h)
	if Save.claimed_key != "":
		await _http("%s/names/%s" % [_base_url(), Save.claimed_key], HTTPClient.METHOD_DELETE, "", h)
	var r := await _auth("delete", {"idToken": token})
	_set_busy(false)
	if not r.ok:
		return false
	_clear_session()
	provider = "local"
	_store()
	Save.save_owner = ""
	Save.set_player_name("", "", 0)
	Save.renamed_at = 0
	Save.reroll_name()
	changed.emit()
	message.emit("Your account and online save were deleted.")
	return true


# ------------------------------------------------------------------ cloud save

## Pulls the cloud save, combines it with this phone (see the top of this file for which
## way) and pushes the result.
func sync() -> void:
	if not is_cloud():
		return
	_set_busy(true)
	var token := await _fresh_token()
	if token == "":
		_set_busy(false)
		return
	var r := await _http(_doc_url(), HTTPClient.METHOD_GET, "", ["Authorization: Bearer " + token])
	if r.code == 200 and r.data is Dictionary:
		var fields: Dictionary = (r.data as Dictionary).get("fields", {})
		var raw := String((fields.get("save", {}) as Dictionary).get("stringValue", ""))
		var cloud: Variant = JSON.parse_string(raw) if raw != "" else null
		_combine(cloud if cloud is Dictionary else {})
	elif r.code == 404:
		_combine({})
	else:
		# Couldn't read the cloud save: don't overwrite it with this phone's progress.
		_set_busy(false)
		return
	await _push(token)
	_set_busy(false)


func _combine(cloud: Dictionary) -> void:
	if Save.save_owner == uid:
		if not cloud.is_empty():
			Save.merge_cloud(cloud)
	elif Save.save_owner == "":
		# Guest progress joins this account (and takes on the account's name and look).
		if not cloud.is_empty():
			Save.merge_cloud(cloud, true)
	else:
		# Another account's progress is on this phone: this account gets its own.
		if cloud.is_empty():
			Save.reset_progress()
		else:
			Save.load_cloud(cloud)
	Save.set_save_owner(uid)


func _schedule_push() -> void:
	if is_cloud():
		_push_timer = PUSH_DELAY


func _process(delta: float) -> void:
	if _push_timer > 0.0:
		_push_timer -= delta
		if _push_timer <= 0.0:
			_push_timer = -1.0
			_push_now()


func _push_now() -> void:
	await push_now()


## Saves to the cloud right away (e.g. before showing the leaderboards).
func push_now() -> void:
	if not is_cloud():
		return
	_push_timer = -1.0
	var token := await _fresh_token()
	if token != "":
		await _push(token)


## Saves progress and the leaderboard entry online. True when the save went through.
func _push(token: String) -> bool:
	var now := str(int(Time.get_unix_time_from_system()))
	var headers := ["Authorization: Bearer " + token, "Content-Type: application/json"]
	var body := {"fields": {
		"save": {"stringValue": JSON.stringify(Save.to_cloud())},
		"updated": {"integerValue": now},
		"app": {"stringValue": "inkbound"},
	}}
	var r := await _http(_doc_url(), HTTPClient.METHOD_PATCH, JSON.stringify(body), headers)
	if r.code != 200:
		return false
	if is_ranked():
		if Save.claimed_key == "":
			await _claim_first_name(token)
		if Save.claimed_key != "":
			# Only the numbers change here; the name changes through rename().
			var mask := "updateMask.fieldPaths=avatar&updateMask.fieldPaths=level&updateMask.fieldPaths=inks" \
				+ "&updateMask.fieldPaths=endless&updateMask.fieldPaths=updated" 				+ ("" if verify_purchases else "&updateMask.fieldPaths=vip")
			await _http(_doc_url("scores") + "?" + mask, HTTPClient.METHOD_PATCH,
				JSON.stringify({"fields": _score_stats()}), headers)
	last_sync = int(Time.get_unix_time_from_system())
	_store()
	return true


func _score_stats() -> Dictionary:
	var d := {"avatar": _int(Save.avatar), "level": _int(Profile.level()), "inks": _int(Save.total_drops),
		"endless": _int(Save.best), "updated": _int(int(Time.get_unix_time_from_system()))}
	if not verify_purchases:
		# Once purchases are checked on the server, only the server writes VIP.
		d["vip"] = {"booleanValue": Save.vip}
	return d


## Asks the server to check a Google Play purchase. {} when it couldn't be checked.
func verify_purchase(product_id: String, token: String) -> Dictionary:
	if not verify_purchases or not is_cloud():
		return {}
	var id_token := await _fresh_token()
	if id_token == "":
		return {}
	var url := "https://%s-%s.cloudfunctions.net/verifyPurchase" % [_region, _project]
	var r := await _http(url, HTTPClient.METHOD_POST, JSON.stringify({"data": {"productId": product_id, "token": token}}),
		["Authorization: Bearer " + id_token, "Content-Type: application/json"])
	if r.code == 200 and r.data is Dictionary:
		return (r.data as Dictionary).get("result", {})
	return {}


static func _int(v: int) -> Dictionary:
	return {"integerValue": str(v)}


# ------------------------------------------------------------------ names

## Days until a signed-in player may change their name again (0 = now).
func rename_wait_days() -> int:
	return NameFilter.days_until_rename(Save.renamed_at) if is_ranked() else 0


## Changes the player's name. Signed in: reserves it online (unique, once a week).
## Guests: just changes it on this phone. Returns "" when done, or why it didn't work.
func rename(name: String) -> String:
	name = name.strip_edges()
	var bad := NameFilter.problem(name)
	if bad != "":
		return bad
	if not is_ranked():
		Save.set_player_name(name, "", 0)
		return ""
	if name == Save.custom_name:
		return ""
	var wait := rename_wait_days()
	if wait > 0:
		return UiKit.plural("You can change your name again in %d day.", "You can change your name again in %d days.", "You can change your name again in %d day(s).", wait)
	_set_busy(true)
	var token := await _fresh_token()
	var res := "offline" if token == "" else await _claim(token, name, true)
	_set_busy(false)
	match res:
		"ok":
			return ""
		"taken":
			return "Someone already has that name. Try another!"
		"denied":
			return "You can only change your name once a week."
	return "Couldn't reach the server. Check your internet and try again."


## Reserves the player's current name when they first sign in (or a numbered version
## if it's taken). This doesn't count as their weekly change.
func _claim_first_name(token: String) -> void:
	var want := Save.player_name()
	if NameFilter.problem(want) != "":
		want = Save.default_name()
	# An entry from before names were reserved is replaced.
	await _http(_doc_url("scores"), HTTPClient.METHOD_DELETE, "", ["Authorization: Bearer " + token])
	var tries := [want]
	for i in 3:
		tries.append("%s %d" % [want.left(NameFilter.MAX_LEN - 3), randi_range(10, 99)])
	for i in 3:
		tries.append("%s %d" % [want.left(NameFilter.MAX_LEN - 5), randi_range(1000, 9999)])
	for t in tries:
		var res := await _claim(token, t, false)
		if res == "ok":
			if t != want:
				message.emit("\"%s\" was taken, so you're %s. You can change it in your profile." % [want, t])
			return
		if res != "taken":
			return


## Reserves name for this account in one go: claims names/<key>, frees the old name and
## rewrites the leaderboard entry. weekly marks it as the player's own change.
## Returns "ok", "taken", "denied" (rules said no) or "offline".
func _claim(token: String, name: String, weekly: bool) -> String:
	var key := NameFilter.key(name)
	var h := ["Authorization: Bearer " + token, "Content-Type: application/json"]
	if key != Save.claimed_key:
		var probe := await _http("%s/names/%s?key=%s" % [_base_url(), key, _api_key], HTTPClient.METHOD_GET, "", [])
		if probe.code == 200:
			return "taken"
		if probe.code != 404:
			return "offline"
	var root := "projects/%s/databases/(default)/documents/" % _project
	var writes := []
	if key != Save.claimed_key:
		writes.append({"update": {"name": root + "names/" + key, "fields": {"uid": {"stringValue": uid}}},
			"currentDocument": {"exists": false}})
		if Save.claimed_key != "":
			writes.append({"delete": root + "names/" + Save.claimed_key})
	var fields := _score_stats()
	fields["name"] = {"stringValue": name}
	fields["key"] = {"stringValue": key}
	var score := {"update": {"name": root + "scores/" + uid, "fields": fields}}
	if weekly:
		score["updateTransforms"] = [{"fieldPath": "renamed", "setToServerValue": "REQUEST_TIME"}]
	else:
		fields["renamed"] = {"timestampValue": "1970-01-01T00:00:00Z"}
	writes.append(score)
	var r := await _http(_base_url() + ":commit", HTTPClient.METHOD_POST, JSON.stringify({"writes": writes}), h)
	if r.code == 200:
		Save.set_player_name(name, key, int(Time.get_unix_time_from_system()) if weekly else 0)
		changed.emit()
		return "ok"
	if r.code == 0:
		return "offline"
	if r.code == 409:
		return "taken"
	return "denied"


func _base_url() -> String:
	return "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % _project


func _doc_url(collection := "users") -> String:
	return "%s/%s/%s" % [_base_url(), collection, uid]


# ------------------------------------------------------------------ leaderboards

## The top players by "inks" (lifetime ink drops) or "endless" (endless best, meters).
## Returns {"ok": bool, "rows": [{"uid", "name", "avatar", "level", "value"}]}.
## Leaderboards are public to read, so this works for every player.
func top_scores(field: String) -> Dictionary:
	var q := {"structuredQuery": {
		"from": [{"collectionId": "scores"}],
		"where": {"fieldFilter": {"field": {"fieldPath": field}, "op": "GREATER_THAN", "value": _int(0)}},
		"orderBy": [{"field": {"fieldPath": field}, "direction": "DESCENDING"}],
		"limit": BOARD_SIZE,
	}}
	var r := await _http("%s:runQuery?key=%s" % [_base_url(), _api_key], HTTPClient.METHOD_POST,
		JSON.stringify(q), ["Content-Type: application/json"])
	if r.code != 200 or not r.data is Array:
		return {"ok": false, "rows": []}
	var rows := []
	for item in r.data:
		var doc: Dictionary = (item as Dictionary).get("document", {})
		if doc.is_empty():
			continue
		var f: Dictionary = doc.get("fields", {})
		rows.append({
			"uid": String(doc.get("name", "")).get_file(),
			"name": String((f.get("name", {}) as Dictionary).get("stringValue", "")),
			"avatar": _field(f, "avatar"),
			"level": maxi(1, _field(f, "level")),
			"value": _field(f, field),
			"vip": bool((f.get("vip", {}) as Dictionary).get("booleanValue", false)),
		})
		if String(rows[-1].name) == "":
			rows.pop_back()
	return {"ok": true, "rows": rows}


## Today's daily run board: the best runs of signed-in players on today's world.
## Same row format as top_scores (value = meters).
func top_daily() -> Dictionary:
	var q := {"structuredQuery": {
		"from": [{"collectionId": "scores"}],
		"where": {"fieldFilter": {"field": {"fieldPath": "meters"}, "op": "GREATER_THAN", "value": _int(0)}},
		"orderBy": [{"field": {"fieldPath": "meters"}, "direction": "DESCENDING"}],
		"limit": BOARD_SIZE,
	}}
	var r := await _http("%s/daily/%s:runQuery?key=%s" % [_base_url(), Goals.daily_id(), _api_key], HTTPClient.METHOD_POST,
		JSON.stringify(q), ["Content-Type: application/json"])
	if r.code != 200 or not r.data is Array:
		return {"ok": false, "rows": []}
	var rows := []
	for item in r.data:
		var doc: Dictionary = (item as Dictionary).get("document", {})
		if doc.is_empty():
			continue
		var f: Dictionary = doc.get("fields", {})
		rows.append({
			"uid": String(doc.get("name", "")).get_file(),
			"name": String((f.get("name", {}) as Dictionary).get("stringValue", "")),
			"avatar": _field(f, "avatar"),
			"level": maxi(1, _field(f, "level")),
			"value": _field(f, "meters"),
			"vip": bool((f.get("vip", {}) as Dictionary).get("booleanValue", false)),
		})
	return {"ok": true, "rows": rows}


## Posts a new best daily run (signed-in players with a reserved name only).
func push_daily(meters: int) -> void:
	if not is_ranked() or Save.claimed_key == "" or meters <= 0:
		return
	var token := await _fresh_token()
	if token == "":
		return
	var body := {"fields": {
		"name": {"stringValue": Save.player_name()}, "avatar": _int(Save.avatar), "level": _int(Profile.level()),
		"vip": {"booleanValue": Save.vip}, "meters": _int(meters),
		"updated": _int(int(Time.get_unix_time_from_system())),
	}}
	await _http("%s/daily/%s/scores/%s" % [_base_url(), Goals.daily_id(), uid], HTTPClient.METHOD_PATCH,
		JSON.stringify(body), ["Authorization: Bearer " + token, "Content-Type: application/json"])


## The player's place on a board (1 = top), or 0 when it can't be worked out.
func my_rank(field: String, value: int) -> int:
	if value <= 0:
		return 0
	var q := {"structuredAggregationQuery": {
		"structuredQuery": {
			"from": [{"collectionId": "scores"}],
			"where": {"fieldFilter": {"field": {"fieldPath": field}, "op": "GREATER_THAN", "value": _int(value)}},
		},
		"aggregations": [{"alias": "n", "count": {}}],
	}}
	var r := await _http("%s:runAggregationQuery?key=%s" % [_base_url(), _api_key], HTTPClient.METHOD_POST,
		JSON.stringify(q), ["Content-Type: application/json"])
	if r.code != 200 or not r.data is Array or (r.data as Array).is_empty():
		return 0
	var res: Dictionary = ((r.data as Array)[0] as Dictionary).get("result", {})
	var n: Dictionary = (res.get("aggregateFields", {}) as Dictionary).get("n", {})
	return int(n.get("integerValue", "-1")) + 1


static func _field(f: Dictionary, key: String) -> int:
	return int((f.get(key, {}) as Dictionary).get("integerValue", "0"))


# ------------------------------------------------------------------ internals

func _email_session(op: String, mail: String, password: String) -> bool:
	if not can_sign_in():
		return false
	var r := await _auth(op, {"email": mail.strip_edges(), "password": password, "returnSecureToken": true})
	if not r.ok:
		return false
	await _switch_to(r.data, "email")
	return true


func _on_google_token(id_token: String) -> void:
	_google_wait = false
	var r := await _auth("signInWithIdp", {"postBody": "id_token=%s&providerId=google.com" % id_token,
		"requestUri": "http://localhost", "returnSecureToken": true, "returnIdpCredential": true})
	if r.ok:
		await _switch_to(r.data, "google")
	_set_busy(false)


func _on_google_failed(reason: String) -> void:
	_google_wait = false
	_set_busy(false)
	if reason == "no_account":
		message.emit("Add a Google account to this phone first, then try again.")
	elif reason != "cancelled":
		message.emit("Google sign-in didn't work: %s" % reason)


## Moves from a guest (or another account) to a new signed-in account. An online guest
## account left behind is deleted; its progress is already on this phone and gets merged.
func _switch_to(data: Dictionary, kind: String) -> void:
	var old_anon_token := ""
	if provider == "anon" and String(data.get("localId", "")) != uid:
		old_anon_token = await _fresh_token()
	var old_uid := uid
	if provider == "anon" and Save.save_owner == old_uid:
		# Upgrading a guest: their progress joins the new account.
		Save.set_save_owner("")
	_take_session(data, kind)
	if old_anon_token != "":
		# The guest's save and leaderboard entry go with it.
		var h := ["Authorization: Bearer " + old_anon_token]
		await _http("%s/users/%s" % [_base_url(), old_uid], HTTPClient.METHOD_DELETE, "", h)
		await _http("%s/scores/%s" % [_base_url(), old_uid], HTTPClient.METHOD_DELETE, "", h)
		_auth("delete", {"idToken": old_anon_token})
	await sync()
	message.emit("Signed in! Your progress is saved online.")


func _take_session(data: Dictionary, kind: String) -> void:
	provider = kind
	uid = String(data.get("localId", ""))
	_id_token = String(data.get("idToken", ""))
	_refresh_token = String(data.get("refreshToken", ""))
	_token_expiry = Time.get_unix_time_from_system() + float(data.get("expiresIn", "3600")) - 60.0
	email = String(data.get("email", ""))
	display_name = String(data.get("displayName", data.get("fullName", "")))
	_store()
	changed.emit()


func _clear_session() -> void:
	uid = ""
	email = ""
	display_name = ""
	_id_token = ""
	_refresh_token = ""
	_token_expiry = 0.0


## A valid ID token, refreshing it when it has expired. "" if the session is gone.
func _fresh_token() -> String:
	if _id_token != "" and Time.get_unix_time_from_system() < _token_expiry:
		return _id_token
	if _refresh_token == "":
		return ""
	var body := "grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode()
	var r := await _http(TOKEN + _api_key, HTTPClient.METHOD_POST, body,
		["Content-Type: application/x-www-form-urlencoded"])
	if r.code == 200 and r.data is Dictionary:
		var d: Dictionary = r.data
		_id_token = String(d.get("id_token", ""))
		_refresh_token = String(d.get("refresh_token", _refresh_token))
		_token_expiry = Time.get_unix_time_from_system() + float(d.get("expires_in", "3600")) - 60.0
		_store()
		return _id_token
	if r.code == 400:
		# The account was deleted or disabled elsewhere: fall back to a local guest.
		_clear_session()
		provider = "local"
		_store()
		changed.emit()
		message.emit("Please sign in again.")
	return ""


func _auth(op: String, body: Dictionary) -> Dictionary:
	_set_busy(true)
	var r := await _http(AUTH + op + "?key=" + _api_key, HTTPClient.METHOD_POST, JSON.stringify(body),
		["Content-Type: application/json"])
	_set_busy(false)
	var ok: bool = r.code == 200 and r.data is Dictionary
	if not ok:
		message.emit(_friendly_error(r))
	return {"ok": ok, "data": r.data if r.data is Dictionary else {}}


func _http(url: String, method: int, body: String, headers: Array) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	var err := req.request(url, PackedStringArray(headers), method, body)
	if err != OK:
		req.queue_free()
		return {"code": 0, "data": null}
	var res: Array = await req.request_completed
	req.queue_free()
	var text := (res[3] as PackedByteArray).get_string_from_utf8()
	return {"code": int(res[1]), "data": JSON.parse_string(text) if text != "" else null}


func _friendly_error(r: Dictionary) -> String:
	if int(r.code) == 0:
		return "No internet connection. Your progress is still saved on this phone."
	var msg := ""
	if r.data is Dictionary:
		var e: Variant = (r.data as Dictionary).get("error", {})
		if e is Dictionary:
			msg = String((e as Dictionary).get("message", ""))
	if msg.begins_with("EMAIL_EXISTS"):
		return "That email already has an account. Try signing in."
	if msg.begins_with("INVALID_LOGIN_CREDENTIALS") or msg.begins_with("INVALID_PASSWORD") or msg.begins_with("EMAIL_NOT_FOUND"):
		return "Email or password doesn't match."
	if msg.begins_with("INVALID_EMAIL") or msg.begins_with("MISSING_EMAIL"):
		return "That doesn't look like an email address."
	if msg.begins_with("WEAK_PASSWORD") or msg.begins_with("MISSING_PASSWORD"):
		return "Use a password with at least 6 characters."
	if msg.begins_with("TOO_MANY_ATTEMPTS"):
		return "Too many tries. Please wait a bit and try again."
	if msg.begins_with("USER_DISABLED"):
		return "This account has been disabled."
	if msg.begins_with("CREDENTIAL_TOO_OLD") or msg.begins_with("TOKEN_EXPIRED"):
		return "Please sign in again first."
	if msg.begins_with("OPERATION_NOT_ALLOWED") or msg.begins_with("ADMIN_ONLY_OPERATION"):
		return "This sign-in method isn't switched on in Firebase yet."
	return UiKit.t("Something went wrong (%s). Please try again.") % (msg if msg != "" else str(r.code))


func _set_busy(on: bool) -> void:
	if on == busy:
		return
	busy = on or _google_wait
	changed.emit()


func _store() -> void:
	_cfg.set_value("account", "age_band", age_band)
	_cfg.set_value("account", "provider", provider)
	_cfg.set_value("account", "uid", uid)
	_cfg.set_value("account", "email", email)
	_cfg.set_value("account", "name", display_name)
	_cfg.set_value("account", "refresh", _refresh_token)
	_cfg.set_value("account", "last_sync", last_sync)
	_cfg.save(STATE)
