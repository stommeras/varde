extends "res://tests/test_case.gd"


func test_stats_show_as_whole_percents_and_counts() -> void:
	var stats := RunStats.new()
	stats.seen_share = 0.4251
	stats.vardes_built = 3
	stats.vardes_found = 7
	stats.island_seed = 482913
	var lines: PackedStringArray = EndScreen.stat_lines(stats)
	var expected := PackedStringArray([
		"Sett: 43 % av øya",
		"Varder bygd: 3",
		"Gamle varder funnet: 7",
		"Frø: 482913",
	])
	expect(lines == expected, "the stats read %s" % " | ".join(lines))


func test_the_end_screen_has_its_texts() -> void:
	for key: String in ["END_YOUR_MAP", "END_ISLAND", "END_SAVE_MAP", "END_MAP_SAVED", "END_MAP_NOT_SAVED", "END_TO_TITLE"]:
		expect(TranslationServer.translate(key) != key, "%s has no text" % key)
