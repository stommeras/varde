class_name Sun
extends DirectionalLight3D
## The sun by day and the moon by night, one directional light that casts shadows across the terrain
## and keeps the run's clock. Both cross the sky from east to west in a half circle over the south.
## Around the swap at dusk and dawn the light fades out and back in, so no one sees the shadows jump.
## The light's tint and strength reach the shaders through global shader parameters, since the
## shaders draw ramp steps and ignore the light's own color and energy.

## The parts of a day, in the order of their tints in Ramps.LIGHT.
enum Phase { DAWN, DAY, DUSK, NIGHT }

## Real seconds per game hour. Raising it lengthens the day. At 60 a day takes 24 minutes, so a run
## of 20 to 40 minutes sees the evening and often a night.
const SECONDS_PER_HOUR: float = 60.0
## The hour a run starts at, early morning with the sun low in the east.
const START_HOUR: float = 7.0
## The hours each phase starts at. Dawn runs to DAY_START, day to DUSK_START, dusk to NIGHT_START,
## and night to DAWN_START.
const DAWN_START: float = 5.0
const DAY_START: float = 6.0
const DUSK_START: float = 21.0
const NIGHT_START: float = 22.0
## Degrees along the path where the sun or moon rises and sets. Kept off the horizon, where the
## shadows grew long enough to cover most of the view.
const RISE_ANGLE: float = 15.0
const SET_ANGLE: float = 165.0
## Hours the light takes to fade out or in on each side of the swap. Between the fades it stays dark
## for an hour minus twice this. At 0.25 nothing casts a shadow for half a real minute.
const FADE_HOURS: float = 0.25
## The sun's height above the southern horizon at noon. Raising it shortens the midday shadows. 45° is
## about midsummer in southern Norway.
const NOON_ELEVATION: float = deg_to_rad(45.0)
## The hours at which the tint is fully the phase beside it, in order through the day. Between two
## keys it steps from one phase's tint to the next. The warm dawn lasts into the morning and the
## orange dusk starts in the evening, so both show while the light still casts shadows.
const TINT_HOURS: Array[float] = [5.0, 5.5, 6.5, 8.0, 19.5, 21.0, 21.5, 22.0]
const TINT_PHASES: Array[Phase] = [Phase.NIGHT, Phase.DAWN, Phase.DAWN, Phase.DAY, Phase.DAY, Phase.DUSK, Phase.DUSK, Phase.NIGHT]

## The hour of the day, from 0 up to 24.
var hour: float = START_HOUR:
	set = set_hour
## False until a run starts and after it ends, so the clock stands still.
var running: bool = false
## Game hours per SECONDS_PER_HOUR. God mode raises it to watch a day go by.
var speed: float = 1.0


func _init() -> void:
	shadow_enabled = true
	# One shadow map over the whole view. The camera is orthographic and its depth range is short, so
	# the splits of the default mode would only spend the map's resolution on bands of the same size.
	directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# How far, in shadow map texels, the shadow test moves each point out along its normal before it
	# reads the map. At the default of 2, the web build's Compatibility renderer drew dark polygons of
	# shadow acne on sunlit slopes and along crests, and at 3 a few remained. At 8 the figure's shadow
	# comes loose from its feet. Forward+ draws the frames checked the same at 2 and 5.
	shadow_normal_bias = 5.0
	hour = START_HOUR


func _process(delta: float) -> void:
	if running:
		hour += delta * speed / SECONDS_PER_HOUR


## Sets the clock to time, wrapped into one day, and moves the light and its tint to match.
func set_hour(time: float) -> void:
	hour = fposmod(time, 24.0)
	basis = Basis.looking_at(-direction(deg_to_rad(angle(hour))))
	var tinted: Vector3 = tint(hour)
	RenderingServer.global_shader_parameter_set("light_tint_from", _linear(int(tinted.x)))
	RenderingServer.global_shader_parameter_set("light_tint_to", _linear(int(tinted.y)))
	RenderingServer.global_shader_parameter_set("light_tint_weight", tinted.z)
	RenderingServer.global_shader_parameter_set("light_energy", energy(hour))


