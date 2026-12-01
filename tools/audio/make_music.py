"""Generates INKBOUND's music with the ElevenLabs Music API.

The API key is read from the ELEVENLABS_API_KEY environment variable (or, on Windows, from
the user's saved environment variables), so it never has to be written in a file or a chat.

Run:
  python tools/audio/make_music.py                 # make every missing track
  python tools/audio/make_music.py only=boss,menu  # (re)make just these
  python tools/audio/make_music.py list            # show the plan, make nothing

Tracks land in assets/music/<id>.mp3. Loops are written to start and end on the beat so
the game can repeat them; the stingers (win/lose) play once.
"""
import os
import sys
import time

import requests

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")
API = "https://api.elevenlabs.io/v1/music"

STYLE = ("Instrumental soundtrack for a cheerful hand-drawn mobile game for kids and families. "
         "No vocals. Warm, polished, catchy melody, clean mix. ")
LOOP = ("It must loop seamlessly: no intro, no fade-in, no fade-out, no ending, constant tempo, "
        "the last bar leads straight back into the first. ")

TRACKS = {
    "menu": (60, STYLE + LOOP +
             "Main menu theme. Cozy and inviting, a little magical: plucked strings, celesta, soft "
             "brushed drums, gentle bass, a whistled-style lead on flute. 100 BPM, major key, "
             "makes you smile and want to press play."),
    "houses": (60, STYLE + LOOP +
               "Level select inside a storybook house. Warm music-box and marimba melody, light "
               "pizzicato, soft shaker, bubbly bass. 96 BPM, curious and happy, calm enough to "
               "sit on while choosing a level."),
    "meadow": (80, STYLE + LOOP +
               "Gameplay music for a sunny meadow of doodled flowers. Bouncy and optimistic: "
               "ukulele strums, pizzicato strings, glockenspiel hooks, hand claps, playful bass. "
               "120 BPM, upbeat but not frantic, keeps you focused while drawing paths."),
    "desert": (80, STYLE + LOOP +
               "Gameplay music for a colourful crayon desert. Playful and sunny: marimba and "
               "kalimba riffs, nylon guitar, light hand percussion, wooden shakers, a bright "
               "pan-flute hook. 118 BPM, adventurous, catchy."),
    "frost": (80, STYLE + LOOP +
              "Gameplay music for snowy frosty peaks. Sparkly and crisp: celesta and glockenspiel "
              "melody, sleigh bells, plucked strings, soft timpani pulses, warm low strings. "
              "116 BPM, wintry wonder, cheerful."),
    "lagoon": (80, STYLE + LOOP +
               "Gameplay music for a watercolour tropical lagoon. Breezy and sunny: steel drums, "
               "ukulele, marimba, light bongos, bubbly synth plucks, relaxed groove. 112 BPM, "
               "carefree summer island fun."),
    "ember": (80, STYLE + LOOP +
              "Gameplay music for a friendly cartoon volcano world. Energetic and bold but still "
              "fun, not scary: punchy taiko drums, bouncy tuba bass, staccato brass hooks, fiery "
              "strings. 126 BPM, exciting final-world energy."),
    "candy": (50, STYLE + LOOP +
              "Gameplay music for a pastel candy land floating in pink clouds. Sweet, bouncy and "
              "sparkly: toy piano and music box hooks, bubbly synth plucks, glockenspiel, finger snaps, "
              "a springy bass. 124 BPM, sugary and joyful."),
    "haunted": (50, STYLE + LOOP +
                "Gameplay music for a spooky-but-cute haunted hollow at dusk. Playful mystery: "
                "pizzicato strings tiptoeing, a theremin-like lead, harpsichord, bouncy tuba, soft "
                "bells, a little swing. 112 BPM, minor key, mischievous rather than scary."),
    "clock": (50, STYLE + LOOP +
              "Gameplay music for a clockwork town of brass gears and steam. Busy and inventive: "
              "ticking woodblock and clock percussion, staccato bassoon and clarinet, plucky strings, "
              "a cheeky oom-pah rhythm. 120 BPM, precise and catchy."),
    "storm": (50, STYLE + LOOP +
              "Gameplay music for thunder skies above stormy clouds. Brave and driving: rolling "
              "timpani, galloping strings, bold horn melody, rain-like harp runs, a heroic lift. "
              "128 BPM, adventurous and windswept, exciting but still friendly."),
    "galaxy": (50, STYLE + LOOP +
               "Gameplay music for a starlight galaxy, the final world. Wondrous and grand: shimmering "
               "synth arpeggios, celesta, soaring strings, warm pads, a hopeful heroic melody, light "
               "electronic drums. 122 BPM, cosmic and triumphant."),
    "boss": (90, "Instrumental boss battle music for a cartoon mobile game for kids and families. "
             "No vocals. " + LOOP +
             "Epic, tense and thrilling, like a big animated-movie showdown: driving orchestral "
             "drums and taiko, low brass stabs, fast ostinato strings, a heroic horn melody that "
             "answers a menacing villain motif, choir-like synth pads. 140 BPM, minor key, "
             "high energy, exciting rather than scary."),
    "boss_ice": (90, "Instrumental boss battle music for a cartoon mobile game for kids and families. "
                 "No vocals. " + LOOP +
                 "An icy wizard showdown in a frozen arena: shimmering celesta and glass-harmonica "
                 "ostinato, icy plucked harp, driving orchestral percussion with taiko and sleigh-bell "
                 "accents, low brass stabs for the villain motif, a heroic horn melody fighting back, "
                 "howling wind-like synth pads. 138 BPM, minor key, frosty and thrilling, exciting "
                 "rather than scary."),
    "boss_fire": (75, "Instrumental boss battle music for a cartoon mobile game for kids and families. "
                  "No vocals. " + LOOP +
                  "A wicked fire witch showdown in a volcanic lair: a sly, swinging minor-key waltz-like "
                  "villain melody on harpsichord and pizzicato strings over driving orchestral drums, "
                  "taiko and crackling percussion, roaring low brass, fiery violin runs and a heroic horn "
                  "theme fighting back, a little mischievous and theatrical. 144 BPM, exciting rather "
                  "than scary."),
    "boss_fire_nightmare": (90, "Instrumental epic boss battle theme for an animated fantasy adventure game, no vocals. " + LOOP +
                            "A powerful, memorable villain theme for a fire witch: a bold heroic-but-menacing main melody "
                            "on French horns and trumpets, answered by a wicked, swirling harpsichord and strings motif, "
                            "pounding taiko and orchestral percussion, driving rock drums and distorted guitar power chords "
                            "underneath, a big wordless choir singing 'ah' on the climaxes, crackling cymbal swells. "
                            "150 BPM, minor key, cinematic, fierce and exciting like a final showdown, original melody."),
    "boss_fire_dragon": (90, "Instrumental epic boss battle theme for an animated fantasy adventure game, no vocals. " + LOOP +
                         "The desperate final phase of the same fire witch battle, now joined by her flame familiar: the "
                         "villain melody returns faster and bigger on full brass and strings in unison, relentless "
                         "double-time taiko and rock drums, heavy guitar riffs, a huge wordless choir, racing violin "
                         "runs and fiery brass stabs, building to a triumphant heroic counter-melody. 165 BPM, minor key, "
                         "massive, urgent and thrilling, original melody."),
    "win": (7, STYLE +
            "Short victory jingle, about 6 seconds: a joyful rising fanfare on brass and "
            "glockenspiel with a cymbal swell, ending on a bright major chord that rings out."),
    "lose": (5, STYLE +
             "Short gentle 'oops, try again' jingle, about 4 seconds: a playful descending "
             "tuba and xylophone phrase with a soft comic ending, encouraging rather than sad."),
}


