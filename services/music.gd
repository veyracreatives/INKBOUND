extends Node
## Background music: one looping track at a time with smooth crossfades, plus short
## one-shot jingles (win / lose). Tracks live in assets/music/<id>.mp3 (made with
## tools/audio/make_music.py). Missing tracks are simply skipped.
## Looping tracks are repeated by crossfading their last seconds into a fresh start, so a
## generated track that ends with a flourish or a fade still loops smoothly.
## Short sound effects (assets/sfx/<id>.mp3, made with tools/audio/make_sfx.py) play
## over everything through sfx(); they follow the Sound setting (Save.sound). The
## drawing scribble is a loop that plays while the finger draws (drawing()).
## Spoken lines (assets/voice/<id>.mp3, made with tools/audio/make_voice.py) play through
## voice(): the music dips while someone talks. Glacius (ice_*) gets a cold, deep echo
## through his own audio bus.

const DIR := "res://assets/music/"
const SFX_DIR := "res://assets/sfx/"
const VOICE_DIR := "res://assets/voice/"
## How much quieter the music gets while someone talks.
const TALK_DUCK_DB := 8.0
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
## Voice channels: 0 = characters, 1 = the announcer.
var _voices: Array[AudioStreamPlayer] = []
var _talking := false
var _paused := false
## Music speed (the Nightmare boss's rage plays it faster).
var _tempo := 1.0


var _notes: Array[AudioStreamPlayer] = []
var _note_next := 0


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
	_make_buses()
	for i in 2:
		var v := AudioStreamPlayer.new()
		v.volume_db = 1.0
		add_child(v)
		_voices.append(v)
	for i in 5:
		var n := AudioStreamPlayer.new()
		add_child(n)
		_notes.append(n)


## Musical roads: one note of an instrument (assets/notes), semitones from its C5.
func note(instrument: String, semitone: int, volume_db := 0.0) -> void:
	if not Save.sound or Save.sfx_volume <= 0.0:
		return
	var key := "note/" + instrument
	if not _streams.has(key):
		var path := "res://assets/notes/%s.wav" % instrument
		_streams[key] = load(path) if ResourceLoader.exists(path) else null
	var st: AudioStream = _streams[key]
	if st == null:
		return
	var p := _notes[_note_next]
	_note_next = (_note_next + 1) % _notes.size()
	p.stream = st
	p.pitch_scale = pow(2.0, semitone / 12.0)
	p.volume_db = SFX_DB - 7.0 + volume_db + _vol_db(Save.sfx_volume)
	p.play()


