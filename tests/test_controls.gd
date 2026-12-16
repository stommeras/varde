extends "res://tests/test_case.gd"


## The pause menu draws its keys from a list of its own, so a rebinding in the project settings would
## leave it showing the wrong keys.
func test_every_key_shown_is_bound_to_its_row() -> void:
	for row: Dictionary in PauseMenu.CONTROLS:
		var actions: Array = row["actions"]
		for key: Key in _shown_keys(row):
			expect(actions.any(func(action: StringName) -> bool: return _bound(action, key)),
					"%s is shown for %s but not bound to it" % [OS.get_keycode_string(key), row["text"]])


## Every action a row names must show at least one key, or the menu hides how to do it.
func test_every_action_shown_has_a_key() -> void:
	for row: Dictionary in PauseMenu.CONTROLS:
		for action: StringName in row["actions"]:
			expect(_shown_keys(row).any(func(key: Key) -> bool: return _bound(action, key)),
					"%s shows no key for %s" % [row["text"], action])


func _shown_keys(row: Dictionary) -> Array[Key]:
	var shown: Array[Key] = []
	for group: Array in row.get("keys", []):
		for keys: Array in group:
			shown.append_array(keys)
	return shown


func _bound(action: StringName, key: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event.physical_keycode == key or event.keycode == key):
			return true
	return false


## The same checks for the gamepad, whose buttons the menu shows while the player uses one.
func test_every_pad_button_shown_is_bound_to_its_row() -> void:
	for row: Dictionary in PauseMenu.CONTROLS:
		var actions: Array = row["actions"] + row.get("pad_actions", [])
		for glyph: PadButton.Glyph in _shown_pad(row):
			expect(actions.any(func(action: StringName) -> bool: return _pad_bound(action, glyph)),
					"%s is shown for %s but not bound to it" % [PadButton.Glyph.keys()[glyph], row["text"]])


func test_every_action_shown_has_a_pad_button() -> void:
	for row: Dictionary in PauseMenu.CONTROLS.filter(func(row: Dictionary) -> bool: return row.has("pad")):
		for action: StringName in row["actions"] + row.get("pad_actions", []):
			expect(_shown_pad(row).any(func(glyph: PadButton.Glyph) -> bool: return _pad_bound(action, glyph)),
					"%s shows no gamepad button for %s" % [row["text"], action])


func _shown_pad(row: Dictionary) -> Array[PadButton.Glyph]:
	var shown: Array[PadButton.Glyph] = []
	for group: Array in row.get("pad", []):
		shown.append_array(group)
	return shown


## The buttons and axes each glyph stands for, written out from the drawings, apart from the menu's list.
const GLYPH_BUTTONS: Dictionary = {
	PadButton.Glyph.L3: [JOY_BUTTON_LEFT_STICK],
	PadButton.Glyph.DPAD: [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT],
	PadButton.Glyph.A: [JOY_BUTTON_A],
	PadButton.Glyph.Y: [JOY_BUTTON_Y],
	PadButton.Glyph.BACK: [JOY_BUTTON_BACK],
	PadButton.Glyph.START: [JOY_BUTTON_START],
	PadButton.Glyph.LB: [JOY_BUTTON_LEFT_SHOULDER],
	PadButton.Glyph.RB: [JOY_BUTTON_RIGHT_SHOULDER],
}
const GLYPH_AXES: Dictionary = {
	PadButton.Glyph.LEFT_STICK: [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y],
	PadButton.Glyph.RIGHT_STICK: [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y],
	PadButton.Glyph.LT: [JOY_AXIS_TRIGGER_LEFT],
	PadButton.Glyph.RT: [JOY_AXIS_TRIGGER_RIGHT],
}


func _pad_bound(action: StringName, glyph: PadButton.Glyph) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and GLYPH_BUTTONS.get(glyph, []).has(event.button_index):
			return true
		if event is InputEventJoypadMotion and GLYPH_AXES.get(glyph, []).has(event.axis):
			return true
	return false
