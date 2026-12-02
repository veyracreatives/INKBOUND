class_name XpGain
extends Control
## The XP part of the result cards: "+48 XP" counting up, the XP bar filling beside the
## player's level, and a line saying where the XP came from. Emits level_up when the
## bar passes a level.

signal level_up(level: int)

const DELAY := 0.55

var from_xp := 0
var to_xp := 0
var shown := 0.0
var parts: Array = []
var _t := -1.0
var _duration := 1.0
var _level := 1
var _pop := 0.0
var _last_tick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(540, 112)


## Animates from the XP before the run to the XP after it. parts: [["Inks", 12], ...].
func play(before: int, after: int, what: Array) -> void:
	from_xp = before
	to_xp = maxi(before, after)
	shown = float(before)
	parts = what
	_level = int(Profile.level_info(before)["level"])
	_duration = clampf(0.7 + (to_xp - from_xp) / 160.0, 0.8, 2.2)
	_t = 0.0
	_last_tick = 0.0
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 2.5)
		queue_redraw()
	if _t < 0.0:
		return
	_t += delta
	var k := clampf((_t - DELAY) / _duration, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	shown = lerpf(from_xp, to_xp, k)
	if k > 0.0 and k < 1.0 and k - _last_tick > 0.08:
		_last_tick = k
		Music.sfx("xp_tick", 0.9 + k * 0.6, -8.0)
	var lv := int(Profile.level_info(int(shown))["level"])
	if lv > _level:
		_level = lv
		_pop = 1.0
		level_up.emit(lv)
	if k >= 1.0:
		_t = -1.0
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var info := Profile.level_info(int(shown))
	var bubble := Vector2(36, 30)
	AvatarIcon.paint_level(self, bubble, 28.0 * (1.0 + _pop * 0.35), int(info["level"]))
	var gain := int(round(shown)) - from_xp
	var label := UiKit.t("+%d XP") % gain
	var f := UiKit.font(900)
	var fs := 38
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bar := Rect2(Vector2(78, 15), Vector2(maxf(120.0, w - 78.0 - tw - 24.0), 30))
	ProfileBadge.draw_xp_bar(self, bar, float(info["into"]) / float(info["need"]))
	var tp := Vector2(w - tw, 44)
	draw_string_outline(f, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, UiKit.INK_DARK)
	draw_string(f, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.GOLD)
	var bits := PackedStringArray()
	for p in parts:
		if int(p[1]) > 0:
			bits.append("%s +%d" % [p[0], int(p[1])])
	var line := "   •   ".join(bits) if not bits.is_empty() else "Grab ink drops to earn XP!"
	UiKit.draw_text(self, line, w * 0.5, 92.0, 25, UiKit.MUTED, 0, 800)
