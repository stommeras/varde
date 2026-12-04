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
