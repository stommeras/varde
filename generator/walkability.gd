class_name Walkability
extends RefCounted
## Which cells the player can stand on and which steps between them they can take. Movement checks
## every step the player takes against can_step(), and route() in generator step 6 searches with the
## same rule, so the generator can never promise a route that movement refuses.

## World units the summit stands above sea level, as in SPEC.md. IslandTerrain.SUMMIT_HEIGHT reads
## it, so the terrain and the debug view's height slider start here. Raising it makes every slope
## steeper in world units, so more of them block.
const SUMMIT_UNITS: float = 100.0
## Steepest slope the player walks up or down, in degrees. At 72° the player climbed spires and
## walked up walls. At 45° the eroded massifs of #94 were too steep to walk up on almost every
## side, with a summit of SUMMIT_UNITS on this grid. Raising it opens more of the mountainsides.
const WALK_DEGREES: float = 60.0
## Steepest walkable slope, in height units per cell: about 1.73 world units per cell at 60°,
## 0.0173 against a summit of 1.0.
const MAX_SLOPE: float = tan(deg_to_rad(WALK_DEGREES)) / SUMMIT_UNITS
## Fewest cells a cliff patch needs, counting cells that touch at a corner. A smaller one is a few
## steps just past the limit, and the player can walk it. Raising it opens more of the steep
## mountainsides, lowering it leaves more dark specks.
const CLIFF_SPECK_CELLS: int = 24
## Slope that makes a cliff cell a wall. A cliff cell stays only within WALL_FRINGE cells of a wall,
## and the rest are crags just past WALK_DEGREES that the player can walk. About two thirds of the
## cliff cells on seeds 0, 2 and 699467 stood under 69°, along ridges and on lesser tops, and walled
## the high ground into dead ends the player only found by walking into them. Keeping every cliff
## patch with a wall somewhere in it cleared almost nothing, since the patches join at their corners
## across whole mountainsides. Raising it opens more of the mountains, and at WALK_DEGREES it clears
## nothing.
const WALL_DEGREES: float = 70.0
## Cliff cells, counted through cliff cells, that a wall's foot and edges reach past its steepest
## cells, so a wall stays whole where it eases toward the limit. Raising it keeps more of the crags.
const WALL_FRINGE: int = 2
## WALL_DEGREES as an excess(), how far past the walk limit the step goes.
const WALL_EXCESS: float = tan(deg_to_rad(WALL_DEGREES)) / tan(deg_to_rad(WALK_DEGREES)) - 1.0
## Fewest cells a pocket of open land walled in by cliffs needs. A smaller one turns to cliff, since
## nothing can walk into it. Raising it fills bigger pockets, which are all out of reach anyway, and
## lowering it leaves more open specks inside the walls.
const POCKET_CELLS: int = 24
## Walking speed in the deepest water, as a share of full speed. Lowering it makes wide rivers
## more of a detour, and at 1.0 they are no obstacle. Forest and marsh walk at full speed, since they
## cover large areas, and slowing them only stretched the run.
const WADE_SPEED: float = 0.6
## Cells from the bank, IslandData.water_depth, that still walk at full speed. A stream this narrow
## never slows the player. At 1, crossing a one-cell stream was a short tick of slowdown that felt
## like lag. Raising it keeps more of each river at full speed.
const SHALLOW_CELLS: int = 2
## Cells from the bank where the water is deepest and the player walks at WADE_SPEED. The speed
## eases down from SHALLOW_CELLS to here, so a wide river slows the player gradually.
const DEEP_CELLS: int = 4


## How deep the player wades on cell, from 0 at SHALLOW_CELLS or less from the bank to 1 at
## DEEP_CELLS or more. It sets both the speed and how far the figure sinks.
static func wading(data: IslandData, cell: int) -> float:
	return smoothstep(0.0, 1.0, inverse_lerp(SHALLOW_CELLS, DEEP_CELLS, data.water_depth[cell]))


## Walking speed on cell, as a share of full speed.
static func speed(data: IslandData, cell: int) -> float:
	return lerpf(1.0, WADE_SPEED, wading(data, cell))


