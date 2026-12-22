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
			# A spring can lie in the bed of a wide river beside it, which sinks it below the ground it
			# was picked on.
			var sunk: float = (Rivers.SINK + Rivers.SINK_WIDE * Rivers.MAX_RADIUS) / Walkability.SUMMIT_UNITS
			expect(data.height[spring] >= Rivers.SPRING_HEIGHT - sunk and data.main_island[spring] == 1,
				"seed %d: river %d starts at height %f" % [island_seed, r, data.height[spring]])
			for peak: Peak in data.peaks:
				var apart: float = Vector2(spring % size, spring / size).distance_to(Vector2(peak.cell % size, peak.cell / size))
				expect(apart >= Rivers.SPRING_TOP_CLEARANCE, "seed %d: river %d starts %.1f cells from a top" % [island_seed, r, apart])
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


## A river's water lies in a bed below its banks, never runs uphill, and stays above the sea on land.
func test_rivers_run_downhill_in_beds() -> void:
	# Cells below a spring or a lake over which the bed eases down, which the banks don't count for.
	const EASE_CELLS: int = 12
	var size: int = IslandData.SIZE
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var uphill: int = 0
		var sunken: int = 0
		var inland: int = 0
		for path: PackedInt32Array in data.rivers:
			var running: int = 0
			for k: int in range(1, path.size()):
				uphill += int(data.height[path[k]] > data.height[path[k - 1]] + 1e-6)
				var i: int = path[k]
				# Close to the sea the bed rises to meet it.
				running = 0 if data.lake[i] == 1 else running + 1
				if running <= EASE_CELLS or data.height[i] < 0.02:
					continue
				# The ground two cells past the water on both sides, at right angles to the river.
				var across := Vector2(127 - data.river_flow[i * 2 + 1], data.river_flow[i * 2] - 127).normalized()
				if across == Vector2.ZERO:
					continue
				inland += 1
				var banks: float = 0.0
				for side: float in [-1.0, 1.0]:
					var out: Vector2 = IslandData.center(i)
					while data.fresh_water[IslandData.index(int(out.x), int(out.y))] == 1:
						out += across * side
					out += across * side * 2.0
					banks += data.height[IslandData.index(int(out.x), int(out.y))] / 2.0
				sunken += int(banks > data.height[i] + 0.5 / Walkability.SUMMIT_UNITS)
		expect(uphill == 0, "seed %d: %d river cells run uphill" % [island_seed, uphill])
		# A river along a hillside has ground below it on one side. Painted on the ground's own height,
		# rivers scored about 0.44 on seeds 1 and 5, and in beds they score 0.85 to 0.92.
		expect(sunken > inland * 0.7, "seed %d: only %d of %d river cells lie below their banks" % [island_seed, sunken, inland])


## The player wades rivers, so only waterfalls on steep ground may block. Where the bed's levels met in
## steps in the water, 5 to 14% of the river cells on seeds 0 to 9 were cliffs, and 1 to 6% without.
func test_rivers_can_be_waded() -> void:
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var river: int = 0
		var blocked: int = 0
		for i: int in data.fresh_water.size():
			if data.fresh_water[i] == 1 and data.lake[i] == 0 and data.height[i] > 0.0:
				river += 1
				blocked += data.cliff[i]
		expect(blocked < river * 0.07, "seed %d: %d of %d river cells are cliffs" % [island_seed, blocked, river])


## A river that reaches the sea runs into it as moving water and its current carries on past the
## mouth, so the mouth opens onto the coast. A flat strip of land along the coast once turned the
## last stretch of most rivers into a still lake that ran parallel to the shore before it touched the
## sea, which read as a pool behind the beach. With no current past the mouth, the coast's surf ran
## across it.
func test_rivers_run_into_the_sea() -> void:
	# Land cells before the sea that must be running water. A hollow a few cells up can still fill as a
	# puddle the river crosses, as on seed 2, which reads as part of the channel.
	const MOUTH: int = 2
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var mouths: int = 0
		var stilled: int = 0
		for r: int in data.rivers.size():
			var path: PackedInt32Array = data.rivers[r]
			if data.height[path[-1]] > 0.0:
				continue
			mouths += 1
			expect(_open_sea(data, path[-1]), "seed %d: river %d ends in a basin closed off from the sea" % [island_seed, r])
			# The current runs on past the mouth, so the shader keeps the surf off it.
			var out: int = _down_sea_floor(data, path[-1], 4)
			var current := Vector2(data.river_flow[out * 2] - 127, data.river_flow[out * 2 + 1] - 127) / 127.0
			expect(current.length() > 0.4, "seed %d: river %d's current is %.2f 4 cells out to sea" % [island_seed, r, current.length()])
			for k: int in range(maxi(path.size() - 1 - MOUTH, 0), path.size() - 1):
				var i: int = path[k]
				var flow := Vector2(data.river_flow[i * 2] - 127, data.river_flow[i * 2 + 1] - 127)
				if data.lake[i] == 1 or flow.length() < 64.0:
					stilled += 1
					break
		expect(stilled == 0, "seed %d: %d of %d river mouths end in still water" % [island_seed, stilled, mouths])


## True when the sea cell sea connects to the grid's edge, or to more cells than any inland basin has.
## Flooding the whole sea of an island takes seconds.
static func _open_sea(data: IslandData, sea: int) -> bool:
	var size: int = IslandData.SIZE
	var seen: Dictionary[int, bool] = {sea: true}
	var queue := PackedInt32Array([sea])
	var head: int = 0
	while head < queue.size() and queue.size() < 20000:
		var cell: int = queue[head]
		head += 1
		var x: int = cell % size
		var y: int = cell / size
		if x == 0 or y == 0 or x == size - 1 or y == size - 1:
			return true
		for k: int in 8:
			var n: int = IslandData.index(x + Rivers.NEIGHBOR_X[k], y + Rivers.NEIGHBOR_Y[k])
			if not seen.has(n) and data.height[n] <= 0.0:
				seen[n] = true
				queue.append(n)
	return queue.size() >= 20000


## The cell steps cells down the steepest slope of the sea floor from cell, or the last one before
## the floor stops falling.
static func _down_sea_floor(data: IslandData, cell: int, steps: int) -> int:
	var size: int = IslandData.SIZE
	for step: int in steps:
		var next: int = -1
		var steepest: float = 0.0
		for k: int in 8:
			var n: int = IslandData.index(cell % size + Rivers.NEIGHBOR_X[k], cell / size + Rivers.NEIGHBOR_Y[k])
			var drop: float = (data.height[cell] - data.height[n]) / Rivers.NEIGHBOR_DISTANCE[k]
			if drop > steepest:
				steepest = drop
				next = n
		if next < 0:
			return cell
		cell = next
	return cell
