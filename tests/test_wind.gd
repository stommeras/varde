extends "res://tests/test_case.gd"


func test_gusts_come_and_go() -> void:
	var calm: bool = false
	var strong: bool = false
	for second: int in 600:
		var gust: float = Wind.gust(second)
		expect(gust >= 0.0 and gust <= 1.0, "the gust is %f at %d s" % [gust, second])
		calm = calm or gust < 0.1
		strong = strong or gust > 0.7
	expect(calm, "the wind never calms in 10 minutes")
	expect(strong, "the wind never gusts in 10 minutes")


func test_the_time_between_gusts_varies() -> void:
	var gaps: Array[float] = []
	var calm_since: float = -1.0
	for second: int in 7200:
		var gust: float = Wind.gust(second)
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
	for second: int in range(0, 600, 7):
		var heading: Vector2 = Wind.direction(second)
		var upwind: Vector2 = Wind.CENTER - heading * 40.0
		var downwind: Vector2 = Wind.CENTER + heading * 40.0
		var later: float = second + 80.0 / Wind.TRAVEL
		# The wind turns a little in those 10 s, which moves the downwind point's lag by a hair.
		expect(absf(Wind.gust_at(second, upwind) - Wind.gust_at(later, downwind)) < 0.05,
				"the gust 80 units upwind at %d s doesn't reach downwind %f s later" % [second, later - second])


func test_the_ring_holds_every_gust_on_the_island() -> void:
	var ticks: float = 2.0 * Wind.MOST_LAG * Wind.RING_RATE + 4.0
	expect(ticks < Wind.RING_SIZE, "the ring holds %d ticks of the %d the island's lag needs" % [Wind.RING_SIZE, ceili(ticks)])