## True when the player can't stand on cell: in the sea, in a lake or on a cliff. Rivers can be
## waded, so they don't block. Land never reaches the grid's edge, so a land cell's neighbors are
## always on the grid.
static func blocked(data: IslandData, cell: int) -> bool:
	return data.height[cell] <= 0.0 or data.lake[cell] == 1 or data.cliff[cell] == 1


## True when the player can step from cell from to its neighbor to, edge or corner. Every step
## between two cells off the cliffs is walkable, because a steeper one would make both cliffs, except
## the few steps of a cliff patch that mark_cliffs() cleared as a speck. A corner step also needs
## the cells beside it open, so the player can't slip between two corners of water or cliff.
static func can_step(data: IslandData, from: int, to: int) -> bool:
	var size: int = IslandData.SIZE
	var dx: int = to % size - from % size
	var dy: int = to / size - from / size
	if dx != 0 and dy != 0 and (blocked(data, from + dx) or blocked(data, from + dy * size)):
		return false
	return not blocked(data, to)


## Sets data.cliff for the whole grid: 1 on every land cell that has a step to a neighbor, edge or
## corner, steeper than WALK_DEGREES. The sea counts at sea level, as the terrain mesh draws it. A
## steep pair marks both its cells, so a wall is about two cells thick: its foot and its top. Then it
## clears the specks, see _clear_specks().
static func mark_cliffs(data: IslandData) -> void:
	var cliff := PackedByteArray()
	cliff.resize(data.height.size())
	for steep: PackedInt32Array in Bands.run(IslandData.SIZE, _steep_cells.bind(data.height)):
		for cell: int in steep:
			cliff[cell] = 1
	data.cliff = cliff
	_clear_specks(data)


## Every land cell in a pair of cells with a step steeper than WALK_DEGREES between them, some more
## than once. Each pair is looked at once, from the cell before it in the grid: east, south-west,
## south and south-east, so the last row's pairs reach one row past to.
static func _steep_cells(from: int, to: int, height: PackedFloat32Array) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var steep := PackedInt32Array()
	var corner: float = MAX_SLOPE * sqrt(2.0)
	# Written out instead of looped, it takes about half as long. The heights carry over from cell to
	# cell, so each step reads two new ones.
	for y: int in range(maxi(from, 1), mini(to, size - 1)):
		var cell: int = y * size
		var here: float = maxf(height[cell], 0.0)
		var east: float = maxf(height[cell + 1], 0.0)
		var south: float = maxf(height[cell + size], 0.0)
		var south_east: float = maxf(height[cell + size + 1], 0.0)
		for x: int in range(1, size - 1):
			cell += 1
			var south_west: float = south
			here = east
			south = south_east
			east = maxf(height[cell + 1], 0.0)
			south_east = maxf(height[cell + size + 1], 0.0)
			if absf(east - here) > MAX_SLOPE:
				_add_pair(steep, height, cell, cell + 1)
			if absf(south_west - here) > corner:
				_add_pair(steep, height, cell, cell + size - 1)
			if absf(south - here) > MAX_SLOPE:
				_add_pair(steep, height, cell, cell + size)
			if absf(south_east - here) > corner:
				_add_pair(steep, height, cell, cell + size + 1)
	return steep


## Adds a and b to steep, those of them on land.
static func _add_pair(steep: PackedInt32Array, height: PackedFloat32Array, a: int, b: int) -> void:
	if height[a] > 0.0:
		steep.append(a)
	if height[b] > 0.0:
		steep.append(b)


## Every cell of data.cliff that is 1, in the grid's order. find() skips the rest natively.
static func _cliff_cells(data: IslandData) -> PackedInt32Array:
	var cells := PackedInt32Array()
	var cell: int = data.cliff.find(1)
	while cell >= 0:
		cells.append(cell)
		cell = data.cliff.find(1, cell + 1)
	return cells


