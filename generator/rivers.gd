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
## A river's water lies level across its bed, below the ground around it. data.height holds the water's
## height there, since the terrain draws the water on the ground's own mesh, and the banks are cut
## down to meet it.

## How many springs to place. Raising it gives more rivers and more forks. Each spring past the
## first few mostly adds a short tributary, because the rivers soon meet in the same valleys.
const SPRINGS: int = 30
## Lowest height a spring can start at, where the summit is 1.0. Lowering it adds short rivers on
## the lowland hills, raising it keeps them to the big mountains.
const SPRING_HEIGHT: float = 0.2
## Fewest cells between two springs. Lowering it lets springs bunch up on one mountain, so their
## rivers run side by side before they join.
const SPRING_SPACING: float = 60.0
## Fewest cells between a spring and a peak's top. A spring on the summit ran its river through
## the zone ring, down the snow of the top the run ends on. Twice Peak.ZONE_RADIUS keeps the spring
## out of the ring and the first steps below it.
const SPRING_TOP_CLEARANCE: float = 2.0 * Peak.ZONE_RADIUS
## Random cells to try before giving up on placing all SPRINGS. Islands with little high ground get
## fewer springs.
const SPRING_TRIES: int = 20000
## River cells upstream of a cell that widen it by one cell on each side. The width grows with the
## square root, so radius 1 at this flow, 2 at 4 times it. Lowering it widens the rivers sooner.
## At 20, with MAX_RADIUS at 5, only 11 to 27% of the cells along the rivers' middles were deep enough
## to wade, on seeds 0, 2, 4, 5 and 8, and the rivers read as brooks beside the figure. At 6 and 8,
## it is 41 to 51%.
const WIDEN_FLOW: float = 6.0
## Widest a river gets, in cells on each side of its middle. At 10, with WIDEN_FLOW at 4, rivers that
## run side by side merged into what looked like a lake.
const MAX_RADIUS: int = 8
## World units the water lies below the ground its river runs on: SINK for a stream, and SINK_WIDE more
## for each cell of radius. Raising them gives higher banks.
const SINK: float = 1.1
const SINK_WIDE: float = 0.16
## Share of its height over the lake, sea or river it runs into that a river keeps at least. The bed
## rises to meet that water with it, so a river never runs uphill into a lake or lies below the sea.
const SINK_KEEP: float = 0.3
## World units more a bed sinks per cell downstream of a spring or a lake, so the water doesn't drop
## off an edge where the lake runs out.
const SINK_EASE: float = 0.1
## World units the ground can rise above a river's middle and still flood as the river widens. Raising
## it lets rivers cut wider beds into the sides of narrow valleys.
const FLOOD_RISE: float = 1.0
## World units a cell the first cell of a bank rises above the water, and each cell after it. The
## foot is low, since the mesh slopes from the middle of the last water cell and the water would climb
## the bank with it. BANK_RISE has to stay well under the walk limit of 1.73, or banks turn to cliff.
const FOOT_RISE: float = 0.15
const BANK_RISE: float = 1.3
## World units a cell that a bank's cut shrinks on ground steeper than BANK_RISE. Lowering it carries
## the cut further up a valley's side, and raising it steepens the side.
const BANK_EASE: float = 0.2

## Cells on each side that the flow direction averages over. Raising it smooths the bends more,
## and at 0 the ripple turns in 45° steps where the river does.
const FLOW_SMOOTHING: int = 2
## River cells on each side of a cell that its way downstream runs across. Raising it cuts the corners
## of tight bends, and at 1 the current jumps between 8 directions.
const FLOW_STEPS: int = 3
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
## The way downstream on each river cell, and the sum of a plume's steps on the sea. See _paint.
var _flow := PackedVector2Array()
## 1 on every cell a lake covers. _paint adds the rivers to it.
var _fresh_water := PackedByteArray()
## The cells below sea level that a lake raised above it, which turn from sea to land.
var _raised := PackedInt32Array()
## How strongly a river's current runs on each sea cell in front of its mouth, from 1 at the mouth's
## middle to 0 at the plume's end and sides. See _plume_from.
var _plume := PackedFloat32Array()
## The height of the water on each cell a river covers, from the nearest cell of a river's middle, and
## the squared distance to that cell, or -1 on cells no river covers.
var _level := PackedFloat32Array()
var _level_distance := PackedInt32Array()


