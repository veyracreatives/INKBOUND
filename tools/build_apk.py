"""Builds the Android test APK and gives it a dated name for sharing.

Run:  python tools/build_apk.py
  1. Stamps the build date and git commit into res://build_info.gd (Settings shows it as
     "Version 0.1.0 · build 30 Nov 21:40 (edb45fd)"; the file is not kept in git).
  2. Exports dist/inkbound-debug.apk with Godot (headless).
  3. Copies it to dist/INKBOUND-test-<YYYY-MM-DD>.apk - the file to send to testers.
Every build is signed with the same debug key on this PC, so new APKs install over old ones.
"""
import datetime
import os
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT = r"E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
APK = os.path.join(ROOT, "dist", "inkbound-debug.apk")


def stamp() -> str:
    now = datetime.datetime.now()
    try:
        commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True,
                                text=True, check=True).stdout.strip()
        dirty = subprocess.run(["git", "status", "--porcelain"], cwd=ROOT, capture_output=True,
                               text=True).stdout.strip() != ""
        commit += "+" if dirty else ""
    except (OSError, subprocess.CalledProcessError):
        commit = "?"
    text = "%s (%s)" % (now.strftime("%d %b %H:%M"), commit)
    with open(os.path.join(ROOT, "build_info.gd"), "w", encoding="utf-8") as f:
        f.write("extends RefCounted\n## Written by tools/build_apk.py - when this build was made.\n")
        f.write('const STAMP := "%s"\n' % text)
    return text


def export() -> bool:
    os.makedirs(os.path.dirname(APK), exist_ok=True)
    before = os.path.getmtime(APK) if os.path.exists(APK) else 0.0
    p = subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--export-debug", "Android", APK],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                         errors="replace")
    exporting = False
    ok = False
    for line in p.stdout:
        if "param: #000000" in line or "savepack" in line.lower():
            exporting = True
        if exporting and "[ DONE ]" in line and "export" in line:
            ok = True
            break
        if "ERROR" in line and "export" in line.lower():
            print(line.rstrip())
    # Godot can linger after an export: stop it once the APK is written.
    p.kill()
    p.wait()
    return ok and os.path.exists(APK) and os.path.getmtime(APK) > before


def main():
    print("build", stamp())
    if not export():
        sys.exit("export failed")
    out = os.path.join(ROOT, "dist", "INKBOUND-test-%s.apk" % datetime.date.today().isoformat())
    shutil.copyfile(APK, out)
    print("ready: %s (%.1f MB)" % (out, os.path.getsize(out) / 1048576))


if __name__ == "__main__":
    main()
