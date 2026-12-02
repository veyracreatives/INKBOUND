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
    # Boss duels
    "parry": (0.6, "Sharp cartoon parry clang, a quick bright metallic ting with an inky splash, punchy."),
    "perfect_parry": (1.5, "Perfect parry in a cartoon action game: a crisp ringing clang that stretches into a "
                           "slow-motion shimmer and a deep whoosh, epic and satisfying."),
    "laser_charge": (1.1, "Magic laser charging up, a rising humming whine with crackling sparkles, cartoon."),
    "laser_fire": (0.8, "Magic laser beam firing, a bright zapping blast that fades, cartoon, not scary."),
    "stone_throw": (0.6, "A rock being hurled, a quick whooshing throw sound, cartoon, short."),
    "vs_slam": (1.2, "Big dramatic versus screen slam for a cartoon fighting game: a heavy impact boom with a "
                     "metallic shing."),
    "critical": (1.4, "Huge critical hit in a cartoon game: a mighty punch impact with a shockwave boom and "
                      "sparkly ring, very satisfying."),
    "mission": (0.8, "Cheerful checklist complete ding with a small sparkle, short and satisfying."),
    # Glacius, the Ice Wizard
    "ice_shard": (0.6, "A sharp ice crystal shard hurled through the air, a glassy whoosh with a crystalline "
                       "shimmer, cartoon, short."),
    "ice_knife": (0.5, "A thin ice dagger thrown fast, a whistling swish with a tiny glassy ting, cartoon, very short."),
    "ice_quake": (1.4, "A wizard slams his staff into frozen ground: a deep heavy thud, ice cracking and rumbling "
                       "as spikes of ice burst up out of the ground, cartoon."),
    "icicle_fall": (1.2, "Big icicles falling from the sky, a descending whistle building up, cartoon, no impact."),
    "ice_shatter": (0.6, "Ice crystal smashing into tiny pieces, a bright glassy crunch and tinkle, cartoon, short."),
    "spear_charge": (1.2, "A magic ice spear charging up, a rising crystalline hum with frosty crackles and a "
                          "chilly wind, cartoon."),
    "blizzard": (2.2, "A howling blizzard rushing in all at once: roaring icy wind, swirling snow and a deep "
                      "magical boom, dramatic but cartoon, not scary."),
    "freeze": (0.8, "A small cartoon character instantly freezing solid in a block of ice: a quick crackling frost "
                    "crunch and a glassy clink."),
    # Glacius on Nightmare
    "snowball_roll": (1.4, "A giant snowball rolling fast over ice and snow, a deep crunchy rumble getting closer, cartoon."),
    "sword_summon": (1.4, "A giant magic ice sword forming in the air: crystals cracking and growing together with a rising "
                          "icy shimmer and a ringing blade shing at the end, epic, cartoon."),
    "sword_slash": (0.8, "A huge sword slicing through the air in one sweep, a heavy deep whoosh with an icy whistle, epic."),
    "sword_clang": (1.0, "A giant ice sword struck hard and knocked away: a huge ringing metallic and glassy clang with a "
                         "sparkly echo, epic, satisfying."),
    "rage_roar": (2.5, "An angry ice wizard bursting into rage: a deep furious magical roar with crackling energy, rumbling "
                       "thunder and a howling wind, dramatic, cartoon, not too scary."),
    "gust": (1.2, "A sudden strong gust of icy wind sweeping past, whooshing and howling, short."),
    "absolute_zero": (4.0, "A colossal freezing spell charging up: deep rising drone, ice crackling and spreading everywhere, "
                           "wind building to a peak, ending in a huge frozen impact boom, epic, cinematic."),
    "heart_pickup": (0.8, "A warm magical healing chime with a soft heartbeat thump and sparkles, cute, short."),
    # Pyra, the Ember Witch
    "fireball": (0.8, "A magic fireball whooshing through the air with a crackling roar, cartoon, short."),
    "fire_slash": (0.7, "A crescent of flame slicing through the air, a sharp fiery whoosh, cartoon, short."),
    "fire_impact": (1.0, "A fireball exploding on stone, a fiery burst with crackling embers, cartoon, not too loud."),
    "meteor_fall": (1.3, "Flaming meteors falling from the sky, a rising roaring whistle, cartoon, no impact."),
    "fire_pillar": (1.2, "Pillars of fire bursting up out of the ground with a deep whoomph and roaring flames, cartoon."),
    "bat_swarm": (1.0, "A few little fire bats flapping and squeaking as they fly past, cartoon, short."),
    "potion_smash": (0.9, "A glass potion bottle smashing and bursting into bubbling flames, cartoon, short."),
    "sword_ignite": (1.4, "A magic sword igniting in flames: a whoosh of fire roaring up along a blade and a ringing "
                          "metal shing, epic, cartoon."),
    "witch_dash": (0.8, "A witch rushing forward in a burst of fire, a fast fiery whoosh, cartoon, short."),
    "inferno": (2.5, "A huge fire erupting all around: a deep roaring blast of flames, crackling and rumbling, "
                     "dramatic, cartoon, not scary."),
    # Pyra on Nightmare
    "clock_tick": (0.6, "One loud heavy tick of a giant magical clock, a deep wooden clack with a metallic ring, short."),
    "midnight_bell": (2.5, "A huge clock tower bell tolling once at midnight, deep and ominous, with a fiery whoosh after it."),
    "flame_wall": (1.6, "A wall of roaring fire rushing forward across the ground, a building whoosh and crackle, cartoon."),
    "dragon_roar": (2.5, "A mighty dragon roar, deep and powerful with a fiery rumble, epic but family-friendly, not gory."),
    "dragon_breath": (1.6, "A dragon breathing a long stream of fire, a roaring blast of flames, cartoon, epic."),
    "dragon_wings": (1.2, "Huge leathery dragon wings flapping powerfully twice, deep whooshes, cartoon."),
    "dragon_hurt": (1.0, "A dragon yelping in surprise and pain, a short snarl, cartoon, not scary."),
    # Boss unlocks and the flame pet
    "chain_rattle": (1.2, "Heavy iron chains rattling and straining, metallic clinks, short."),
    "chain_break": (1.8, "Heavy iron chains snapping and bursting apart with a big metallic crack and links clattering "
                         "away, then a magical whoosh, epic, satisfying."),
    "unlock_fanfare": (2.5, "A heroic new-challenge-unlocked fanfare for a cartoon game: bold brass and timpani with a "
                            "sparkly shimmer, short and exciting."),
    "pet_growl": (1.2, "A small fiery creature growling and crackling like a living campfire, cheeky and menacing, "
                       "cartoon, not scary."),
    "pet_hiss": (0.8, "A little flame spirit hissing and sputtering in pain, cartoon, short."),
    # The later worlds' hazards
    "thunder_crack": (1.6, "A sharp cartoon lightning strike: an electric zap and a big thunder crack with a short rumble, "
                           "punchy, not too long."),
    "tile_note": (0.8, "A single bright, clean piano note (middle C, C4), soft attack and a short ringing tail, "
                       "no other sounds, isolated."),
    "boing": (0.8, "A bouncy cartoon spring boing, springy and playful, short and clean."),
    "ice_whoosh": (1.0, "A frosty magical whoosh with sparkling ice chimes, cartoon power-up, short."),
    "ghost_boo": (1.0, "A cute cartoon ghost going 'wooOOoo', airy and spooky but friendly, short."),
    # The story book
    "page_turn": (0.9, "A single thick storybook page being turned, a crisp papery flip and soft whoosh, close up."),
    "rain": (6.0, "Steady gentle rain falling on paper and puddles at night, soft and melancholy, with distant "
                  "low thunder rumble, no music."),
    "thunder": (2.5, "A distant rolling thunder clap, deep and soft, cinematic, not too loud."),
    "magic_glow": (2.5, "A warm magical light slowly appearing: a soft rising shimmer of chimes and a gentle "
                        "angelic hum, hopeful."),
    "staff_tap": (1.4, "A wooden staff tapping the ground once with a burst of magic: a woody knock, a bright "
                       "ringing chime and a whoosh of wind, cartoon."),
    "wind_temple": (5.0, "High mountain wind blowing softly past a temple above the clouds, with a faint wind chime, "
                         "peaceful, no music."),
    "bully_laugh": (2.0, "A gang of mean cartoon blob monsters laughing and jeering together, goofy, kids cartoon."),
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
