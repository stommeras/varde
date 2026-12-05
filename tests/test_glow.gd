extends "res://tests/test_case.gd"


func test_glow_is_faint_by_day_and_full_by_night() -> void:
	expect(Glow.darkness(12.0) == 0.0, "noon glows at %f" % Glow.darkness(12.0))
	expect(Glow.darkness(1.0) == 1.0, "01:00 glows at %f" % Glow.darkness(1.0))
	expect(Glow.darkness(Sun.DUSK_SWAP) == 1.0, "the dusk swap glows at %f" % Glow.darkness(Sun.DUSK_SWAP))
	expect(Glow.darkness(Sun.DAWN_SWAP) == 1.0, "the dawn swap glows at %f" % Glow.darkness(Sun.DAWN_SWAP))


func test_glow_grows_through_the_evening_and_fades_through_the_morning() -> void:
	var evening: float = Glow.darkness(20.5)
	expect(evening > 0.0 and evening < 1.0, "20:30 glows at %f" % evening)
	expect(Glow.darkness(21.0) > evening, "glow fades toward dusk")
	var morning: float = Glow.darkness(7.0)
	expect(morning > 0.0 and morning < 1.0, "07:00 glows at %f" % morning)
	expect(Glow.darkness(6.0) > morning, "glow grows toward day")
	expect(Glow.darkness(Glow.EVENING_START) == 0.0 and Glow.darkness(Glow.MORNING_END) == 0.0, "glow grows outside the evening and morning")


func test_the_intensity_follows_the_darkness() -> void:
	expect(is_equal_approx(Glow.intensity(12.0), Glow.DAY_INTENSITY), "noon glows at %f" % Glow.intensity(12.0))
	expect(is_equal_approx(Glow.intensity(1.0), Glow.NIGHT_INTENSITY), "01:00 glows at %f" % Glow.intensity(1.0))


func test_the_lamp_glass_glows_less_as_it_covers_more_pixels() -> void:
	expect(is_equal_approx(Lamp.glow_at(Lamp.GLOW_ZOOM), Lamp.GLOW), "the glass glows at %f at GLOW_ZOOM" % Lamp.glow_at(Lamp.GLOW_ZOOM))
	var half: float = Lamp.glow_at(Lamp.GLOW_ZOOM / 2.0)
	expect(is_equal_approx(half, Lamp.GLOW / 4.0), "at half the zoom, four times the pixels glow at %f" % half)
	expect(Lamp.glow_at(GameCamera.STEPS[-1]) == Lamp.GLOW, "past GLOW_ZOOM the lantern grows and the glow holds")
