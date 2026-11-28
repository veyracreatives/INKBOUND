# INKBOUND: Draw or Die

Portrait, one-finger endless runner for Android (iOS later). Inky runs up the
page on their own; you draw ink roads across the gaps between floating paper islands.

Engine: **Godot 4.7.2** (GL Compatibility renderer, for low-end phones).

## Project layout

| Folder | What lives there |
|---|---|
| `game/` | Gameplay: `main.gd` (game loop, input, states), `track.gd` (the road Inky follows), `world_gen.gd` (endless islands, hazards, drops), `inky.gd`, `world_view.gd` (drawing), `tuning.gd` (**all balance numbers**) |
| `ui/` | HUD, menus, button styles |
| `services/` | `save.gd` (local save). Ads, purchases and Google sign-in will go here behind their own scripts |
| `tests/` | `sim_test.gd` (headless gameplay checks with a bot), `capture.gd` (screenshots) |
| `assets/fonts/` | Nunito (SIL Open Font License, see `Nunito-OFL.txt`) |

## Common commands (PowerShell)

Run the gameplay tests:

```powershell
& "E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path E:\INKBOUND -s res://tests/sim_test.gd
```

Build the debug APK:

```powershell
& "E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path E:\INKBOUND --export-debug "Android" E:/INKBOUND/dist/inkbound-debug.apk
```

Install on a USB-connected phone (USB debugging on):

```powershell
adb install -r E:\INKBOUND\dist\inkbound-debug.apk
```

## Rules in one breath

- Touch near the glowing pen (end of the road) and drag to draw ink. Ink snaps onto the next island's dotted road.
- Touch your own ink ahead of Inky to cut it and redraw from there (ink is refunded).
- Ink is limited: it slowly refills, and ink drops refill it faster.
- Reach the end of an unfinished road = fall. Spiky blots and patrolling erasers end the run; erasers also erase ink they touch.
- Speed, gap size and hazards rise with distance.
