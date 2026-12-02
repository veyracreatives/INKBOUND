class_name Tuning
extends RefCounted
## Every gameplay balance number lives here so the team can tune in one place.
## Units are logical pixels (the screen is 720 wide) and seconds.

const WORLD_WIDTH := 720.0
## Inky's height on screen (0 = top, 1 = bottom). Lower = more road visible ahead.
const INKY_SCREEN_Y := 0.70
const CAMERA_FOLLOW := 7.0

# --- Running ---
const SPEED_START := 210.0
const SPEED_MAX := 560.0
## Speed gained per pixel of upward progress (levels).
const SPEED_GAIN := 0.0075
## Endless: speed eases up towards a steady cruising speed instead of climbing forever.
## About 63% of the way there after SPEED_EASE_M meters, nearly flat after ~450 m.
const ENDLESS_CRUISE := 440.0
const SPEED_EASE_M := 380.0
## Propeller cap flight: speed and how far Inky is carried (meters).
const FLY_SPEED := 820.0
const FLY_MIN_M := 50.0
const FLY_MAX_M := 100.0
const METERS_PER_PX := 1.0 / 40.0

# --- Drawing ---
## How close a touch must be to the glowing pen (road end) to start drawing.
const START_RADIUS := 120.0
## Redrawing: touching your ink ahead of Inky cuts it there, but not right under Inky's feet.
const REDRAW_MIN_AHEAD := 50.0
## How close ink must get to an island's dotted road to snap onto it.
const CONNECT_RADIUS := 64.0
const POINT_SPACING := 9.0
## Per-sample smoothing of the finger path (1 = raw finger, lower = smoother).
const FINGER_SMOOTHING := 0.6
## How fast the line settles onto a resting finger.
const PEN_SETTLE := 25.0

# --- Ink ---
const INK_MAX := 1400.0
const INK_REGEN := 42.0
## Endless runs are long: a bigger ink tank that refills faster.
const ENDLESS_INK_MAX := 2100.0
const ENDLESS_INK_REGEN := 56.0
const DROPLET_INK := 260.0
const DROPLET_PICKUP := 42.0

# --- Inky ---
const INKY_RADIUS := 24.0
## Fraction of Inky's radius used for hazard hits (forgiving on purpose).
const HIT_FORGIVENESS := 0.7

# --- Generation ---
## Island index at which difficulty reaches its maximum (levels).
const DIFFICULTY_ISLANDS := 30.0
## Endless: a long, gentle climb - difficulty follows (islands / ENDLESS_DIFFICULTY_ISLANDS)
## ^ ENDLESS_DIFFICULTY_CURVE, so it stays easy for the first ~1000 m (about 40% at 1000 m)
## and reaches its maximum around 2000 m (an island is roughly 18 m).
const ENDLESS_DIFFICULTY_ISLANDS := 110.0
const ENDLESS_DIFFICULTY_CURVE := 1.35
## ...and then levels off here, so a long run stays tough but fair; forks, tile bridges and
## mixed-in world hazards keep it fresh instead.
const ENDLESS_DIFFICULTY_MAX := 0.6
## Endless forks (the road splits into two lanes of islands that merge again), piano-tile
## bridges (tap the lit tile in each row), and other worlds' hazards mixed in.
const FORK_FROM_ISLAND := 5
const BRIDGE_FROM_ISLAND := 8
const FORK_CHANCE := 0.24
const BRIDGE_CHANCE := 0.14
const FEATURE_SPACING := 4
const BRIDGE_ROW := 132.0
const MIX_HAZARDS_FROM_ISLAND := 14
## Endless island types: stepping stones (a quick run of tiny islands), crumbling islands
## (connect before they fall, or draw on to the one after) and sliding islands.
const STONES_FROM_ISLAND := 10
const STONES_CHANCE := 0.13
const SPECIAL_FROM_ISLAND := 7
const CRUMBLE_CHANCE := 0.11
const SLIDE_CHANCE := 0.13
const CRUMBLE_TIME := 6.0
## Endless mini-bosses: every MINIBOSS_EVERY_M meters the world's boss turns up and throws
## things at your road until you've reached MINIBOSS_ISLANDS more islands.
const MINIBOSS_EVERY_M := 1000
const MINIBOSS_ISLANDS := 5
const MINIBOSS_REWARD := 25
## Musical roads: a note for every this much ink drawn.
const NOTE_SPACING := 58.0
## Lost critters for the sticker book: the chance an island has one, and how close Inky
## has to pass to rescue it.
const CRITTER_CHANCE := 0.07
const CRITTER_PICKUP := 95.0
const BLOT_FROM_ISLAND := 3
const ERASER_FROM_ISLAND := 6
## Endless extras (island numbers where they start showing up).
const DRIFT_FROM_ISLAND := 18
const SPINNER_FROM_ISLAND := 30
const PLANE_FROM_ISLAND := 42
const POWER_FROM_ISLAND := 4
## Chance of a power-up in a gap (at most one every 3 islands).
const POWER_CHANCE := 0.3
## A hazard passed this close (px, edge to Inky) counts as a near miss.
const NEAR_MISS := 26.0
