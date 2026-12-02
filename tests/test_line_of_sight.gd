extends "res://tests/test_case.gd"

const CENTER: int = 512


## A flat island of land at height, with every array the line of sight reads.
static func _flat(height: float) -> IslandData:
	var island := IslandData.new()
	island.height.resize(IslandData.SIZE * IslandData.SIZE)
	island.height.fill(height)
	return island


func test_flat_ground_shows_the_full_radius() -> void:
	var island := _flat(0.0)
	var cell: int = IslandData.index(CENTER, CENTER)
	var seen := {}
	for index: int in LineOfSight.visible_cells(island, cell):
		seen[index] = true
	var reach: int = int(LineOfSight.SEA_RADIUS) - 1
	var missing: int = 0
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			if x * x + y * y <= reach * reach and not seen.has(IslandData.index(CENTER + x, CENTER + y)):
				missing += 1
	expect(missing == 0, "%d cells inside the radius are unseen on flat ground" % missing)
	expect(not seen.has(IslandData.index(CENTER + int(LineOfSight.SEA_RADIUS) + 2, CENTER)), "a cell past the radius is seen")


func test_a_radius_with_a_fraction_stays_in_bounds() -> void:
	# A radius of 40.7, whose rays end in a cell 41 away, past floor(40.7).
	var island := _flat(0.00875)
	var seen: PackedInt32Array = LineOfSight.visible_cells(island, IslandData.index(CENTER, CENTER))
	expect(seen.has(IslandData.index(CENTER + 41, CENTER)), "the cell at the end of an eastward ray is unseen")


func test_a_wall_hides_what_lies_behind_it() -> void:
	var island := _flat(0.0)
	# A wall 0.3 high, 30 world units, running north to south 12 cells east of the player, past NEAR_RADIUS.
	for y: int in IslandData.SIZE:
		island.height[IslandData.index(CENTER + 12, y)] = 0.3
	var seen := {}
	for index: int in LineOfSight.visible_cells(island, IslandData.index(CENTER, CENTER)):
		seen[index] = true
	expect(seen.has(IslandData.index(CENTER + 12, CENTER)), "the wall itself is unseen")
	expect(not seen.has(IslandData.index(CENTER + 17, CENTER)), "a cell behind the wall is seen")
	expect(seen.has(IslandData.index(CENTER - 17, CENTER)), "a cell on the open side is unseen")


func test_the_radius_grows_with_height() -> void:
	expect(LineOfSight.radius(0.0) == LineOfSight.SEA_RADIUS, "the radius at sea level is %f" % LineOfSight.radius(0.0))
	expect(LineOfSight.radius(1.0) == LineOfSight.SUMMIT_RADIUS, "the radius at the summit is %f" % LineOfSight.radius(1.0))


func test_the_same_position_sees_the_same_cells() -> void:
	var generated := island(0)
	var first: PackedInt32Array = LineOfSight.visible_cells(generated, generated.start)
	var second: PackedInt32Array = LineOfSight.visible_cells(generated, generated.start)
	expect(first == second, "two casts from the start saw different cells")


func test_sea_cells_are_seen() -> void:
	var seen: PackedInt32Array = LineOfSight.visible_cells(_flat(-0.1), IslandData.index(CENTER, CENTER))
	expect(seen.has(IslandData.index(CENTER + 20, CENTER)), "a sea cell in reach is unseen")


func test_the_ground_close_by_is_seen_from_a_rounded_top() -> void:
	var island := _flat(0.0)
	# A dome whose sides steepen away from the top, so they drop out of the view from it.
	for y: int in range(-40, 41):
		for x: int in range(-40, 41):
			island.height[IslandData.index(CENTER + x, CENTER + y)] = maxf(0.8 - 0.0005 * (x * x + y * y), 0.0)
	var seen := {}
	for index: int in LineOfSight.visible_cells(island, IslandData.index(CENTER, CENTER)):
		seen[index] = true
	var reach: int = int(LineOfSight.NEAR_RADIUS) - 1
	var missing: int = 0
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			if x * x + y * y <= reach * reach and not seen.has(IslandData.index(CENTER + x, CENTER + y)):
				missing += 1
	expect(missing == 0, "%d cells close to the player are unseen on a dome" % missing)
	expect(not seen.has(IslandData.index(CENTER + 16, CENTER)), "the dome's side is seen past the near radius, so the test shows nothing")


func test_night_shrinks_the_walking_view() -> void:
	expect(LineOfSight.night_scale(0.0) == 1.0 and LineOfSight.night_scale(1.0) == LineOfSight.NIGHT_SCALE, "night doesn't scale the view from 1 to NIGHT_SCALE")
	var island := _flat(0.0)
	var cell: int = IslandData.index(CENTER, CENTER)
	var night: int = LineOfSight.visible_cells(island, cell, LineOfSight.night_scale(1.0)).size()
	var reach: float = LineOfSight.SEA_RADIUS * LineOfSight.NIGHT_SCALE
	expect(absf(night - PI * reach * reach) < 0.1 * PI * reach * reach, "night shows %d cells on flat ground, not a circle of %.0f cells" % [night, reach])
