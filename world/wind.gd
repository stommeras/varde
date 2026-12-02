class_name Wind
## The wind over the island: a direction that wanders over minutes and gusts that come and go every
## half minute or so. Ambient keeps its clock and hands both to the shaders as global shader
## parameters, so the trees and every kind of particle lean the same way at the same time.

## Seconds of wind clock per unit of the direction's noise. Raising it turns the wind more slowly. At
## 600 the wind turns well under a degree a second and swings 30° or more over 20 minutes.
const TURN_SECONDS: float = 600.0
## Radians the direction swings each way of WEST_WIND at the noise's extremes. Raising it lets the
## wind come from any side, lowering it holds it near the west. At PI it turned more than a degree a
## second.
const TURN_RANGE: float = PI / 2.0
## The wind's heading when the noise sits at 0, toward +x, so it blows in from the sea to the west on
## average, as on the Norwegian coast.
const WEST_WIND := Vector2(1.0, 0.0)
## Seconds of wind clock per unit of the gust noise. Raising it makes gusts longer and rarer.
const GUST_SECONDS: float = 12.0
## The gust noise below which the air is calm. Raising it gives more calm and shorter gusts.
const GUST_FROM: float = 0.0
## The gust noise at which a gust is at full strength. Lowering it toward GUST_FROM makes gusts
## arrive more abruptly.
const GUST_TO: float = 0.45

## The wind clock's time at the last apply(), for scripts that move things with the wind, such as
## the lamp's embers.
static var now: float = 0.0
static var _noise: FastNoiseLite


## The unit vector, in world x and z, that the wind blows toward at time seconds.
static func direction(time: float) -> Vector2:
	return WEST_WIND.rotated(_sample(time / TURN_SECONDS, 0.0) * TURN_RANGE)


## The gust's strength at time seconds, from 0 in calm air to 1 in a full gust.
static func gust(time: float) -> float:
	return smoothstep(GUST_FROM, GUST_TO, _sample(time / GUST_SECONDS, 100.0))


## Sets the global shader parameters for the wind at time seconds.
static func apply(time: float) -> void:
	now = time
	RenderingServer.global_shader_parameter_set("wind_direction", direction(time))
	RenderingServer.global_shader_parameter_set("wind_gust", gust(time))


# The wind's noise at x along row y, from about -1 to 1. A fixed seed, since the wind doesn't depend
# on the island and only has to vary.
static func _sample(x: float, y: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.seed = 152
	return _noise.get_noise_2d(x, y)
