class_name Hop
extends RefCounted
## A small hop for the look of it. It moves nothing on the grid: the figure squats, leaves the ground
## at a fixed speed upward, falls back under gravity and squats again where its feet meet the ground.
## The arc is in world height, so walking uphill lands it sooner and downhill keeps it up longer.

## World units the feet rise at the top of the arc on flat ground. At zoom 40 a pixel is 0.052 units,
## so 0.35 lifts the figure about 7 pixels, a quarter of its height. Raising it makes the hop read as
## a jump.
const HEIGHT: float = 0.35
## Seconds the figure squats before it leaves the ground. Raising it makes the hop slower to answer
## the key. At 0 the figure left the ground straight-legged, as if pulled up on a string.
const TAKEOFF_SECONDS: float = 0.06
## Seconds from leaving the ground to landing on flat ground. With HEIGHT it sets the speed upward and
## the gravity. Raising it floats the figure longer at the top.
const AIR_SECONDS: float = 0.35
## Seconds the figure takes to stand up from the squat it lands in. Raising it makes the landing
## heavier.
const LAND_SECONDS: float = 0.12
## Seconds a press in the air still counts, and hops again as the feet touch down. Raising it forgives
## a press that comes earlier. At 0 a press a few frames early did nothing.
const BUFFER_SECONDS: float = 0.12
const _SPEED: float = 4.0 * HEIGHT / AIR_SECONDS
const _GRAVITY: float = 8.0 * HEIGHT / (AIR_SECONDS * AIR_SECONDS)

enum _Phase { STANDING, TAKEOFF, AIR, LANDING }

var _phase: _Phase = _Phase.STANDING
## Seconds into the takeoff or the landing.
var _time: float = 0.0
## The feet's world height and speed upward while in the air.
var _feet: float = 0.0
var _speed: float = 0.0
var _ground: float = 0.0
## Seconds left on a press made in the air.
var _buffer: float = 0.0


## Starts a hop on the ground, or holds the press for BUFFER_SECONDS in the air.
func press() -> void:
	if _phase == _Phase.STANDING or _phase == _Phase.LANDING:
		_phase = _Phase.TAKEOFF
		_time = 0.0
	elif _phase == _Phase.AIR:
		_buffer = BUFFER_SECONDS


## Moves the hop on by delta seconds over ground at world height ground. True on the frame the feet
## touch the ground again.
func update(delta: float, ground: float) -> bool:
	_ground = ground
	_time += delta
	_buffer -= delta
	match _phase:
		_Phase.TAKEOFF:
			if _time >= TAKEOFF_SECONDS:
				_phase = _Phase.AIR
				_feet = ground
				_speed = _SPEED
				_fall(_time - TAKEOFF_SECONDS)
		_Phase.AIR:
			_fall(delta)
			if _speed < 0.0 and _feet <= ground:
				_phase = _Phase.LANDING
				_time = 0.0
				if _buffer > 0.0:
					_buffer = 0.0
					_phase = _Phase.TAKEOFF
				return true
		_Phase.LANDING:
			if _time >= LAND_SECONDS:
				_phase = _Phase.STANDING
	return false


# Ground that rises past the rising feet carries them up with it.
func _fall(delta: float) -> void:
	_feet = maxf(_feet + _speed * delta - _GRAVITY * delta * delta / 2.0, _ground)
	_speed -= _GRAVITY * delta


func airborne() -> bool:
	return _phase == _Phase.AIR


## World units the feet stand above the ground.
func height() -> float:
	return _feet - _ground if airborne() else 0.0


## The feet's speed upward as a share of the speed they left at: 1 leaving the ground, 0 at the top,
## and -1 on flat ground as they land. Downhill it falls past -1.
func rise() -> float:
	return _speed / _SPEED if airborne() else 0.0


## How deep the figure squats, from 0 standing to 1 at its deepest, on the ground either side of the
## arc.
func crouch() -> float:
	match _phase:
		_Phase.TAKEOFF:
			return minf(_time / TAKEOFF_SECONDS, 1.0)
		_Phase.LANDING:
			return 1.0 - _time / LAND_SECONDS
	return 0.0
