extends "res://tests/test_case.gd"


func test_the_wind_grows_with_height() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(WindSound.level(layer, 0.5, 1.0) > WindSound.level(layer, 0.5, 0.0), "layer %d is no louder on the summit than at sea level" % layer)


func test_the_wind_grows_with_gusts() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(WindSound.level(layer, 1.0, 0.5) > WindSound.level(layer, 0.0, 0.5), "layer %d is no louder in a gust" % layer)


func test_calm_air_is_silent() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(WindSound.level(layer, 0.0, 1.0) == 0.0, "layer %d plays in calm air on the summit" % layer)


func test_the_wind_loops_as_a_sound() -> void:
	var stream := Synth.wav(Synth.wind(1, Synth.WindLayer.LOW))
	expect(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the wind doesn't loop")
	expect(is_equal_approx(stream.get_length(), Synth.WIND_SECONDS), "the wind lasts %f s" % stream.get_length())


func test_a_summit_gale_doesnt_clip() -> void:
	var loudest: float = 0.0
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		loudest += WindSound.level(layer, 1.0, 1.0) * Synth.PEAK
	expect(loudest < 1.0, "the layers can reach %f together on the summit" % loudest)
