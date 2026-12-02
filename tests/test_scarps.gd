extends "res://tests/test_case.gd"


## Every contender has a wall the player can't walk, within reach of its top, so the direct way up
## is blocked somewhere.
func test_every_contender_has_a_wall() -> void:
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		for top: int in data.contenders:
			expect(_wall_cells(data, top) > 0, "seed %d: no wall within reach of the contender at %d" % [island_seed, top])


## Cutting the walls never moves a peak's top, so the contenders keep their place in the band.
func test_walls_keep_the_tops() -> void:
	var data: IslandData = island(0)
	var copy := IslandData.new()
	copy.height = data.height.duplicate()
	copy.main_island = data.main_island
	copy.peaks = data.peaks
	copy.contenders = data.contenders
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var mask: PackedByteArray = Scarps.cut(copy, rng, PackedFloat32Array())
	expect(mask.count(1) > 0, "seed 0: the walls marked no cell")
	for peak: Peak in data.peaks:
		expect(copy.height[peak.cell] == data.height[peak.cell], "seed 0: a wall moved the top at %d" % peak.cell)


## The cliff cells beside a scarp within Scarps.REACH of top.
func _wall_cells(data: IslandData, top: int) -> int:
	var size: int = IslandData.SIZE
	var reach: int = int(Scarps.REACH)
	var count: int = 0
	for y: int in range(maxi(top / size - reach, 0), mini(top / size + reach + 1, size)):
		for x: int in range(maxi(top % size - reach, 0), mini(top % size + reach + 1, size)):
			var cell: int = y * size + x
			count += data.scarp[cell] * data.cliff[cell]
	return count
