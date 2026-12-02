"""Lists the player-facing English text in the game's scripts (for translations).

Run:  python tools/extract_strings.py            prints a count and the strings
      python tools/extract_strings.py --missing  only strings not yet in translations/strings.csv
"""
import csv
import glob
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
QUOTED = re.compile(r'"((?:[^"\\]|\\.)*)"')
# Calls whose string argument is shown to the player.
SHOWN = re.compile(r'(_label|Label|button|primary_button|secondary_button|_ink_button|draw_text|popup|show_goal|'
                   r'show_world_banner|_say|say|_show_toast|_setting_row|_slider_row|_small_note|text\s*=|return|'
                   r'"name"|"tag"|"text"|"title"|NAMES|TITLES|NOTES|_tip|hint|placeholder_text|speak)', re.I)
SKIP_FILES = ("tests/", "tools/")


def strings():
    found = {}
    files = glob.glob(os.path.join(ROOT, "ui", "*.gd")) + glob.glob(os.path.join(ROOT, "game", "*.gd")) + \
        glob.glob(os.path.join(ROOT, "services", "*.gd"))
    for f in files:
        for line in open(f, encoding="utf-8"):
            code = line.strip()
            if code.startswith("#") or code.startswith("##"):
                continue
            if not SHOWN.search(line) and not re.search(r'"[A-Z][A-Z !?\'.]{3,}"', line):
                continue
            for m in QUOTED.finditer(line):
                s = m.group(1)
                if len(s) < 2 or not re.search(r"[A-Za-z]{2}", s):
                    continue
                if re.fullmatch(r"[a-z0-9_./:#%-]+", s) or s.startswith(("res://", "user://", "http", "#")):
                    continue
                if re.fullmatch(r"[A-Za-z]+_[a-z0-9_]+", s):
                    continue
                if not re.search(r"[A-Z]", s) and " " not in s:
                    continue
                found.setdefault(s, os.path.relpath(f, ROOT))
    return found


if __name__ == "__main__":
    found = strings()
    have = set()
    path = os.path.join(ROOT, "translations", "strings.csv")
    if "--missing" in sys.argv and os.path.exists(path):
        with open(path, encoding="utf-8") as fh:
            have = {row[0] for row in csv.reader(fh)}
    todo = [s for s in sorted(found) if s not in have]
    for s in todo:
        print("%-22s %s" % (found[s], s))
    print(len(todo), "strings", file=sys.stderr)
