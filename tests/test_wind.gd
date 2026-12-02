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


func test_the_wind_turns_slowly() -> void:
	var widest: float = 0.0
	for second: int in 1200:
		var turn: float = absf(Wind.direction(second).angle_to(Wind.direction(second + 1)))
		expect(turn < deg_to_rad(1.0), "the wind turns %f° in a second at %d s" % [rad_to_deg(turn), second])
		widest = maxf(widest, absf(Wind.direction(0).angle_to(Wind.direction(second))))
		expect(is_equal_approx(Wind.direction(second).length(), 1.0), "the direction isn't a unit vector at %d s" % second)
	expect(widest > deg_to_rad(30.0), "the wind turns only %f° in 20 minutes" % rad_to_deg(widest))
