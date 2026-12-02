class_name Wind
## The wind over the island, which is a direction that wanders over minutes and gusts that come in
## stormy and calm spells, from a few seconds to a few minutes apart. Ambient keeps its clock and hands both to the shaders as global shader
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
## Seconds of wind clock per unit of the gust noise. Raising it makes each gust last longer.
const GUST_SECONDS: float = 12.0
## The share of a second, finer octave in the gust noise. It breaks a gust into a few puffs and makes
## one gust's shape unlike the next. At 0 every gust swelled and died on the same smooth curve.
const GUST_DETAIL: float = 0.35
## Seconds of wind clock per unit of the gustiness noise, which raises and lowers the bar a gust must
## clear. Raising it makes stormy and calm spells last longer. With one bar for all time, gusts came
## evenly about every half minute, with never more than a minute of calm between them.
const SPELL_SECONDS: float = 240.0
## The bar at the calmest and the stormiest of the spells. Raising the calm bar lengthens calm spells,
## lowering the stormy one makes stormy spells gust almost without a break.
const CALM_BAR: float = 0.55
const STORMY_BAR: float = -0.4
## How far over the bar the gust noise must rise for a full gust. Lowering it makes gusts arrive more
## abruptly.
const GUST_RISE: float = 0.4

## The wind clock's time at the last apply(), for scripts that move things with the wind, such as
## the lamp's embers.
static var now: float = 0.0
static var _noise: FastNoiseLite


## The unit vector, in world x and z, that the wind blows toward at time seconds.
static func direction(time: float) -> Vector2:
	return WEST_WIND.rotated(_sample(time / TURN_SECONDS, 0.0) * TURN_RANGE)


## The gust's strength at time seconds, from 0 in calm air to 1 in a full gust.
static func gust(time: float) -> float:
	var noise: float = _sample(time / GUST_SECONDS, 100.0) + GUST_DETAIL * _sample(time / GUST_SECONDS * 2.7, 300.0)
	var bar: float = lerpf(CALM_BAR, STORMY_BAR, (_sample(time / SPELL_SECONDS, 200.0) + 1.0) / 2.0)
	return smoothstep(bar, bar + GUST_RISE, noise)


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
