extends Node
## Crash reports through Firebase Crashlytics (InkCrash Android plugin). Crashes are
## reported by the plugin itself; script errors in the game are sent as non-fatal reports
## (a few per session at most, each different error once), with the player's id and the
## current screen attached so they can be looked up.
## Needs "android_app_id" in services/firebase_config.json.

const MAX_ERRORS := 8

var _crash: Object
var _on := false
var _sent := {}
var _queue: Array = []
var _mutex := Mutex.new()
var _logger: ErrorLogger


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Engine.has_singleton("InkCrash"):
		return
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://services/firebase_config.json"))
	if not cfg is Dictionary or String(cfg.get("android_app_id", "")) == "":
		return
	_crash = Engine.get_singleton("InkCrash")
	_on = bool(_crash.call("start", String(cfg.android_app_id), String(cfg.api_key), String(cfg.project_id),
		String(cfg.get("sender_id", ""))))
	if not _on:
		return
	_crash.call("setKey", "version", String(ProjectSettings.get_setting("application/config/version", "")))
	_logger = ErrorLogger.new()
	_logger.owner_node = self
	OS.add_logger(_logger)
	Account.changed.connect(func() -> void: _crash.call("setUser", Account.uid))
	_crash.call("setUser", Account.uid)
	get_tree().tree_changed.connect(_screen_changed)


## A breadcrumb that shows up with the next report.
func note(text: String) -> void:
	if _on:
		_crash.call("log", text)


func _screen_changed() -> void:
	var scene := get_tree().current_scene
	if _on and scene != null:
		_crash.call("setKey", "screen", String(scene.scene_file_path).get_file())


## Called from the logger (any thread): queue it, send it from the main thread.
func _push(message: String, where: String) -> void:
	_mutex.lock()
	_queue.append([message, where])
	_mutex.unlock()


func _process(_delta: float) -> void:
	if not _on or _queue.is_empty():
		return
	_mutex.lock()
	var items := _queue.duplicate()
	_queue.clear()
	_mutex.unlock()
	for it in items:
		var key := "%s@%s" % [it[0], it[1]]
		if _sent.has(key) or _sent.size() >= MAX_ERRORS:
			continue
		_sent[key] = true
		_crash.call("recordError", String(it[0]), String(it[1]))


## Hears the engine's error messages (script errors, failed loads, ...).
class ErrorLogger extends Logger:
	var owner_node: Node

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var message := rationale if rationale != "" else code
		owner_node._push(message, "%s:%d %s()" % [file.get_file(), line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass
