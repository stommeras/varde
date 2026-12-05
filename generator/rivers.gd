class_name Rivers
extends RefCounted
## Generator step 4: rivers and lakes. Springs on the high ground of the main island each send a
## river downhill to the sea. A river that runs into a pit fills it up to the lowest point on its rim
## and runs on from the other side, so water always flows out, and the filled pit is a lake. A river
## that meets an earlier one joins it and ends there. A pit below sea level that land closes off
## from the open sea counts as a pit too, so the river fills it as a lake instead of ending in a
## pool of sea water inland.
## Pits are filled only where a river finds one, instead of over the whole grid first. A full fill
## needs a priority queue over every land cell, which takes seconds in GDScript, and the rivers only
## ever touch a few thousand cells.

## How many springs to place. Raising it gives more rivers and more forks. Each spring past the
## first few mostly adds a short tributary, because the rivers soon meet in the same valleys.
const SPRINGS: int = 30
## Lowest height a spring can start at, where the summit is 1.0. Lowering it adds short rivers on
## the lowland hills, raising it keeps them to the big mountains.
const SPRING_HEIGHT: float = 0.2
## Fewest cells between two springs. Lowering it lets springs bunch up on one mountain, so their
## rivers run side by side before they join.
const SPRING_SPACING: float = 60.0
## Fewest cells between a spring and a top. A spring on the summit ran its river through the zone
## ring, down the snow of the top the run ends on. Twice Peak.ZONE_RADIUS keeps the river out of the
## ring and the first steps below it.
const SPRING_TOP_CLEARANCE: int = 10
## Random cells to try before giving up on placing all SPRINGS. Islands with little high ground get
## fewer springs.
const SPRING_TRIES: int = 20000
## River cells upstream of a cell that widen it by one cell on each side. The width grows with the
## square root, so radius 1 at this flow, 2 at 4 times it. Lowering it widens the rivers sooner.
const WIDEN_FLOW: float = 20.0
## Widest a river gets, in cells on each side of its middle.
const MAX_RADIUS: int = 5
## Cells on each side that the flow direction averages over. Raising it smooths the bends more,
## and at 0 the ripple turns in 45° steps where the river does.
const FLOW_SMOOTHING: int = 2
## Most cells a pit below sea level can have and still turn into a lake when a river runs into it.
## Erosion leaves pits of tens to a few hundred cells on the flat lowland by the coast, where the sea
## shader drew them as pale pools of surf. Below sea level, a larger area is a basin of its own. Each
## river that reaches the sea checks this many cells before it ends, so raising it slows the step.
## At 500, basins of 602 to 1,813 cells on seeds 0, 5 and 8 stayed sea, and 3 or 4 rivers each ended
## in them, inland pools of surf behind a strip of beach.
const SEA_PIT_CELLS: int = 2000

## Cells a river's flow carries on into the sea past its mouth, fading out. The shader drops the surf
## where the flow is and runs the river's ripples instead, so the mouth opens onto the sea. Without
## it, the coast's line of foam and the bands rolling in ran across the mouth as if the beach were
## unbroken. Raising it carries the current farther out.
const PLUME_CELLS: int = 14
## Steps into the sea over which the plume widens by one more cell on each side. Lowering it fans
## the current out faster.
const PLUME_SPREAD: int = 4

## The eight neighbors as column and row offsets, with the distance to each, so diagonal slopes
## aren't overstated.
const NEIGHBOR_X: Array[int] = [-1, 0, 1, -1, 1, -1, 0, 1]
const NEIGHBOR_Y: Array[int] = [-1, -1, -1, 0, 0, 1, 1, 1]
const NEIGHBOR_DISTANCE: Array[float] = [1.4142135, 1.0, 1.4142135, 1.0, 1.0, 1.4142135, 1.0, 1.4142135]

