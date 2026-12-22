class_name MapScreen
extends CanvasLayer
## The map screen, a square sheet about 90% of the screen's height with the run still going on both
## sides. M opens and closes it, and Escape closes it too. A gamepad pans it with the right stick
## and zooms it with the triggers. The map is ink on paper, drawn by map.gdshader at the picture's
## own resolution, so its lines stay thin at every zoom. The sheet follows the player until the
## player drags it, and the mouse wheel or + and - zoom it, and it keeps its zoom between closing
## and reopening it. North is always up. A red dot shows the player, with a pointer on its edge the
## way the figure faces and a faint wedge the way the camera looks, and a small cairn shows each
## varde the player has built. A hollow cairn shows each old varde the player has found, and only
## those, so a survey doesn't give away a marked way up. God mode shows them all. A small hull with
## a leaning mast shows the wreck the run starts beside. Beside the sheet stands how many old vardes
## the player has found. A list under that names the notes the player has read, and a click on one
## shows it again under the list, with a red ring around its cell on the map. Up and down on the
## D-pad move through the list, so a gamepad reads them too, and the D-pad doesn't walk while it does.

const SHADER: Shader = preload("res://map/map.gdshader")
## The sheet's side as a share of the screen's height. Raising it covers more of the run.
const HEIGHT_SHARE: float = 0.9
## Screen pixels per map pixel the player can zoom between, in the 960×540 base resolution, after
## the zoom that fits the whole island on the sheet.
const ZOOMS: Array[float] = [1.0, 2.0, 4.0]
## The index in _zooms the map first opens at in a run, 1, the first of ZOOMS. Each run makes its
## own map screen, so a new run starts here again.
const OPEN_ZOOM: int = 1
## How far known land takes the color of its ground over the paper, from 0, plain paper, to 1, the
## ground's own color. With plain paper, known land was hard to tell from the unknown paper around
## it, and at 0.45 it reads as a watercolor wash under the ink.
const LAND_TINT: float = 0.45
## Screen pixels of ink around the sheet.
const BORDER: float = 2.0
## Radius of the player's dot in screen pixels.
const MARKER_RADIUS: float = 4.0
## Screen pixels the pointer on the dot's edge reaches past the dot, and half its width where it
## meets the dot. Raising them draws a bigger pointer.
const POINTER_LENGTH: float = 6.0
const POINTER_HALF_WIDTH: float = 3.0
## The wedge that shows where the camera looks: its reach in sheet pixels, half its angle, its
## opacity over the paper, and the points along its arc. A longer or wider wedge reads more easily
## and covers more of the map under it.
const BEAM_LENGTH: float = 22.0
const BEAM_HALF_ANGLE: float = PI / 4.0
const BEAM_ALPHA: float = 0.3
const BEAM_POINTS: int = 8
## Half the width of a varde's cairn in screen pixels. Its height is twice this.
const VARDE_SIZE: float = 4.0
## Half the width of a found old varde's hollow cairn in screen pixels. Smaller than VARDE_SIZE, so
## the player's own vardes stand out among a line of old ones.
const OLD_VARDE_SIZE: float = 3.0
## Half the length of the wreck's hull in screen pixels. Raising it covers more of the landing beach.
const WRECK_SIZE: float = 5.0
## Width in screen pixels of the walked path's dashes. At 1 the line vanishes among the contours at
## the zoom that fits the island, and at 3 it covers the contours it runs along.
const PATH_WIDTH: float = 2.0
## Share of the gap between two points of the walked path that its dash covers. Raising it shortens
## the gaps until the line reads as solid.
const PATH_DASH: float = 0.5
## Opacity of the oldest dash of the walked path on the map screen. Lowering it fades the old end out
## further.
const PATH_FADE: float = 0.15
## Radius in screen pixels of the ring around the cell of the note shown under the list.
const NOTE_RING: float = 8.0
## Screen pixels a second the right stick pans the sheet at full tilt. Raising it crosses the map
## faster and makes it harder to stop on a spot.
const PAN_SPEED: float = 240.0
## Pixels between the sheet and the list of notes, and between the list and the screen's edge.
const LIST_GAP: float = 8.0

