extends "res://tests/test_case.gd"

const MIDDLE := Vector2(IslandData.SIZE / 2.0, IslandData.SIZE / 2.0)


func test_gusts_come_and_go() -> void:
	var calm: bool = false
	var strong: bool = false
	for second: int in 600:
		Wind.advance(second)
		var gust: float = Wind.gust_at(MIDDLE)
		expect(gust >= 0.0 and gust <= 1.0, "the gust is %f at %d s" % [gust, second])
		calm = calm or gust < 0.1
		strong = strong or gust > 0.7
	expect(calm, "the wind never calms in 10 minutes")
	expect(strong, "the wind never gusts in 10 minutes")


func test_the_time_between_gusts_varies() -> void:
	var gaps: Array[float] = []
	var calm_since: float = -1.0
	for second: int in 7200:
		Wind.advance(second)
		var gust: float = Wind.gust_at(MIDDLE)
		if gust < 0.1 and calm_since < 0.0:
			calm_since = second
		elif gust > 0.5 and calm_since >= 0.0:
			gaps.append(second - calm_since)
			calm_since = -1.0
	gaps.sort()
	expect(gaps.size() >= 10, "only %d gusts in two hours" % gaps.size())
	expect(not gaps.is_empty() and gaps[0] <= 10.0, "the shortest calm between gusts is %s s" % str(gaps.front()))
	expect(not gaps.is_empty() and gaps[-1] >= 120.0, "the longest calm between gusts is %s s" % str(gaps.back()))


func test_the_wind_turns_slowly() -> void:
	var widest: float = 0.0
	for second: int in 1200:
		var turn: float = absf(Wind.direction(second).angle_to(Wind.direction(second + 1)))
		expect(turn < deg_to_rad(1.0), "the wind turns %f° in a second at %d s" % [rad_to_deg(turn), second])
		widest = maxf(widest, absf(Wind.direction(0).angle_to(Wind.direction(second))))
		expect(is_equal_approx(Wind.direction(second).length(), 1.0), "the direction isn't a unit vector at %d s" % second)
	expect(widest > deg_to_rad(30.0), "the wind turns only %f° in 20 minutes" % rad_to_deg(widest))


func test_a_gust_rolls_downwind() -> void:
	# Compares the pattern, without the bar, which the spells move a little in the meantime. The wind
	# turns a little too, which bends the path.
	for second: int in range(0, 600, 37):
		var heading: Vector2 = Wind.direction(second)
		Wind.advance(second)
		var upwind: float = _pattern(MIDDLE - heading * 30.0)
		var steps: int = roundi(60.0 / Wind.TRAVEL / 0.1)
		for step: int in steps:
			Wind.advance(second + (step + 1) * 0.1)
		var downwind: float = _pattern(MIDDLE + heading * 30.0)
		expect(absf(upwind - downwind) < 0.05, "the gust 60 units upwind at %d s doesn't reach downwind: %f then %f" % [second, upwind, downwind])


func test_gusts_keep_moving_far_from_the_middle() -> void:
	# The pattern passes every point at TRAVEL, so a corner sees a gust neither stall nor run back
	# while the wind turns. Measured as the pattern's drift over a second against TRAVEL.
	for second: int in range(0, 3600, 13):
		Wind.advance(second)
		var before: Vector2 = Wind._drift
		Wind.advance(second + 1)
		var moved: float = (Wind._drift - before).length()
		if moved > Wind.TRAVEL * 2.0:
			# The drift wrapped around the pattern's repeat.
			continue
		expect(absf(moved - Wind.TRAVEL) < 0.01, "the pattern moved %f units in a second at %d s" % [moved, second])


func test_the_pattern_tiles() -> void:
	var width: float = Wind.PATTERN_TEXELS * Wind.TEXEL
	expect(width > IslandData.SIZE, "the pattern repeats every %f units, within the island" % width)
	Wind.advance(0.0)
	for i: int in 50:
		var point := Vector2(i * 17.3, i * 41.7)
		expect(is_equal_approx(Wind.gust_at(point), Wind.gust_at(point + Vector2(width, 0.0))),
				"the pattern doesn't repeat at %s" % str(point))


func _pattern(point: Vector2) -> float:
	return Wind._pattern_at((point - Wind._drift) / Wind.TEXEL)
