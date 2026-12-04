extends "res://tests/test_case.gd"
## Checks debug/shot.gd's arguments. Loading the script also compiles it, so a rename in Game that
## the tool reaches into fails here and not in the middle of someone's capture.

const Shot := preload("res://debug/shot.gd")


func test_parse_takes_known_keys() -> void:
	var args: Dictionary[String, String] = Shot.parse(["seed=4", "cell=413,659", "screen=pause", "pad=playstation", "out=/tmp/a=b.png"])
	expect(args.get("seed") == "4", "seed is %s" % args.get("seed"))
	expect(args.get("cell") == "413,659", "cell is %s" % args.get("cell"))
	expect(args.get("out") == "/tmp/a=b.png", "an = in the value stays in it: %s" % args.get("out"))


func test_parse_rejects_bad_arguments() -> void:
	for bad: String in ["sead=4", "--shot", "screen=inventory", "pad=sega"]:
		expect(Shot.parse([bad]).has("error"), "%s should be an error" % bad)


func test_cell_of_names() -> void:
	var data: IslandData = island(0)
	expect(Shot.cell_of(data, "start") == data.start, "start")
	expect(Shot.cell_of(data, "summit") == data.peaks[Survey.SUMMIT].cell, "summit")
	expect(Shot.cell_of(data, "peak1") == data.peaks[1].cell, "peak1")
	expect(Shot.cell_of(data, "varde0") == data.vardes[0], "varde0")
	expect(Shot.cell_of(data, "3,2") == IslandData.index(3, 2), "x,y")
	for bad: String in ["peak999", "peak-1", "varde-1", "varde", "north", "1,2,3", "5000,3", "-1,0", "3,1024"]:
		expect(Shot.cell_of(data, bad) == -1, "%s should name no cell" % bad)
