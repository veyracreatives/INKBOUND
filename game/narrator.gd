class_name Narrator
extends RefCounted
## Early taste of the sarcastic narrator. Original, family-friendly lines.
## Will become a full system (events, voice, on/off setting) later.

const FELL := [
	"You had ONE job. Draw the road.",
	"Roads usually reach the other side. Usually.",
	"The island was right there. RIGHT there.",
	"Inky trusted you. Inky is now a cloud.",
	"Bold plan: no road at all.",
	"Gravity says hello.",
]
const BLOT := [
	"That spiky blot was not a pillow.",
	"Tip: go AROUND the scary ink.",
	"The blot wins this round.",
]
const ERASER := [
	"Erased. Like a spelling mistake.",
	"The Eraser King sends his regards.",
	"Never draw through an eraser. Ever.",
]
const BOSS := [
	"The boss is laughing. Loudly.",
	"Watch the red circles. They are not decorations.",
	"Bonk! Maybe dodge next time?",
]
const NEW_BEST := [
	"A new record?! That was NOT supposed to happen!",
	"Okay, okay. That was actually good.",
	"New best! The Eraser King is furious.",
]
const QUICK := [
	"That was fast. Like, really fast.",
	"Blink and you missed it. So did Inky.",
]


static func game_over_line(reason: String, meters: int, new_best: bool, fails: int, run_time: float) -> String:
	if new_best and meters >= 20:
		return _pick(NEW_BEST)
	if fails >= 5 and fails % 5 == 0:
		return UiKit.t("%d tries this session. Impressive consistency.") % fails
	if run_time < 6.0:
		return _pick(QUICK)
	match reason:
		"blot":
			return _pick(BLOT)
		"eraser":
			return _pick(ERASER)
		"boss":
			return _pick(BOSS)
	return _pick(FELL)


static func _pick(lines: Array) -> String:
	return lines[randi() % lines.size()]
