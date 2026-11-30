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
const SPEED_EASE_M := 160.0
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
const DROPLET_INK := 260.0
const DROPLET_PICKUP := 42.0

# --- Inky ---
const INKY_RADIUS := 24.0
## Fraction of Inky's radius used for hazard hits (forgiving on purpose).
const HIT_FORGIVENESS := 0.7

# --- Generation ---
## Island index at which difficulty reaches its maximum.
const DIFFICULTY_ISLANDS := 30.0
const BLOT_FROM_ISLAND := 3
const ERASER_FROM_ISLAND := 6
## Endless extras (island numbers where they start showing up).
const DRIFT_FROM_ISLAND := 10
const SPINNER_FROM_ISLAND := 16
const PLANE_FROM_ISLAND := 22
const POWER_FROM_ISLAND := 4
## Chance of a power-up in a gap (at most one every 3 islands).
const POWER_CHANCE := 0.3
## A hazard passed this close (px, edge to Inky) counts as a near miss.
const NEAR_MISS := 26.0