func _init(height: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	_height = height
	_rng = rng
	_owner.resize(height.size())
	_flood_mark.resize(height.size())
	_fresh_water.resize(height.size())
	_plume.resize(height.size())
	_level.resize(height.size())
	_level_distance.resize(height.size())
	_level_distance.fill(-1)


## Traces the rivers of data from its height, main island and peaks, fills data.height flat where
## they made lakes, and stores data.rivers, data.fresh_water, data.lake, data.water_depth and
## data.river_flow. Spring places and river bends come from rng.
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
	# A lake in a pit below sea level lies on beach, the material of the lowest land, and the land
	# around it is the main island's, where every river runs.
	for i: int in tracer._raised:
		data.material[i] = Ramps.Terrain.BEACH
		data.main_island[i] = 1
	data.rivers = rivers
	# Before _paint adds the rivers, the fresh water is the lakes alone.
	data.lake = tracer._fresh_water.duplicate()
	data.fresh_water = tracer._paint(rivers, data.lake)
	tracer._sink(data.lake)
	data.height = tracer._height
	data.water_depth = depth(data.fresh_water)
	data.river_flow = tracer._flow_bytes(data.lake)


## Picks spring cells on the main island's high ground, at least SPRING_SPACING apart and
## SPRING_TOP_CLEARANCE from any peak's top.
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
		if not crowded and not _near_top(data, place):
			springs.append(i)
			places.append(place)
	return springs


## Whether place lies within SPRING_TOP_CLEARANCE cells of a peak's top.
static func _near_top(data: IslandData, place: Vector2) -> bool:
	for peak: Peak in data.peaks:
		if place.distance_to(Vector2(peak.cell % IslandData.SIZE, peak.cell / IslandData.SIZE)) < SPRING_TOP_CLEARANCE:
			return true
	return false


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
## that count, over the ground that rises no more than FLOOD_RISE above its middle. Each cell takes its
## level and its way downstream from the nearest cell of a river's middle, so a stream beside a wide
## river keeps its own.
func _paint(rivers: Array[PackedInt32Array], lake: PackedByteArray) -> PackedByteArray:
	var size: int = IslandData.SIZE
	_flow.resize(_height.size())
	var widths: Array[PackedInt32Array] = _radii(rivers)
	# From the first river to the last, so a river that joins another finds the other's water in place.
	for r: int in rivers.size():
		var path: PackedInt32Array = rivers[r]
		var radii: PackedInt32Array = widths[r]
		var levels: PackedFloat32Array = _levels(path, radii, lake)
		for k: int in radii.size():
			var i: int = path[k]
			var radius: int = radii[k]
			var x: int = i % size
			var y: int = i / size
			# The way over a few cells, since a single step only runs in one of 8 directions.
			var next: int = path[mini(k + FLOW_STEPS, path.size() - 1)]
			var previous: int = path[maxi(k - FLOW_STEPS, 0)]
			var step := Vector2(next % size - previous % size, next / size - previous / size).normalized()
			var land: bool = _height[i] > 0.0
			if k == path.size() - 1 and not land:
				_plume_from(i, radius, step)
			var highest: float = _height[i] + FLOOD_RISE / Walkability.SUMMIT_UNITS
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					var distance: int = dx * dx + dy * dy
					# The extra radius rounds the disc, so radius 1 is a plus instead of a lone cell.
					if distance > radius * radius + radius:
						continue
					var cell: int = IslandData.index(x + dx, y + dy)
					if _height[cell] > highest:
						continue
					_fresh_water[cell] = 1
					if land and (_level_distance[cell] < 0 or distance < _level_distance[cell]):
						_level_distance[cell] = distance
						_level[cell] = levels[k]
						_flow[cell] = step
	return _fresh_water


## The radius of each river at each of its cells, without the cell where it joins an earlier one.
func _radii(rivers: Array[PackedInt32Array]) -> Array[PackedInt32Array]:
	var widths: Array[PackedInt32Array] = []
	widths.resize(rivers.size())
	# Flow that tributaries bring into each cell. A river only joins an earlier one, so going from
	# the last river to the first adds every tributary before the river it joins.
	var inflow: Dictionary[int, int] = {}
	for r: int in range(rivers.size() - 1, -1, -1):
		var radii := PackedInt32Array()
		var flow: int = 0
		for i: int in rivers[r]:
			if _owner[i] != r + 1:
				# The cell where this river joins an earlier one.
				inflow[i] = inflow.get(i, 0) + flow
				break
			flow += 1 + inflow.get(i, 0)
			radii.append(mini(int(sqrt(flow / WIDEN_FLOW)), MAX_RADIUS))
		widths[r] = radii
	return widths


## The height of the water along a river's middle: SINK and SINK_WIDE below the ground, but always
## above the water it runs into and never higher than the cell before. Lakes keep their level.
func _levels(path: PackedInt32Array, radii: PackedInt32Array, lake: PackedByteArray) -> PackedFloat32Array:
	# The height of the next lake, sea or river downstream of each cell.
	var end: int = path[-1]
	var base: float = maxf(_height[end], 0.0)
	if radii.size() < path.size() and lake[end] == 0:
		base = _level[end]
	var bases := PackedFloat32Array()
	bases.resize(radii.size())
	for k: int in range(radii.size() - 1, -1, -1):
		if lake[path[k]] == 1:
			base = _height[path[k]]
		bases[k] = base
	var levels := PackedFloat32Array()
	levels.resize(radii.size())
	var sink: float = 0.0
	var above: float = INF
	for k: int in radii.size():
		var i: int = path[k]
		var ground: float = _height[i]
		if lake[i] == 1:
			sink = 0.0
			above = ground
		else:
			var level: float = maxf(ground - sink / Walkability.SUMMIT_UNITS, lerpf(bases[k], ground, SINK_KEEP))
			# On its last cells a river runs over the wider one it joins, and lies level with it there.
			if _level_distance[i] >= 0:
				level = maxf(minf(level, _level[i]), bases[k])
			above = minf(above, level)
			sink = minf(sink + SINK_EASE, SINK + SINK_WIDE * radii[k])
		levels[k] = above
	return levels


## Lowers the ground under each river to its water, and cuts the banks around it so they can be
## walked. The water beside a river's middle gets the same cut, since the levels of two stretches meet
## in a step where the river falls or bends, and those steps blocked the player in the water. It only
## lowers ground, and leaves lakes and the sea as they are.
func _sink(lake: PackedByteArray) -> void:
	var size: int = IslandData.SIZE
	var ground: PackedFloat32Array = _height.duplicate()
	var queue := PackedInt32Array()
	for i: int in _height.size():
		if _level_distance[i] >= 0 and lake[i] == 0 and ground[i] > 0.0:
			_height[i] = minf(ground[i], _level[i])
			queue.append(i)
	var ease_off: float = BANK_EASE / Walkability.SUMMIT_UNITS
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var cut: float = ground[i] - _height[i]
		if cut <= ease_off:
			continue
		for k: int in 8:
			var n: int = i + NEIGHBOR_Y[k] * size + NEIGHBOR_X[k]
			# A river's middle keeps its level, so it never runs uphill.
			if lake[n] == 1 or _level_distance[n] == 0 or ground[n] <= 0.0:
				continue
			var foot: bool = _fresh_water[i] == 1 and _fresh_water[n] == 0
			var rise: float = (FOOT_RISE if foot else BANK_RISE) / Walkability.SUMMIT_UNITS
			var low: float = maxf(_height[i] + rise * NEIGHBOR_DISTANCE[k], ground[n] - cut + ease_off * NEIGHBOR_DISTANCE[k])
			# The rim of a lake still holds its water.
			if low < _height[n] - 1e-6 and not _beside_lake(n, lake):
				_height[n] = low
				queue.append(n)


func _beside_lake(cell: int, lake: PackedByteArray) -> bool:
	for k: int in 8:
		if lake[cell + NEIGHBOR_Y[k] * IslandData.SIZE + NEIGHBOR_X[k]] == 1:
			return true
	return false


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
