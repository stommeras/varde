extends Control
## The title screen, and the game's main scene. The backdrop island pans behind the menu. "Ny øy"
## generates an island from the seed in the seed field, or from a random seed when the field is empty,
## with the backdrop dimmed behind the loading bar, and then starts the run. When a run is saved,
## "Fortsett å utforske" stands above "Ny øy" and continues it, and "Ny øy" asks first, since it
## deletes the saved run. "Innstillinger" opens the SettingsMenu in place of the buttons, so the player
## can set the volume before a run. The buttons stand on a PaperUI card under the title.

const GAME: PackedScene = preload("res://game/game.tscn")
## Seconds the backdrop takes to dim when a run starts.
const FADE_SECONDS: float = 1.0
## How much the sea color hides the backdrop while the run's island generates. Raising it dims more.
const LOADING_DIM: float = 0.6
## Pixels of dark outline around the title's letters, so it reads over bright ground.
const TITLE_OUTLINE: int = 8
## Pixels across the seed field, narrower than the keys since a seed is at most a few digits.
const SEED_WIDTH: int = 140

var _backdrop := Backdrop.new()
## The sea color over the backdrop, clear until a run starts.
var _veil := ColorRect.new()
var _menu := CenterContainer.new()
var _new_island := Button.new()
var _seed_field := LineEdit.new()
var _loader := IslandLoader.new()
## The saved run, or null. A new island deletes it.
var _save: RunSave = RunSave.read()
## True while the run starting is the saved one.
var _continuing: bool = false
var _column := VBoxContainer.new()
## Replaces _column on the card while it asks whether a new island may delete the saved run.
var _confirm := VBoxContainer.new()
var _back := Button.new()
var _settings_menu := SettingsMenu.new()
var _settings_key: Button = PaperUI.key("SETTINGS", false)
var _fade: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_veil.color = Ramps.RAMPS[Ramps.Terrain.WATER][0]
	_veil.color.a = 0.0
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)

	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 16)
	_menu.add_child(outer)

	var title := Label.new()
	title.text = tr("GAME_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Pixel Operator is drawn on a 16px grid, so 80 scales its pixels by a whole 5.
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", Ramps.RAMPS[Ramps.Terrain.SNOW][3])
	title.add_theme_color_override("font_outline_color", Ramps.RAMPS[Ramps.Terrain.WATER][0])
	title.add_theme_constant_override("outline_size", TITLE_OUTLINE)
	outer.add_child(title)

	# On a card, so every button reads the same over sea, sand or snow.
	var card: PanelContainer = PaperUI.card()
	outer.add_child(card)
	_column.add_theme_constant_override("separation", 12)
	card.add_child(_column)

	# The red key is what most players want next: the saved run if there is one, else a new island.
	var first: Button = _new_island
	if _save != null:
		first = PaperUI.key("CONTINUE_RUN", true)
		first.pressed.connect(_continue)
		_column.add_child(first)
	_new_island.text = tr("NEW_ISLAND")
	PaperUI.style_key(_new_island, _save == null)
	_new_island.pressed.connect(_start)
	_column.add_child(_new_island)

	# Below the keys, since most runs start on a random seed.
	_seed_field.placeholder_text = tr("SEED_OPTIONAL")
	_seed_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_field.custom_minimum_size.x = SEED_WIDTH
	_seed_field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PaperUI.style_field(_seed_field)
	_seed_field.text_submitted.connect(_start.unbind(1))
	_column.add_child(_seed_field)
	_settings_key.pressed.connect(_show_settings.bind(true))
	_column.add_child(_settings_key)
	# The web build can't close its tab, so it has no way out to show.
	if not OS.has_feature("web"):
		var quit := Button.new()
		quit.text = tr("QUIT_GAME")
		PaperUI.style_minor_key(quit)
		quit.pressed.connect(get_tree().quit)
		_column.add_child(quit)
	_build_confirm(card)
	_settings_menu.back.connect(_show_settings.bind(false))
	card.add_child(_settings_menu)
	# Hidden until the player tabs or uses the arrow keys, like focus-visible on the web.
	first.grab_focus(true)

	add_child(VersionLabel.new())

	# Clear, so the veil does the dimming and can fade.
	_loader.cover_alpha = 0.0
	_loader.loaded.connect(_on_loaded)
	add_child(_loader)


# Builds the question "Ny øy" asks on card when a run is saved, hidden until then.
func _build_confirm(card: PanelContainer) -> void:
	_confirm.add_theme_constant_override("separation", 12)
	_confirm.hide()
	card.add_child(_confirm)
	var warning := Label.new()
	warning.text = tr("NEW_ISLAND_WARNING")
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning.add_theme_color_override("font_color", Ramps.MAP[Ramps.MapPart.INK][0])
	_confirm.add_child(warning)
	var replace := PaperUI.key("NEW_ISLAND_CONFIRM", false)
	replace.pressed.connect(_start_new)
	_confirm.add_child(replace)
	_back.text = tr("BACK")
	PaperUI.style_key(_back, true)
	_back.pressed.connect(_ask_new.bind(false))
	_confirm.add_child(_back)


# Shows the question in place of the menu, or the menu again. Going back is the red key and takes
# the focus, so a stray Enter keeps the saved run.
func _ask_new(asking: bool) -> void:
	_column.visible = not asking
	_confirm.visible = asking
	if asking:
		_back.grab_focus(true)
	else:
		_new_island.grab_focus(true)


# Shows the settings in place of the buttons, or the buttons again with "Innstillinger" focused.
func _show_settings(on: bool) -> void:
	_column.visible = not on
	if on:
		_settings_menu.open()
	else:
		_settings_menu.hide()
		_settings_key.grab_focus(true)


func _unhandled_input(event: InputEvent) -> void:
	if _confirm.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_ask_new(false)


# A click outside the seed field ends editing, and Enter starts the run again.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _seed_field.has_focus():
		_new_island.grab_focus(true)


# "Ny øy", which asks first when it would delete a saved run.
func _start() -> void:
	if _save != null:
		_ask_new(true)
	else:
		_start_new()


func _start_new() -> void:
	RunSave.erase()
	_save = null
	_load(IslandLoader.seed_from(_seed_field.text))


func _continue() -> void:
	_continuing = true
	_load(_save.island_seed)


func _load(island_seed: int) -> void:
	# Hidden at once, so a second press can't start a second island.
	_menu.hide()
	_fade_veil(LOADING_DIM)
	_loader.start(island_seed)


func _fade_veil(alpha: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_veil, "color:a", alpha, FADE_SECONDS)


func _on_loaded(island: IslandData, meshes: Array[ArrayMesh], _msec: int) -> void:
	var game: Game = GAME.instantiate()
	game.island = island
	game.meshes = meshes
	game.save = _save if _continuing else null
	get_tree().change_scene_to_node(game)
