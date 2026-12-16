extends "res://tests/test_case.gd"


func test_a_full_bar_runs_dry_after_seconds_of_sprint() -> void:
	var stamina := Stamina.new()
	stamina.press()
	_run(stamina, Stamina.SECONDS - 0.5, true)
	expect(stamina.sprinting and stamina.level > 0.0, "the bar runs dry before Stamina.SECONDS")
	_run(stamina, 1.0, true)
	expect(stamina.level == 0.0, "the bar isn't empty after Stamina.SECONDS")
	expect(not stamina.sprinting, "an empty bar doesn't end the sprint")


func test_sprint_held_while_standing_drains_nothing() -> void:
	var stamina := Stamina.new()
	stamina.press()
	_run(stamina, 2.0, false)
	expect(stamina.level == 1.0, "standing still with sprint held drains the bar")


func test_refills_after_a_delay() -> void:
	var stamina := Stamina.new()
	stamina.press()
	while stamina.sprinting:
		stamina.update(1.0 / 60.0, true)
	_run(stamina, Stamina.REFILL_DELAY - 0.1, true)
	expect(stamina.level == 0.0, "the bar refills before Stamina.REFILL_DELAY")
	_run(stamina, Stamina.REFILL_SECONDS / 2.0 + 0.1, true)
	expect(stamina.level > 0.4 and stamina.level < 0.6, "the bar isn't half full halfway through its refill")
	_run(stamina, Stamina.REFILL_SECONDS / 2.0 + 0.5, false)
	expect(stamina.level == 1.0, "the bar isn't full after Stamina.REFILL_SECONDS")


## Any stamina sprints again on a fresh press, however little, and none doesn't.
func test_a_fresh_press_sprints_on_what_is_left() -> void:
	var stamina := Stamina.new()
	stamina.press()
	while stamina.sprinting:
		stamina.update(1.0 / 60.0, true)
	stamina.press()
	expect(not stamina.sprinting, "a press on an empty bar sprints")
	_run(stamina, Stamina.REFILL_DELAY + 0.1, false)
	stamina.press()
	expect(stamina.sprinting, "a press on a sliver of stamina doesn't sprint")


func _run(stamina: Stamina, seconds: float, moving: bool) -> void:
	for i: int in roundi(seconds * 60.0):
		stamina.update(1.0 / 60.0, moving)