## Set these before adding the node.
var player: Player
var camera: GameCamera
var survey: Survey
var reading: Reading
var _sheet := ColorRect.new()
var _frame := ColorRect.new()
var _view := Control.new()
## The map point in the middle of the sheet.
var _center: Vector2
## The zoom that fits the island on the sheet, then ZOOMS.
var _zooms: Array[float] = []
var _zoom: int = OPEN_ZOOM
## True while the sheet keeps the player in its middle. Dragging the sheet stops it until it reopens.
var _follow: bool = true
## Whether the sheet last drew the whole island for god mode.
var _shown_all: bool = false
var _list := PanelContainer.new()
var _found := Label.new()
var _heading_row := HBoxContainer.new()
var _notes := VBoxContainer.new()
var _note_text := Label.new()
var _button := PadButton.new(PadButton.Glyph.DPAD)
## The cell of the note shown under the list, or -1.
var _shown_note: int = -1


func _ready() -> void:
	layer = 4
	hide()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Under the marks, which _view draws itself.
	_sheet.show_behind_parent = true
	_view.add_child(_sheet)
	_frame.color = Ramps.MAP[Ramps.MapPart.INK][0]
	add_child(_frame)
	_view.position = Vector2(BORDER, BORDER)
	_view.clip_contents = true
	_view.draw.connect(_draw_map)
	_view.gui_input.connect(_on_view_input)
	_frame.add_child(_view)
	_build_list()
	_fit_screen()
	# The picture grows when the window does, as GameWindow decides, so the sheet fits it again.
	get_viewport().size_changed.connect(_fit_screen)


func _fit_screen() -> void:
	var screen: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	var side: float = roundf(screen.y * HEIGHT_SHARE)
	_zooms.clear()
	_zooms.append(side / IslandData.SIZE)
	_zooms.append_array(ZOOMS)
	_frame.position = ((screen - Vector2(side, side)) / 2.0).round() - Vector2(BORDER, BORDER)
	_frame.size = Vector2(side, side) + Vector2(BORDER, BORDER) * 2.0
	_view.size = Vector2(side, side)
	_list.position = Vector2(_frame.position.x + _frame.size.x + LIST_GAP, _frame.position.y)
	_list.custom_minimum_size.x = screen.x - _list.position.x - LIST_GAP
	_list.reset_size()
	_set_zoom(_zoom)


func _build_list() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Ramps.MAP[Ramps.MapPart.PAPER][2]
	paper.border_color = Ramps.MAP[Ramps.MapPart.INK][1]
	paper.set_border_width_all(2)
	paper.set_content_margin_all(LIST_GAP)
	_list.add_theme_stylebox_override("panel", paper)
	_list.hide()
	add_child(_list)
	var column := VBoxContainer.new()
	_list.add_child(column)
	# A picture close to 4:3 leaves less room beside the sheet than the count needs on one line.
	_found.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_found)
	# The D-pad, which moves through the notes, stands before the heading, as on a prompt.
	_heading_row.add_theme_constant_override("separation", 6)
	_heading_row.add_child(_button)
	var heading := Label.new()
	heading.text = tr("NOTES")
	_heading_row.add_child(heading)
	column.add_child(_heading_row)
	# Hidden until there are notes, so the panel starts no taller than the count.
	_heading_row.hide()
	column.add_child(_notes)
	_note_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_text.hide()
	column.add_child(_note_text)
	var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
	for label: Label in [_found, heading, _note_text]:
		label.add_theme_color_override("font_color", ink)


## Draws the map of the island terrain shows from here on. It shares the terrain's grid textures
## rather than building its own copies, which would be another 6 MB.
func start(terrain: IslandTerrain) -> void:
	_sheet.material = map_material(terrain)


