class_name Features
## Generator step 5, the nameable things the note writer refers to: lakes, river forks, coves and
## the largest forest of the main island. Runs on the final heights and materials, after WaysUp.

## Fewest cells a lake needs to be named, one hectare at 10 m a cell. Rivers leave a hundred or more
## filled pits of a few cells on each island, which read as puddles, not lakes. Raising it names only
## the big lakes, 3 to 8 per island on seeds 0 to 4 at 100.
const MIN_LAKE_CELLS: int = 100

## Cells per side of the coarse grid that coves are found on.
const COVE_BLOCK: int = 4
## Coarse cells the closing reaches. Sea that land wraps round with a mouth narrower than about
## 2 * COVE_RADIUS + 1 coarse cells, 68 cells at 8, fills in and counts as a cove. Raising it names
## wider bays as coves too.
const COVE_RADIUS: int = 8
## Fewest coarse cells a cove needs. At 1 the closing names every nook of the coast, a few cells of
## sea between two rocks.
const MIN_COVE_BLOCKS: int = 16


## Finds the features of data and stores them in data.lakes, data.river_forks, data.coves and
## data.forest.
static func find(data: IslandData) -> void:
	var main_lakes := PackedByteArray()
	main_lakes.resize(data.lake.size())
	var cell: int = data.lake.find(1)
	while cell >= 0:
		main_lakes[cell] = data.main_island[cell]
		cell = data.lake.find(1, cell + 1)
	data.lakes = _areas(main_lakes, IslandData.SIZE).filter(func(lake: PackedInt32Array) -> bool:
		return lake.size() >= MIN_LAKE_CELLS)
	# A river ends on land only where it runs into an earlier one, so that last cell is the fork.
	# Two rivers can run into the same cell, which is still one fork.
	data.river_forks = PackedInt32Array()
	for river: PackedInt32Array in data.rivers:
		if data.height[river[-1]] > 0.0 and not data.river_forks.has(river[-1]):
			data.river_forks.append(river[-1])
	data.coves = _coves(data.main_island)
	var forest := PackedByteArray()
	forest.resize(data.material.size())
	var material: PackedByteArray = data.material
	var main_island: PackedByteArray = data.main_island
	for i: int in forest.size():
		if material[i] == Ramps.Terrain.FOREST and main_island[i] == 1:
			forest[i] = 1
	var forests: Array[PackedInt32Array] = _areas(forest, IslandData.SIZE)
	data.forest = forests[0] if not forests.is_empty() else PackedInt32Array()


## The sea cell at the head of each cove of the main island, largest cove first. A cove is sea that
## a morphological closing of the main island fills. The closing is a dilation by COVE_RADIUS, then
## an erosion by the same, on a grid of COVE_BLOCK cells to a side.
static func _coves(main_island: PackedByteArray) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var width: int = size / COVE_BLOCK
	var land := PackedByteArray()
	land.resize(width * width)
	for i: int in main_island.size():
		if main_island[i] == 1:
			land[(i / size / COVE_BLOCK) * width + (i % size) / COVE_BLOCK] += 1
	var half: int = COVE_BLOCK * COVE_BLOCK / 2
	for b: int in land.size():
		land[b] = 1 if land[b] >= half else 0
	var closed: PackedByteArray = _spread(_spread(land, width, 1), width, 0)
	var sea := PackedByteArray()
	sea.resize(land.size())
	for b: int in land.size():
		sea[b] = 1 if closed[b] == 1 and land[b] == 0 else 0
	var coves := PackedInt32Array()
	for blocks: PackedInt32Array in _areas(sea, width):
		if blocks.size() < MIN_COVE_BLOCKS:
			continue
		var cove_head: int = _cove_head(blocks, land, closed, width)
		var middle: Vector2 = Vector2(cove_head % width + 0.5, cove_head / width + 0.5) * COVE_BLOCK
		var nearest: int = -1
		var nearest_distance: float = INF
		for k: int in COVE_BLOCK * COVE_BLOCK:
			var i: int = IslandData.index((cove_head % width) * COVE_BLOCK + k % COVE_BLOCK, (cove_head / width) * COVE_BLOCK + k / COVE_BLOCK)
			var distance: float = IslandData.center(i).distance_squared_to(middle)
			if main_island[i] == 0 and distance < nearest_distance:
				nearest = i
				nearest_distance = distance
		coves.append(nearest)
	return coves