## Mountainsides near WALK_DEGREES cross the limit back and forth with the crag noise, which marked
## hundreds of small cliff patches and walled-in pockets per island. The shader drew them as dark
## blotches. This clears the crags away from the walls (_clear_crags), then every cliff patch smaller
## than CLIFF_SPECK_CELLS, so the player can walk over steps a little steeper than the limit. Then it turns every pocket of open land smaller
## than POCKET_CELLS that cliffs wall in on all sides to cliff. Nothing can walk into a pocket, so
## filling it changes no route.
static func _clear_specks(data: IslandData) -> void:
	_clear_crags(data)
	var size: int = IslandData.SIZE
	var seen := PackedByteArray()
	seen.resize(data.cliff.size())
	# Corners count for a cliff patch, since a corner step can't slip between two cliff cells.
	var corners := PackedInt32Array([-size - 1, -size, -size + 1, -1, 1, size - 1, size, size + 1])
	for start: int in _cliff_cells(data):
		if seen[start] == 0 and data.lake[start] == 0:
			var patch: PackedInt32Array = _patch(data, start, seen, corners, 1)
			if patch.size() < CLIFF_SPECK_CELLS:
				for i: int in patch:
					data.cliff[i] = 0
	_open_pinches(data)
	seen.fill(0)
	# Open land joins only through edges, since a corner step needs both cells beside it open too.
	var edges := PackedInt32Array([-size, -1, 1, size])
	# A walled-in pocket always has a cell beside a cliff, so the search starts only there.
	for cell: int in _cliff_cells(data):
		for edge: int in edges:
			var start: int = cell + edge
			if seen[start] == 0 and data.cliff[start] == 0 and data.height[start] > 0.0 and data.lake[start] == 0:
				var pocket: PackedInt32Array = _patch(data, start, seen, edges, 0, POCKET_CELLS)
				if pocket.size() < POCKET_CELLS and _walled_in(data, pocket, edges):
					for i: int in pocket:
						data.cliff[i] = 1


## Clears every cliff cell further than WALL_FRINGE cliff cells from a cell with a step of
## WALL_DEGREES or steeper.
static func _clear_crags(data: IslandData) -> void:
	var size: int = IslandData.SIZE
	# Steps from the nearest wall cell, or -1 for a cliff cell no wall reaches yet.
	var reach := PackedInt32Array()
	reach.resize(data.cliff.size())
	reach.fill(-1)
	var queue := PackedInt32Array()
	var cliffs: PackedInt32Array = _cliff_cells(data)
	for cell: int in cliffs:
		if excess(data, cell) >= WALL_EXCESS:
			reach[cell] = 0
			queue.append(cell)
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		if reach[cell] == WALL_FRINGE:
			continue
		for offset: int in [-size - 1, -size, -size + 1, -1, 1, size - 1, size, size + 1]:
			var next: int = cell + offset
			if data.cliff[next] == 1 and reach[next] < 0:
				reach[next] = reach[cell] + 1
				queue.append(next)
	for cell: int in cliffs:
		if reach[cell] < 0 and data.lake[cell] == 0:
			data.cliff[cell] = 0


## Opens every pinch, where two open cells touch only at a corner between two cliff cells. A corner
## step needs both cells beside it open, so the player couldn't pass, but the shader blends the cliff
## grid between cells and drew the corner as a narrow open gap. This clears the side cell with the
## gentler worst step, so the player walks over one step a little steeper than the limit, as over a
## cleared speck. Clearing a cell can pinch another corner, so it checks the blocks around each
## cell it clears again. Runs before
## the pockets are filled, so a pocket the pinch joined to open land stays open.
static func _open_pinches(data: IslandData) -> void:
	var size: int = IslandData.SIZE
	# Top-left cells of the 2×2 blocks to check. A pinch has a cliff cell in its top row, so the first
	# pass looks only at those.
	var blocks := PackedInt32Array()
	for cell: int in _cliff_cells(data):
		if blocks.is_empty() or blocks[-1] != cell - 1:
			blocks.append(cell - 1)
		blocks.append(cell)
	var head: int = 0
	while head < blocks.size():
		var top: int = blocks[head]
		head += 1
		# A pinch has cliff on one diagonal only. This skips most blocks without a call.
		if data.cliff[top] + data.cliff[top + size + 1] == data.cliff[top + 1] + data.cliff[top + size]:
			continue
		var opened: int = _pinch(data, top, top + 1, top + size, top + size + 1)
		if opened < 0:
			opened = _pinch(data, top + 1, top, top + size + 1, top + size)
		if opened < 0:
			continue
		data.cliff[opened] = 0
		# The four blocks that hold the opened cell may pinch now.
		for offset: int in [-size - 1, -size, -1, 0]:
			blocks.append(opened + offset)


