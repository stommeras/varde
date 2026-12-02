extends "res://tests/test_case.gd"


func test_stats_show_as_whole_percents_and_counts() -> void:
	var stats := RunStats.new()
	stats.seen_share = 0.4251
	stats.vardes_built = 3
	stats.vardes_found = 7
	stats.vardes_total = 15
	stats.island_seed = 482913
	var lines: PackedStringArray = EndScreen.stat_lines(stats)
	var expected := PackedStringArray([
		"Sett: 43 % av øya",
		"Varder bygd: 3",
		"Gamle varder funnet: 7 av 15",
		"Frø: 482913",
	])
	expect(lines == expected, "the stats read %s" % " | ".join(lines))


func test_the_crop_is_a_square_around_the_main_island() -> void:
	var crop: Rect2i = EndScreen.island_crop(_island_with_land(Rect2i(100, 200, 100, 50)))
	expect(crop == Rect2i(76, 151, 148, 148), "the crop is %s" % crop)


func test_the_crop_stays_on_the_grid() -> void:
	var crop: Rect2i = EndScreen.island_crop(_island_with_land(Rect2i(0, 0, 10, 10)))
	expect(crop == Rect2i(0, 0, 58, 58), "the crop is %s" % crop)


func test_the_end_screen_has_its_texts() -> void:
	for key: String in ["END_HEADING", "END_YOUR_MAP", "END_ISLAND", "END_SAVE_MAP", "END_MAP_SAVED", "END_MAP_NOT_SAVED", "END_TO_TITLE"]:
		expect(TranslationServer.translate(key) != key, "%s has no text" % key)


func _island_with_land(box: Rect2i) -> IslandData:
	var island := IslandData.new()
	island.main_island.resize(IslandData.SIZE * IslandData.SIZE)
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			island.main_island[y * IslandData.SIZE + x] = 1
	return island
