class_name Gamepad
extends Node
## Runs as the GamepadInput autoload in every scene, also while the tree is paused. It notes whether the
## player last used a gamepad, so the controls and prompts can show its buttons, and turns stick and
## trigger movement into single presses.

## The pads that print different labels on the same buttons. Steam Deck pads print Xbox labels.
enum Family { XBOX, PLAYSTATION, NINTENDO }

## Words in a pad's name that give its family. 054c and 057e are Sony's and Nintendo's USB vendor
## ids, which browsers put in the name.
const PLAYSTATION_NAMES: PackedStringArray = ["playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "054c"]
const NINTENDO_NAMES: PackedStringArray = ["nintendo", "switch", "joy-con", "057e"]

## How far a stick or trigger must move to count as the player picking up the gamepad. Lower values
## let a drifting stick switch the prompts away from the keyboard.
const PICK_UP: float = 0.5

## True when the last button, stick or trigger the player used was on a gamepad. A key or a mouse
## click sets it back to false.
static var active: bool = false
## The family of the pad the player last used, for the labels drawn on its buttons.
static var family: Family = Family.XBOX

var _held: Dictionary[StringName, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var motion := event as InputEventJoypadMotion
	if event is InputEventJoypadButton or (motion != null and absf(motion.axis_value) >= PICK_UP):
		active = true
		family = family_of(Input.get_joy_name(event.device))
	elif event is InputEventKey or event is InputEventMouseButton:
		active = false
	# A stick sends an event for every small movement, and each one past the deadzone reads as a fresh
	# press, so a flick would turn the camera several times. Only the event that presses an action
	# goes on to the game. Input.get_vector() still sees every movement, since Input updates before
	# the event reaches any node.
	if motion != null and not presses(motion):
		get_viewport().set_input_as_handled()


## Whether motion pushes a stick or trigger past the deadzone of an action it didn't hold before.
## It remembers which actions motion holds, so call it once for each event.
func presses(motion: InputEventJoypadMotion) -> bool:
	var pressed: bool = false
	for action: StringName in InputMap.get_actions():
		if not motion.is_action(action):
			continue
		if motion.is_action_pressed(action):
			pressed = pressed or not _held.has(action)
			_held[action] = true
		else:
			_held.erase(action)
	return pressed


## The family of a pad from the name the system or the browser gives it. A name not known gives
## Xbox, the most common layout.
static func family_of(pad_name: String) -> Family:
	var lower: String = pad_name.to_lower()
	for word: String in PLAYSTATION_NAMES:
		if lower.contains(word):
			return Family.PLAYSTATION
	for word: String in NINTENDO_NAMES:
		if lower.contains(word):
			return Family.NINTENDO
	return Family.XBOX
