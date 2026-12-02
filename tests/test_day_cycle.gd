extends "res://tests/test_case.gd"


func test_the_sun_crosses_its_arc_by_day() -> void:
	expect(is_equal_approx(Sun.angle(6.0), 15.0), "the sun rises at %f°" % Sun.angle(6.0))
	expect(is_equal_approx(Sun.angle(21.0), 165.0), "the sun sets at %f°" % Sun.angle(21.0))
	expect(is_equal_approx(Sun.angle(13.5), 90.0), "the sun stands at %f° at 13:30" % Sun.angle(13.5))
	expect(not Sun.is_moon(12.0), "the moon shines at noon")


func test_the_moon_crosses_the_same_arc_by_night() -> void:
	expect(is_equal_approx(Sun.angle(22.0), 15.0), "the moon rises at %f°" % Sun.angle(22.0))
	expect(is_equal_approx(Sun.angle(5.0), 165.0), "the moon sets at %f°" % Sun.angle(5.0))
	expect(Sun.is_moon(1.0) and Sun.is_moon(22.0) and Sun.is_moon(4.9), "the sun shines at night")


func test_the_light_swaps_while_dark() -> void:
	expect(not Sun.is_moon(21.4) and Sun.is_moon(21.6), "the sun doesn't turn into the moon at 21:30")
	expect(Sun.is_moon(5.4) and not Sun.is_moon(5.6), "the moon doesn't turn into the sun at 05:30")
	for hour: float in [21.5, 5.5]:
		expect(Sun.energy(hour) == 0.0, "the light shines at the swap at %f" % hour)
	expect(Sun.energy(21.3) == 0.0 and Sun.energy(21.7) == 0.0, "the dark lasts less than half an hour")
	expect(Sun.energy(21.0) == 1.0 and Sun.energy(22.0) == 1.0, "the dusk fade reaches past its phase")
	expect(is_equal_approx(Sun.energy(21.125), 0.5), "the light doesn't fade evenly")
	expect(Sun.energy(12.0) == 1.0 and Sun.energy(1.0) == 1.0, "day or night is dimmed")


func test_the_phases() -> void:
	expect(Sun.phase(5.5) == Sun.Phase.DAWN, "05:30 isn't dawn")
	expect(Sun.phase(12.0) == Sun.Phase.DAY, "noon isn't day")
	expect(Sun.phase(21.5) == Sun.Phase.DUSK, "21:30 isn't dusk")
	expect(Sun.phase(1.0) == Sun.Phase.NIGHT and Sun.phase(23.0) == Sun.Phase.NIGHT, "01:00 or 23:00 isn't night")


func test_the_tint_steps_between_phases() -> void:
	expect(Sun.tint_step(12.0) == Vector3(Sun.Phase.DAY, Sun.Phase.DAY, 0.0), "noon isn't white: %s" % Sun.tint_step(12.0))
	expect(Sun.tint_step(1.0) == Vector3(Sun.Phase.NIGHT, Sun.Phase.NIGHT, 0.0), "01:00 isn't blue: %s" % Sun.tint_step(1.0))
	var dusk: Vector3 = Sun.tint_step(20.0)
	expect(dusk.x == Sun.Phase.DAY and dusk.y == Sun.Phase.DUSK and dusk.z > 0.0 and dusk.z < 1.0, "20:00 doesn't step toward dusk: %s" % dusk)


func test_a_day_wraps_around() -> void:
	for hour: float in [0.0, 5.25, 7.0, 21.5, 23.9]:
		var next: float = hour + 24.0
		expect(is_equal_approx(Sun.angle(hour), Sun.angle(next)) and Sun.energy(hour) == Sun.energy(next)
				and Sun.tint_step(hour) == Sun.tint_step(next) and Sun.is_moon(hour) == Sun.is_moon(next),
				"%f differs a day later" % hour)


func test_night_comes_at_the_swaps() -> void:
	expect(Sun.night(12.0) == 0.0 and Sun.night(21.0) == 0.0 and Sun.night(6.0) == 0.0, "night falls by day")
	expect(Sun.night(1.0) == 1.0 and Sun.night(22.0) == 1.0 and Sun.night(5.0) == 1.0, "night lifts at night")
	expect(is_equal_approx(Sun.night(Sun.DUSK_SWAP), 0.5) and is_equal_approx(Sun.night(Sun.DAWN_SWAP), 0.5), "night doesn't turn at the swaps")
	expect(Sun.night(Sun.DUSK_SWAP + 0.05) > 0.5 and Sun.night(Sun.DAWN_SWAP + 0.05) < 0.5, "night eases the wrong way")
