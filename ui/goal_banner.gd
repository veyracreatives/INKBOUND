class_name GoalBanner
extends Control
## The banner that drops in at the top when an achievement unlocks or a mission is done.
## Several in a row queue up and show one after another.

const SHOW := 2.6

var _queue: Array = []
var _cur := {}
var _t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_goal(title: String, text: String, reward: String, icon: String) -> void:
	_queue.append({"title": title, "text": text, "reward": reward, "icon": icon})
	if _t < 0.0:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_t = -1.0
		_cur = {}
		queue_redraw()
		return
	_cur = _queue.pop_front()
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t >= SHOW:
		_next()
	queue_redraw()


func _draw() -> void:
	if _cur.is_empty():
		return
	var top := UiKit.safe_top(get_viewport()) + 14.0
	var k := minf(_t / 0.35, 1.0)
	var out := clampf((_t - (SHOW - 0.35)) / 0.35, 0.0, 1.0)
	var y := lerpf(-150.0, top, 1.0 - pow(1.0 - k, 3.0)) - out * 170.0
	var w := minf(640.0, size.x - 40.0)
	var r := Rect2(Vector2((size.x - w) * 0.5, y), Vector2(w, 116))
	VipStyle.plate(self, r, _t, 32)
	BadgeIcon.draw(self, Vector2(r.position.x + 60, r.position.y + 58), 40, String(_cur.icon))
	var f := UiKit.font(900)
	draw_string(f, Vector2(r.position.x + 116, r.position.y + 46), String(_cur.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
		VipStyle.GOLD_DEEP.darkened(0.2))
	draw_string(f, Vector2(r.position.x + 116, r.position.y + 86), String(_cur.text), HORIZONTAL_ALIGNMENT_LEFT,
		w - 250, 32, VipStyle.BROWN)
	var reward := String(_cur.reward)
	var rw := f.get_string_size(reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	ShopPanel.WalletPill.drop_icon(self, Vector2(r.end.x - rw - 52, r.position.y + 62), 13.0)
	draw_string(f, Vector2(r.end.x - rw - 26, r.position.y + 72), reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, VipStyle.BROWN)