def api_key():
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                key = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0]
        except OSError:
            key = ""
    return key.strip()


def make(track_id, seconds, prompt, key):
    path = os.path.join(OUT, track_id + ".mp3")
    body = {"prompt": prompt, "music_length_ms": int(seconds * 1000), "force_instrumental": True}
    for attempt in range(3):
        r = requests.post(API, params={"output_format": "mp3_44100_128"},
                          headers={"xi-api-key": key, "Content-Type": "application/json"},
                          json=body, timeout=600)
        if r.status_code == 200 and r.content:
            with open(path, "wb") as f:
                f.write(r.content)
            print(f"made {track_id}.mp3  {len(r.content) // 1024} KB")
            return True
        msg = r.text[:300].replace(key, "<key>")
        print(f"{track_id}: HTTP {r.status_code} {msg}")
        if r.status_code in (401, 403, 422):
            return False
        time.sleep(5 * (attempt + 1))
    return False


def main():
    args = sys.argv[1:]
    opts = dict(a.split("=", 1) for a in args if "=" in a)
    only = [t for t in opts.get("only", "").split(",") if t]
    if "list" in args:
        for tid, (sec, _) in TRACKS.items():
            print(f"{tid:8s} {sec:3d}s")
        print("total", sum(s for s, _ in TRACKS.values()), "seconds")
        return
    key = api_key()
    if not key:
        sys.exit("No ELEVENLABS_API_KEY found. Save it as a user environment variable first.")
    os.makedirs(OUT, exist_ok=True)
    ok = True
    for tid, (sec, prompt) in TRACKS.items():
        if only and tid not in only:
            continue
        if not only and os.path.exists(os.path.join(OUT, tid + ".mp3")):
            print(f"skip {tid} (already made)")
            continue
        ok = make(tid, sec, prompt, key) and ok
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