# The tint of phase as the linear color the shaders multiply by.
static func _linear(phase_tint: int) -> Vector3:
	var color: Color = Ramps.LIGHT[phase_tint].srgb_to_linear()
	return Vector3(color.r, color.g, color.b)


## The phase of the day at time.
static func phase(time: float) -> Phase:
	var at: float = fposmod(time, 24.0)
	if at < DAWN_START or at >= NIGHT_START:
		return Phase.NIGHT
	if at < DAY_START:
		return Phase.DAWN
	if at < DUSK_START:
		return Phase.DAY
	return Phase.DUSK


## True when the light is the moon at time. It swaps halfway through dusk and dawn, while it is dark.
static func is_moon(time: float) -> bool:
	var at: float = fposmod(time, 24.0)
	return at >= (DUSK_START + NIGHT_START) / 2.0 or at < (DAWN_START + DAY_START) / 2.0


## Degrees along the path of the sun or moon at time, from RISE_ANGLE when it rises to SET_ANGLE when
## it sets. It waits at either end through the half of dusk or dawn it shines in.
static func angle(time: float) -> float:
	var t: float = _arc(time, NIGHT_START, DAWN_START + 24.0 - NIGHT_START) if is_moon(time) else _arc(time, DAY_START, DUSK_START - DAY_START)
	return lerpf(RISE_ANGLE, SET_ANGLE, t)


# How far along its arc a light that rises at rise and shines for length hours is at time, from 0 to 1.
# An hour before rise counts as before it, not as the end of the previous day's arc.
static func _arc(time: float, rise: float, length: float) -> float:
	return clampf((fposmod(time - rise + 1.0, 24.0) - 1.0) / length, 0.0, 1.0)


## The light's strength at time, from 0 to 1. It is 1 through day and night, and fades to 0 over
## FADE_HOURS toward the swap halfway through dusk and dawn, where it stays dark for a while.
static func energy(time: float) -> float:
	var dusk: float = absf(wrapf(time - (DUSK_START + NIGHT_START) / 2.0, -12.0, 12.0))
	var dawn: float = absf(wrapf(time - (DAWN_START + DAY_START) / 2.0, -12.0, 12.0))
	var dark: float = (NIGHT_START - DUSK_START) / 2.0 - FADE_HOURS
	return clampf((minf(dusk, dawn) - dark) / FADE_HOURS, 0.0, 1.0)


## The tint at time, as the Phase whose tint it steps from in x, the one it steps to in y, and in z
## the share of pixels, from 0 to 1, that already show the second. The shaders dither between them.
static func tint(time: float) -> Vector3:
	var at: float = fposmod(time, 24.0)
	var count: int = TINT_HOURS.size()
	# Before the first key, the hour belongs to the stretch from the last key the day before.
	var from: int = count - 1
	for i: int in count:
		if TINT_HOURS[i] <= at:
			from = i
	var to: int = (from + 1) % count
	if TINT_PHASES[from] == TINT_PHASES[to]:
		return Vector3(TINT_PHASES[from], TINT_PHASES[from], 0.0)
	var start: float = TINT_HOURS[from]
	var end: float = TINT_HOURS[to] + (24.0 if to == 0 else 0.0)
	if at < start:
		at += 24.0
	return Vector3(TINT_PHASES[from], TINT_PHASES[to], (at - start) / (end - start))


## The unit vector from the ground toward the light at angle radians along its path. The path is a
## half circle from east (+x) over the south (+z), tilted so it peaks at NOON_ELEVATION.
static func direction(angle_radians: float) -> Vector3:
	return Vector3(cos(angle_radians), sin(angle_radians) * sin(NOON_ELEVATION), sin(angle_radians) * cos(NOON_ELEVATION))
