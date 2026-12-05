class_name Wind
## The wind over the island, which is a direction that wanders over minutes and gusts that come in
## stormy and calm spells, from a few seconds to a few minutes apart. A gust blows in from upwind and
## rolls across the island at TRAVEL, so the trees, particles and sound downwind feel it later.
## Ambient keeps the clock, and apply() hands the wind to the shaders as global shader parameters,
## with the gusts in a ring of samples that wind.gdshaderinc reads the same way gust_at() does.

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
## World units a second a gust rolls downwind. At 6 a gust crosses the walking view in about 11 s, so
## the trees bow and the wind lines run in a band that sweeps over the screen. Raising it makes a
## gust arrive everywhere more at once.
const TRAVEL: float = 6.0
## Gust samples a second in the ring, and the ring's length. A gust swells over about a second, which
## 10 samples a second follow closely. The ring must hold the gusts from the island's upwind corner to
## its downwind one, MOST_LAG each way of now.
const RING_RATE: float = 10.0
const RING_SIZE: int = 4096
## Seconds a gust takes from the island's middle to its farthest corner, which is half a diagonal away.
const MOST_LAG: float = IslandData.SIZE * 0.7072 / TRAVEL
const CENTER := Vector2(IslandData.SIZE / 2.0, IslandData.SIZE / 2.0)

## The wind clock's time at the last apply(), for scripts that move things with the wind, such as
## the lamp's embers.
static var now: float = 0.0
static var _noise: FastNoiseLite
static var _ring_image: Image
static var _ring: ImageTexture
# The ticks, at RING_RATE, that the ring holds, from _ring_from up to but not including _ring_to.
static var _ring_from: int = 0
static var _ring_to: int = 0


## The unit vector, in world x and z, that the wind blows toward at time seconds.
static func direction(time: float) -> Vector2:
	return WEST_WIND.rotated(_sample(time / TURN_SECONDS, 0.0) * TURN_RANGE)


## The gust's strength at time seconds over the island's middle, from 0 in calm air to 1 in a full gust.
static func gust(time: float) -> float:
	var noise: float = _sample(time / GUST_SECONDS, 100.0) + GUST_DETAIL * _sample(time / GUST_SECONDS * 2.7, 300.0)
	var bar: float = lerpf(CALM_BAR, STORMY_BAR, (_sample(time / SPELL_SECONDS, 200.0) + 1.0) / 2.0)
	return smoothstep(bar, bar + GUST_RISE, noise)


## The gust's strength at time seconds over point, in world x and z. A point downwind of the middle
## gets the middle's gusts later, and one upwind gets them sooner.
static func gust_at(time: float, point: Vector2) -> float:
	return gust(time - (point - CENTER).dot(direction(time)) / TRAVEL)


## Sets the global shader parameters for the wind at time seconds.
static func apply(time: float) -> void:
	now = time
	var heading: Vector2 = direction(time)
	_fill_ring(time)
	RenderingServer.global_shader_parameter_set("wind_direction", heading)
	RenderingServer.global_shader_parameter_set("wind_gusts", _ring)
	# The ring slot of the gust over the world's origin. A shader takes away its point's distance
	# downwind times wind_gust_lag, which gives gust_at() up to the ring's linear steps.
	RenderingServer.global_shader_parameter_set("wind_gust_slot", fposmod((time + CENTER.dot(heading) / TRAVEL) * RING_RATE, RING_SIZE))
	RenderingServer.global_shader_parameter_set("wind_gust_lag", RING_RATE / TRAVEL)


# Writes the gusts from MOST_LAG before time to MOST_LAG after it into the ring, skipping the ticks it
# already holds. The gusts follow the clock alone, so the ring can hold ones still to come.
static func _fill_ring(time: float) -> void:
	var first: int = floori((time - MOST_LAG) * RING_RATE) - 1
	var last: int = ceili((time + MOST_LAG) * RING_RATE) + 1
	if _ring == null:
		_ring_image = Image.create_empty(RING_SIZE, 1, false, Image.FORMAT_RF)
	if first < _ring_from or first > _ring_to:
		# The clock jumped, as when a new island starts, so every tick is new.
		_ring_to = first
	if last < _ring_to:
		return
	for tick: int in range(maxi(_ring_to, first), last + 1):
		_ring_image.set_pixel(posmod(tick, RING_SIZE), 0, Color(gust(tick / RING_RATE), 0.0, 0.0))
	_ring_from = first
	_ring_to = last + 1
	if _ring == null:
		_ring = ImageTexture.create_from_image(_ring_image)
	else:
		_ring.update(_ring_image)


# The wind's noise at x along row y, from about -1 to 1. A fixed seed, since the wind doesn't depend
# on the island and only has to vary.
static func _sample(x: float, y: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.seed = 152
	return _noise.get_noise_2d(x, y)
