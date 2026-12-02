class_name Challenge
extends RefCounted
## Friend challenges: a short code that holds an endless run's seed, the distance reached
## and the daily twist (if any), so a friend can play exactly the same run and try to beat
## it. 12 characters like "K7Q2-M9XA-3F4B": 32 bits seed, 16 bits meters, 3 bits twist,
## 1 spare bit and an 8-bit check, in an alphabet without look-alike letters.

const ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const LEN := 12


static func encode(seed_value: int, meters: int, twist: int) -> String:
	var data := (seed_value & 0xFFFFFFFF) | (clampi(meters, 0, 65535) << 32) | ((twist & 7) << 48)
	var v := (data << 8) | _check(data)
	var out := ""
	for i in LEN:
		out = ALPHABET[v & 31] + out
		v = v >> 5
	return "%s-%s-%s" % [out.substr(0, 4), out.substr(4, 4), out.substr(8, 4)]


## {"seed", "meters", "twist"}, or {} when the code isn't valid.
static func decode(code: String) -> Dictionary:
	var c := code.to_upper().replace("-", "").replace(" ", "").strip_edges()
	if c.length() != LEN:
		return {}
	var v := 0
	for ch in c:
		var k := ALPHABET.find(ch)
		if k < 0:
			return {}
		v = (v << 5) | k
	var data := v >> 8
	if (v & 0xFF) != _check(data):
		return {}
	return {"seed": data & 0xFFFFFFFF, "meters": (data >> 32) & 0xFFFF, "twist": (data >> 48) & 7}


static func _check(data: int) -> int:
	var h := 2166136261
	for i in 7:
		h = ((h ^ ((data >> (i * 8)) & 0xFF)) * 16777619) & 0xFFFFFFFF
	return h & 0xFF


## The message sent to a friend.
static func message(meters: int, code: String) -> String:
	return (UiKit.t("I reached %d m in INKBOUND! Can you beat me? Tap the gift button on the main menu ") % meters) \
		+ "and enter my challenge code: %s" % code
