extends Control
## The title screen, and the game's main scene. The backdrop island pans behind the menu. "Ny øy"
## swaps the buttons for the new-island card, with a seed field, "Start ny øy" and "Tilbake".
## "Start ny øy" generates an island from the seed, or from a random seed when the field is empty,
## with the backdrop dimmed behind the loading bar, and then starts the run. When a run is saved, "Fortsett å utforske"
## stands above "Ny øy" and continues it, and the new-island card warns that "Start ny øy" deletes it.
## "Innstillinger" opens the SettingsMenu in place of the buttons, so the player can set the volume
## before a run. The buttons stand on a PaperUI card under the title.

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
var _explore: Button = PaperUI.key("EXPLORE", true)
var _seed_field := LineEdit.new()
var _loader := IslandLoader.new()
## The saved run, or null. A new island deletes it.
var _save: RunSave = RunSave.read()
## True while the run starting is the saved one.
var _continuing: bool = false
var _column := VBoxContainer.new()
## Replaces _column on the card while the player picks the seed of a new island.
var _new_card := VBoxContainer.new()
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
	_new_island.pressed.connect(_show_new.bind(true))
	_column.add_child(_new_island)
	_settings_key.pressed.connect(_show_settings.bind(true))
	_column.add_child(_settings_key)
	# The web build can't close its tab, so it has no way out to show.
	if not OS.has_feature("web"):
		var quit := Button.new()
		quit.text = tr("QUIT_GAME")
		PaperUI.style_minor_key(quit)
		quit.pressed.connect(get_tree().quit)
		_column.add_child(quit)
	_build_new_card(card)
	_settings_menu.back.connect(_show_settings.bind(false))
	card.add_child(_settings_menu)
	# Hidden until the player tabs or uses the arrow keys, like focus-visible on the web.
	first.grab_focus(true)

	add_child(VersionLabel.new())

	# Clear, so the veil does the dimming and can fade.
	_loader.cover_alpha = 0.0
	_loader.loaded.connect(_on_loaded)
	add_child(_loader)


# Builds the new-island card on card, hidden until "Ny øy". The seed field sits here and not among
# the title's keys, where a gamepad player had to pass it, and later options for a run can join it.
func _build_new_card(card: PanelContainer) -> void:
	var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
	_new_card.add_theme_constant_override("separation", 12)
	_new_card.hide()
	card.add_child(_new_card)
	# Taking the place of a separate question, so a saved run costs no extra press to replace.
	if _save != null:
		var warning := Label.new()
		warning.text = tr("NEW_ISLAND_WARNING")
		warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		warning.add_theme_color_override("font_color", ink)
		_new_card.add_child(warning)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 12)
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_new_card.add_child(seed_row)
	var seed_label := Label.new()
	seed_label.text = tr("SEED")
	seed_label.add_theme_color_override("font_color", ink)
	seed_row.add_child(seed_label)
	_seed_field.placeholder_text = tr("RANDOM_SEED")
	_seed_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_field.custom_minimum_size.x = SEED_WIDTH
	PaperUI.style_field(_seed_field)
	_seed_field.text_submitted.connect(_start_new.unbind(1))
	seed_row.add_child(_seed_field)
	_explore.pressed.connect(_start_new)
	_new_card.add_child(_explore)
	var back := PaperUI.key("BACK", false)
	back.pressed.connect(_show_new.bind(false))
	_new_card.add_child(back)


# Shows the new-island card in place of the buttons, or the buttons again with "Ny øy" focused.
# "Start ny øy" takes the focus, so A or Enter twice starts a random island.
func _show_new(on: bool) -> void:
	_column.visible = not on
	_new_card.visible = on
	if on:
		_explore.grab_focus(true)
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
	if _new_card.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_new(false)


# A click outside the seed field ends editing, and Enter starts the run again.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _seed_field.has_focus():
		_explore.grab_focus(true)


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
	# Forward+ builds its shaders on threads, so only the web build's renderer freezes on them.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# The first shaders freeze the page, so the loading bar has to be drawn before them.
		await RenderingServer.frame_post_draw
		add_child(ShaderWarmup.new())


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