## The material that draws the map of the island terrain shows, as the player knows it, onto a sheet
## of the whole grid. Its zoom parameter is the sheet's pixels per cell, 1 by default. The end screen
## draws its maps with it too.
static func map_material(terrain: IslandTerrain) -> ShaderMaterial:
	var ground: ShaderMaterial = terrain.ground_material()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	for parameter: String in ["height_map", "material_map", "fresh_water_map", "knowledge_map"]:
		material.set_shader_parameter(parameter, ground.get_shader_parameter(parameter))
	material.set_shader_parameter("forest", Ramps.Terrain.FOREST)
	material.set_shader_parameter("snow", Ramps.Terrain.SNOW)
	var paper: PackedColorArray = Ramps.MAP[Ramps.MapPart.PAPER]
	var ink: PackedColorArray = Ramps.MAP[Ramps.MapPart.INK]
	var water: PackedColorArray = Ramps.MAP[Ramps.MapPart.WATER]
	material.set_shader_parameter("paper_stain", paper[0])
	material.set_shader_parameter("paper", paper[1])
	material.set_shader_parameter("paper_land", paper[2])
	material.set_shader_parameter("ink", ink[0])
	material.set_shader_parameter("ink_faded", ink[1])
	material.set_shader_parameter("water_ink", water[0])
	material.set_shader_parameter("sea_wash", water[1])
	var colors := PackedColorArray()
	for kind: Ramps.Terrain in Ramps.Terrain.values():
		colors.append(Ramps.base(kind))
	material.set_shader_parameter("ground", colors)
	material.set_shader_parameter("land_tint", LAND_TINT)
	return material


## Shows the map around the player.
func open() -> void:
	_follow = true
	_set_zoom(_zoom)
	player.dpad_walks = false
	show()


## Hides the map and the note shown under the list.
func close() -> void:
	hide()
	player.dpad_walks = true
	_show_note(-1)


## The names the list gives the notes read, in the order read: the wreck's log, and the varde notes
## numbered from 1.
static func note_titles(read_notes: PackedInt32Array, wreck: int) -> PackedStringArray:
	var titles := PackedStringArray()
	var count: int = 0
	for cell: int in read_notes:
		if cell == wreck:
			titles.append(TranslationServer.translate("NOTE_TITLE_WRECK"))
		else:
			count += 1
			titles.append(TranslationServer.translate("NOTE_TITLE_VARDE") % count)
	return titles


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Start closes the map as Escape does, so the pause menu never opens over it.
	if event.is_action_pressed("map") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
	# The left stick still walks under the map, but the figure doesn't hop.
	elif event.is_action_pressed("hop"):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dpad_up") or event.is_action_pressed("dpad_down"):
		var to: int = step_note(reading.read_notes, _shown_note, -1 if event.is_action_pressed("dpad_up") else 1)
		if to != _shown_note:
			_show_note(to)
	elif event.is_action_pressed("zoom_in"):
		_set_zoom(_zoom + 1)
	elif event.is_action_pressed("zoom_out"):
		_set_zoom(_zoom - 1)
	# The right stick pans the map, so it doesn't turn the camera too.
	elif event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_button.visible = Gamepad.active
	var stick: Vector2 = Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if stick != Vector2.ZERO:
		_follow = false
		_center += stick * PAN_SPEED * delta / _zooms[_zoom]
	if player.god != _shown_all:
		_shown_all = player.god
		(_sheet.material as ShaderMaterial).set_shader_parameter("show_all", _shown_all)
	if _notes.get_child_count() != reading.read_notes.size():
		_list_notes()
	_found.text = tr("VARDES_FOUND") % reading.found_vardes.size()
	_found.visible = not reading.found_vardes.is_empty()
	_heading_row.visible = not reading.read_notes.is_empty()
	_list.visible = _found.visible or _heading_row.visible
	if _follow:
		_center = player.grid_position
	_pan(Vector2.ZERO)


func _list_notes() -> void:
	var titles: PackedStringArray = note_titles(reading.read_notes, reading.wreck)
	for i: int in range(_notes.get_child_count(), titles.size()):
		var button := Button.new()
		button.text = titles[i]
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Without focus, so the arrow keys keep walking the figure instead of moving through the list.
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_show_note.bind(reading.read_notes[i]))
		button.add_theme_color_override("font_hover_color", Ramps.MAP[Ramps.MapPart.MARKER][1])
		button.add_theme_color_override("font_pressed_color", Ramps.MAP[Ramps.MapPart.MARKER][1])
		_notes.add_child(button)
	_mark_shown()