## Plays a short sound effect once, over the music. pitch varies it a little.
func sfx(id: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not Save.sound or Save.sfx_volume <= 0.0:
		return
	var st := _sfx_stream(id, false)
	if st == null:
		return
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = st
	p.pitch_scale = pitch
	p.volume_db = SFX_DB + volume_db + _vol_db(Save.sfx_volume)
	p.play()


## Crossfades to a looping track ("menu", "houses", a world id, "boss"). Same track: no-op.
func play(id: String, fade: float = 0.9) -> void:
	if id == _current:
		return
	tempo(1.0)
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
	_fade_to(_active, _music_db(), fade)


## Plays the music faster or slower (1 = normal).
func tempo(scale: float) -> void:
	_tempo = scale
	for p in _players:
		p.pitch_scale = scale


## Fades the music out (e.g. on a win or a fall) and plays a short jingle once.
func jingle(id: String) -> void:
	stop(0.35)
	if not Save.music:
		return
	var stream := _stream(id, false)
	if stream != null:
		_jingle.stream = stream
		_jingle.volume_db = VOLUME_DB + 1.0 + _vol_db(Save.music_volume)
		_jingle.play()


func stop(fade: float = 0.6) -> void:
	_current = ""
	_fade_out(_active, fade)


## Quieter while the game is paused.
func duck(on: bool) -> void:
	_paused = on
	if _current != "" and Save.music:
		_fade_to(_active, _music_db(), 0.25)


func _music_db() -> float:
	return VOLUME_DB - (12.0 if _paused else 0.0) - (TALK_DUCK_DB if _talking else 0.0) + _vol_db(Save.music_volume)


## A volume slider's 0..1 as decibels.
func _vol_db(v: float) -> float:
	return linear_to_db(maxf(v, 0.001))


## The music slider moved: fade to the new level.
func volumes_changed() -> void:
	if _current != "" and Save.music:
		_fade_to(_active, _music_db(), 0.15)


## Says a line out loud (assets/voice/<id>.mp3). A new line on the same channel cuts the
## old one off. Returns how long it lasts in seconds (0 when there's no such line or the
## sound is off).
func voice(id: String) -> float:
	if not Save.sound or Save.voice_volume <= 0.0:
		return 0.0
	var st := _voice_stream(id)
	if st == null:
		return 0.0
	var ch := _channel(id)
	var p := _voices[ch]
	p.stream = st
	p.bus = "VoiceIce" if id.begins_with("ice_") else ("VoiceFire" if id.begins_with("fire_") else "Voice")
	p.volume_db = 1.0 + _vol_db(Save.voice_volume)
	p.play()
	return st.get_length()


## How long a line lasts (0 if it doesn't exist).
func voice_length(id: String) -> float:
	var st := _voice_stream(id)
	return st.get_length() if st != null else 0.0


func voice_exists(id: String) -> bool:
	return _voice_stream(id) != null


## Stops a voice channel (-1: all of them).
func stop_voice(ch := 0) -> void:
	for i in _voices.size():
		if ch < 0 or ch == i:
			_voices[i].stop()


## Is someone still talking on this channel?
func voice_playing(ch := 0) -> bool:
	return _voices[ch].playing


func _channel(id: String) -> int:
	return 1 if id.begins_with("ann_") else 0


func _voice_stream(id: String) -> AudioStream:
	var key := "voice/" + id
	if not _streams.has(key):
		var path := VOICE_DIR + id + ".mp3"
		_streams[key] = load(path) if ResourceLoader.exists(path) else null
	return _streams[key]


## The voice buses: plain voices (evened out a little) and Glacius (deeper, with an icy
## echo).
func _make_buses() -> void:
	var comp := AudioEffectCompressor.new()
	comp.threshold = -18.0
	comp.ratio = 3.0
	comp.gain = 2.0
	_bus("Voice", [comp])
	var deep := AudioEffectPitchShift.new()
	deep.pitch_scale = 0.88
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.6
	echo.damping = 0.25
	echo.wet = 0.22
	echo.dry = 0.95
	echo.spread = 0.8
	var comp2 := AudioEffectCompressor.new()
	comp2.threshold = -18.0
	comp2.ratio = 3.0
	comp2.gain = 2.0
	_bus("VoiceIce", [deep, echo, comp2])
	# Pyra: a warm, theatrical echo with a little magic shimmer.
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.5
	hall.damping = 0.5
	hall.wet = 0.18
	hall.dry = 0.95
	var shimmer := AudioEffectChorus.new()
	shimmer.wet = 0.18
	var comp3 := AudioEffectCompressor.new()
	comp3.threshold = -18.0
	comp3.ratio = 3.0
	comp3.gain = 2.0
	_bus("VoiceFire", [shimmer, hall, comp3])


func _bus(bus_name: String, effects: Array) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")
	for e in effects:
		AudioServer.add_bus_effect(i, e)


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
	var target := (-9.0 + clampf(speed, 0.0, 1.0) * 5.0 + _vol_db(Save.sfx_volume)) if on else -60.0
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
	# The music dips while a character or the announcer talks.
	var talking := _voices[0].playing or _voices[1].playing
	if talking != _talking:
		_talking = talking
		if _current != "" and Save.music and not JINGLES.has(_current):
			_fade_to(_active, _music_db(), 0.3 if talking else 0.8)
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
		q.pitch_scale = _tempo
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
