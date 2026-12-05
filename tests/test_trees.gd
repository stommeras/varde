extends "res://tests/test_case.gd"


func test_trees_grow_only_where_they_may() -> void:
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		expect(data.tree_kinds.size() == data.trees.size(), "seed %d: a kind per tree" % island_seed)
		var counts: Dictionary[int, int] = {}
		for t: int in data.trees.size():
			var cell: int = data.trees[t]
			var kind: int = data.tree_kinds[t]
			counts[kind] = counts.get(kind, 0) + 1
			expect(data.material[cell] in [Ramps.Terrain.FOREST, Ramps.Terrain.GRASS, Ramps.Terrain.MARSH, Ramps.Terrain.ROCK], "seed %d: a tree on ground %d" % [island_seed, data.material[cell]])
			expect(data.cliff[cell] == 0 and data.fresh_water[cell] == 0, "seed %d: a tree on a cliff or in water" % island_seed)
			var meters: float = IslandData.meters(data.height[cell])
			expect(meters < Trees.TREE_LINE_M + Trees.TREE_LINE_WOBBLE_M * 2.0, "seed %d: a tree at %.0f m" % [island_seed, meters])
			expect(kind == Trees.Kind.MOUNTAIN_BIRCH or meters < Trees.MOUNTAIN_M, "seed %d: kind %d at %.0f m" % [island_seed, kind, meters])
		print("seed %d: %d trees, by kind %s, in %d ms" % [island_seed, data.trees.size(), counts, data.step_msec["trees"]])


func test_vardes_landing_and_tops_stay_open() -> void:
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var grown: Dictionary[int, bool] = {}
		for cell: int in data.trees:
			grown[cell] = true
		for cell: int in data.vardes:
			expect(not grown.has(cell), "seed %d: a tree on varde cell %d" % [island_seed, cell])
		expect(not grown.has(data.start) and not grown.has(data.wreck), "seed %d: a tree on the landing" % island_seed)
		# Walk the square around each top instead of every tree for every peak.
		var reach: int = ceili(Peak.ZONE_RADIUS)
		for peak: Peak in data.peaks:
			for dy: int in range(-reach, reach + 1):
				for dx: int in range(-reach, reach + 1):
					var x: int = peak.cell % IslandData.SIZE + dx
					var y: int = peak.cell / IslandData.SIZE + dy
					if x < 0 or y < 0 or x >= IslandData.SIZE or y >= IslandData.SIZE:
						continue
					var cell: int = IslandData.index(x, y)
					if grown.has(cell) and IslandData.center(cell).distance_to(IslandData.center(peak.cell)) <= Peak.ZONE_RADIUS:
						expect(false, "seed %d: a tree in the zone of the peak at %d" % [island_seed, peak.cell])


func test_hidden_vardes_stand_among_trees() -> void:
	var hidden: int = 0
	# Neighbors that can grow a spruce, and how many of them did, over every hidden varde. Each grows
	# one at Trees.HIDDEN_COVER, so a varde against a cliff with few such neighbors can come out
	# with only one or two, but the share over all of them holds.
	var open: int = 0
	var grown_open: int = 0
	for island_seed: int in SEEDS:
		var data: IslandData = island(island_seed)
		var grown: Dictionary[int, bool] = {}
		for cell: int in data.trees:
			grown[cell] = true
		var kept: PackedByteArray = Trees._open_cells(data)
		var size: int = IslandData.SIZE
		for i: int in data.vardes.size():
			if data.varde_kinds[i] != Trail.Kind.HIDDEN:
				continue
			hidden += 1
			var cell: int = data.vardes[i]
			var can_grow: int = 0
			var around: int = 0
			for n: int in [cell - size - 1, cell - size, cell - size + 1, cell - 1, cell + 1, cell + size - 1, cell + size, cell + size + 1]:
				# The cells Trees.place skips, and those above MOUNTAIN_M, where only mountain birch grows.
				if kept[n] == 1 or data.cliff[n] == 1 or data.fresh_water[n] == 1 or data.height[n] <= 0.0 \
						or data.material[n] not in Trees.GROUNDS or IslandData.meters(data.height[n]) >= Trees.MOUNTAIN_M:
					continue
				can_grow += 1
				around += int(grown.has(n))
			open += can_grow
			grown_open += around
			if can_grow >= 3:
				expect(around >= 1, "seed %d: hidden varde %d has none of %d trees around it" % [island_seed, i, can_grow])
	var share: float = float(grown_open) / maxi(open, 1)
	expect(share >= Trees.HIDDEN_COVER - 0.1, "%d of %d open cells around hidden vardes grow a tree" % [grown_open, open])
	expect(hidden > 0, "no hidden varde on seeds 0 to 9")
