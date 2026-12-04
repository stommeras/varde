class_name Synth
## Sound made in code, as buffers of samples rendered once and then played. It holds no nodes, so it
## runs in tests and on a background thread. Every filter runs here, before the buffer becomes an
## AudioStreamWAV, because the web build's default "Sample" playback hands sounds to the browser's
## own audio, where Godot's bus effects don't run.

## Samples per second. Wind has little above 4 kHz, so 22050 keeps all of it at half the work of
## 44100. Raising it only costs render time until a sound needs higher tones.
const RATE: int = 22050
## Seconds in one loop of wind. Raising it hides the repeat better and renders slower. At 4 s the
## same whoosh came back often enough to notice.
const WIND_SECONDS: float = 10.0
## Loudest sample a buffer is scaled to, under 1.0 so two layers and the volume never clip.
const PEAK: float = 0.9
## Seconds at the end of a loop that fade into its start. Too short and the seam is a click or a
## thud, too long and the faded part sounds hollow.
const SEAM_SECONDS: float = 0.5

## Seconds a breath of wind takes to swell and die away. Raising it makes each breath slower and
## more like a gust.
const BREATH_SECONDS: float = 3.0

## The two layers of wind. LOW is a rumble and HIGH a whistle, and WindSound brings both in with
## gusts and height.
enum WindLayer { LOW, HIGH }

## Hz the low layer's filter lets through. Raising it turns the rumble into a hiss.
const LOW_CUTOFF: float = 220.0
## The range in Hz the whistle's band wanders over. A wider range makes the whistle rise and fall
## more. Above about 2000 it sounded like a kettle.
const HIGH_BAND_MIN: float = 450.0
const HIGH_BAND_MAX: float = 1300.0
## How narrow the whistle's band is. Raising it gives a clearer tone, lowering it a breathier one.
## At 6 it whistled like a bottle, at 1 it was plain hiss.
const HIGH_RESONANCE: float = 2.5
## Seconds between the points the whistle's band and loudness wander through. Raising it makes each
## rise and fall slower.
const HIGH_WANDER_SECONDS: float = 0.8


## A loop of wind for layer, the same for the same rng_seed.
static func wind(rng_seed: int, layer: WindLayer) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rng_seed, layer])
	var count: int = int(WIND_SECONDS * RATE)
	var seam: int = int(SEAM_SECONDS * RATE)
	var samples: PackedFloat32Array
	match layer:
		WindLayer.LOW:
			samples = _low_wind(rng, count + seam)
		WindLayer.HIGH:
			samples = _high_wind(rng, count + seam)
	return _normalized(_looped(samples, seam))


## One breath of wind, a soft swell of whistle over rumble that starts and ends in silence. Each
## variant of rng_seed is a different breath, so repeats don't stand out.
static func breath(rng_seed: int, variant: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rng_seed, "breath", variant])
	var count: int = int(BREATH_SECONDS * RATE)
	var high := _normalized(_high_wind(rng, count))
	var low := _normalized(_low_wind(rng, count))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in count:
		var swell: float = sin(PI * i / (count - 1))
		samples[i] = (high[i] + low[i]) * swell * swell
	return _normalized(samples)


# Renders seam samples past the loop and fades them into its start, so the last sample leads on to
# the first as it leads on to the next. Noise is uncorrelated, so equal-power weights keep the
# loudness steady through the fade, where linear ones dipped by 3 dB in the middle.
static func _looped(samples: PackedFloat32Array, seam: int) -> PackedFloat32Array:
	var count: int = samples.size() - seam
	for i: int in seam:
		var t: float = float(i) / seam
		samples[i] = samples[i] * sqrt(t) + samples[count + i] * sqrt(1.0 - t)
	samples.resize(count)
	return samples


# Two one-pole low passes in a row fall off faster above the cutoff than one.
static func _low_wind(rng: RandomNumberGenerator, count: int) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(count)
	var a: float = 1.0 - exp(-TAU * LOW_CUTOFF / RATE)
	var first: float = 0.0
	var second: float = 0.0
	for i: int in count:
		first += a * (rng.randf_range(-1.0, 1.0) - first)
		second += a * (first - second)
		samples[i] = second
	return samples


# The band's center and the loudness wander, so the whistle rises and falls like air over an edge.
static func _high_wind(rng: RandomNumberGenerator, count: int) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(count)
	var step: int = int(HIGH_WANDER_SECONDS * RATE)
	var bands := _wander(rng, count, step)
	var swells := _wander(rng, count, step)
	var low: float = 0.0
	var band: float = 0.0
	var damping: float = 1.0 / HIGH_RESONANCE
	for i: int in count:
		var knot: int = i / step
		var t: float = smoothstep(0.0, 1.0, float(i % step) / step)
		var center: float = lerpf(HIGH_BAND_MIN, HIGH_BAND_MAX, lerpf(bands[knot], bands[knot + 1], t))
		# Chamberlin's filter, stable while center stays well under RATE / 6.
		var f: float = 2.0 * sin(PI * center / RATE)
		low += f * band
		var high: float = rng.randf_range(-1.0, 1.0) - low - damping * band
		band += f * high
		samples[i] = band * lerpf(swells[knot], swells[knot + 1], t)
	return samples


# Random values from 0 to 1, one per step samples, with one to spare at the end for interpolating.
static func _wander(rng: RandomNumberGenerator, count: int, step: int) -> PackedFloat32Array:
	var knots := PackedFloat32Array()
	for i: int in count / step + 2:
		knots.append(rng.randf())
	return knots


static func _normalized(samples: PackedFloat32Array) -> PackedFloat32Array:
	var loudest: float = 0.0
	for sample: float in samples:
		loudest = maxf(loudest, absf(sample))
	if loudest > 0.0:
		for i: int in samples.size():
			samples[i] *= PEAK / loudest
	return samples


## A 16-bit sound of samples, looping unless looping is false.
static func wav(samples: PackedFloat32Array, looping: bool = true) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(samples[i] * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream
