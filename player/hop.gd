class_name Hop
extends RefCounted
## A small hop for the look of it. It moves nothing on the grid: the figure squats, rises HEIGHT above
## the ground on an arc and squats again as it lands.

## World units the feet rise at the top of the arc. At zoom 40 a pixel is 0.052 units, so 0.35 lifts
## the figure about 7 pixels, a quarter of its height. Raising it makes the hop read as a jump.
const HEIGHT: float = 0.35
## Seconds the figure squats before it leaves the ground. Raising it makes the hop slower to answer
## the key. At 0 the figure left the ground straight-legged, as if pulled up on a string.
const TAKEOFF_SECONDS: float = 0.06
## Seconds from leaving the ground to landing. Raising it floats the figure longer at the top.
const AIR_SECONDS: float = 0.35
## Seconds the figure takes to stand up from the squat it lands in. Raising it makes the landing
## heavier.
const LAND_SECONDS: float = 0.12
## Seconds before landing that a press still counts, and hops again as the feet touch down. Raising it
## forgives a press that comes earlier. At 0 a press a few frames early did nothing.
const BUFFER_SECONDS: float = 0.12
const _LANDING: float = TAKEOFF_SECONDS + AIR_SECONDS

## Seconds since the hop started, or -1 between hops.
var _time: float = -1.0
var _buffered: bool = false


## Starts a hop on the ground. In the air only a press in the last BUFFER_SECONDS counts.
func press() -> void:
	if _time < 0.0 or _time >= _LANDING:
		_time = 0.0
	elif _time >= _LANDING - BUFFER_SECONDS:
		_buffered = true


## Moves the hop on by delta seconds. True on the frame the feet touch the ground again.
func update(delta: float) -> bool:
	if _time < 0.0:
		return false
	var before: float = _time
	_time += delta
	var landed: bool = before < _LANDING and _time >= _LANDING
	if landed and _buffered:
		_buffered = false
		_time = 0.0
	elif _time >= _LANDING + LAND_SECONDS:
		_time = -1.0
	return landed


func airborne() -> bool:
	return _time >= TAKEOFF_SECONDS and _time < _LANDING


## World units the feet stand above the ground.
func height() -> float:
	if not airborne():
		return 0.0
	var share: float = (_time - TAKEOFF_SECONDS) / AIR_SECONDS
	return HEIGHT * 4.0 * share * (1.0 - share)


## How deep the figure squats, from 0 standing to 1 at its deepest, on the ground either side of the
## arc.
func crouch() -> float:
	if _time < 0.0 or airborne():
		return 0.0
	if _time < TAKEOFF_SECONDS:
		return _time / TAKEOFF_SECONDS
	return 1.0 - (_time - _LANDING) / LAND_SECONDS
