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
}


def make(sound_id, seconds, prompt, key):
    path = os.path.join(OUT, sound_id + ".mp3")
    body = {"text": prompt, "duration_seconds": seconds, "prompt_influence": 0.6}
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
    ok = all(make(i, *SOUNDS[i], key) for i in ids)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
