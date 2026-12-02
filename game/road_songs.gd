class_name RoadSongs
extends RefCounted
## Musical roads: as you draw, every bit of ink plays the next note of a song, so each road
## sounds like a little tune. Each world has its own instrument and songs ("auto"), or the
## player picks one song in Settings. Traditional tunes are public domain; the rest are
## INKBOUND's own.
## Notes: "C5", "D#5", "Bb4"... (C5 = the instrument sample's own pitch), "R" = a rest.

const SONGS := {
	"inky": {"name": "Inky's Theme", "notes":
		"C5 E5 G5 A5 G5 E5 D5 R E5 G5 C6 B5 A5 G5 R A5 G5 E5 D5 C5 D5 E5 R G5 E5 D5 C5 R"},
	"twinkle": {"name": "Twinkle Twinkle Little Star", "notes":
		"C5 C5 G5 G5 A5 A5 G5 R F5 F5 E5 E5 D5 D5 C5 R G5 G5 F5 F5 E5 E5 D5 R G5 G5 F5 F5 E5 E5 D5 R " +
		"C5 C5 G5 G5 A5 A5 G5 R F5 F5 E5 E5 D5 D5 C5 R"},
	"ode": {"name": "Ode to Joy", "notes":
		"E5 E5 F5 G5 G5 F5 E5 D5 C5 C5 D5 E5 E5 D5 D5 R E5 E5 F5 G5 G5 F5 E5 D5 C5 C5 D5 E5 D5 C5 C5 R " +
		"D5 D5 E5 C5 D5 E5 F5 E5 C5 D5 E5 F5 E5 D5 C5 D5 G4 R E5 E5 F5 G5 G5 F5 E5 D5 C5 C5 D5 E5 D5 C5 C5 R"},
	"jacques": {"name": "Frère Jacques", "notes":
		"C5 D5 E5 C5 C5 D5 E5 C5 E5 F5 G5 R E5 F5 G5 R G5 A5 G5 F5 E5 C5 G5 A5 G5 F5 E5 C5 " +
		"C5 G4 C5 R C5 G4 C5 R"},
	"jingle": {"name": "Jingle Bells", "notes":
		"E5 E5 E5 R E5 E5 E5 R E5 G5 C5 D5 E5 R F5 F5 F5 F5 F5 E5 E5 E5 E5 D5 D5 E5 D5 R G5 R " +
		"E5 E5 E5 R E5 E5 E5 R E5 G5 C5 D5 E5 R F5 F5 F5 F5 F5 E5 E5 E5 G5 G5 F5 D5 C5 R"},
	"lamb": {"name": "Mary Had a Little Lamb", "notes":
		"E5 D5 C5 D5 E5 E5 E5 R D5 D5 D5 R E5 G5 G5 R E5 D5 C5 D5 E5 E5 E5 E5 D5 D5 E5 D5 C5 R"},
	"lullaby": {"name": "Brahms' Lullaby", "notes":
		"E5 E5 G5 R E5 E5 G5 R E5 G5 C6 B5 A5 A5 G5 R D5 E5 F5 D5 D5 E5 F5 R D5 F5 B5 A5 G5 B5 C6 R"},
	"boat": {"name": "Row, Row, Row Your Boat", "notes":
		"C5 C5 C5 D5 E5 R E5 D5 E5 F5 G5 R C6 C6 C6 G5 G5 G5 E5 E5 E5 C5 C5 C5 G5 F5 E5 D5 C5 R"},
	"elise": {"name": "Für Elise", "notes":
		"E5 D#5 E5 D#5 E5 B4 D5 C5 A4 R C4 E4 A4 B4 R E4 G#4 B4 C5 R E4 E5 D#5 E5 D#5 E5 B4 D5 C5 A4 R " +
		"C4 E4 A4 B4 R E4 C5 B4 A4 R"},
	"bridge": {"name": "London Bridge", "notes":
		"G5 A5 G5 F5 E5 F5 G5 R D5 E5 F5 R E5 F5 G5 R G5 A5 G5 F5 E5 F5 G5 R D5 G5 E5 C5 R"},
	"farm": {"name": "Old MacDonald", "notes":
		"G4 G4 G4 D4 E4 E4 D4 R B4 B4 A4 A4 G4 R D4 G4 G4 G4 D4 E4 E4 D4 R B4 B4 A4 A4 G4 R"},
	"mountain": {"name": "Hall of the Mountain King", "notes":
		"B4 C#5 D5 E5 F#5 D5 F#5 R F5 C#5 F5 R E5 C5 E5 R B4 C#5 D5 E5 F#5 D5 F#5 B5 A5 F#5 D5 F#5 A5 R"},
	"waltz": {"name": "Starlight Waltz", "notes":
		"A4 C5 E5 A5 G5 E5 F5 A5 C6 B5 G5 E5 D5 F5 A5 G5 E5 C5 B4 D5 G5 E5 C5 A4 R"},
	"tick": {"name": "Clockwork Tick", "notes":
		"C5 G4 C5 G4 E5 C5 G5 E5 F5 D5 B4 G4 C5 E5 G5 C6 R B5 G5 F5 D5 E5 C5 G4 C5 R"},
	"dunes": {"name": "Desert Dance", "notes":
		"D5 F5 A5 G5 F5 E5 D5 C#5 D5 A4 D5 F5 E5 D5 C#5 A4 R D5 E5 F5 G5 A5 Bb5 A5 G5 F5 E5 D5 R"},
}

## Each world (Worlds.LIST order): its instrument and its songs (played in turn).
const WORLDS := [
	{"instrument": "music_box", "songs": ["inky", "twinkle", "lamb"]},
	{"instrument": "marimba", "songs": ["dunes", "farm"]},
	{"instrument": "celesta", "songs": ["jingle", "lullaby"]},
	{"instrument": "harp", "songs": ["boat", "bridge"]},
	{"instrument": "piano", "songs": ["mountain", "elise"]},
	{"instrument": "music_box", "songs": ["twinkle", "inky"]},
	{"instrument": "glass", "songs": ["mountain", "elise"]},
	{"instrument": "marimba", "songs": ["tick", "jacques"]},
	{"instrument": "flute", "songs": ["ode", "boat"]},
	{"instrument": "celesta", "songs": ["waltz", "ode"]},
]
## Picking a song in Settings: these, then every song by name.
const INSTRUMENT_NAMES := {"music_box": "Music box", "celesta": "Celesta", "marimba": "Marimba", "piano": "Piano",
	"harp": "Harp", "flute": "Flute", "chiptune": "Chiptune", "glass": "Glass bells"}
const NAMES := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

static var _parsed := {}


## The song order for the Settings picker: "auto" first, then every song.
static func choices() -> Array:
	var out := ["auto"]
	out.append_array(SONGS.keys())
	return out


static func song_name(id: String) -> String:
	if id == "auto":
		return "Each world's own"
	return String(SONGS.get(id, {}).get("name", id))


## A song's notes as semitones from C5 (or null for a rest).
static func notes(id: String) -> Array:
	if not _parsed.has(id):
		var out := []
		for tok in String(SONGS.get(id, SONGS.inky).notes).split(" ", false):
			out.append(_semitone(tok))
		_parsed[id] = out
	return _parsed[id]


static func _semitone(tok: String) -> Variant:
	if tok == "R":
		return null
	var n: int = NAMES.get(tok[0], 0)
	var i := 1
	while i < tok.length() and (tok[i] == "#" or tok[i] == "b"):
		n += 1 if tok[i] == "#" else -1
		i += 1
	var octave := int(tok.substr(i))
	return n + (octave - 5) * 12
