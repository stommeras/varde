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
## Cells of sea kept around the main island when the maps crop to it. Raising it shows more of the
## islets and sea around it, and draws the island smaller.
const CROP_MARGIN: int = 24
## Font size of the heading, twice the theme's 16, so the pixel font stays crisp.
const HEADING_SIZE: int = 32

## Set these before adding the node. my_vardes are the cells of the vardes the player built, and
## found_vardes those of the old vardes the player found.
var stats: RunStats
var terrain: IslandTerrain
var island: IslandData
var my_vardes := PackedInt32Array()
var found_vardes := PackedInt32Array()
## The whole way the player walked, in grid cells.
var walked := PackedVector2Array()
var _crop: Rect2i
var _my_map := SubViewport.new()
## The walked path on the player's map, a node of its own so _save_map can hide it.
var _path := Control.new()
var _saved: Label
var _title_button := Button.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = Game.FADE_LAYER + 1
	var sea := ColorRect.new()
	sea.color = Ramps.RAMPS[Ramps.Terrain.WATER][0]
	sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sea)
	var content := CenterContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.modulate.a = 0.0
	add_child(content)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", GAP)
	content.add_child(page)
	var heading := _label(tr("END_HEADING"))
	heading.add_theme_font_size_override("font_size", HEADING_SIZE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	page.add_child(row)
	_crop = island_crop(island)
	row.add_child(_map("END_YOUR_MAP", _my_map, MapScreen.map_material(terrain), _draw_my_marks))
	_path.draw.connect(_draw_path)
	# Under the cairns, which _map added last.
	_my_map.add_child(_path)
	_my_map.move_child(_path, -2)
	var whole: ShaderMaterial = MapScreen.map_material(terrain)
	whole.set_shader_parameter("show_all", true)
	row.add_child(_map("END_ISLAND", SubViewport.new(), whole, _draw_summit))
	row.add_child(_column())
	create_tween().tween_property(content, "modulate:a", 1.0, FADE_IN_SECONDS)
	_title_button.grab_focus(true)


## The lines the screen shows for stats: the seen share in whole percent, the vardes built, the old
## vardes found out of the island's, and the seed.
static func stat_lines(run: RunStats) -> PackedStringArray:
	return PackedStringArray([
		TranslationServer.translate("END_SEEN") % roundi(run.seen_share * 100.0),
		TranslationServer.translate("END_VARDES_BUILT") % run.vardes_built,
		TranslationServer.translate("END_VARDES_FOUND") % [run.vardes_found, run.vardes_total],
		TranslationServer.translate("PAUSE_SEED") % run.island_seed,
	])


## The square of the grid the maps show: the main island's bounds with CROP_MARGIN cells around
## them, grown to a square around their middle and kept on the grid. Most of the grid is open sea,
## so the whole grid drew the island at half the size.
static func island_crop(land: IslandData) -> Rect2i:
	var low := Vector2i(IslandData.SIZE, IslandData.SIZE)
	var high := Vector2i(-1, -1)
	for cell: int in land.main_island.size():
		if land.main_island[cell] != 0:
			var at := Vector2i(cell % IslandData.SIZE, cell / IslandData.SIZE)
			low = low.min(at)
			high = high.max(at)
	var side: int = mini(maxi(high.x - low.x, high.y - low.y) + 1 + CROP_MARGIN * 2, IslandData.SIZE)
	var corner: Vector2i = (low + high + Vector2i.ONE) / 2 - Vector2i(side, side) / 2
	corner = corner.clamp(Vector2i.ZERO, Vector2i(IslandData.SIZE - side, IslandData.SIZE - side))
	return Rect2i(corner, Vector2i(side, side))


# A map of the cropped island, drawn by material with draw_marks on top, in a viewport of one pixel
# per cell under title_key.
func _map(title_key: String, viewport: SubViewport, material: ShaderMaterial, draw_marks: Callable) -> VBoxContainer:
	viewport.size = _crop.size
	viewport.disable_3d = true
	# The run is over, so the map never changes and draws once.
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.position = -Vector2(_crop.position)
	sheet.size = Vector2(IslandData.SIZE, IslandData.SIZE)
	sheet.material = material
	viewport.add_child(sheet)
	var marks := Control.new()
	marks.size = Vector2(_crop.size)
	marks.draw.connect(draw_marks.bind(marks))
	viewport.add_child(marks)
	add_child(viewport)
	var column := VBoxContainer.new()
	column.add_child(_label(tr(title_key)))
	var map := TextureRect.new()
	map.texture = viewport.get_texture()
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.custom_minimum_size = Vector2(MAP_SIDE, MAP_SIDE)
	# Linear, since the map shrinks to MAP_SIDE, so thin lines blend instead of dropping out.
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
	var save := PaperUI.key("END_SAVE_MAP", false)
	save.custom_minimum_size.x = COLUMN_WIDTH
	save.pressed.connect(_save_map)
	column.add_child(save)
	_saved = _label("")
	_saved.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	column.add_child(_saved)
	_title_button.text = tr("END_TO_TITLE")
	PaperUI.style_key(_title_button, true, int(COLUMN_WIDTH))
	_title_button.pressed.connect(_to_title)
	column.add_child(_title_button)
	return column


func _draw_path() -> void:
	var path := PackedVector2Array()
	for point: Vector2 in walked:
		path.append(point - Vector2(_crop.position))
	MapScreen.draw_path(_path, path, _cairn_scale())


# The wreck, the player's vardes and the old vardes they found, as the map screen draws them.
func _draw_my_marks(marks: Control) -> void:
	if island.wreck >= 0:
		MapScreen.draw_wreck(marks, _on_map(island.wreck), _cairn_scale())
	for cell: int in my_vardes:
		MapScreen.draw_varde(marks, _on_map(cell), _cairn_scale(), Ramps.MAP[Ramps.MapPart.INK][0])
	for cell: int in found_vardes:
		MapScreen.draw_old_varde(marks, _on_map(cell), _cairn_scale())


# The summit varde, where the run ended, as a red cairn.
func _draw_summit(marks: Control) -> void:
	MapScreen.draw_varde(marks, _on_map(island.peaks[Survey.SUMMIT].cell), _cairn_scale(), Ramps.MAP[Ramps.MapPart.MARKER][1])


func _on_map(cell: int) -> Vector2:
	return IslandData.center(cell) - Vector2(_crop.position)


# The viewport shrinks to MAP_SIDE on screen, so the cairns grow by as much to keep the map screen's size.
func _cairn_scale() -> float:
	return _crop.size.x / MAP_SIDE


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Ramps.RAMPS[Ramps.Terrain.SNOW][3])
	return label


# The player's map without the walked path, which only the screen shows. It draws the frame without
# presenting it, so the path doesn't blink off the screen.
func _map_image() -> Image:
	_path.hide()
	_my_map.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	var image: Image = _my_map.get_texture().get_image()
	_path.show()
	_my_map.render_target_update_mode = SubViewport.UPDATE_ONCE
	return image


func _save_map() -> void:
	var png: PackedByteArray = _map_image().save_png_to_buffer()
	var file_name: String = "varde-%d.png" % stats.island_seed
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(png, file_name, "image/png")
		return
	var folder: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if folder.is_empty():
		folder = OS.get_user_data_dir()
	var file := FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
	# A full disk opens the file but fails the write.
	if file == null or not file.store_buffer(png):
		_saved.text = tr("END_MAP_NOT_SAVED")
		return
	_saved.text = "%s\n%s" % [tr("END_MAP_SAVED") % file_name, folder]


func _to_title() -> void:
	# Unpaused first, or the title screen would load paused and ignore its buttons.
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.TITLE_SCREEN)
