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


## Pads print different labels on the same buttons, so the prompts need the family from the name the
## system or the browser gives the pad. Names not known fall back to Xbox, the most common layout.
func test_names_give_the_family() -> void:
	var names: Dictionary[String, Gamepad.Family] = {
		"Xbox Series Controller": Gamepad.Family.XBOX,
		"Steam Deck": Gamepad.Family.XBOX,
		"PS5 Controller": Gamepad.Family.PLAYSTATION,
		"DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)": Gamepad.Family.PLAYSTATION,
		"054c-09cc-Wireless Controller": Gamepad.Family.PLAYSTATION,
		"Nintendo Switch Pro Controller": Gamepad.Family.NINTENDO,
		"Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)": Gamepad.Family.NINTENDO,
		"Some Generic Pad": Gamepad.Family.XBOX,
	}
	for pad_name: String in names:
		expect(Gamepad.family_of(pad_name) == names[pad_name], "%s gives family %d" % [pad_name, Gamepad.family_of(pad_name)])
