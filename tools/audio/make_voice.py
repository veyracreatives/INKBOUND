"""Makes INKBOUND's spoken lines with ElevenLabs text to speech (Eleven v3, with audio tags
like [chuckles] for acting).

Run:  python tools/audio/make_voice.py [id or prefix ...]   (no ids = every missing line)
      python tools/audio/make_voice.py force story_          (remake lines starting story_)
      python tools/audio/make_voice.py count                 (characters it would use)
Needs ELEVENLABS_API_KEY (environment or the Windows user environment).
Writes assets/voice/<id>.mp3. The game finds lines by id (see services/music.gd voice()).
The written text in the game can differ a little: these are the spoken versions.
"""
import os
import sys
import time

import requests

sys.path.insert(0, os.path.dirname(__file__))
from make_music import api_key  # noqa: E402

API = "https://api.elevenlabs.io/v1/text-to-speech/{voice}"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "voice")
MODEL = "eleven_v3"

# Who speaks: (premade voice id, stability: 0.0 creative / 0.5 natural / 1.0 robust)
CAST = {
    "narrator": ("JBFqnCBsd6RMkjVDRZzb", 0.5),   # George: warm storyteller
    "sumi": ("pqHfZKP75CvOlQylNhV4", 0.5),       # Bill: old and wise
    "ice": ("N2lVS1w4EtoT3dr4eOWO", 0.0),        # Callum: husky trickster (made icy in game)
    "blots": ("IKne3meq5aSn9XLyUdCD", 0.0),      # Charlie: loud bullies
    "announcer": ("pNInz6obpgDQGcFmaJgB", 0.0),  # Adam: big fight announcer
    "fire": ("pFZP5JQG7iQjIQuC4Bku", 0.0),       # Lily: velvety - a wicked witch (fiery echo in game)
}

