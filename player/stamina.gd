class_name Stamina
extends RefCounted
## How long the player can sprint. Sprinting drains the bar, and an empty bar drops the player back to
## a walk until they press sprint again. It refills after REFILL_DELAY of not sprinting.

## Seconds of sprint a full bar holds. Raising it lets the player sprint further between rests.
const SECONDS: float = 8.0
## Seconds an empty bar takes to fill. Lowering it shortens the walk between sprints.
const REFILL_SECONDS: float = 6.0
## Seconds after a sprint ends before the bar starts to refill, so a short pause between sprints
## doesn't top it up.
const REFILL_DELAY: float = 0.75

## The share of a full bar left, 0 to 1.
var level: float = 1.0
var sprinting: bool = false
## Seconds since the player last sprinted.
var _rested: float = 0.0


## Starts a sprint if any stamina is left, however little.
func start() -> void:
	sprinting = level > 0.0


func stop() -> void:
	sprinting = false


## Moves the bar on by delta seconds. moving is true while the player moves, so pushing into a wall or
## standing still with sprint held drains nothing.
func update(delta: float, moving: bool) -> void:
	if sprinting and moving:
		_rested = 0.0
		level = maxf(level - delta / SECONDS, 0.0)
		if level == 0.0:
			sprinting = false
		return
	_rested += delta
	if _rested >= REFILL_DELAY:
		level = minf(level + delta / REFILL_SECONDS, 1.0)
