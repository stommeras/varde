extends "res://tests/test_case.gd"


## Every river must end in the sea, or on an earlier river that does, with no gaps along the way.
func test_every_river_reaches_the_sea() -> void:
	var size: int = IslandData.SIZE
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		expect(data.rivers.size() >= 5, "seed %d has only %d rivers" % [island_seed, data.rivers.size()])
		# The river each cell first belongs to, plus 1.
		var owner: Dictionary[int, int] = {}
		for r: int in data.rivers.size():
			var path: PackedInt32Array = data.rivers[r]
			var spring: int = path[0]
			expect(data.height[spring] >= Rivers.SPRING_HEIGHT and data.main_island[spring] == 1,
				"seed %d: river %d starts at height %f" % [island_seed, r, data.height[spring]])
			var mouth: int = path[-1]
			var joins: bool = owner.has(mouth) and owner[mouth] < r + 1
			expect(data.height[mouth] <= 0.0 or joins, "seed %d: river %d ends on land at height %f" % [island_seed, r, data.height[mouth]])
			for k: int in range(1, path.size()):
				var a: int = path[k - 1]
				var b: int = path[k]
				var apart: int = maxi(absi(a % size - b % size), absi(a / size - b / size))
				expect(apart == 1, "seed %d: river %d jumps %d cells at step %d" % [island_seed, r, apart, k])
				expect(data.fresh_water[a] == 1, "seed %d: river %d's cell %d is not fresh water" % [island_seed, r, a])
			for i: int in path:
				if not owner.has(i):
					owner[i] = r + 1


## Depth counts cells to dry land, and every river cell has a way it runs that follows its path.
func test_depth_and_flow_follow_the_rivers() -> void:
	var size: int = IslandData.SIZE
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var deepest: int = 0
		for i: int in data.fresh_water.size():
			var wet: bool = data.fresh_water[i] == 1
			expect((data.water_depth[i] > 0) == wet, "seed %d: cell %d has depth %d" % [island_seed, i, data.water_depth[i]])
			if wet and data.lake[i] == 0:
				deepest = maxi(deepest, data.water_depth[i])
		expect(deepest > Walkability.DEEP_CELLS, "seed %d: the deepest river is %d cells from its bank" % [island_seed, deepest])
		for r: int in data.rivers.size():
			var path: PackedInt32Array = data.rivers[r]
			# The last steps join the sea or a bigger river, whose water runs its own way.
			for k: int in range(1, path.size() - 3):
				var a: int = path[k - 1]
				if data.lake[a] == 1 or data.height[a] <= 0.0:
					continue
				# The way over a few steps on each side, since a single step can jog sideways off it.
				var up: int = path[maxi(k - 4, 0)]
				var down: int = path[mini(k + 3, path.size() - 1)]
				var way := Vector2(down % size - up % size, down / size - up / size).normalized()
				var flow := Vector2(data.river_flow[a * 2] - 127, data.river_flow[a * 2 + 1] - 127) / 127.0
				# Smoothing over a bend turns the flow, but never against the river.
				expect(flow.dot(way) > 0.0, "seed %d: river %d runs upstream at step %d" % [island_seed, r, k])
