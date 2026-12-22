class_name PauseMenu
extends CanvasLayer
## Pauses the run behind "Fortsett", "Innstillinger" and "Lagre og avslutt" on a PaperUI card in the
## middle of the screen, with the controls listed on both sides as drawn keys, or as drawn gamepad
## buttons while the player uses a gamepad. Escape, Start, B or "Fortsett" resumes the run.
## "Innstillinger" swaps the buttons for the SettingsMenu, and "Lagre og avslutt" saves the run and
## goes back to the title screen, where "Fortsett å utforske" picks it up. The game scene opens the menu.

## Emitted when the player leaves the run, before the title screen loads, so the game can save it.
signal quitting

## How much of the run shows through the dimmed background. Raising it dims the run more.
const DIM: float = 0.6
## The first LEFT_HAND rows of CONTROLS go left of the buttons and the rest go right, so the keys for
## the left hand sit on the left as on a keyboard.
const LEFT_HAND: int = 4
## Pixels between the buttons and the controls on each side. Raising it spreads the menu wider.
const SIDE_GAP: int = 32
## Pixels between neighbouring keys, as on a keyboard. Raising it spreads the keys apart.
const KEY_GAP: int = 2

## The controls list, one row per thing to do: the translation key of what it does, the actions it
## covers, and its keys. The keys come in groups with "eller" between them, and each group lists its
## keys row by row as they sit on a keyboard, so WASD and the arrows keep their shape. A row with
## "wheel" shows the mouse wheel before its keys. "pad" lists the gamepad buttons the row shows instead
## while the player uses a gamepad, in groups with "eller" between them. A row without "pad", such as
## fullscreen, has no gamepad button and hides while the player uses a gamepad. "pad_actions" lists
## actions only the gamepad buttons do, and a row without "keys" shows only while the player uses a
## gamepad.
const CONTROLS: Array[Dictionary] = [
	{
		"text": "CONTROL_WALK",
		"actions": [&"move_up", &"move_left", &"move_down", &"move_right"],
		"pad_actions": [&"dpad_up", &"dpad_left", &"dpad_down", &"dpad_right"],
		"keys": [[[KEY_W], [KEY_A, KEY_S, KEY_D]], [[KEY_UP], [KEY_LEFT, KEY_DOWN, KEY_RIGHT]]],
		"pad": [[PadButton.Glyph.LEFT_STICK], [PadButton.Glyph.DPAD]],
	},
	{"text": "CONTROL_SPRINT", "actions": [&"sprint"], "keys": [[[KEY_SHIFT]]], "pad": [[PadButton.Glyph.L3]]},
	{"text": "CONTROL_HOP", "actions": [&"hop"], "keys": [[[KEY_SPACE]]], "pad": [[PadButton.Glyph.A]]},
	{
		"text": "CONTROL_TURN",
		"actions": [&"turn_left", &"turn_right"],
		"keys": [[[KEY_Q, KEY_E]]],
		"pad": [[PadButton.Glyph.LB, PadButton.Glyph.RB], [PadButton.Glyph.RIGHT_STICK]],
	},
	{"text": "CONTROL_INTERACT", "actions": [&"survey"], "keys": [[[KEY_F]]], "pad": [[PadButton.Glyph.Y]]},
	{"text": "CONTROL_MAP", "actions": [&"map"], "keys": [[[KEY_M]], [[KEY_TAB]]], "pad": [[PadButton.Glyph.BACK]]},
	{"text": "CONTROL_NOTES", "actions": [], "pad_actions": [&"dpad_up", &"dpad_down"], "pad": [[PadButton.Glyph.DPAD]]},
	{
		"text": "CONTROL_ZOOM",
		"actions": [&"zoom_in", &"zoom_out"],
		"keys": [[[KEY_PLUS, KEY_MINUS]], [[KEY_PAGEUP], [KEY_PAGEDOWN]]],
		"wheel": true,
		"pad": [[PadButton.Glyph.LT, PadButton.Glyph.RT]],
	},
	{"text": "CONTROL_PAUSE", "actions": [&"pause"], "keys": [[[KEY_ESCAPE]]], "pad": [[PadButton.Glyph.START]]},
	{"text": "CONTROL_FULLSCREEN", "actions": [&"fullscreen"], "keys": [[[KEY_F11]]]},
]

var _resume := Button.new()
var _column := VBoxContainer.new()
var _settings_menu := SettingsMenu.new()
var _settings_key: Button = PaperUI.key("SETTINGS", false)
## VersionLabel hides itself without a version, so the seed shows it again once it has text.
var _seed := VersionLabel.new()
var _keys: Array[Control] = []
var _pads: Array[Control] = []


func _ready() -> void:
	# Runs while the tree is paused, so its buttons and Escape still work.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	hide()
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
	_column.add_theme_constant_override("separation", 12)
	card.add_child(_column)
	_resume.text = tr("RESUME")
	PaperUI.style_key(_resume, true)
	_resume.pressed.connect(close)
	_column.add_child(_resume)
	_settings_key.pressed.connect(_show_settings.bind(true))
	_column.add_child(_settings_key)
	var quit := PaperUI.key("QUIT_RUN", false)
	quit.pressed.connect(_quit)
	_column.add_child(quit)
	_settings_menu.back.connect(_show_settings.bind(false))
	card.add_child(_settings_menu)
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


# Shows the settings in place of the buttons, or the buttons again with "Innstillinger" focused.
func _show_settings(on: bool) -> void:
	_column.visible = not on
	if on:
		_settings_menu.open()
	else:
		_settings_menu.hide()
		_settings_key.grab_focus(true)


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
		var groups: Array = row.get("keys", [])
		for i: int in groups.size():
			if i > 0:
				keys.add_child(_label("CONTROL_OR"))
			keys.add_child(_key_group(groups[i]))
		var text := _label(row["text"])
		if not row.has("pad"):
			_keys.append(text)
		elif not row.has("keys"):
			text.hide()
			cell.hide()
			_pads.append_array([text, cell])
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
	_column.show()
	_settings_menu.hide()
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
