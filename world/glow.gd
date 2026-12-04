class_name Glow
extends WorldEnvironment
## Bloom around the few bright things on the island. The shaders draw ramp steps, which never pass
## 1.0, so nothing glows by itself. Light sources and glints multiply their color past 1.0 by the
## global shader parameters glow_source and glow_glint, and only pixels above glow_hdr_threshold
## bloom. The halo is computed at the game's 960×540, so it scales up in whole pixels like the rest.
## Glow is faint by day and full at night, following sun's hour.

## How far past full brightness a point of light draws: the lamp's glass and embers and the
## fireflies. Each is a pixel or two across, and the blur spreads its light over a hundred, so the
## glass showed no halo at 12 and only a faint one at 40. At 150 its halo covered the figure's arm
## and chest. Raising it widens and brightens their halos.
const SOURCE: float = 80.0
## How far past full brightness a glint on water or sparkle on snow draws, before the light's tint.
## Kept under SOURCE, so glints read as light catching the surface and not as lamps. The night tint
## takes about two thirds off, so at 6 moon glints showed no halo. Raising it brightens and widens
## glint halos, toward the lamp's. At 1.0 they don't glow.
const GLINT: float = 16.0
## Glow strength at noon. At 0.4 the halos were too faint to notice. Raising it makes glints and
## the zone ring bloom more by day.
const DAY_INTENSITY: float = 0.6
## Glow strength at night, when the lamp and fireflies carry the scene against the blue dark.
## Raising it widens every halo at night.
const NIGHT_INTENSITY: float = 1.5
## The hour glow starts to grow toward night, when the light starts to tint toward dusk (Sun.TINT_KEYS).
## Lowering it brings the stronger glow into the afternoon.
const EVENING_START: float = 19.5
## The hour glow has faded back to its day strength, when the dawn tint has turned white. Raising it
## keeps the stronger glow later into the morning.
const MORNING_END: float = 8.0

## The sun whose hour sets the glow's strength. Without one, glow stays at DAY_INTENSITY.
var sun: Sun


func _init() -> void:
	RenderingServer.global_shader_parameter_set("glow_source", SOURCE)
	RenderingServer.global_shader_parameter_set("glow_glint", GLINT)
	var env := Environment.new()
	# The clear color is the sea beyond the grid. Ambient and reflected light stay off, as the shaders
	# light every pixel from the ramps themselves.
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.glow_enabled = true
	# Only what the shaders push past full brightness blooms, so snow and foam at their top step
	# stay sharp.
	env.glow_hdr_threshold = 1.0
	# Godot caps each pixel's glow before the blur. At the default of 12, a source 1 or 2 pixels across
	# spread too thin to show a halo at any brightness. Raising the cap lets SOURCE and GLINT decide.
	env.glow_hdr_luminance_cap = 256.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# Each level is a blur at a coarser resolution, the first at half. The two finest give a halo a
	# few pixels wide, and the third at 0.4 adds a soft fade around it. With the third and fourth at
	# full weight, a point of light hazed a circle 60 pixels across.
	for level: int in 7:
		env.set_glow_level(level, 1.0 if level <= 1 else 0.4 if level == 2 else 0.0)
	env.glow_intensity = DAY_INTENSITY
	environment = env


func _process(_delta: float) -> void:
	if sun != null:
		environment.glow_intensity = intensity(sun.hour)


## Glow strength at time, from DAY_INTENSITY by day to NIGHT_INTENSITY by night.
static func intensity(time: float) -> float:
	return lerpf(DAY_INTENSITY, NIGHT_INTENSITY, darkness(time))


## How dark it is for glow at time, from 0 by day to 1 from the dusk swap to the dawn swap. It grows
## from EVENING_START and fades out by MORNING_END.
static func darkness(time: float) -> float:
	var at: float = fposmod(time, 24.0)
	if at >= 12.0:
		return smoothstep(EVENING_START, Sun.DUSK_SWAP, at)
	return 1.0 - smoothstep(Sun.DAWN_SWAP, MORNING_END, at)
