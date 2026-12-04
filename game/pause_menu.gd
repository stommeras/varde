class_name PauseMenu
extends CanvasLayer
## Pauses the run behind "Fortsett", "Fullskjerm" and "Lagre og avslutt" on a PaperUI card in the
## middle of the screen, with the volume under them and the controls listed on both sides as drawn
## keys, or as drawn gamepad buttons while the player uses a gamepad. Escape, Start, B or "Fortsett"
## resumes the run, "Fullskjerm" toggles fullscreen as F11 does, and "Lagre og avslutt" saves the run
## and goes back to the title screen, where "Fortsett å utforske" picks it up. The web build has no
## "Fullskjerm". The game scene opens the menu.

## Emitted when the player leaves the run, before the title screen loads, so the game can save it.
signal quitting

## The GameWindow autoload's script. Its global name isn't known when the tests load this script.
const GAME_WINDOW: GDScript = preload("res://game/game_window.gd")
## How much of the run shows through the dimmed background. Raising it dims the run more.
const DIM: float = 0.6
## The first LEFT_HAND rows of CONTROLS go left of the buttons and the rest go right, so the keys for
## the left hand sit on the left as on a keyboard.
const LEFT_HAND: int = 2
## Pixels between the buttons and the controls on each side. Raising it spreads the menu wider.
const SIDE_GAP: int = 32
## Pixels between neighbouring keys, as on a keyboard. Raising it spreads the keys apart.
const KEY_GAP: int = 2
## Where the volume is saved between launches.
const SETTINGS: String = "user://settings.cfg"
## The volume slider's step. At 0.1 the arrow keys reach silence or full volume in ten presses.
const VOLUME_STEP: float = 0.1
## Godot's master bus. Every sound plays through it, so the slider sets them all.
const MASTER_BUS: int = 0

## The controls list, one row per thing to do: the translation key of what it does, the actions it
## covers, and its keys. The keys come in groups with "eller" between them, and each group lists its
## keys row by row as they sit on a keyboard, so WASD and the arrows keep their shape. A row with
## "wheel" shows the mouse wheel before its keys. "pad" lists the gamepad buttons the row shows instead
## while the player uses a gamepad, in groups with "eller" between them. A row without "pad", such as
## fullscreen, has no gamepad button and hides while the player uses a gamepad.
const CONTROLS: Array[Dictionary] = [
	{
		"text": "CONTROL_WALK",
		"actions": [&"move_up", &"move_left", &"move_down", &"move_right"],
		"keys": [[[KEY_W], [KEY_A, KEY_S, KEY_D]], [[KEY_UP], [KEY_LEFT, KEY_DOWN, KEY_RIGHT]]],
		"pad": [[PadButton.Glyph.LEFT_STICK], [PadButton.Glyph.DPAD]],
	},
	{
		"text": "CONTROL_TURN",
		"actions": [&"turn_left", &"turn_right"],
		"keys": [[[KEY_Q, KEY_E]]],
		"pad": [[PadButton.Glyph.LB, PadButton.Glyph.RB], [PadButton.Glyph.RIGHT_STICK]],
	},
	{"text": "CONTROL_INTERACT", "actions": [&"survey"], "keys": [[[KEY_F]]], "pad": [[PadButton.Glyph.A]]},
	{"text": "CONTROL_MAP", "actions": [&"map"], "keys": [[[KEY_M]]], "pad": [[PadButton.Glyph.BACK]]},
	{
		"text": "CONTROL_ZOOM",
		"actions": [&"zoom_in", &"zoom_out"],
		"keys": [[[KEY_PLUS, KEY_MINUS]]],
		"wheel": true,
		"pad": [[PadButton.Glyph.LT, PadButton.Glyph.RT]],
	},
	{"text": "CONTROL_PAUSE", "actions": [&"pause"], "keys": [[[KEY_ESCAPE]]], "pad": [[PadButton.Glyph.START]]},
	{"text": "CONTROL_FULLSCREEN", "actions": [&"fullscreen"], "keys": [[[KEY_F11]]]},
]

var _resume := Button.new()
## VersionLabel hides itself without a version, so the seed shows it again once it has text.
var _seed := VersionLabel.new()
var _settings := ConfigFile.new()
var _keys: Array[Control] = []
var _pads: Array[Control] = []


