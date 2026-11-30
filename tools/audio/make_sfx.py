"""Makes INKBOUND's sound effects with the ElevenLabs Sound Effects API.

Run:  python tools/audio/make_sfx.py [id ...]     (no ids = all of them)
Needs ELEVENLABS_API_KEY (environment or the Windows user environment).
Writes assets/sfx/<id>.mp3.
"""
import os
import sys
import time

import requests

sys.path.insert(0, os.path.dirname(__file__))
from make_music import api_key  # noqa: E402

API = "https://api.elevenlabs.io/v1/sound-generation"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sfx")

# id: (seconds, prompt)
SOUNDS = {
    "levelup": (2.0, "Bright magical level up sound for a cheerful cartoon mobile game: a quick rising "
                     "sparkly glockenspiel arpeggio ending in a shimmering chime, joyful and rewarding."),
    "buy": (1.2, "Cheerful cartoon shop purchase sound for a kids mobile game: a bright coin jingle "
                 "followed by a soft magical sparkle, short, happy and satisfying."),
    "equip": (0.6, "Soft cute cartoon pop with a tiny sparkle, like trying on a new outfit in a mobile game, "
                   "very short."),
    "xp_tick": (0.5, "Tiny soft cartoon coin tick, a single short bright pluck for a counting-up score, "
                     "very short and clean."),
    # Gameplay (a third value True asks for a seamless loop)
    "draw_loop": (2.0, "Seamless loop of a felt-tip marker scribbling quickly on paper, soft and pleasant "
                       "scratchy drawing sound, steady, no pauses.", True),
    "pickup": (0.5, "Cute bubbly water droplet collect sound for a cartoon game, a single bright plip "
                    "with a tiny sparkle, very short."),
    "connect": (0.9, "Satisfying cartoon snap and sparkle when a drawn road connects to an island, a bright "
                     "pop followed by a quick magical twinkle."),
    "fall": (1.5, "Cartoon falling whistle, a descending slide whistle as a little character drops away, "
                  "playful not scary."),
    "splat": (0.8, "Wet cartoon ink splat, a squishy blob splash, funny and short."),
    "erased": (0.9, "Rubber eraser rubbing quickly on paper with a squeaky cartoon swish, short."),
    "hurt": (0.6, "Cute cartoon bonk when a small character gets bumped, a soft hollow knock with a "
                  "tiny squeak, short."),
    "boss_hit": (0.9, "Big cartoon impact on a monster: a punchy thump with a wobbly boing, satisfying."),
    "ink_empty": (0.6, "Dry marker pen squeak on paper, the pen has run out of ink, short and comic."),
    "tap": (0.5, "Soft rounded UI button tap for a cartoon mobile game, a gentle wooden pop, extremely short."),
    "reward": (1.6, "Treasure chest opening in a cartoon game: a creak, a burst of coins and sparkles, "
                    "joyful and rewarding."),
    "achievement": (1.6, "Achievement unlocked sound for a kids game: a bright trumpet flourish with "
                         "glockenspiel sparkle, short and triumphant."),
    "powerup": (1.0, "Magical power-up collect sound for a cartoon mobile game: a rising sparkly whoosh "
                     "ending in a bright twinkle, energetic."),
    "shield_pop": (0.8, "A protective bubble shield popping in a cartoon game: a springy glassy boing and "
                        "soap bubble pop, satisfying."),
    "propeller": (2.0, "Little toy propeller cap spinning up and whirring as a cartoon character takes off, "
                       "cute and buzzy, rising pitch."),
    "near_miss": (0.6, "Quick cartoon whoosh as something narrowly zips past, airy and exciting, very short."),
    "milestone": (1.0, "Short cheerful milestone chime for a running game, two bright bell notes going up."),
    "mission": (0.8, "Cheerful checklist complete ding with a small sparkle, short and satisfying."),
}


def make(sound_id, seconds, prompt, key, loop=False):
    path = os.path.join(OUT, sound_id + ".mp3")
    body = {"text": prompt, "duration_seconds": seconds, "prompt_influence": 0.6}
    if loop:
        body["loop"] = True
    for attempt in range(3):
        r = requests.post(API, params={"output_format": "mp3_44100_128"},
                          headers={"xi-api-key": key, "Content-Type": "application/json"},
                          json=body, timeout=120)
        if r.status_code == 200 and r.content:
            with open(path, "wb") as f:
                f.write(r.content)
            print(f"made {sound_id}.mp3  {len(r.content) // 1024} KB")
            return True
        msg = r.text[:300].replace(key, "<key>")
        print(f"{sound_id}: HTTP {r.status_code} {msg}")
        if r.status_code in (401, 403, 422):
            return False
        time.sleep(3 * (attempt + 1))
    return False


def main():
    key = api_key()
    if not key:
        sys.exit("ELEVENLABS_API_KEY is not set.")
    os.makedirs(OUT, exist_ok=True)
    ids = sys.argv[1:] or list(SOUNDS)
    ok = all(make(i, SOUNDS[i][0], SOUNDS[i][1], key, *SOUNDS[i][2:]) for i in ids)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
