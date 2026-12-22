class_name Moisture
## Generator step 2: a second noise layer, from 0.0 (driest cell) to 1.0 (wettest cell).

## Cycles per cell. Raising it gives smaller, more scattered wet and dry patches.
const FREQUENCY: float = 0.003


## Takes the next seed from rng, so it must run after Height.
static func generate(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var noise := Height.make_noise(rng, FREQUENCY, 4)
	var moisture: PackedFloat32Array = Bands.floats(IslandData.SIZE, _noise_rows.bind(noise))
	var lowest: float = INF
	var highest: float = -INF
	for m: float in moisture:
		if m < lowest:
			lowest = m
		if m > highest:
			highest = m
	# Fractal noise spans a different range on each seed. Stretching it to 0..1 over the whole map
	# keeps the material thresholds close in meaning between islands, though the land's own share
	# of the range still varies.
	var span: float = highest - lowest
	for i: int in moisture.size():
		moisture[i] = (moisture[i] - lowest) / span
	return moisture


static func _noise_rows(from: int, to: int, noise: FastNoiseLite) -> PackedFloat32Array:
	var size: int = IslandData.SIZE
	var rows := PackedFloat32Array()
	rows.resize((to - from) * size)
	for i: int in rows.size():
		rows[i] = noise.get_noise_2d(i % size, from + i / size)
	return rows
