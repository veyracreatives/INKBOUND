extends CanvasLayer
## Ink-coloured fade between scenes.

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	_rect = ColorRect.new()
	_rect.color = Color("#2f6fe4")
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.modulate.a = 0.0
	add_child(_rect)


## Fades out (in the given colour, ink blue by default), switches scene and fades back in.
func go_to(scene_path: String, color := Color("#2f6fe4")) -> void:
	if _busy:
		return
	_busy = true
	_rect.color = color
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade_in := create_tween()
	fade_in.tween_property(_rect, "modulate:a", 1.0, 0.22)
	await fade_in.finished
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	var fade_out := create_tween()
	fade_out.tween_property(_rect, "modulate:a", 0.0, 0.3)
	await fade_out.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
