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
## The hour a run starts at. At 07:00 the sun stands 25° along its path, low in the east.
const START_HOUR: float = 7.0
## The hour dawn starts and the moon sets. Moving it earlier shortens the night.
const DAWN_START: float = 5.0
## The hour day starts and the sun rises. Dawn lasts from DAWN_START to here, and the light swaps from
## moon to sun halfway between them.
const DAY_START: float = 6.0
## The hour dusk starts and the sun sets. Moving it later lengthens the day.
const DUSK_START: float = 21.0
## The hour night starts and the moon rises. Dusk lasts from DUSK_START to here, and the light swaps
## from sun to moon halfway between them.
const NIGHT_START: float = 22.0
## The hours at which the light swaps between sun and moon, in the dark middle of dusk and dawn.
const DUSK_SWAP: float = (DUSK_START + NIGHT_START) / 2.0
const DAWN_SWAP: float = (DAWN_START + DAY_START) / 2.0
## Degrees along the path where the sun or moon rises. Kept off the horizon, where the shadows grew
## long enough to cover most of the view. Lowering it lengthens the morning shadows.
const RISE_ANGLE: float = 15.0
## Degrees along the path where the sun or moon sets, as far off the western horizon as RISE_ANGLE is
## off the eastern one. Raising it lengthens the evening shadows.
const SET_ANGLE: float = 165.0
## Hours the light takes to fade out or in on each side of the swap. Between the fades it stays dark
## for an hour minus twice this. At 0.25 nothing casts a shadow for half a real minute.
const FADE_HOURS: float = 0.25
## Hours, centered on the swaps at dusk and dawn, over which night comes and goes: the lamp's light
## fades in or out and the line of sight shrinks or grows. Raising it makes the change slower. At
## 0.25 it takes a quarter of a real minute, inside the dark between the fades of the sun and moon.
const NIGHT_EASE_HOURS: float = 0.25
## The sun's height above the southern horizon at noon. Raising it shortens the midday shadows. 45° is
## about midsummer in southern Norway.
const NOON_ELEVATION: float = deg_to_rad(45.0)
## World units toward the sun that the shadow map reaches past the view. Godot flattens whatever stands
## nearer the sun onto the map's near side, one vertex at a time. At its default of 20 that bent the
## large triangles of a far mountain, and its shadow over a lake broke up and came back as the camera
## turned or walked, so the water flashed. This is how far a ray at RISE_ANGLE runs from the sea up to
## the summit's height, so no terrain lies past it. Lowering it brings the flashes back, first in the
## morning and evening. Only the Compatibility renderer takes it, in the web build and on desktops
## without Vulkan. Godot's shadow bias grows with the reach in both renderers. In Compatibility the
## figure's shadow stayed at its feet, but in Forward+ it came loose, and Forward+ keeps far shadows
## whole at the default.
const SHADOW_REACH: float = IslandTerrain.SUMMIT_HEIGHT / (sin(deg_to_rad(RISE_ANGLE)) * sin(NOON_ELEVATION))
## The hours at which the tint is fully a phase's tint, in order through the day. Between two keys
## it steps from one tint to the next. The warm dawn lasts into the morning and the orange dusk starts
## in the evening, so both show while the light still casts shadows. Moving a key toward its
## neighbor shortens that step.
const TINT_KEYS: Dictionary[float, Phase] = {
	5.0: Phase.NIGHT, 5.5: Phase.DAWN, 6.5: Phase.DAWN, 8.0: Phase.DAY,
	19.5: Phase.DAY, 21.0: Phase.DUSK, 21.5: Phase.DUSK, 22.0: Phase.NIGHT,
}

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
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		directional_shadow_pancake_size = SHADOW_REACH
	hour = START_HOUR


func _process(delta: float) -> void:
	if running:
		hour += delta * speed / SECONDS_PER_HOUR


## Sets the clock to time, wrapped into one day, and moves the light and its tint to match.
func set_hour(time: float) -> void:
	hour = fposmod(time, 24.0)
	var toward: Vector3 = direction(deg_to_rad(angle(hour)))
	basis = Basis.looking_at(-toward)
	RenderingServer.global_shader_parameter_set("light_direction", toward)
	var tinted: Vector3 = tint_step(hour)
	RenderingServer.global_shader_parameter_set("light_tint_from", _linear(int(tinted.x)))
	RenderingServer.global_shader_parameter_set("light_tint_to", _linear(int(tinted.y)))
	RenderingServer.global_shader_parameter_set("light_tint_weight", tinted.z)
	RenderingServer.global_shader_parameter_set("light_energy", energy(hour))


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
	return at >= DUSK_SWAP or at < DAWN_SWAP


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
	var dusk: float = absf(wrapf(time - DUSK_SWAP, -12.0, 12.0))
	var dawn: float = absf(wrapf(time - DAWN_SWAP, -12.0, 12.0))
	var dark: float = NIGHT_START - DUSK_SWAP - FADE_HOURS
	return clampf((minf(dusk, dawn) - dark) / FADE_HOURS, 0.0, 1.0)


## How far into night it is at time, from 0 by day to 1 by night. It eases across NIGHT_EASE_HOURS
## around the swaps at dusk and dawn. The lamp shines by it, and the line of sight shrinks by it.
static func night(time: float) -> float:
	var dusk: float = wrapf(time - DUSK_SWAP, -12.0, 12.0)
	var dawn: float = wrapf(DAWN_SWAP - time, -12.0, 12.0)
	# Each is positive on the night side of its swap. Between the swaps, the nearer one decides.
	var nearer: float = dusk if absf(dusk) < absf(dawn) else dawn
	return clampf(nearer / NIGHT_EASE_HOURS + 0.5, 0.0, 1.0)


## Where the tint stands at time, between the tints of two phases. x is the Phase it steps from, y
## the Phase it steps to, and z the share of pixels, from 0 to 1, that already show y's tint. The
## shaders dither between the two.
static func tint_step(time: float) -> Vector3:
	var at: float = fposmod(time, 24.0)
	var hours: Array[float] = TINT_KEYS.keys()
	# Before the first key, the hour belongs to the stretch from the last key the day before.
	var from: int = hours.size() - 1
	for i: int in hours.size():
		if hours[i] <= at:
			from = i
	var to: int = (from + 1) % hours.size()
	var from_phase: Phase = TINT_KEYS[hours[from]]
	var to_phase: Phase = TINT_KEYS[hours[to]]
	if from_phase == to_phase:
		return Vector3(from_phase, from_phase, 0.0)
	var start: float = hours[from]
	var end: float = hours[to] + (24.0 if to == 0 else 0.0)
	if at < start:
		at += 24.0
	return Vector3(from_phase, to_phase, (at - start) / (end - start))


## The time at hour with its phase and the light's angle, such as "kl. 21:30 skumring (måne 15°)",
## for god mode's panel and the debug view.
static func clock(time: float) -> String:
	var minutes: int = int(fposmod(time, 24.0) * 60.0)
	return TranslationServer.translate("GOD_TIME") % [minutes / 60, minutes % 60,
			TranslationServer.translate("PHASE_" + Phase.keys()[phase(time)]),
			TranslationServer.translate("GOD_MOON" if is_moon(time) else "GOD_SUN"), angle(time)]


## The unit vector from the ground toward the light at angle radians along its path. The path is a
## half circle from east (+x) over the south (+z), tilted so it peaks at NOON_ELEVATION.
static func direction(angle_radians: float) -> Vector3:
	return Vector3(cos(angle_radians), sin(angle_radians) * sin(NOON_ELEVATION), sin(angle_radians) * cos(NOON_ELEVATION))
