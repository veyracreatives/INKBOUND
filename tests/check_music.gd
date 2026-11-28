extends SceneTree
## Lists every music track with its length (checks they import and decode).
## Run: Godot --headless --path . -s res://tests/check_music.gd


func _initialize() -> void:
	for id in ["menu", "houses", "meadow", "desert", "frost", "lagoon", "ember", "boss", "win", "lose"]:
		var path := "res://assets/music/%s.mp3" % id
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		print("%-7s %5.1fs" % [id, s.get_length() if s else -1.0])
	quit()
