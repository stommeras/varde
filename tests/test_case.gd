extends RefCounted
## Base for test files. Extend it by path, write methods named test_*, and call expect().

## Tests that check every island loop over seeds 0 to SEEDS - 1. Each island takes about 9 s to
## generate, most of the suite's time. VARDE_TEST_SEEDS=3 checks fewer islands for a quick run while
## working. CI and the run before a PR leave it unset and check all 10.
static var SEEDS: int = maxi(1, int(OS.get_environment("VARDE_TEST_SEEDS"))) if OS.has_environment("VARDE_TEST_SEEDS") else 10

## Generated islands by seed, shared by every test in the run.
static var _islands: Dictionary[int, IslandData] = {}

## The cells reachable from each island's start, by seed, shared like the islands.
static var _reached: Dictionary[int, PackedInt32Array] = {}

var failures: PackedStringArray = []


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


## The island for a seed, generated once per test run because each one takes about 9 s. Tests that
## name a seed pick one under 3, so a quick run doesn't generate an island outside the cache.
static func island(island_seed: int) -> IslandData:
	if not _islands.has(island_seed):
		_islands[island_seed] = IslandGenerator.generate(island_seed)
	return _islands[island_seed]


## The cells the player can walk to from the start of a seed's island, found once per test run
## because the walk takes about 1.5 s. Tests that change an island must put it back as it was.
static func reachable(island_seed: int) -> PackedInt32Array:
	if not _reached.has(island_seed):
		var data: IslandData = island(island_seed)
		_reached[island_seed] = Walkability.reachable(data, data.start)
	return _reached[island_seed]


## Every peak's cell, height and prominence as one string, to compare two lists of peaks.
static func peaks_text(peaks: Array[Peak]) -> String:
	var text: String = ""
	for peak: Peak in peaks:
		text += "%d %f %f;" % [peak.cell, peak.height, peak.prominence]
	return text