## The cell of the note by steps from shown in read_notes, stopping at the ends. With shown not in
## the list, a step down gives the first note and a step up the last. With no notes it gives shown.
static func step_note(read_notes: PackedInt32Array, shown: int, by: int) -> int:
	if read_notes.is_empty():
		return shown
	var at: int = read_notes.find(shown)
	return read_notes[(0 if by > 0 else read_notes.size() - 1) if at < 0 else clampi(at + by, 0, read_notes.size() - 1)]


func _show_note(cell: int) -> void:
	_shown_note = -1 if cell == _shown_note else cell
	_note_text.visible = _shown_note >= 0
	if _shown_note >= 0:
		_note_text.text = reading.note_at(_shown_note)
	_mark_shown()
	_view.queue_redraw()


# Keeps the shown note's title red, so a gamepad player sees where in the list they are.
func _mark_shown() -> void:
	for i: int in _notes.get_child_count():
		var shown: bool = reading.read_notes[i] == _shown_note
		_notes.get_child(i).add_theme_color_override("font_color", Ramps.MAP[Ramps.MapPart.MARKER if shown else Ramps.MapPart.INK][1])


func _on_view_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_follow = false
		_pan(-motion.relative / _zooms[_zoom])
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	var step: int = WheelSteps.step(button)
	if step != 0:
		if _follow:
			_set_zoom(_zoom + step)
			return
		# Zooms around the point under the cursor, so it stays under the cursor.
		var before: Vector2 = _to_map(button.position)
		_set_zoom(_zoom + step)
		_pan(before - _to_map(button.position))


func _set_zoom(index: int) -> void:
	_zoom = clampi(index, 0, _zooms.size() - 1)
	_pan(Vector2.ZERO)


# Moves the sheet by a map distance, as far as keeps the map covering the whole sheet.
func _pan(by: Vector2) -> void:
	var half: float = minf(_view.size.x / 2.0 / _zooms[_zoom], IslandData.SIZE / 2.0)
	_center = (_center + by).clamp(Vector2(half, half), Vector2(IslandData.SIZE - half, IslandData.SIZE - half))
	_sheet.position = _to_screen(Vector2.ZERO)
	_sheet.size = Vector2(IslandData.SIZE, IslandData.SIZE) * _zooms[_zoom]
	if _sheet.material != null:
		(_sheet.material as ShaderMaterial).set_shader_parameter("zoom", _zooms[_zoom])
	_view.queue_redraw()


# The map point under a point on the sheet.
func _to_map(local: Vector2) -> Vector2:
	return _center + (local - _view.size / 2.0) / _zooms[_zoom]


# The sheet point over a map point, in whole pixels, so the sheet doesn't shimmer as it pans.
func _to_screen(point: Vector2) -> Vector2:
	return ((point - _center) * _zooms[_zoom] + _view.size / 2.0).round()


func _draw_map() -> void:
	if reading.wreck >= 0:
		draw_wreck(_view, _to_screen(IslandData.center(reading.wreck)), 1.0)
	for cell: int in survey.varde_cells():
		draw_varde(_view, _to_screen(IslandData.center(cell)), 1.0, Ramps.MAP[Ramps.MapPart.INK][0])
	# God mode shows the whole island, so it shows every old varde too.
	for cell: int in reading.vardes if player.god else reading.found_vardes:
		draw_old_varde(_view, _to_screen(IslandData.center(cell)), 1.0)
	var marker: PackedColorArray = Ramps.MAP[Ramps.MapPart.MARKER]
	if _shown_note >= 0:
		_view.draw_arc(_to_screen(IslandData.center(_shown_note)), NOTE_RING, 0.0, TAU, 24, marker[1], 2.0)
	var recent: PackedVector2Array = player.walked_path.recent()
	for i: int in recent.size():
		recent[i] = _to_screen(recent[i])
	draw_path(_view, recent, 1.0, PATH_FADE)
	var at: Vector2 = _to_screen(player.grid_position)
	# The camera's forward on the ground, in map axes with y south. At heading 0 it points north.
	var view := Vector2(-sin(camera.heading), -cos(camera.heading))
	# A faint wedge toward where the camera looks, under the marker, so the arrow is free to show
	# the way the figure faces.
	var beam := PackedVector2Array([at])
	for k: int in BEAM_POINTS + 1:
		beam.append(at + view.rotated(lerpf(-BEAM_HALF_ANGLE, BEAM_HALF_ANGLE, float(k) / BEAM_POINTS)) * BEAM_LENGTH)
	_view.draw_colored_polygon(beam, Color(marker[1], BEAM_ALPHA))
	var ahead: Vector2 = player.facing_direction
	var side: Vector2 = ahead.orthogonal() * POINTER_HALF_WIDTH
	var base: Vector2 = at + ahead * (MARKER_RADIUS - 1.0)
	var tip: Vector2 = at + ahead * (MARKER_RADIUS + POINTER_LENGTH)
	# The dark shapes go first and a pixel larger, so they draw the rim around the red ones.
	_view.draw_circle(at, MARKER_RADIUS + 1.0, marker[0])
	_view.draw_colored_polygon(PackedVector2Array([tip + ahead, base + side * 1.4, base - side * 1.4]), marker[0])
	_view.draw_circle(at, MARKER_RADIUS, marker[1])
	_view.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), marker[1])


