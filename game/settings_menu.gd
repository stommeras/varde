class_name SettingsMenu
extends VBoxContainer
## The "Innstillinger" submenu, shared by the title screen and the pause menu. It goes on their PaperUI
## card in place of their buttons. It holds a "Fullskjerm" checkbox, the volume slider and "Tilbake".
## "Tilbake", Escape or B emits back, and the owner shows its buttons again. The checkbox follows the
## window, so F11 pressed while the submenu is open ticks or clears it. The web build has no checkbox,
## since a browser enters fullscreen only on a key press or a click, and a gamepad press counts as
## neither.

## Emitted when the player leaves the submenu.
signal back

## The GameWindow autoload's script. Its global name isn't known when the tests load this script.
const GAME_WINDOW: GDScript = preload("res://game/game_window.gd")
## The volume slider's step. At 0.1 the arrow keys reach silence or full volume in ten presses.
const VOLUME_STEP: float = 0.1

var _fullscreen := CheckBox.new()
var _volume := HSlider.new()


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	hide()
	# A gamepad has no button for F11, so this checkbox is how a couch player reaches fullscreen.
	if not OS.has_feature("web"):
		_fullscreen.text = tr("CONTROL_FULLSCREEN")
		PaperUI.style_check(_fullscreen)
		_fullscreen.toggled.connect(_set_fullscreen)
		add_child(_fullscreen)
	var volume := Label.new()
	volume.text = tr("VOLUME")
	volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	volume.add_theme_color_override("font_color", Ramps.MAP[Ramps.MapPart.INK][0])
	add_child(volume)
	_volume.max_value = 1.0
	_volume.step = VOLUME_STEP
	_volume.value = AudioServer.get_bus_volume_linear(GAME_WINDOW.MASTER_BUS)
	_volume.value_changed.connect(GAME_WINDOW.set_volume)
	PaperUI.style_slider(_volume)
	add_child(_volume)
	var leave := PaperUI.key("BACK", true)
	leave.pressed.connect(back.emit)
	add_child(leave)


## Shows the submenu and focuses its first control. The focus ring stays hidden until the player
## tabs or uses the arrow keys, as on the rest of the menu.
func open() -> void:
	show()
	if OS.has_feature("web"):
		_volume.grab_focus(true)
	else:
		_fullscreen.grab_focus(true)


# Polled, since F11 goes to GameWindow and nothing signals a change of window mode.
func _process(_delta: float) -> void:
	if visible:
		_fullscreen.set_pressed_no_signal(_is_fullscreen())


func _set_fullscreen(on: bool) -> void:
	if on != _is_fullscreen():
		GAME_WINDOW.toggle_fullscreen()


func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


# Runs before the owner's _unhandled_input, since it sits deeper in the tree, so Escape and B leave
# the submenu and not the whole menu.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back.emit()
