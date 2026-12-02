extends Node
## Bringing players back and learning what they enjoy:
##   - a daily reminder notification ("Your Daily Challenge is ready!") in the evening,
##   - Google Play's own review popup, asked rarely and only after a great moment,
##   - anonymous usage stats (Firebase Analytics): which levels are won or failed, how far
##     endless runs get, which characters are picked - so we can see where players quit.
## All through the InkAds Android plugin; on other platforms everything here quietly does
## nothing. Players under 13 never get the review popup, and their usage stats stay off.

const REMINDER_HOUR := 18
## Review popup: at most this many times, this many days apart, after this many runs.
const REVIEW_MAX := 3
const REVIEW_GAP_DAYS := 60
const REVIEW_MIN_RUNS := 8
const REVIEW_MIN_DAYS := 2
const REMINDERS := [
	"Your Daily Challenge is ready!",
	"Inky misses you! Come draw a road.",
	"A new daily twist is waiting. How far can you get?",
	"Your daily reward is ready to claim!",
	"Lost critters need rescuing!",
]

var _plugin: Object


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Save.goals.has("first_seen"):
		Save.goals["first_seen"] = int(Time.get_unix_time_from_system())
	if Engine.has_singleton("InkAds"):
		_plugin = Engine.get_singleton("InkAds")
		if _plugin.has_method("analytics_start"):
			_start_analytics()
		refresh_reminder()


func available() -> bool:
	return _plugin != null and _plugin.has_method("schedule_reminder")


# ------------------------------------------------------------------ daily reminder

## Sets tomorrow's reminder (with a fresh message each time the game opens), or clears it.
func refresh_reminder() -> void:
	if not available():
		return
	if Save.reminder:
		var msg := tr(String(REMINDERS[randi() % REMINDERS.size()]))
		_plugin.call("schedule_reminder", REMINDER_HOUR, 0, "INKBOUND", msg)
	else:
		_plugin.call("cancel_reminder")


func set_reminder(on: bool) -> void:
	Save.set_reminder(on)
	if on and available() and not _plugin.call("can_notify"):
		_plugin.call("ask_notify")
	refresh_reminder()


## Once, after the first runs: Android 13+ asks the player whether notifications are OK.
func ask_once() -> void:
	if not available() or not Save.reminder or Save.goals.get("notify_asked", false) or Save.runs < 1:
		return
	Save.goals["notify_asked"] = true
	Save.write()
	if not _plugin.call("can_notify"):
		_plugin.call("ask_notify")


# ------------------------------------------------------------------ review popup

## After a great moment (a new best, a 3-star level, a boss beaten): maybe ask for a review.
func great_moment() -> void:
	if _plugin == null or not _plugin.has_method("request_review") or Account.is_child() or Save.admin:
		return
	var now := int(Time.get_unix_time_from_system())
	var asked := int(Save.goals.get("review_count", 0))
	var last := int(Save.goals.get("review_at", 0))
	var first := int(Save.goals.get("first_seen", now))
	if asked >= REVIEW_MAX or Save.runs < REVIEW_MIN_RUNS or now - first < REVIEW_MIN_DAYS * 86400:
		return
	if last > 0 and now - last < REVIEW_GAP_DAYS * 86400:
		return
	Save.goals["review_count"] = asked + 1
	Save.goals["review_at"] = now
	Save.write()
	_plugin.call("request_review")


# ------------------------------------------------------------------ usage stats

func _start_analytics() -> void:
	var f := FileAccess.open(Account.CONFIG, FileAccess.READ)
	if f == null:
		return
	var cfg: Variant = JSON.parse_string(f.get_as_text())
	if not cfg is Dictionary or String(cfg.get("android_app_id", "")) == "":
		return
	_plugin.call("analytics_start", String(cfg.get("api_key", "")), String(cfg.android_app_id),
		String(cfg.get("project_id", "")), String(cfg.get("sender_id", "")), stats_on())


## Usage stats are on unless the player turned them off - and never for players under 13.
func stats_on() -> bool:
	return Save.share_stats and not Account.is_child() and not Save.admin


func set_stats(on: bool) -> void:
	Save.set_share_stats(on)
	if _plugin != null and _plugin.has_method("analytics_enabled"):
		_plugin.call("analytics_enabled", stats_on())


## Logs an anonymous event (no names, no ad IDs). params: short strings and numbers.
func event(name: String, params := {}) -> void:
	if _plugin == null or not _plugin.has_method("log_event") or not stats_on():
		return
	_plugin.call("log_event", name, JSON.stringify(params))
