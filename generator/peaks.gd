class_name Peaks
extends RefCounted
## Part of generator step 5: the peaks of the main island, with their prominence.
## The cells are visited from the highest down, and each joins the land above it. Two separate
## groups meeting at a cell means that cell is the saddle between them, and the lower group's
## peak rises from it by the difference in height. This is the standard union-find way to get
## prominence, and it needs one sort and one pass over the main island's high ground.

## The least prominence a peak needs, as a share of the summit's height. Lowering it adds small
## knolls, raising it keeps only the big mountains. SPEC.md aims for 5 to 10 peaks per island. The
## massifs stand in ranges with saddles about half the summit's height, so 0.35 kept only 2 to 4
## of their tops, and 0.25 left seed 2 with 3. With MIN_HEIGHT, 0.2 gives 6 to 12 on seeds 0 to 9.
const MIN_PROMINENCE: float = 0.2
## The least height a peak needs, as a share of the summit's. A lone knoll on the lowland rises from
## a low saddle, so prominence alone counted hills at 29 to 58% of the summit's height on four of
## seeds 0 to 9. Raising it keeps only the high tops of the massifs.
const MIN_HEIGHT: float = 0.5
## Heights are packed into the sort key as whole numbers of this many steps per height unit. Two
## cells less than 2^-30 apart tie in the key and sort by cell index, which shifts a saddle by far
## less than MIN_PROMINENCE.
const HEIGHT_STEPS: float = 1073741824.0
## Bits the cell index takes in the sort key, enough for IslandData.SIZE squared cells. The height
## goes above them, so the sort puts the highest cell last.
const INDEX_BITS: int = 20
## Cells above this height, where the summit is 1.0, are sorted and joined first. The groups with a
## tall enough top have mostly joined by here, and then the land below is never sorted. It changes only
## how long the step takes.
const FIRST_HEIGHT: float = 0.25


## Every peak of the main island with at least MIN_PROMINENCE times the summit's height of
## prominence, highest first. Neighbors connect through edges and corners, as the player's steps do.
static func generate(height: PackedFloat32Array, main_island: PackedByteArray) -> Array[Peak]:
	var size: int = IslandData.SIZE
	var keys := PackedInt64Array()
	var low_keys := PackedInt64Array()
	for i: int in height.size():
		if main_island[i] == 1:
			if height[i] >= FIRST_HEIGHT:
				keys.append((int(height[i] * HEIGHT_STEPS) << INDEX_BITS) | i)
			else:
				low_keys.append((int(height[i] * HEIGHT_STEPS) << INDEX_BITS) | i)
	var peaks: Array[Peak] = []
	if keys.is_empty():
		keys = low_keys
		low_keys = PackedInt64Array()
	if keys.is_empty():
		return peaks
	# Packed keys sort natively, which is far faster than a Callable sort over the cells.
	keys.sort()
	var summit: int = keys[-1] & ((1 << INDEX_BITS) - 1)
	var cell_mask: int = (1 << INDEX_BITS) - 1
	var min_prominence: float = MIN_PROMINENCE * height[summit]
	var min_height: float = MIN_HEIGHT * height[summit]

	# -1 is a cell not visited yet. A visited cell points at another cell of its group, and a
	# group's root points at itself.
	var parent := PackedInt32Array()
	parent.resize(height.size())
	parent.fill(-1)
	# The highest cell of each group, stored at the group's root.
	var top := PackedInt32Array()
	top.resize(height.size())

	# Groups whose top is at least min_height. Below that height no new one appears, so once a
	# single one is left, no group that joins it can be a peak.
	var tall: int = 0
	var offsets := PackedInt32Array([-size - 1, -size, -size + 1, -1, 1, size - 1, size, size + 1])
	var k: int = keys.size()
	while true:
		if k == 0:
			if low_keys.is_empty():
				break
			keys = low_keys
			low_keys = PackedInt64Array()
			keys.sort()
			k = keys.size()
		k -= 1
		var cell: int = keys[k] & cell_mask
		if height[cell] >= min_height:
			tall += 1
		elif tall == 1:
			break
		parent[cell] = cell
		top[cell] = cell
		# The root of the group cell is in.
		var a: int = cell
		# Land never reaches the grid's edge, so a land cell's neighbors are always on the grid.
		for offset: int in offsets:
			var next: int = cell + offset
			if parent[next] == -1 or parent[next] == a:
				continue
			var b: int = _find(parent, next)
			if a == b:
				continue
			# The group with the higher peak survives. On a tie the lower cell index does, so the
			# result doesn't depend on the order of the neighbors.
			var peak_a: int = top[a]
			var peak_b: int = top[b]
			var a_wins: bool = height[peak_a] > height[peak_b] or (height[peak_a] == height[peak_b] and peak_a < peak_b)
			var winner: int = a if a_wins else b
			var loser: int = b if a_wins else a
			var prominence: float = height[top[loser]] - height[cell]
			if prominence >= min_prominence and height[top[loser]] >= min_height:
				peaks.append(Peak.new(top[loser], height[top[loser]], prominence))
			if height[top[loser]] >= min_height:
				tall -= 1
			parent[loser] = winner
			a = winner
	# The group that is left is topped by the summit, which rises from the sea.
	peaks.append(Peak.new(summit, height[summit], height[summit]))
	peaks.sort_custom(func(a: Peak, b: Peak) -> bool: return a.height > b.height or (a.height == b.height and a.cell < b.cell))
	return peaks


## The root of cell's group. Halves the path as it climbs, so later lookups are short.
static func _find(parent: PackedInt32Array, cell: int) -> int:
	while parent[cell] != cell:
		parent[cell] = parent[parent[cell]]
		cell = parent[cell]
	return cell
