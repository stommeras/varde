class_name Wind
## The wind over the island, which is a direction that wanders over minutes and gusts that come in
## stormy and calm spells, from a few seconds to a few minutes apart. The gusts are patches in a
## pattern that the wind blows across the island at TRAVEL, so the trees, particles and sound
## downwind feel a gust later. Ambient keeps the clock, and apply() moves the pattern and hands the
## wind to the shaders as global shader parameters. wind.gdshaderinc reads the pattern the same way
## gust_at() does.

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
## Seconds a gust takes to pass a point, which sets how wide the patches are. Raising it makes each
## gust last longer.
const GUST_SECONDS: float = 12.0
## The share of a second, finer octave in the pattern. It breaks a gust into a few puffs and makes
## one gust's shape unlike the next. At 0 every gust swelled and died on the same smooth curve.
const GUST_DETAIL: float = 0.35
## The finer octave's cells along one gust's width.
const DETAIL_CELLS: int = 3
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
## World units a second the pattern drifts downwind. At 6 a gust crosses the walking view in about
## 11 s, so the trees bow and the wind lines run in a patch that sweeps over the screen. Raising it
## makes gusts pass faster and lowering it makes them hang over one place longer.
const TRAVEL: float = 6.0
## Texels across the square pattern, which repeats every PATTERN_TEXELS * TEXEL world units, more
## than the island's width, and texels across one gust. The texture is 256 KB.
const PATTERN_TEXELS: int = 256
const GUST_TEXELS: int = 8
const TEXEL: float = GUST_SECONDS * TRAVEL / GUST_TEXELS
## The spread of the pattern's values, their standard deviation. At 0.26, as the simplex noise of the
## gust's time series had before gusts drifted, the bars keep the spells they were tuned for.
const SPREAD: float = 0.26
## Seconds the clock can jump in one step and still drift the pattern. A longer jump, as when a new
## island starts, leaves the pattern where it was.
const MOST_STEP: float = 60.0

## The seed of the wind's noise and pattern. The wind doesn't depend on the island, so it is fixed.
const NOISE_SEED: int = 152

## The wind clock's time at the last advance(), for scripts that move things with the wind, such as
## the lamp's embers.
static var now: float = 0.0
static var _noise: FastNoiseLite
static var _pattern: Image
static var _texture: ImageTexture
# The pattern's texel with the strongest gust.
static var _strongest: Vector2i
# World units the pattern has drifted, wrapped to one repeat of it.
static var _drift: Vector2 = Vector2.ZERO


## The unit vector, in world x and z, that the wind blows toward at time seconds.
static func direction(time: float) -> Vector2:
	return WEST_WIND.rotated(_sample(time / TURN_SECONDS, 0.0) * TURN_RANGE)


## The gust's strength over point, in world x and z, at the clock's time now, from 0 in calm air to 1
## in a full gust.
static func gust_at(point: Vector2) -> float:
	var bar: float = _bar(now)
	return smoothstep(bar, bar + GUST_RISE, _pattern_at(point / TEXEL - _drift / TEXEL))


## Moves the clock to time and drifts the pattern downwind by the seconds passed. Every point sees
## the pattern pass at TRAVEL whichever way the wind turns, so a gust never stalls or runs back.
static func advance(time: float) -> void:
	var passed: float = time - now
	if passed > 0.0 and passed <= MOST_STEP:
		_drift = (_drift + direction(time) * TRAVEL * passed).posmod(PATTERN_TEXELS * TEXEL)
	now = time


## Drifts the pattern so its strongest gust lies seconds of drift upwind of point, or downwind for
## negative seconds, as debug/shot.gd asks for a gust on the way.
static func place_gust(point: Vector2, seconds: float) -> void:
	_pattern_image()
	var at: Vector2 = point - direction(now) * TRAVEL * seconds
	_drift = (at - Vector2(_strongest) * TEXEL).posmod(PATTERN_TEXELS * TEXEL)


## Moves the clock to time and sets the global shader parameters for the wind.
static func apply(time: float) -> void:
	advance(time)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_pattern_image())
	var bar: float = _bar(now)
	RenderingServer.global_shader_parameter_set("wind_direction", direction(now))
	RenderingServer.global_shader_parameter_set("wind_gusts", _texture)
	RenderingServer.global_shader_parameter_set("wind_gust_texel", TEXEL)
	RenderingServer.global_shader_parameter_set("wind_gust_drift", _drift / TEXEL)
	RenderingServer.global_shader_parameter_set("wind_gust_bar", Vector2(bar, bar + GUST_RISE))