# For the 2×2 block with open1 and open2 on one diagonal and side1 and side2 on the other, the side
# cell to open when it is a pinch, or -1.
static func _pinch(data: IslandData, open1: int, side1: int, side2: int, open2: int) -> int:
	if blocked(data, open1) or blocked(data, open2) or not _bare_cliff(data, side1) or not _bare_cliff(data, side2):
		return -1
	return side1 if excess(data, side1) <= excess(data, side2) else side2


# True on a cliff cell that only its steepness blocks, so clearing it opens it.
static func _bare_cliff(data: IslandData, cell: int) -> bool:
	return data.cliff[cell] == 1 and data.lake[cell] == 0 and data.height[cell] > 0.0


## How far the steepest step from cell, a land cell, goes past the walk limit, in walk limits: 0 for a
## cell off the cliffs, 1 for a step twice as steep as the limit allows.
static func excess(data: IslandData, cell: int) -> float:
	var h: PackedFloat32Array = data.height
	var size: int = IslandData.SIZE
	var here: float = h[cell]
	# Written out, since a loop over the neighbors takes several times as long.
	var edge: float = maxf(
		maxf(absf(maxf(h[cell - 1], 0.0) - here), absf(maxf(h[cell + 1], 0.0) - here)),
		maxf(absf(maxf(h[cell - size], 0.0) - here), absf(maxf(h[cell + size], 0.0) - here)))
	var corner: float = maxf(
		maxf(absf(maxf(h[cell - size - 1], 0.0) - here), absf(maxf(h[cell - size + 1], 0.0) - here)),
		maxf(absf(maxf(h[cell + size - 1], 0.0) - here), absf(maxf(h[cell + size + 1], 0.0) - here)))
	return maxf(maxf(edge - MAX_SLOPE, corner - MAX_SLOPE * sqrt(2.0)), 0.0) / MAX_SLOPE


## The cells joined to start through offsets that have the same cliff value as start, on land off the
## lakes. Marks each in seen. Stops growing at limit cells, so a search through a big open area stays short.
static func _patch(data: IslandData, start: int, seen: PackedByteArray, offsets: PackedInt32Array, cliff: int, limit: int = 1 << 30) -> PackedInt32Array:
	seen[start] = 1
	var patch := PackedInt32Array([start])
	var head: int = 0
	while head < patch.size() and patch.size() < limit:
		var i: int = patch[head]
		head += 1
		# Land never reaches the grid's edge, so a land cell's neighbors are always on the grid.
		for offset: int in offsets:
			var n: int = i + offset
			if seen[n] == 0 and data.cliff[n] == cliff and data.height[n] > 0.0 and data.lake[n] == 0:
				seen[n] = 1
				patch.append(n)
	return patch


## True when every edge neighbor of pocket outside it is a cliff, so no sea or lake shore borders it.
static func _walled_in(data: IslandData, pocket: PackedInt32Array, edges: PackedInt32Array) -> bool:
	for i: int in pocket:
		for offset: int in edges:
			var n: int = i + offset
			if data.cliff[n] == 0 and pocket.find(n) < 0:
				return false
	return true


## True when cell, on land, has a step to a neighbor steeper than WALK_DEGREES. mark_cliffs() sets
## data.cliff to this on every cell before it clears the specks, and WaysUp calls it on the cells
## around those it raises.
static func is_cliff(data: IslandData, cell: int) -> bool:
	var h: PackedFloat32Array = data.height
	if h[cell] <= 0.0:
		return false
	var size: int = IslandData.SIZE
	for dy: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			var limit: float = MAX_SLOPE if dx == 0 or dy == 0 else MAX_SLOPE * sqrt(2.0)
			if absf(maxf(h[cell + dy * size + dx], 0.0) - h[cell]) > limit:
				return true
	return false


