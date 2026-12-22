extends "res://tests/test_case.gd"

const PATH: String = "user://test_run.save"


func test_a_save_reads_back_as_written() -> void:
	var save := RunSave.new()
	save.island_seed = 482913
	save.island_print = 3_000_000_000
	save.levels.resize(IslandData.SIZE * IslandData.SIZE)
	save.levels[5] = 1
	save.hour = 19.25
	save.position = Vector2(300.5, 410.25)
	save.facing = Vector2.LEFT
	save.built_peaks = PackedInt32Array([3, 7])
	save.built_at = PackedVector3Array([Vector3(1, 2, 3), Vector3(4, 5, 6)])
	save.found_vardes = PackedInt32Array([1000, 2000])
	save.read_notes = PackedInt32Array([2000])
	save.walked = PackedVector2Array([Vector2(1, 1), Vector2(5, 1)])
	save.quarters = -3
	save.zoom_step = 2
	expect(save.write(PATH) == OK, "the save didn't write")
	var back: RunSave = RunSave.read(PATH)
	RunSave.erase(PATH)
	expect(back != null, "the save didn't read back")
	if back == null:
		return
	expect(back.levels == save.levels, "the levels changed")
	expect(back.island_seed == 482913 and back.island_print == 3_000_000_000, "the island's seed or fingerprint changed")
	expect(back.hour == 19.25 and back.position == save.position and back.facing == Vector2.LEFT, "the clock or the player changed")
	expect(back.built_peaks == save.built_peaks and back.built_at == save.built_at, "the player's vardes changed")
	expect(back.found_vardes == save.found_vardes and back.read_notes == save.read_notes, "the found vardes or read notes changed")
	expect(back.walked == save.walked and back.quarters == -3 and back.zoom_step == 2, "the path or the camera changed")
	expect(not FileAccess.file_exists(PATH), "erase left the file")


func test_a_save_fits_only_its_island() -> void:
	var island: IslandData = island(0)
	var save := RunSave.new()
	save.island_seed = island.island_seed
	save.island_print = RunSave.fingerprint(island)
	expect(save.fits(island), "the save doesn't fit its own island")
	# The same peaks and vardes on ground a generator change moved by a hair.
	var changed := IslandData.new()
	changed.island_seed = island.island_seed
	changed.height = island.height.duplicate()
	changed.height[island.start] += 0.001
	changed.cliff = island.cliff
	changed.lake = island.lake
	changed.vardes = island.vardes
	changed.peaks = island.peaks
	expect(not save.fits(changed), "a save fits an island with other ground")


func test_a_missing_or_old_save_reads_as_none() -> void:
	RunSave.erase(PATH)
	expect(RunSave.read(PATH) == null, "a missing save read as a run")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_var({"format": RunSave.FORMAT - 1})
	file.close()
	expect(RunSave.read(PATH) == null, "an old format read as a run")
	RunSave.erase(PATH)


# What the player knows after a long run on the main island compresses small enough to write every
# SAVE_SECONDS, also to the web build's IndexedDB.
func test_a_long_run_saves_small() -> void:
	var island: IslandData = island(0)
	var knowledge := Knowledge.new()
	var cells := PackedInt32Array()
	for cell: int in island.main_island.size():
		if island.main_island[cell] != 0 and (cell / IslandData.SIZE) % 3 != 0:
			cells.append(cell)
	knowledge.mark_cells(cells, Knowledge.Level.SEEN)
	var save := RunSave.new()
	save.levels = knowledge.levels
	save.write(PATH)
	var size: int = FileAccess.get_file_as_bytes(PATH).size()
	RunSave.erase(PATH)
	expect(size < 100_000, "the save takes %d bytes" % size)


func test_restored_knowledge_shows_without_fog() -> void:
	var levels := PackedByteArray()
	levels.resize(IslandData.SIZE * IslandData.SIZE)
	levels[10] = Knowledge.Level.SEEN
	var knowledge := Knowledge.new()
	knowledge.restore(levels)
	expect(knowledge.levels[10] == Knowledge.Level.SEEN, "the seen cell was lost")
	expect(knowledge.revealed_at(10) == Knowledge.LONG_AGO, "the seen cell is still fogged")
	expect(knowledge.revealed_at(11) == Knowledge.NEVER, "an unknown cell lost its fog")


func test_the_title_screen_has_its_texts() -> void:
	for key: String in ["CONTINUE_RUN", "NEW_ISLAND_WARNING", "EXPLORE", "SEED", "RANDOM_SEED", "BACK"]:
		expect(TranslationServer.translate(key) != key, "%s has no text" % key)