## The island's height, with every pit a river ran into filled flat up to its rim.
var _height: PackedFloat32Array
var _rng: RandomNumberGenerator
## The river each cell belongs to, plus 1, so 0 is no river.
var _owner := PackedInt32Array()
## Which pit fill or sea pit check last looked at each cell, so each can tell its cells apart
## without clearing. Fill n marks the rim cells it looked at with 2n and the lake's cells with 2n + 1,
## and check n marks the sea cells it reached with 2n.
var _flood_mark := PackedInt32Array()
var _floods: int = 0
## The sum of the downstream steps of the river cells whose water covers each cell. See _paint.
var _flow := PackedVector2Array()
## 1 on every cell a lake covers. _paint adds the rivers to it.
var _fresh_water := PackedByteArray()
## The cells below sea level that a lake raised above it, which turn from sea to land.
var _raised := PackedInt32Array()
## How strongly a river's current runs on each sea cell in front of its mouth, from 1 at the mouth's
## middle to 0 at the plume's end and sides. See _plume_from.
var _plume := PackedFloat32Array()


func _init(height: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	_height = height
	_rng = rng
	_owner.resize(height.size())
	_flood_mark.resize(height.size())
	_fresh_water.resize(height.size())
	_plume.resize(height.size())


## Traces the rivers of data from its height and main island, fills data.height flat where they made
## lakes, and stores data.rivers, data.fresh_water, data.lake, data.water_depth and data.river_flow. Spring places and river bends come from rng.
static func generate(data: IslandData, rng: RandomNumberGenerator) -> void:
	var tracer := Rivers.new(data.height, rng)
	var rivers: Array[PackedInt32Array] = []
	for spring: int in _springs(data, rng):
		if tracer._owner[spring] != 0:
			continue
		var path: PackedInt32Array = tracer._trace(spring)
		for i: int in path:
			if tracer._owner[i] == 0:
				tracer._owner[i] = rivers.size() + 1
		rivers.append(path)
	data.height = tracer._height
	# A lake in a pit below sea level lies on beach, the material of the lowest land, and the land
	# around it is the main island's, where every river runs.
	for i: int in tracer._raised:
		data.material[i] = Ramps.Terrain.BEACH
		data.main_island[i] = 1
	data.rivers = rivers
	# Before _paint adds the rivers, the fresh water is the lakes alone.
	data.lake = tracer._fresh_water.duplicate()
	data.fresh_water = tracer._paint(rivers)
	data.water_depth = depth(data.fresh_water)
	data.river_flow = tracer._flow_bytes(data.lake)


## Picks spring cells on the main island's high ground, at least SPRING_SPACING apart and
## SPRING_TOP_CLEARANCE from any top.
static func _springs(data: IslandData, rng: RandomNumberGenerator) -> PackedInt32Array:
	var springs := PackedInt32Array()
	var places: Array[Vector2] = []
	for attempt: int in SPRING_TRIES:
		if springs.size() == SPRINGS:
			break
		var place := Vector2(rng.randi_range(0, IslandData.SIZE - 1), rng.randi_range(0, IslandData.SIZE - 1))
		var i: int = IslandData.index(int(place.x), int(place.y))
		if data.main_island[i] == 0 or data.height[i] < SPRING_HEIGHT:
			continue
		var crowded: bool = false
		for other: Vector2 in places:
			if other.distance_to(place) < SPRING_SPACING:
				crowded = true
				break
		if not crowded and not _near_top(data.height, int(place.x), int(place.y)):
			springs.append(i)
			places.append(place)
	return springs


## Whether a top lies within SPRING_TOP_CLEARANCE cells of x, y. The peaks aren't found until after
## the rivers, and finding them here would add almost half a second, so it looks for the highest
## cell in a circle one cell wider instead. Within the clearance, that cell is a top. On the rim,
## the ground rises on beyond it, so no top lies within the clearance.
static func _near_top(height: PackedFloat32Array, x: int, y: int) -> bool:
	var r: int = SPRING_TOP_CLEARANCE + 1
	var highest: float = -INF
	var highest_distance: int = 0
	for dy: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var d2: int = dx * dx + dy * dy
			if d2 > r * r or x + dx < 0 or y + dy < 0 or x + dx >= IslandData.SIZE or y + dy >= IslandData.SIZE:
				continue
			var h: float = height[IslandData.index(x + dx, y + dy)]
			if h > highest:
				highest = h
				highest_distance = d2
	return highest_distance <= SPRING_TOP_CLEARANCE * SPRING_TOP_CLEARANCE


## The cells of one river from spring down to the first cell of the open sea, or to the first cell
## of an earlier river. Fills each pit it runs into.
func _trace(spring: int) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var path := PackedInt32Array([spring])
	var cell: int = spring
	var drops := PackedFloat32Array()
	drops.resize(8)
	# Each step either goes strictly downhill or fills a pit and leaves it lower than its new level,
	# so the trace always ends. The cap only turns a bug into an error instead of a hang.
	for step: int in _height.size():
		if _owner[cell] != 0 or (_height[cell] <= 0.0 and not _is_sea_pit(cell)):
			return path
		# A random downhill neighbor, weighted by slope. Always taking the steepest one ran the rivers
		# in straight lines along the grid's 8 directions, tens of cells long on the lowland. Weighting
		# by slope still follows the fall line on average, so the river wanders around it.
		var x: int = cell % size
		var y: int = cell / size
		var total: float = 0.0
		for k: int in 8:
			var n: int = IslandData.index(x + NEIGHBOR_X[k], y + NEIGHBOR_Y[k])
			drops[k] = maxf((_height[cell] - _height[n]) / NEIGHBOR_DISTANCE[k], 0.0)
			total += drops[k]
		if total > 0.0:
			var pick: float = _rng.randf() * total
			# Rounding can leave pick a hair above 0 after the last drop, so the last downhill
			# neighbor seen is the fallback instead of staying on this cell.
			var next: int = -1
			for k: int in 8:
				if drops[k] > 0.0:
					next = k
					pick -= drops[k]
					if pick <= 0.0:
						break
			cell = IslandData.index(x + NEIGHBOR_X[next], y + NEIGHBOR_Y[next])
			path.append(cell)
			continue
		var outlet: int = _fill_pit(cell)
		var lake: int = _floods * 2 + 1
		# The river enters the lake at its first cell in the lake. Every cell after that is lower, so
		# it lies in the lake too, and gives way to the shortest crossing to the outlet.
		var entry: int = 0
		while _flood_mark[path[entry]] != lake:
			entry += 1
		path.resize(entry + 1)
		for i: int in _cross(path[entry], outlet, lake):
			path.append(i)
			if _owner[i] != 0:
				return path
		cell = outlet
	push_error("Rivers: the river from cell %d never reached the sea" % spring)
	return path


## Fills the pit at cell up to the lowest point on its rim, and returns the cell just outside the
## rim that the water spills into. Land never reaches the grid's edge, so the fill never checks it.
func _fill_pit(pit: int) -> int:
	var size: int = IslandData.SIZE
	_floods += 1
	var seen: int = _floods * 2
	var lake: int = seen + 1
	var level: float = _height[pit]
	var region := PackedInt32Array([pit])
	_flood_mark[pit] = lake
	# A min-heap of the cells on the lake's rim, keyed by height in the high bits and the index in the
	# low 20. Heights stay above -8. The scale of 1e9 orders heights more than 1e-9 apart, and closer
	# ones pop by index. A slightly higher cell popping first then makes the next one spill early, and
	# the trace fills again from there, so the lake still ends at its rim.
	var rim := PackedInt64Array()
	var cell: int = pit
	while true:
		var x: int = cell % size
		var y: int = cell / size
		for k: int in 8:
			var n: int = IslandData.index(x + NEIGHBOR_X[k], y + NEIGHBOR_Y[k])
			if _flood_mark[n] < seen:
				_flood_mark[n] = seen
				_push(rim, (int((_height[n] + 8.0) * 1e9) << 20) | n)
		cell = _pop(rim) & 0xFFFFF
		# The rim pops lowest first, so the first cell below the water spills it.
		if _height[cell] < level:
			break
		level = _height[cell]
		_flood_mark[cell] = lake
		region.append(cell)
	for i: int in region:
		if _height[i] <= 0.0 and level > 0.0:
			_raised.append(i)
		_height[i] = level
		_fresh_water[i] = 1
	return cell


## True when the sea cell sea lies in a pit below sea level of at most SEA_PIT_CELLS cells, which
## land closes off from the open sea. Sea cells that touch only at a corner count as joined, so a pit
## with a gap of one corner to the sea stays sea.
func _is_sea_pit(sea: int) -> bool:
	var size: int = IslandData.SIZE
	_floods += 1
	var seen: int = _floods * 2
	_flood_mark[sea] = seen
	var queue := PackedInt32Array([sea])
	var head: int = 0
	while head < queue.size():
		if queue.size() > SEA_PIT_CELLS:
			return false
		var cell: int = queue[head]
		head += 1
		var x: int = cell % size
		var y: int = cell / size
		for k: int in 8:
			var nx: int = x + NEIGHBOR_X[k]
			var ny: int = y + NEIGHBOR_Y[k]
			# The open sea reaches the grid's edge.
			if nx < 0 or ny < 0 or nx >= size or ny >= size:
				return false
			var n: int = IslandData.index(nx, ny)
			if _flood_mark[n] != seen and _height[n] <= 0.0:
				_flood_mark[n] = seen
				queue.append(n)
	return true


## The shortest way from entry to outlet through the cells of lake, without entry. Breadth first.
## The lake hides the river, so its way across only has to connect.
func _cross(entry: int, outlet: int, lake: int) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var came_from: Dictionary[int, int] = {entry: -1}
	var queue := PackedInt32Array([entry])
	var head: int = 0
	while not came_from.has(outlet):
		var cell: int = queue[head]
		head += 1
		var x: int = cell % size
		var y: int = cell / size
		for k: int in 8:
			var n: int = IslandData.index(x + NEIGHBOR_X[k], y + NEIGHBOR_Y[k])
			if not came_from.has(n) and (_flood_mark[n] == lake or n == outlet):
				came_from[n] = cell
				queue.append(n)
	var crossing := PackedInt32Array()
	var cell: int = outlet
	while cell != entry:
		crossing.append(cell)
		cell = came_from[cell]
	crossing.reverse()
	return crossing


## 1 on every lake cell and every cell a river's water covers. Each river cell counts the river
## cells upstream of it, its own river's and every tributary's, and widens with the square root of
## that count. Fills _flow with the sum of the downstream steps of every river cell whose disc covers
## a cell, so a wide river's cells point the way its middle runs.
func _paint(rivers: Array[PackedInt32Array]) -> PackedByteArray:
	var size: int = IslandData.SIZE
	_flow.resize(_height.size())
	# Flow that tributaries bring into each cell. A river only joins an earlier one, so going from
	# the last river to the first adds every tributary before its river is painted.
	var inflow: Dictionary[int, int] = {}
	for r: int in range(rivers.size() - 1, -1, -1):
		var path: PackedInt32Array = rivers[r]
		var flow: int = 0
		for k: int in path.size():
			var i: int = path[k]
			if _owner[i] != r + 1:
				# The cell where this river joins an earlier one.
				inflow[i] = inflow.get(i, 0) + flow
				break
			flow += 1 + inflow.get(i, 0)
			var radius: int = mini(int(sqrt(flow / WIDEN_FLOW)), MAX_RADIUS)
			var x: int = i % size
			var y: int = i / size
			# The way from this cell to the next, the last cell's from the one before it.
			var next: int = path[mini(k + 1, path.size() - 1)]
			var previous: int = path[maxi(k - 1, 0)] if next == i else i
			var step := Vector2(next % size - previous % size, next / size - previous / size).normalized()
			if k == path.size() - 1 and _height[i] <= 0.0:
				_plume_from(i, radius, step)
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					# The extra radius rounds the disc, so radius 1 is a plus instead of a lone cell.
					if dx * dx + dy * dy <= radius * radius + radius:
						var cell: int = IslandData.index(x + dx, y + dy)
						_fresh_water[cell] = 1
						_flow[cell] += step
	return _fresh_water


## Carries a river's current on from its mouth, the sea cell mouth, PLUME_CELLS cells down the sea
## floor, so it runs straight out from the coast. step is the river's way at the mouth. Fills _flow
## and _plume over a disc that starts as wide as the river and widens as it goes, and fades along
## and across, so the surf closes in again at the plume's sides and end.
func _plume_from(mouth: int, radius: int, step: Vector2) -> void:
	var size: int = IslandData.SIZE
	var cell: int = mouth
	for k: int in PLUME_CELLS:
		var x: int = cell % size
		var y: int = cell / size
		var reach: int = radius + 1 + k / PLUME_SPREAD
		var along: float = 1.0 - float(k) / PLUME_CELLS
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				var across: float = 1.0 - float(dx * dx + dy * dy) / ((reach + 1) * (reach + 1))
				var n: int = IslandData.index(x + dx, y + dy)
				if across > 0.0 and _height[n] <= 0.0:
					_plume[n] = maxf(_plume[n], along * across)
					_flow[n] += step
		# Down the steepest slope of the sea floor, which runs out from the coast.
		var next: int = -1
		var steepest: float = 0.0
		for j: int in 8:
			var n: int = IslandData.index(x + NEIGHBOR_X[j], y + NEIGHBOR_Y[j])
			var drop: float = (_height[cell] - _height[n]) / NEIGHBOR_DISTANCE[j]
			if drop > steepest:
				steepest = drop
				next = n
		if next < 0:
			return
		step = Vector2(next % size - x, next / size - y).normalized()
		cell = next


## Cells from each fresh water cell to the nearest cell that isn't fresh water, counting corner
## steps as one, so the cells along a bank are 1. 0 off the water, and at most 255.
static func depth(fresh_water: PackedByteArray) -> PackedByteArray:
	var size: int = IslandData.SIZE
	var depths := PackedByteArray()
	depths.resize(fresh_water.size())
	var queue := PackedInt32Array()
	for i: int in fresh_water.size():
		if fresh_water[i] == 1 and _on_bank(fresh_water, i):
			depths[i] = 1
			queue.append(i)
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		if depths[i] == 255:
			continue
		var x: int = i % size
		var y: int = i / size
		for n: int in 8:
			var near: int = IslandData.index(x + NEIGHBOR_X[n], y + NEIGHBOR_Y[n])
			if fresh_water[near] == 1 and depths[near] == 0:
				depths[near] = depths[i] + 1
				queue.append(near)
	return depths


# True when cell touches a cell that isn't fresh water, edge or corner. Water never reaches the
# grid's edge, so its neighbors are on the grid.
static func _on_bank(fresh_water: PackedByteArray, cell: int) -> bool:
	var size: int = IslandData.SIZE
	for n: int in 8:
		if fresh_water[IslandData.index(cell % size + NEIGHBOR_X[n], cell / size + NEIGHBOR_Y[n])] == 0:
			return true
	return false


## The way the water runs on each river cell, two bytes per cell for an RG8 texture: x east and y
## south, each from -1 at 0 to +1 at 254, so 127 is still. Lakes and dry land are still. Each cell
## takes the mean of the steps around it within FLOW_SMOOTHING cells, so the direction turns
## smoothly instead of in 45° steps. On the sea, the way shortens with the plume's strength, so the
## current fades out into the sea.
func _flow_bytes(lake: PackedByteArray) -> PackedByteArray:
	var size: int = IslandData.SIZE
	var bytes := PackedByteArray()
	bytes.resize(_flow.size() * 2)
	bytes.fill(127)
	for i: int in _flow.size():
		var sea: bool = _height[i] <= 0.0
		if lake[i] == 1 or (_fresh_water[i] == 0 and not sea) or (sea and _plume[i] == 0.0):
			continue
		var x: int = i % size
		var y: int = i / size
		var sum := Vector2.ZERO
		for dy: int in range(-FLOW_SMOOTHING, FLOW_SMOOTHING + 1):
			for dx: int in range(-FLOW_SMOOTHING, FLOW_SMOOTHING + 1):
				sum += _flow[IslandData.index(x + dx, y + dy)]
		var way: Vector2 = sum.normalized() * (_plume[i] if sea else 1.0)
		bytes[i * 2] = roundi(way.x * 127.0) + 127
		bytes[i * 2 + 1] = roundi(way.y * 127.0) + 127
	return bytes


## Adds key to the min-heap.
static func _push(heap: PackedInt64Array, key: int) -> void:
	var i: int = heap.size()
	heap.append(key)
	while i > 0:
		var parent: int = (i - 1) / 2
		if heap[parent] <= key:
			break
		heap[i] = heap[parent]
		i = parent
	heap[i] = key


## Removes and returns the smallest key of the min-heap.
static func _pop(heap: PackedInt64Array) -> int:
	var top: int = heap[0]
	var last: int = heap[heap.size() - 1]
	heap.resize(heap.size() - 1)
	var count: int = heap.size()
	if count == 0:
		return top
	var i: int = 0
	while true:
		var child: int = i * 2 + 1
		if child >= count:
			break
		if child + 1 < count and heap[child + 1] < heap[child]:
			child += 1
		if heap[child] >= last:
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return top