LINES = {
    # ---- The Boss Fights story
    "story_0": ("narrator", "[warmly] Once upon a page... there lived a little ink drop named Inky."),
    "story_1a": ("narrator", "But the big Blots laughed at Inky."),
    "story_1b": ("blots", "[mocking laughter] Too small! Too runny! [laughs] You'll NEVER be part of a real story!"),
    "story_2": ("narrator", "[softly] One day, they splashed Inky right off the page... into the cold, empty margins."),
    "story_3": ("narrator", "[hushed] Then, through the rain... a warm light began to glow."),
    "story_4a": ("sumi", "[thoughtful] Hmm. A small drop... with a big heart."),
    "story_4b": ("narrator", "said Elder Sumi. One tap of his staff... and the bullies fled!"),
    "story_5": ("narrator", "He took Inky far away, to his temple above the clouds."),
    "story_6": ("sumi", "Bosses block the way, and you can't draw roads to them. You must learn to dodge... "
                        "to parry... [firmly] and to STRIKE!"),
    "story_7": ("narrator", "[warmly] And so... Inky's training began."),
    # ---- Elder Sumi's training
    "monk_lesson_0": ("sumi", "[chuckles] Ho ho, little one. You came! Your training starts now."),
    "monk_lesson_1": ("sumi", "Bosses won't sit still for your roads. To reach them, you must dodge... and parry!"),
    "monk_lesson_2": ("sumi", "First, DODGE. Swipe left or right to hop lanes. Dodge my stones!"),
    "monk_lesson_3": ("sumi", "[impressed] Nimble! Now, PARRY. Tap the screen just before a stone hits you."),
    "monk_lesson_4": ("sumi", "The real secret... tap at the very LAST moment, for a PERFECT PARRY. "
                              "[chuckles] It flies right back at me!"),
    "monk_lesson_5": ("sumi", "My ink orbs are fast... but they can be parried too. Show me!"),
    "monk_lesson_6": ("sumi", "[serious] Now, the most important rule. Anything that glows RED can never be parried. "
                              "Red means DODGE!"),
    "monk_lesson_7": ("sumi", "Every dodge and parry brings you closer. Fill the bar, and you'll land a CRITICAL HIT!"),
    "monk_lesson_8": ("sumi", "Now, show me everything you've learned. [excited] Spar with me!"),
    "monk_win": ("sumi", "[laughs heartily] Splendid! The bullies won't stand a chance. "
                         "You're ready for the real bosses, little ink!"),
    "monk_hit_0": ("sumi", "[playfully] Too slow, little one!"),
    "monk_hit_1": ("sumi", "[chuckles] Ho ho! Eyes open!"),
    "monk_parried_0": ("sumi", "[impressed] Good!"),
    "monk_parried_1": ("sumi", "[chuckles] Well parried!"),
    # ---- Glacius, the Ice Wizard
    "ice_start_0": ("ice", "[cold laugh] Little blot of ink... I'll freeze you SOLID!"),
    "ice_start_1": ("ice", "[menacing] Winter has come for you, ink drop!"),
    "ice_hit_0": ("ice", "[sneering] Too slow!"),
    "ice_hit_1": ("ice", "[gleeful] Brrr-illiant!"),
    "ice_hit_2": ("ice", "[chuckles] Chilly, isn't it?"),
    "ice_hit_3": ("ice", "[hissing] Feel the frost!"),
    "ice_parried_0": ("ice", "[shocked] What?!"),
    "ice_parried_1": ("ice", "[angry] Impossible!"),
    "ice_parried_2": ("ice", "[grumbling] Lucky shot..."),
    "ice_frozen_0": ("ice", "[cold laugh] Stay... frozen!"),
    "ice_frozen_1": ("ice", "[mocking] Hold still, little drop!"),
    "ice_avalanche_0": ("ice", "[shouting] AVALANCHE!"),
    "ice_phase_0": ("ice", "[furious] ENOUGH! [shouting] Feel the BLIZZARD!"),
    "ice_low_0": ("ice", "[desperate] No... ink can't melt ice!"),
    "ice_won_0": ("ice", "[smug] Winter... always... wins."),
    "ice_lost_0": ("ice", "[weakly] The thaw... has come..."),
    # Glacius on Nightmare
    "ice_start_nightmare_0": ("ice", "[cold, menacing] So... you seek my TRUE power. [shouting] Then FREEZE, little drop!"),
    "ice_sword_0": ("ice", "[shouting] Taste my blade!"),
    "ice_sword_1": ("ice", "[snarling] I'll cut you in two!"),
    "ice_sword_back_0": ("ice", "[shocked] My own blade?!"),
    "ice_sword_back_1": ("ice", "[furious] You DARE?!"),
    "ice_rage_0": ("ice", "[roaring, furious] ENOUGH! [shouting] Now you face my FURY!"),
    "ice_absolute_0": ("ice", "[slowly, booming] ABSOLUTE... [shouting] ZERO!"),
    "ice_revive_0": ("ice", "[mocking laugh] An ad won't save you twice!"),
    "ice_revive_1": ("ice", "[sneering] Back from your little break? [cold laugh] How brave."),
    "ice_revive_2": ("ice", "[menacing] Even a second chance freezes, little drop!"),
    "ice_stunned_0": ("ice", "[gasping, weak] Impossible... my power...!"),
    "ice_won_nightmare_0": ("ice", "[triumphant, booming] Kneel before the eternal WINTER!"),
    "ice_lost_nightmare_0": ("ice", "[desperate, fading] No... the ice... is cracking...!"),
    # ---- Pyra, the Ember Witch
    "fire_start_0": ("fire", "[cackles wickedly] Well, well... a little drop of ink! [sly] Come closer, dearie... and BURN!"),
    "fire_start_1": ("fire", "[purring, amused] Ooh, a visitor! [cackles] Let's turn up the heat!"),
    "fire_hit_0": ("fire", "[cackles] Too hot to handle?"),
    "fire_hit_1": ("fire", "[mocking] Sizzle sizzle, little drop!"),
    "fire_hit_2": ("fire", "[delighted laugh] Toasty!"),
    "fire_hit_3": ("fire", "[sly] Careful... you're steaming!"),
    "fire_parried_0": ("fire", "[shocked gasp] How DARE you!"),
    "fire_parried_1": ("fire", "[annoyed hiss] Insolent drip!"),
    "fire_parried_2": ("fire", "[irritated] Lucky splash..."),
    "fire_sword_0": ("fire", "[menacing whisper] Come here, dearie..."),
    "fire_sword_1": ("fire", "[shouting with glee] Taste my blade!"),
    "fire_sword_back_0": ("fire", "[outraged shriek] Ahh! My beautiful blade!"),
    "fire_sword_back_1": ("fire", "[furious] You... little... BLOT!"),
    "fire_airstrike_0": ("fire", "[shouting, gleeful] Fire from the sky!"),
    "fire_firestorm_0": ("fire", "[cackling wildly] FIRESTORM!"),
    "fire_phase_0": ("fire", "[furious, booming] ENOUGH! [shouting] Let it all BURN! INFERNO!"),
    "fire_low_0": ("fire", "[desperate] No... my flames... are fading!"),
    "fire_revive_0": ("fire", "[cackles] Back for another roasting?"),
    "fire_revive_1": ("fire", "[sly] An ad won't put out MY fire, dearie!"),
    "fire_revive_2": ("fire", "[mocking laugh] Oh, you came back! How deliciously foolish."),
    "fire_won_0": ("fire", "[triumphant cackle] Another drop... gone up in smoke!"),
    "fire_lost_0": ("fire", "[weakly, fading] My fire... burnt... out..."),
    # Pyra on Nightmare
    "fire_start_nightmare_0": ("fire", "[sing-song, menacing] Tick... tock... little drop. [cackles] Your time is UP!"),
    "fire_clock_0": ("fire", "[whispering, sly] Tick... tock..."),
    "fire_clock_1": ("fire", "[gleeful] The clock strikes YOU!"),
    "fire_midnight_0": ("fire", "[shouting, triumphant] MIDNIGHT!"),
    "fire_wall_0": ("fire", "[cackling] Walls of fire, dearie! Find the gap!"),
    "fire_dragon_0": ("fire", "[furious, booming] ENOUGH! [shouting] Rise, my pet... IGNIS! BURN THEM ALL!"),
    "fire_pet_0": ("fire", "[delighted] Isn't he ADORABLE?"),
    "fire_pet_1": ("fire", "[gleeful cackle] Get them, Ignis!"),
    "fire_revive_nightmare_0": ("fire", "[mocking] Back again? [sly] The clock is still ticking, dearie!"),
    "fire_won_nightmare_0": ("fire", "[slow, triumphant] Midnight... has come for you."),
    "fire_lost_nightmare_0": ("fire", "[weak, fading] No... my pet... my flame... gone..."),
    # ---- The announcer
    "ann_fight": ("announcer", "[shouting] FIGHT!"),
    "ann_victory": ("announcer", "[shouting] VICTORY!"),
    "ann_defeat": ("announcer", "[dramatic] Defeated..."),
    "ann_critical": ("announcer", "[shouting] CRITICAL HIT!"),
}


