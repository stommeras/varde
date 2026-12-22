class_name MainIsland
## Finds the largest connected land area. Islets off its coast are scenery the player can see but
## not reach, so later steps place peaks, vardes and points of interest only on the main island.


## Returns a mask with 1 on the main island's cells and 0 everywhere else. Land is height above 0.0.
## Cells connect through their four edge neighbors, so islets touching only at a corner stay apart.
static func generate(height: PackedFloat32Array) -> PackedByteArray:
	var size: int = IslandData.SIZE
	var cells: int = height.size()
	# 0 is unvisited, and each land area gets the next number from 1.
	var area := PackedInt32Array()
	area.resize(cells)
	# Each cell joins the queue once at most, so one buffer of the grid's size holds every fill.
	var queue := PackedInt32Array()
	queue.resize(cells)
	var areas: int = 0
	# -1 matches no cell, so a map with no land gives an empty mask instead of marking the sea.
	var largest: int = -1
	var largest_size: int = 0
	for start: int in cells:
		if area[start] != 0 or height[start] <= 0.0:
			continue
		areas += 1
		area[start] = areas
		queue[0] = start
		var head: int = 0
		var tail: int = 1
		while head < tail:
			var i: int = queue[head]
			head += 1
			var x: int = i % size
			# Written out, since a loop over an array of the four builds the array for every cell.
			if x > 0 and area[i - 1] == 0 and height[i - 1] > 0.0:
				area[i - 1] = areas
				queue[tail] = i - 1
				tail += 1
			if x < size - 1 and area[i + 1] == 0 and height[i + 1] > 0.0:
				area[i + 1] = areas
				queue[tail] = i + 1
				tail += 1
			if i >= size and area[i - size] == 0 and height[i - size] > 0.0:
				area[i - size] = areas
				queue[tail] = i - size
				tail += 1
			if i + size < cells and area[i + size] == 0 and height[i + size] > 0.0:
				area[i + size] = areas
				queue[tail] = i + size
				tail += 1
		if tail > largest_size:
			largest = areas
			largest_size = tail

	var mask := PackedByteArray()
	mask.resize(cells)
	for i: int in cells:
		if area[i] == largest:
			mask[i] = 1
	return mask
