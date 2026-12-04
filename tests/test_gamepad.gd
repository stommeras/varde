extends "res://tests/test_case.gd"


## A stick sends an event for every small movement. One flick past the deadzone must turn the camera
## once, and only coming back and flicking again turns it again.
func test_a_flick_presses_once() -> void:
	var pad := Gamepad.new()
	var turns: int = 0
	for value: float in [-0.3, -0.6, -0.8, -1.0, -0.7, -0.1, 0.0, -0.6, -0.9]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_RIGHT_X
		motion.axis_value = value
		if pad.presses(motion) and motion.is_action_pressed("turn_left"):
			turns += 1
	expect(turns == 2, "two flicks turned the camera %d times" % turns)
	pad.free()


## A trigger pulled and held zooms one step.
func test_a_held_trigger_zooms_once() -> void:
	var pad := Gamepad.new()
	var zooms: int = 0
	for value: float in [0.1, 0.4, 0.7, 1.0, 1.0, 0.9]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_TRIGGER_RIGHT
		motion.axis_value = value
		if pad.presses(motion) and motion.is_action_pressed("zoom_in"):
			zooms += 1
	expect(zooms == 1, "one pull zoomed %d times" % zooms)
	pad.free()