## The open neighbors of cell, edge and corner, that the player can step to.
static func steps(data: IslandData, cell: int) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var open := PackedInt32Array()
	for dy: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			var to: int = cell + dy * size + dx
			if (dx != 0 or dy != 0) and can_step(data, cell, to):
				open.append(to)
	return open


## The cells of a shortest walk from cell from to cell to, from first. When to is blocked, as a
## peak's top on a cliff can be, the walk ends on the neighbor of to it reaches, edge before corner.
## Empty when it reaches neither. AStarGrid2D's corner rule, ONLY_IF_NO_OBSTACLES, is can_step()'s, so
## movement takes every step of it. A breadth-first search with steps() took 1.8 s to cover the main
## island of seed 0, and the grid takes about 0.2 s to set up and a few ms to search, so pass the
## grid from path_grid() when searching more than once.
static func route(data: IslandData, from: int, to: int, grid: AStarGrid2D = null) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	if grid == null:
		grid = path_grid(data)
	# A blocked to can't be reached, so the search returns the reached cell nearest to it.
	var path: Array[Vector2i] = grid.get_id_path(Vector2i(from % size, from / size), Vector2i(to % size, to / size), true)
	var cells := PackedInt32Array()
	for point: Vector2i in path:
		cells.append(IslandData.index(point.x, point.y))
	if cells.is_empty() or absi(cells[-1] % size - to % size) > 1 or absi(cells[-1] / size - to / size) > 1:
		return PackedInt32Array()
	return cells


## A search grid for route() whose open points are the main island's open cells.
static func path_grid(data: IslandData) -> AStarGrid2D:
	var size: int = IslandData.SIZE
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, size, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region)
	var main_island: PackedByteArray = data.main_island
	var lake: PackedByteArray = data.lake
	var cliff: PackedByteArray = data.cliff
	# Opens each run of open cells in a row with one call. Only the main island can join from to to, and
	# it has no sea.
	for y: int in size:
		var run_start: int = -1
		for x: int in size:
			var cell: int = y * size + x
			if main_island[cell] == 1 and lake[cell] == 0 and cliff[cell] == 0:
				if run_start < 0:
					run_start = x
			elif run_start >= 0:
				grid.fill_solid_region(Rect2i(run_start, y, x - run_start, 1), false)
				run_start = -1
	return grid


## The cells the player can walk to from start, start first, breadth first. Stops after limit cells.
## It takes the steps can_step() allows, written out, since a call per step takes several times as
## long.
static func reachable(data: IslandData, start: int, limit: int = 1 << 30) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var height: PackedFloat32Array = data.height
	var lake: PackedByteArray = data.lake
	var cliff: PackedByteArray = data.cliff
	var edges := PackedInt32Array([-size, 1, size, -1])
	# 1 on the cells found so far and on the blocked cells the search has looked at.
	var seen := PackedByteArray()
	seen.resize(height.size())
	seen[start] = 1
	var open := PackedByteArray([0, 0, 0, 0])
	var queue := PackedInt32Array([start])
	var head: int = 0
	while head < queue.size() and queue.size() < limit:
		var cell: int = queue[head]
		head += 1
		for k: int in 4:
			var to: int = cell + edges[k]
			open[k] = 1 if height[to] > 0.0 and lake[to] == 0 and cliff[to] == 0 else 0
			if open[k] == 1 and seen[to] == 0:
				seen[to] = 1
				queue.append(to)
		for k: int in 4:
			var beside: int = (k + 1) % 4
			if open[k] == 0 or open[beside] == 0:
				continue
			var to: int = cell + edges[k] + edges[beside]
			if seen[to] == 0:
				seen[to] = 1
				if height[to] > 0.0 and lake[to] == 0 and cliff[to] == 0:
					queue.append(to)
	return queue