## The block of a cove farthest in from the open sea, the sea the closing left unfilled. A
## breadth-first walk goes in from the blocks beside the open sea, and the block it reaches last is
## the head. The middle of the blocks would lie near the mouth of a wide bay, since the closing fills
## a square out past the mouth too.
static func _cove_head(blocks: PackedInt32Array, land: PackedByteArray, closed: PackedByteArray, width: int) -> int:
	var inside: Dictionary[int, bool] = {}
	for b: int in blocks:
		inside[b] = false
	var queue := PackedInt32Array()
	for b: int in blocks:
		for n: int in _neighbors(b, width, land.size()):
			if land[n] == 0 and closed[n] == 0:
				inside[b] = true
				queue.append(b)
				break
	# A sea basin that land closes off all round has no open sea beside it.
	if queue.is_empty():
		queue.append(blocks[0])
	var next_index: int = 0
	while next_index < queue.size():
		var b: int = queue[next_index]
		next_index += 1
		for n: int in _neighbors(b, width, land.size()):
			if inside.has(n) and not inside[n]:
				inside[n] = true
				queue.append(n)
	return queue[-1]


## A copy of grid, width columns square, where every cell within radius COVE_RADIUS of a cell
## holding value, in a square, holds value too. With value 1 it dilates the 1s, with 0 it erodes them.
static func _spread(grid: PackedByteArray, width: int, value: int) -> PackedByteArray:
	var result: PackedByteArray = grid.duplicate()
	# A square spreads as a run along each row, then a run along each column of that.
	for step: int in [1, width]:
		var source: PackedByteArray = result.duplicate()
		for line: int in width:
			var first: int = line * (width if step == 1 else 1)
			# Along the line and back, so each cell is looked at twice whatever the radius.
			for way: int in [1, -1]:
				var i: int = first if way == 1 else first + (width - 1) * step
				# Cells the last cell holding value still reaches.
				var reach: int = 0
				for k: int in width:
					if source[i] == value:
						reach = COVE_RADIUS
					elif reach > 0:
						reach -= 1
						result[i] = value
					i += way * step
	return result


## The 4-connected areas of the cells where mask is 1, on a square grid of width columns, largest
## first. Two areas of the same size keep the order of their first cell, so the result is the same
## every run.
static func _areas(mask: PackedByteArray, width: int) -> Array[PackedInt32Array]:
	var cells: int = mask.size()
	# The cells no area has taken yet.
	var left: PackedByteArray = mask.duplicate()
	var found: Array[PackedInt32Array] = []
	var start: int = -1
	while true:
		start = left.find(1, start + 1)
		if start < 0:
			break
		left[start] = 0
		var area := PackedInt32Array([start])
		var next_index: int = 0
		while next_index < area.size():
			var i: int = area[next_index]
			next_index += 1
			# _neighbors() written out, since the call builds an array for every cell.
			var x: int = i % width
			if x > 0 and left[i - 1] == 1:
				left[i - 1] = 0
				area.append(i - 1)
			if x < width - 1 and left[i + 1] == 1:
				left[i + 1] = 0
				area.append(i + 1)
			if i >= width and left[i - width] == 1:
				left[i - width] = 0
				area.append(i - width)
			if i + width < cells and left[i + width] == 1:
				left[i + width] = 0
				area.append(i + width)
		found.append(area)
	# sort_custom isn't stable, so equal sizes fall back to the first cell.
	found.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool:
		return a.size() > b.size() if a.size() != b.size() else a[0] < b[0])
	return found


## The edge neighbors of cell i on a square grid of width columns and cells cells, without wrapping
## round the grid's sides.
static func _neighbors(i: int, width: int, cells: int) -> PackedInt32Array:
	var x: int = i % width
	var found := PackedInt32Array()
	if x > 0:
		found.append(i - 1)
	if x < width - 1:
		found.append(i + 1)
	if i >= width:
		found.append(i - width)
	if i + width < cells:
		found.append(i + width)
	return found