## Draws the walked path on canvas as dashes in the marker's red, scale times the width the map
## screen draws them. The oldest dash has opacity fade and the dashes grow opaque toward the newest.
static func draw_path(canvas: CanvasItem, points: PackedVector2Array, scale: float, fade: float = 1.0) -> void:
	var red: Color = Ramps.MAP[Ramps.MapPart.MARKER][1]
	for i: int in points.size() - 1:
		var age: float = float(i) / maxi(points.size() - 2, 1)
		canvas.draw_line(points[i], points[i].lerp(points[i + 1], PATH_DASH), Color(red, lerpf(fade, 1.0, age)), PATH_WIDTH * scale)


## Draws one of the player's vardes on canvas as a cairn in color with its top at top, scale times
## the size the map screen draws it.
static func draw_varde(canvas: CanvasItem, top: Vector2, scale: float, color: Color) -> void:
	var cairn: PackedVector2Array = _cairn(top, VARDE_SIZE * scale)
	# A rim of light paper, so the cairn stands apart from the dense contours of a peak.
	canvas.draw_polyline(cairn + PackedVector2Array([cairn[0]]), Ramps.MAP[Ramps.MapPart.PAPER][2], 3.0 * scale)
	canvas.draw_colored_polygon(cairn, color)


## Draws a found old varde on canvas as a hollow cairn with its top at top, scale times the size the
## map screen draws it.
static func draw_old_varde(canvas: CanvasItem, top: Vector2, scale: float) -> void:
	var cairn: PackedVector2Array = _cairn(top, OLD_VARDE_SIZE * scale)
	cairn.append(cairn[0])
	canvas.draw_polyline(cairn, Ramps.MAP[Ramps.MapPart.PAPER][2], 3.0 * scale)
	canvas.draw_polyline(cairn, Ramps.MAP[Ramps.MapPart.INK][0], scale)


## Draws the shipwreck on canvas as a dark hull with a leaning mast, its deck's middle at deck, scale
## times the size the map screen draws it.
static func draw_wreck(canvas: CanvasItem, deck: Vector2, scale: float) -> void:
	var size: float = WRECK_SIZE * scale
	var hull := PackedVector2Array([deck + Vector2(-size, 0.0), deck + Vector2(size, 0.0), deck + Vector2(size * 0.5, size * 0.8), deck + Vector2(-size * 0.6, size * 0.8)])
	var mast := PackedVector2Array([deck, deck + Vector2(size * 0.6, -size * 1.2)])
	var paper: Color = Ramps.MAP[Ramps.MapPart.PAPER][2]
	var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
	canvas.draw_polyline(hull + PackedVector2Array([hull[0]]), paper, 3.0 * scale)
	canvas.draw_polyline(mast, paper, 4.0 * scale)
	canvas.draw_colored_polygon(hull, ink)
	canvas.draw_polyline(mast, ink, 1.5 * scale)


static func _cairn(top: Vector2, half_width: float) -> PackedVector2Array:
	return PackedVector2Array([top + Vector2(-half_width, half_width), top + Vector2(half_width, half_width), top + Vector2(0.0, -half_width)])
