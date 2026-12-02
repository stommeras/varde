extends "res://tests/test_case.gd"


func test_fireflies_come_out_at_night() -> void:
	expect(Ambient.rate(Ambient.Kind.FIREFLY, 0.0, 12.0) == 0.0, "fireflies fly at noon")
	expect(Ambient.rate(Ambient.Kind.FIREFLY, 0.0, 23.0) > 0.0, "no fireflies at 23:00")
	expect(Ambient.rate(Ambient.Kind.FIREFLY, 0.0, 21.5) > 0.0, "no fireflies at dusk")


func test_fluff_drifts_by_day() -> void:
	expect(Ambient.rate(Ambient.Kind.FLUFF, 0.0, 12.0) > 0.0, "no fluff at noon")
	expect(Ambient.rate(Ambient.Kind.FLUFF, 0.0, 2.0) == 0.0, "fluff drifts at night")


func test_snow_and_wind_lines_need_a_gust() -> void:
	for kind: Ambient.Kind in [Ambient.Kind.SPINDRIFT, Ambient.Kind.WIND_LINE]:
		expect(Ambient.rate(kind, 0.0, 12.0) == 0.0, "%s shows in calm air" % Ambient.Kind.keys()[kind])
		expect(Ambient.rate(kind, 1.0, 12.0) > 0.0, "%s doesn't show in a gust" % Ambient.Kind.keys()[kind])


func test_leaves_and_spray_grow_with_the_gust() -> void:
	for kind: Ambient.Kind in [Ambient.Kind.LEAF, Ambient.Kind.SPRAY]:
		var calm: float = Ambient.rate(kind, 0.0, 12.0)
		expect(calm > 0.0, "%s stops in calm air" % Ambient.Kind.keys()[kind])
		expect(Ambient.rate(kind, 1.0, 12.0) > calm, "%s doesn't grow in a gust" % Ambient.Kind.keys()[kind])
