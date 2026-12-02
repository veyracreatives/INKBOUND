"""Merge translations/src_part*.py into translations/strings.csv for Godot.

Run: python translations/build_translations.py
Godot imports strings.csv into strings.<lang>.translation files.
"""
import csv, importlib.util, pathlib, re, sys

HERE = pathlib.Path(__file__).parent
LANGS = ["es", "pt", "fr", "de", "id", "hi"]
PH = re.compile(r"%[0-9]*[ds]")


def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.ROWS


def main():
    seen, rows, bad = set(), [], 0
    for src in sorted(HERE.glob("src_part*.py")):
        for row in load(src):
            if len(row) != 1 + len(LANGS):
                print("wrong column count:", row[0]); bad += 1; continue
            key = row[0]
            if key in seen:
                continue
            want = PH.findall(key)
            for lang, text in zip(LANGS, row[1:]):
                if PH.findall(text) != want:
                    print(f"placeholder mismatch [{lang}]: {key!r} -> {text!r}"); bad += 1
            seen.add(key)
            rows.append(row)
    out = HERE / "strings.csv"
    with out.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["keys"] + LANGS)
        w.writerows(rows)
    print(f"{len(rows)} keys -> {out}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
