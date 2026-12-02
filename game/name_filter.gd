class_name NameFilter
extends RefCounted
## Checks names players type for the leaderboards: length, allowed characters, and a
## list of rude or misleading words (including l33t spellings like "sh1t").
## This runs in the game; the Firestore rules repeat the length / character checks.

const MIN_LEN := 3
const MAX_LEN := 16
const RENAME_DAYS := 7

## Blocked anywhere inside a name (after removing spaces, digits-as-letters, repeats).
const BLOCKED := [
	"fuck", "fuk", "fck", "shit", "bitch", "cunt", "dick", "pussy", "whore", "slut",
	"nigg", "niga", "fag", "rapist", "porn", "sex", "nazi", "hitler", "penis", "vagina",
	"boob", "wank", "twat", "bastard", "retard", "killyourself", "suicide", "molest",
	"pedo", "nude", "horny", "jizz", "dildo", "asshole", "dumbass", "jackass", "tranny",
	"bollock", "blowjob", "handjob", "milf", "orgasm", "testicle", "kkk", "isis",
]
## Blocked only as a whole word ("ass" is fine inside "class", "cock" inside "peacock").
const BLOCKED_WORDS := [
	"ass", "arse", "tit", "tits", "cum", "hoe", "hoes", "cock", "cocks", "anal", "rape",
	"kys", "spic", "kike", "chink", "coon", "piss", "crap", "damn", "hell",
]
## Names that could pass for staff or the game itself.
const RESERVED := ["admin", "moderator", "inkbound", "official", "staff", "support", "developer", "veyra", "firebase"]
const RESERVED_WORDS := ["mod", "dev", "gm", "system"]

const LEET := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "9": "g"}


## "" when the name is fine, otherwise a short reason to show the player.
static func problem(name: String) -> String:
	var n := name.strip_edges()
	if n.length() < MIN_LEN:
		return UiKit.t("Names need at least %d characters.") % MIN_LEN
	if n.length() > MAX_LEN:
		return UiKit.t("Names can be up to %d characters.") % MAX_LEN
	var re := RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9 _]*[A-Za-z0-9]$")
	if re.search(n) == null:
		return "Use letters, numbers, spaces or _ only."
	if n.contains("  ") or n.contains("__"):
		return "Only one space or _ in a row."
	if key(n).length() < 2:
		return "Use at least two letters or numbers."
	var words := _words(n)
	var flat := "".join(words)
	for form in [flat, _squash(flat)]:
		for w in BLOCKED:
			if form.contains(w):
				return "Please pick a different name."
		for w in RESERVED:
			if form.contains(w):
				return "That name is reserved."
	for w in words:
		for form in [w, _squash(w)]:
			if form in BLOCKED_WORDS:
				return "Please pick a different name."
			if form in RESERVED_WORDS:
				return "That name is reserved."
	return ""


## The unique form of a name: lowercase letters and digits only ("Brave Otter" -> "braveotter").
## Two names with the same key can't both exist. Matches the Firestore rule.
static func key(name: String) -> String:
	var out := ""
	for ch in name.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


## The name split into lowercase words, with digits read as the letters they look like.
static func _words(name: String) -> Array:
	var out := []
	for part in name.to_lower().replace("_", " ").split(" ", false):
		var w := ""
		for ch in part:
			w += String(LEET.get(ch, ch))
		out.append(w)
	return out


## "fuuuuck" -> "fuck".
static func _squash(s: String) -> String:
	var out := ""
	for ch in s:
		if out.is_empty() or out[out.length() - 1] != ch:
			out += ch
	return out


## Whole days until the name may change again (0 = now).
static func days_until_rename(changed_at: int) -> int:
	if changed_at <= 0:
		return 0
	var left := changed_at + RENAME_DAYS * 86400 - int(Time.get_unix_time_from_system())
	return 0 if left <= 0 else int(ceil(left / 86400.0))
