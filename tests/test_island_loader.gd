extends "res://tests/test_case.gd"


## The title screen and the debug view both read their seed fields with seed_from().
func test_seed_from_takes_numbers_as_they_are_and_hashes_other_text() -> void:
	expect(IslandLoader.seed_from(" 123 ") == 123, "a number is not used as it is")
	expect(IslandLoader.seed_from("-5") == -5, "a negative number is not used as it is")
	expect(IslandLoader.seed_from("fjell") == "fjell".hash(), "text is not hashed")
	expect(IslandLoader.seed_from("fjell") != IslandLoader.seed_from("hav"), "two words give the same seed")
	for i: int in 100:
		var random: int = IslandLoader.seed_from("")
		expect(random >= 0 and random < IslandLoader.RANDOM_SEEDS, "a random seed %d is out of range" % random)


## The loader's bar looks each finished step up in STEP_MSEC, so a renamed or added step must be added there too.
## test_generator.gd checks that the generator reports the same steps it times.
func test_generator_reports_the_steps_the_loader_weighs() -> void:
	var steps: Array = island(0).step_msec.keys()
	var expected: Array = IslandLoader.STEP_MSEC.keys()
	expected.erase("mesh")
	expect(steps == expected, "the generator reports %s, the loader weighs %s" % [steps, expected])
