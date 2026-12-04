extends "res://tests/test_case.gd"


func test_the_wind_grows_with_height() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(WindSound.level(layer, 0.5, 1.0) > WindSound.level(layer, 0.5, 0.0), "layer %d is no louder on the summit than at sea level" % layer)


func test_the_wind_grows_with_gusts() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(WindSound.level(layer, 1.0, 0.5) > WindSound.level(layer, 0.0, 0.5), "layer %d is no louder in a gust" % layer)


func test_the_whistle_is_faint_on_a_calm_shore() -> void:
	var whistle: float = WindSound.level(Synth.WindLayer.HIGH, 0.0, 0.0)
	expect(whistle < 0.25 * WindSound.level(Synth.WindLayer.HIGH, 1.0, 1.0), "the whistle on a calm shore is %f of a summit gale's" % whistle)
	expect(WindSound.level(Synth.WindLayer.LOW, 0.0, 0.0) > 0.0, "the shore is silent in calm air")


func test_the_wind_loops_as_a_sound() -> void:
	var stream := Synth.wav(Synth.wind(1, Synth.WindLayer.LOW))
	expect(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the wind doesn't loop")
	expect(is_equal_approx(stream.get_length(), Synth.WIND_SECONDS), "the wind lasts %f s" % stream.get_length())


func test_a_summit_gale_doesnt_clip() -> void:
	var loudest: float = 0.0
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		loudest += WindSound.level(layer, 1.0, 1.0) * Synth.PEAK
	expect(loudest < 1.0, "the layers can reach %f together on the summit" % loudest)
