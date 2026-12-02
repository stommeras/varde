class_name EndScreen
extends CanvasLayer
## The end of a run: the player's map next to the real island, the stats recorded at the summit varde,
## a button that saves the player's map as a PNG, and one back to the title screen. The game scene adds
## it once the final reveal has faded out, and pauses the run under it.

## Pixels on a side of each map. Two maps and the stats column fit the 960×540 base resolution.
const MAP_SIDE: float = 340.0
## Seconds the screen takes to fade in over the dark sea the run faded to.
const FADE_IN_SECONDS: float = 1.0
## Pixels between the maps and the stats column.
const GAP: int = 24
## Pixels between the lines and buttons in the stats column.
const LINE_GAP: int = 8
## Width of the stats column in pixels, as wide as the pause menu's buttons. The saved path wraps to it.
const COLUMN_WIDTH: float = 200.0

## Set these before adding the node.
var stats: RunStats
var terrain: IslandTerrain
var _my_map := SubViewport.new()
var _saved: Label
var _title_button := Button.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Drawn over the game's fade, in the same dark sea.
	layer = Game.FADE_LAYER + 1
	var sea := ColorRect.new()
	sea.color = Ramps.RAMPS[Ramps.Terrain.WATER][0]
	sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sea)
	var content := CenterContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.modulate.a = 0.0
	add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	content.add_child(row)
	row.add_child(_map("END_YOUR_MAP", _my_map, MapScreen.map_material(terrain)))
	var island: ShaderMaterial = MapScreen.map_material(terrain)
	island.set_shader_parameter("show_all", true)
	row.add_child(_map("END_ISLAND", SubViewport.new(), island))
	row.add_child(_column())
	create_tween().tween_property(content, "modulate:a", 1.0, FADE_IN_SECONDS)
	_title_button.grab_focus(true)


## The lines the screen shows for stats: the seen share in whole percent, the vardes
## built and found, and the seed.
static func stat_lines(run: RunStats) -> PackedStringArray:
	return PackedStringArray([
		TranslationServer.translate("END_SEEN") % roundi(run.seen_share * 100.0),
		TranslationServer.translate("END_VARDES_BUILT") % run.vardes_built,
		TranslationServer.translate("END_VARDES_FOUND") % run.vardes_found,
		TranslationServer.translate("PAUSE_SEED") % run.island_seed,
	])


func _map(title_key: String, viewport: SubViewport, material: ShaderMaterial) -> VBoxContainer:
	viewport.size = Vector2i(IslandData.SIZE, IslandData.SIZE)
	viewport.disable_3d = true
	# The run is over, so the map never changes and draws once.
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = Vector2(IslandData.SIZE, IslandData.SIZE)
	sheet.material = material
	viewport.add_child(sheet)
	add_child(viewport)
	var column := VBoxContainer.new()
	column.add_child(_label(tr(title_key)))
	var map := TextureRect.new()
	map.texture = viewport.get_texture()
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.custom_minimum_size = Vector2(MAP_SIDE, MAP_SIDE)
	# Linear below one pixel per cell, as on the map screen, so thin lines blend instead of dropping out.
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	column.add_child(map)
	return column


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", LINE_GAP)
	column.custom_minimum_size.x = COLUMN_WIDTH
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for line: String in stat_lines(stats):
		column.add_child(_label(line))
	var save := Button.new()
	save.text = tr("END_SAVE_MAP")
	save.pressed.connect(_save_map)
	column.add_child(save)
	_saved = _label("")
	_saved.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	column.add_child(_saved)
	_title_button.text = tr("END_TO_TITLE")
	_title_button.pressed.connect(_to_title)
	column.add_child(_title_button)
	return column


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Ramps.RAMPS[Ramps.Terrain.SNOW][3])
	return label


# The web build hands the PNG to the browser as a download. The desktop builds write it to the
# pictures folder, or the user data folder where there is none.
func _save_map() -> void:
	var png: PackedByteArray = _my_map.get_texture().get_image().save_png_to_buffer()
	var file_name: String = "varde-%d.png" % stats.island_seed
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(png, file_name, "image/png")
		return
	var folder: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if folder.is_empty():
		folder = OS.get_user_data_dir()
	var path: String = folder.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_saved.text = tr("END_MAP_NOT_SAVED")
		return
	file.store_buffer(png)
	_saved.text = tr("END_MAP_SAVED") % path


func _to_title() -> void:
	# Unpaused first, or the title screen would load paused and ignore its buttons.
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.TITLE_SCREEN)
