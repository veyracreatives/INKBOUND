extends Node
## Background music: one looping track at a time with smooth crossfades, plus short
## one-shot jingles (win / lose). Tracks live in assets/music/<id>.mp3 (made with
## tools/audio/make_music.py). Missing tracks are simply skipped.
## Looping tracks are repeated by crossfading their last seconds into a fresh start, so a
## generated track that ends with a flourish or a fade still loops smoothly.
## Short sound effects (assets/sfx/<id>.mp3, made with tools/audio/make_sfx.py) play
## over everything through sfx(); they follow the Sound setting (Save.sound). The
## drawing scribble is a loop that plays while the finger draws (drawing()).

const DIR := "res://assets/music/"
const SFX_DIR := "res://assets/sfx/"
const SFX_DB := -4.0
const VOLUME_DB := -5.0
const SILENT_DB := -40.0
const JINGLES := ["win", "lose"]
## Seconds of overlap when a looping track wraps around.
const LOOP_FADE := 3.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _jingle: AudioStreamPlayer
var _current := ""
var _streams := {}
var _fades: Array[Tween] = [null, null]
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _draw: AudioStreamPlayer
var _draw_on := false
var _draw_frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	_jingle = AudioStreamPlayer.new()
	_jingle.volume_db = VOLUME_DB + 1.0
	add_child(_jingle)
	_draw = AudioStreamPlayer.new()
	_draw.volume_db = -60.0
	add_child(_draw)
	for i in 6:
		var s := AudioStreamPlayer.new()
		s.volume_db = SFX_DB
		add_child(s)
		_sfx.append(s)


## Plays a short sound effect once, over the music. pitch varies it a little.
func sfx(id: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not Save.sound:
		return
	var st := _sfx_stream(id, false)
	if st == null:
		return
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = st
	p.pitch_scale = pitch
	p.volume_db = SFX_DB + volume_db
	p.play()


## Crossfades to a looping track ("menu", "houses", a world id, "boss"). Same track: no-op.
func play(id: String, fade: float = 0.9) -> void:
	if id == _current:
		return
	_current = id
	var stream := _stream(id, true)
	_fade_out(_active, fade)
	if stream == null or not Save.music:
		return
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = SILENT_DB
	p.play()
	_fade_to(_active, VOLUME_DB, fade)


## Fades the music out (e.g. on a win or a fall) and plays a short jingle once.
func jingle(id: String) -> void:
	stop(0.35)
	if not Save.music:
		return
	var stream := _stream(id, false)
	if stream != null:
		_jingle.stream = stream
		_jingle.play()


func stop(fade: float = 0.6) -> void:
	_current = ""
	_fade_out(_active, fade)


## Quieter while the game is paused.
func duck(on: bool) -> void:
	if _current != "" and Save.music:
		_fade_to(_active, VOLUME_DB - 12.0 if on else VOLUME_DB, 0.25)


## Called when the music setting changes.
func refresh() -> void:
	var id := _current
	_current = ""
	if Save.music:
		play(id if id != "" else "menu", 0.4)
	else:
		_fade_out(_active, 0.3)
		_jingle.stop()


## The scribble loop while the player draws (call every frame; it fades in and out).
func drawing(on: bool, speed := 1.0) -> void:
	_draw_frame = Engine.get_process_frames()
	on = on and Save.sound
	if on and not _draw_on:
		var st := _sfx_stream("draw_loop", true)
		if st == null:
			return
		if _draw.stream != st or not _draw.playing:
			_draw.stream = st
			_draw.play()
	_draw_on = on
	var target := (-9.0 + clampf(speed, 0.0, 1.0) * 5.0) if on else -60.0
	_draw.volume_db = move_toward(_draw.volume_db, target, 2.5 if on else 4.0)
	_draw.pitch_scale = 0.92 + clampf(speed, 0.0, 1.0) * 0.16
	if not on and _draw.volume_db <= -59.0 and _draw.playing:
		_draw.stop()


func _sfx_stream(id: String, loop: bool) -> AudioStream:
	var key := "sfx/" + id
	if not _streams.has(key):
		var path := SFX_DIR + id + ".mp3"
		var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = loop
		_streams[key] = st
	return _streams[key]


func _stream(id: String, loop: bool) -> AudioStream:
	if not _streams.has(id):
		var path := DIR + id + ".mp3"
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = false
		_streams[id] = s
	return _streams[id]


func _process(_delta: float) -> void:
	# Nobody asked for the scribble this frame (left the game mid-draw): fade it out.
	if _draw.playing and Engine.get_process_frames() - _draw_frame > 2:
		drawing(false)
	if _current == "" or JINGLES.has(_current):
		return
	var p := _players[_active]
	if not p.playing or p.stream == null:
		return
	var length := p.stream.get_length()
	if length > LOOP_FADE * 3.0 and p.get_playback_position() >= length - LOOP_FADE - 0.5:
		var stream := p.stream
		var db := p.volume_db
		_fade_out(_active, LOOP_FADE)
		_active = 1 - _active
		var q := _players[_active]
		q.stream = stream
		q.volume_db = SILENT_DB
		q.play()
		_fade_to(_active, db, LOOP_FADE * 0.6)


func _fade_to(i: int, db: float, time: float) -> void:
	if _fades[i] != null:
		_fades[i].kill()
	var tw := create_tween()
	tw.tween_property(_players[i], "volume_db", db, time).set_trans(Tween.TRANS_SINE)
	_fades[i] = tw


func _fade_out(i: int, time: float) -> void:
	var p := _players[i]
	if not p.playing:
		return
	if _fades[i] != null:
		_fades[i].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", SILENT_DB, time)
	tw.tween_callback(p.stop)
	_fades[i] = tw
