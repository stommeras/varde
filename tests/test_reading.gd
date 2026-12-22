extends "res://tests/test_case.gd"


## A varde is announced the first time the player comes near it, and never when a save restored it.
func test_each_varde_is_announced_once() -> void:
	var island := IslandData.new()
	island.vardes = PackedInt32Array([IslandData.index(100, 100), IslandData.index(130, 100)])
	var reading := Reading.new()
	# The card slides on a tween, which needs the scene tree, and the tests run without one.
	reading.varde_found.disconnect(reading._card.announce)
	var announced: Array[int] = []
	reading.varde_found.connect(func() -> void: announced.append(reading.found_vardes[-1]))
	reading.player = Player.new()
	reading.start(island)
	reading.found_vardes = PackedInt32Array([island.vardes[0]])
	reading.player.grid_position = IslandData.center(island.vardes[0])
	reading._process(0.0)
	expect(announced.is_empty(), "a varde from the save is announced again")
	reading.player.grid_position = IslandData.center(island.vardes[1])
	reading._process(0.0)
	reading._process(0.0)
	expect(announced == [island.vardes[1]], "the varde found is announced as %s" % [announced])
	reading.player.free()
	reading.free()
