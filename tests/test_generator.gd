extends "res://tests/test_case.gd"


## The game generates on a background thread, so the result there must match the main thread's.
## This is also the suite's one check that a seed gives the same island twice, since each extra
## island costs about 9 s. Like the loader, it listens for the steps as they finish.
func test_thread_gives_same_island() -> void:
	var steps: Array[String] = []
	var thread := Thread.new()
	thread.start(IslandGenerator.generate.bind(1, steps.append))
	var threaded: IslandData = thread.wait_to_finish()
	var data: IslandData = island(1)
	expect(steps == data.step_msec.keys(), "the generator reported %s, but timed %s" % [steps, data.step_msec.keys()])
	expect(threaded.height == data.height, "seed 1 gave a different height on a thread")
	expect(threaded.moisture == data.moisture, "seed 1 gave a different moisture on a thread")
	expect(threaded.material == data.material, "seed 1 gave a different material on a thread")
	expect(threaded.main_island == data.main_island, "seed 1 gave a different main island on a thread")
	expect(threaded.rivers == data.rivers, "seed 1 gave different rivers on a thread")
	expect(threaded.fresh_water == data.fresh_water, "seed 1 gave different fresh water on a thread")
	expect(threaded.river_flow == data.river_flow and threaded.water_depth == data.water_depth, "seed 1 gave different river depth or flow on a thread")
	expect(threaded.lake == data.lake, "seed 1 gave different lakes on a thread")
	expect(threaded.cliff == data.cliff, "seed 1 gave different cliffs on a thread")
	expect(peaks_text(threaded.peaks) == peaks_text(data.peaks), "seed 1 gave different peaks on a thread")
	expect(threaded.contenders == data.contenders, "seed 1 gave different contenders on a thread")
	expect(threaded.lakes == data.lakes and threaded.river_forks == data.river_forks and threaded.coves == data.coves and threaded.forest == data.forest, "seed 1 gave different features on a thread")
	expect(threaded.start == data.start, "seed 1 gave a different start cell on a thread")
	expect(threaded.wreck == data.wreck, "seed 1 gave a different wreck on a thread")
	expect(threaded.route == data.route, "seed 1 gave a different route on a thread")
	expect(threaded.vardes == data.vardes and threaded.varde_kinds == data.varde_kinds and threaded.varde_peaks == data.varde_peaks, "seed 1 gave different old vardes on a thread")
	expect(threaded.notes == data.notes, "seed 1 gave different notes on a thread")
	expect(threaded.trees == data.trees and threaded.tree_kinds == data.tree_kinds, "seed 1 gave different trees on a thread")


func test_every_step_is_timed() -> void:
	var steps: Array[String] = island(0).step_msec.keys()
	expect(steps == ["height", "erosion", "crags", "moisture", "material", "main_island", "rivers", "peaks", "contenders", "start", "ways_up", "features", "route", "notes", "trees"], "timed steps are %s" % [steps])