def make(line_id, key):
    who, text = LINES[line_id]
    voice, stability = CAST[who]
    body = {"text": text, "model_id": MODEL, "voice_settings": {"stability": stability, "similarity_boost": 0.8}}
    path = os.path.join(OUT, line_id + ".mp3")
    for attempt in range(3):
        r = requests.post(API.format(voice=voice), params={"output_format": "mp3_44100_128"},
                          headers={"xi-api-key": key, "Content-Type": "application/json"}, json=body, timeout=120)
        if r.status_code == 200 and r.content:
            with open(path, "wb") as f:
                f.write(r.content)
            print(f"made {line_id}.mp3  {len(r.content) // 1024} KB")
            return True
        msg = r.text[:300].replace(key, "<key>")
        print(f"{line_id}: HTTP {r.status_code} {msg}")
        if r.status_code in (401, 403, 422):
            return False
        time.sleep(3 * (attempt + 1))
    return False


def main():
    args = sys.argv[1:]
    force = "force" in args
    args = [a for a in args if a != "force"]
    if args == ["count"]:
        print(sum(len(t) for _, t in LINES.values()), "characters in", len(LINES), "lines")
        return
    ids = [i for i in LINES if not args or any(i == a or i.startswith(a) for a in args)]
    if not force:
        ids = [i for i in ids if args or not os.path.exists(os.path.join(OUT, i + ".mp3"))]
    key = api_key()
    if not key:
        sys.exit("ELEVENLABS_API_KEY is not set.")
    os.makedirs(OUT, exist_ok=True)
    ok = all([make(i, key) for i in ids])
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
