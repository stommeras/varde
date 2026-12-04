extends "res://tests/test_case.gd"


func test_the_same_seed_gives_the_same_wind() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		expect(Synth.wind(7, layer) == Synth.wind(7, layer), "layer %d differs between two renders of seed 7" % layer)
		expect(Synth.wind(7, layer) != Synth.wind(8, layer), "layer %d is the same for seeds 7 and 8" % layer)


func test_the_wind_stays_under_full_scale() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		var loudest: float = 0.0
		for sample: float in Synth.wind(3, layer):
			loudest = maxf(loudest, absf(sample))
		expect(loudest < 1.0 and loudest > 0.5, "layer %d peaks at %f" % [layer, loudest])


# A click is a jump between two samples far bigger than the sound makes on its own, so the step
# from the last sample back to the first must be one the loop also makes inside.
func test_the_wind_loops_without_a_click() -> void:
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		var samples := Synth.wind(3, layer)
		var steps := PackedFloat32Array()
		for i: int in range(1, samples.size()):
			steps.append(absf(samples[i] - samples[i - 1]))
		steps.sort()
		var seam: float = absf(samples[0] - samples[-1])
		expect(seam <= steps[int(steps.size() * 0.99)], "layer %d jumps %f at the seam" % [layer, seam])


func test_a_breath_swells_from_silence_and_back() -> void:
	var samples := Synth.breath(5, 0)
	expect(is_equal_approx(samples.size() / float(Synth.RATE), Synth.BREATH_SECONDS), "the breath lasts %f s" % (samples.size() / float(Synth.RATE)))
	var loudest: float = 0.0
	for sample: float in samples:
		loudest = maxf(loudest, absf(sample))
	expect(loudest < 1.0 and loudest > 0.5, "the breath peaks at %f" % loudest)
	expect(absf(samples[0]) < 0.01 and absf(samples[-1]) < 0.01, "the breath starts at %f and ends at %f" % [samples[0], samples[-1]])
	expect(Synth.breath(5, 0) == samples, "two renders of the same breath differ")
	expect(Synth.breath(5, 1) != samples, "two variants of a breath are the same")