# The bar the pattern must clear for a gust at time, which the spells raise and lower.
static func _bar(time: float) -> float:
	return lerpf(CALM_BAR, STORMY_BAR, (_sample(time / SPELL_SECONDS, 200.0) + 1.0) / 2.0)


# The pattern at at, in texels, between the four texels around it, as the shader reads it.
static func _pattern_at(at: Vector2) -> float:
	var image: Image = _pattern_image()
	var cell := Vector2i(at.floor())
	var f: Vector2 = at - Vector2(cell)
	var x0: int = posmod(cell.x, PATTERN_TEXELS)
	var x1: int = posmod(cell.x + 1, PATTERN_TEXELS)
	var y0: int = posmod(cell.y, PATTERN_TEXELS)
	var y1: int = posmod(cell.y + 1, PATTERN_TEXELS)
	var top: float = lerpf(image.get_pixel(x0, y0).r, image.get_pixel(x1, y0).r, f.x)
	var bottom: float = lerpf(image.get_pixel(x0, y1).r, image.get_pixel(x1, y1).r, f.x)
	return lerpf(top, bottom, f.y)


# Builds the pattern once: value noise on two lattices that both repeat across the pattern, so it
# tiles without a seam, scaled to SPREAD around 0.
static func _pattern_image() -> Image:
	if _pattern != null:
		return _pattern
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var coarse: int = PATTERN_TEXELS / GUST_TEXELS
	var fine: int = coarse * DETAIL_CELLS
	var coarse_lattice := PackedFloat32Array()
	for i: int in coarse * coarse:
		coarse_lattice.append(rng.randf_range(-1.0, 1.0))
	var fine_lattice := PackedFloat32Array()
	for i: int in fine * fine:
		fine_lattice.append(rng.randf_range(-1.0, 1.0))
	var values := PackedFloat32Array()
	values.resize(PATTERN_TEXELS * PATTERN_TEXELS)
	var sum: float = 0.0
	var squares: float = 0.0
	for y: int in PATTERN_TEXELS:
		for x: int in PATTERN_TEXELS:
			var at := Vector2(x, y) / GUST_TEXELS
			var value: float = _lattice(coarse_lattice, coarse, at) + GUST_DETAIL * _lattice(fine_lattice, fine, at * DETAIL_CELLS)
			values[y * PATTERN_TEXELS + x] = value
			sum += value
			squares += value * value
	var mean: float = sum / values.size()
	var scale: float = SPREAD / sqrt(squares / values.size() - mean * mean)
	var strongest: int = 0
	for i: int in values.size():
		values[i] = (values[i] - mean) * scale
		if values[i] > values[strongest]:
			strongest = i
	_strongest = Vector2i(strongest % PATTERN_TEXELS, strongest / PATTERN_TEXELS)
	_pattern = Image.create_from_data(PATTERN_TEXELS, PATTERN_TEXELS, false, Image.FORMAT_RF, values.to_byte_array())
	return _pattern


# Smooth value noise at at, in cells of a size by size lattice that wraps.
static func _lattice(lattice: PackedFloat32Array, size: int, at: Vector2) -> float:
	var cell := Vector2i(at.floor())
	var f: Vector2 = at - Vector2(cell)
	# The quintic fade, whose slope and curve are 0 at each cell's edge, so no creases show.
	f = f * f * f * (f * (f * 6.0 - Vector2(15.0, 15.0)) + Vector2(10.0, 10.0))
	var x0: int = posmod(cell.x, size)
	var x1: int = posmod(cell.x + 1, size)
	var y0: int = posmod(cell.y, size) * size
	var y1: int = posmod(cell.y + 1, size) * size
	return lerpf(lerpf(lattice[y0 + x0], lattice[y0 + x1], f.x), lerpf(lattice[y1 + x0], lattice[y1 + x1], f.x), f.y)


# The wind's noise at x along row y, from about -1 to 1. A fixed seed, since the wind doesn't depend
# on the island and only has to vary.
static func _sample(x: float, y: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.seed = NOISE_SEED
	return _noise.get_noise_2d(x, y)