func _ready() -> void:
	# Runs while the tree is paused, so its buttons and Escape still work.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	hide()
	_settings.load(SETTINGS)
	AudioServer.set_bus_volume_linear(MASTER_BUS, _settings.get_value("sound", "volume", 1.0))
	var dim := ColorRect.new()
	dim.color = Ramps.RAMPS[Ramps.Terrain.WATER][0]
	dim.color.a = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	# The two sides expand by the same amount whatever their width, which keeps the buttons centered.
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", SIDE_GAP)
	sides.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sides)
	sides.add_child(_controls(CONTROLS.slice(0, LEFT_HAND), true))
	# On a card, like the title screen's menu.
	var card: PanelContainer = PaperUI.card()
	sides.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	_resume.text = tr("RESUME")
	PaperUI.style_key(_resume, true)
	_resume.pressed.connect(close)
	column.add_child(_resume)
	# A gamepad has no button for F11. The web build hides it, since a browser enters fullscreen only
	# on a key press or a click, and a gamepad press counts as neither.
	if not OS.has_feature("web"):
		var fullscreen := PaperUI.key("CONTROL_FULLSCREEN", false)
		fullscreen.pressed.connect(GAME_WINDOW.toggle_fullscreen)
		column.add_child(fullscreen)
	var quit := PaperUI.key("QUIT_RUN", false)
	quit.pressed.connect(_quit)
	column.add_child(quit)
	var volume := _label("VOLUME")
	volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	volume.add_theme_color_override("font_color", Ramps.MAP[Ramps.MapPart.INK][0])
	column.add_child(volume)
	column.add_child(_volume_slider())
	sides.add_child(_controls(CONTROLS.slice(LEFT_HAND), false))
	add_child(VersionLabel.new())
	# Styled like the version, in the other corner, so a bug report can name the island too.
	_seed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, VersionLabel.MARGIN)
	_seed.grow_horizontal = Control.GROW_DIRECTION_END
	_seed.hide()
	add_child(_seed)


## Shows island_seed in the bottom-left corner, as the number the seed field takes to load the island again.
func show_seed(island_seed: int) -> void:
	_seed.text = tr("PAUSE_SEED") % island_seed
	_seed.show()


func _volume_slider() -> HSlider:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = VOLUME_STEP
	slider.value = AudioServer.get_bus_volume_linear(MASTER_BUS)
	slider.value_changed.connect(_set_volume)
	PaperUI.style_slider(slider)
	return slider


func _set_volume(volume: float) -> void:
	AudioServer.set_bus_volume_linear(MASTER_BUS, volume)
	_settings.set_value("sound", "volume", volume)
	_settings.save(SETTINGS)


func _controls(rows: Array[Dictionary], mirrored: bool) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	var toward_buttons := Control.SIZE_SHRINK_END if mirrored else Control.SIZE_SHRINK_BEGIN
	grid.size_flags_horizontal = Control.SIZE_EXPAND | toward_buttons
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for row: Dictionary in rows:
		var cell := HBoxContainer.new()
		var keys := HBoxContainer.new()
		keys.add_theme_constant_override("separation", 8)
		cell.add_child(keys)
		_keys.append(keys)
		cell.add_child(_pad_row(row.get("pad", [])))
		# The wheel isn't an input action, since game.gd reads it straight from the mouse events.
		if row.get("wheel", false):
			keys.add_child(MouseWheel.new())
			keys.add_child(_label("CONTROL_OR"))
		var groups: Array = row["keys"]
		for i: int in groups.size():
			if i > 0:
				keys.add_child(_label("CONTROL_OR"))
			keys.add_child(_key_group(groups[i]))
		var text := _label(row["text"])
		if not row.has("pad"):
			_keys.append(text)
		if mirrored:
			text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(text)
			grid.add_child(cell)
		else:
			grid.add_child(cell)
			grid.add_child(text)
	return grid


func _pad_row(groups: Array) -> HBoxContainer:
	var pad := HBoxContainer.new()
	pad.add_theme_constant_override("separation", 8)
	pad.hide()
	for i: int in groups.size():
		if i > 0:
			pad.add_child(_label("CONTROL_OR"))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", KEY_GAP)
		for glyph: PadButton.Glyph in groups[i]:
			line.add_child(PadButton.new(glyph))
		pad.add_child(line)
	_pads.append(pad)
	return pad


func _key_group(rows: Array) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", KEY_GAP)
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for keys: Array in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", KEY_GAP)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		for key: Key in keys:
			line.add_child(KeyCap.new(key))
		group.add_child(line)
	return group


func _label(text_key: String) -> Label:
	var label := Label.new()
	label.text = tr(text_key)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_color_override("font_color", Ramps.RAMPS[Ramps.Terrain.SNOW][3])
	return label


func _process(_delta: float) -> void:
	if not visible or _keys[0].visible != Gamepad.active:
		return
	for keys: Control in _keys:
		keys.visible = not Gamepad.active
	for pad: Control in _pads:
		pad.visible = Gamepad.active


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


## Pauses the run and shows the menu.
func open() -> void:
	get_tree().paused = true
	show()
	# Hidden until the player tabs or uses the arrow keys, as on the title screen.
	_resume.grab_focus(true)


## Hides the menu and resumes the run.
func close() -> void:
	hide()
	get_tree().paused = false


func _quit() -> void:
	quitting.emit()
	# Unpaused first, or the title screen would load paused and ignore its buttons.
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.TITLE_SCREEN)
