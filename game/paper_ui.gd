class_name PaperUI
extends RefCounted
## The look the menus share: a card of map paper with an ink border and a hard ink shadow, like the web
## build's loading card, and raised keys outlined in ink. The key to press next is marker red with paper
## text, the others are darker paper with ink text, and the least likely choice is a smaller key of
## stone gray. Every button is opaque, because buttons the
## backdrop showed through were hard to read over bright land.

## Pixels across a key, so the keys of a menu line up as one column.
const KEY_WIDTH: int = 220
## Pixels across a minor key, narrower so it ranks below the others.
const MINOR_KEY_WIDTH: int = 140
## Pixels a key sits below its hover height when the mouse is elsewhere, so hovering lifts it.
const KEY_REST_SINK: int = 2


## A card of map paper, sized to what it holds.
static func card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CardStyle.new())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel


## A key with the text of text_key, red if primary, else paper.
static func key(text_key: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = TranslationServer.translate(text_key)
	style_key(button, primary)
	return button


## Makes button a raised key, red if primary, else paper, width pixels across. Hover lifts it, pressing
## sinks it.
static func style_key(button: Button, primary: bool, width: int = KEY_WIDTH) -> void:
	var marker: PackedColorArray = Ramps.MAP[Ramps.MapPart.MARKER]
	var paper: PackedColorArray = Ramps.MAP[Ramps.MapPart.PAPER]
	var ink: PackedColorArray = Ramps.MAP[Ramps.MapPart.INK]
	_style(button, marker[1] if primary else paper[1], marker[0] if primary else paper[0], paper[2] if primary else ink[0], width)


# Makes button a raised key with face and lip colors and text in text_color, width pixels across.
static func _style(button: Button, face: Color, lip: Color, text_color: Color, width: int) -> void:
	button.custom_minimum_size.x = width
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", KeyStyle.new(KEY_REST_SINK, face, lip))
	button.add_theme_stylebox_override("hover", KeyStyle.new(0, face, lip))
	button.add_theme_stylebox_override("pressed", KeyStyle.new(KeyStyle.LIP - 1, lip, lip))
	button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
	button.add_theme_stylebox_override("focus", focus_ring())
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color, text_color)


## Makes button a small key of light stone gray, width pixels across, for the least likely choice on a
## card. The gray is the varde stones' and stands apart from the paper without competing with the red.
static func style_minor_key(button: Button, width: int = MINOR_KEY_WIDTH) -> void:
	var rock: PackedColorArray = Ramps.RAMPS[Ramps.Terrain.ROCK]
	_style(button, rock[4], rock[3], Ramps.MAP[Ramps.MapPart.INK][0], width)


## Makes field a line of ink to write on, so it reads as a field and not as another key.
static func style_field(field: LineEdit) -> void:
	var ink: PackedColorArray = Ramps.MAP[Ramps.MapPart.INK]
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = ink[1]
	line.border_width_bottom = 2
	line.content_margin_top = 4
	line.content_margin_bottom = 4
	var focused: StyleBoxFlat = line.duplicate()
	focused.border_color = ink[0]
	field.add_theme_stylebox_override("normal", line)
	field.add_theme_stylebox_override("focus", focused)
	field.add_theme_color_override("font_color", ink[0])
	field.add_theme_color_override("font_placeholder_color", ink[1])
	field.add_theme_color_override("caret_color", ink[0])
	field.add_theme_color_override("selection_color", Ramps.MAP[Ramps.MapPart.PAPER][0])


## Makes slider an ink-bordered groove that fills with marker red up to an ink-outlined handle, like
## the web build's loading bar.
static func style_slider(slider: HSlider) -> void:
	var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
	var groove := StyleBoxFlat.new()
	groove.bg_color = Ramps.MAP[Ramps.MapPart.PAPER][1]
	groove.border_color = ink
	groove.set_border_width_all(2)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	var filled: StyleBoxFlat = groove.duplicate()
	filled.bg_color = Ramps.MAP[Ramps.MapPart.MARKER][1]
	slider.add_theme_stylebox_override("slider", groove)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	slider.add_theme_stylebox_override("focus", focus_ring())
	slider.add_theme_icon_override("grabber", _handle(Ramps.MAP[Ramps.MapPart.PAPER][2]))
	slider.add_theme_icon_override("grabber_highlight", _handle(Ramps.MAP[Ramps.MapPart.PAPER][1]))


## Makes check a line of ink text after an ink-bordered paper box, which shows a marker red square
## while it is ticked. It is as wide as a key, so it lines up with the keys on the card.
static func style_check(check: CheckBox) -> void:
	var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
	var paper: Color = Ramps.MAP[Ramps.MapPart.PAPER][2]
	check.custom_minimum_size.x = KEY_WIDTH
	check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		check.add_theme_stylebox_override(state, empty)
	check.add_theme_stylebox_override("focus", focus_ring())
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		check.add_theme_color_override(color, ink)
	check.add_theme_constant_override("h_separation", 8)
	check.add_theme_icon_override("unchecked", _box(paper, paper))
	check.add_theme_icon_override("checked", _box(paper, Ramps.MAP[Ramps.MapPart.MARKER][1]))


# A 16-pixel check box: a 2-pixel ink border around face, with a square of mark inside.
static func _box(face: Color, mark: Color) -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Ramps.MAP[Ramps.MapPart.INK][0])
	image.fill_rect(Rect2i(2, 2, 12, 12), face)
	image.fill_rect(Rect2i(4, 4, 8, 8), mark)
	return ImageTexture.create_from_image(image)


## A ring of ink just outside a control, shown only after keyboard navigation.
static func focus_ring() -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Ramps.MAP[Ramps.MapPart.INK][0]
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(5)
	focus.set_expand_margin_all(3)
	return focus


# A slider handle: a square of face color in a 2-pixel ink border.
static func _handle(face: Color) -> ImageTexture:
	var image := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	image.fill(Ramps.MAP[Ramps.MapPart.INK][0])
	image.fill_rect(Rect2i(2, 2, 8, 12), face)
	return ImageTexture.create_from_image(image)


## A card of map paper with an ink border and a hard ink shadow down and to the right.
class CardStyle:
	extends StyleBox

	## Pixels of ink border.
	const BORDER: int = 2
	## Pixels the shadow falls right and down. Raising it lifts the card further off what lies under it.
	const SHADOW: int = 6
	## Pixels between the border and what the card holds.
	const PADDING := Vector2(24, 20)

	func _init() -> void:
		content_margin_left = BORDER + PADDING.x
		content_margin_right = BORDER + PADDING.x
		content_margin_top = BORDER + PADDING.y
		content_margin_bottom = BORDER + PADDING.y

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var ink: Color = Ramps.MAP[Ramps.MapPart.INK][0]
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(rect.position + Vector2.ONE * SHADOW, rect.size), ink)
		RenderingServer.canvas_item_add_rect(to_canvas_item, rect, ink)
		RenderingServer.canvas_item_add_rect(to_canvas_item, rect.grow(-BORDER), Ramps.MAP[Ramps.MapPart.PAPER][2])


## A key drawn as an ink outline around a face standing on a darker lip. sink moves the whole key down
## and shortens the lip by as much, so the key keeps its height and seems to go down.
class KeyStyle:
	extends StyleBox

	## Pixels of lip under the face at hover height. Raising it makes the key stand taller.
	const LIP: int = 6
	## Pixels of ink outline, so the key stays clear over any ground.
	const OUTLINE: int = 2
	## Pixels between the face's edge and the text.
	const PADDING := Vector2(16, 6)

	var _sink: int
	var _outline := StyleBoxFlat.new()
	var _lip := StyleBoxFlat.new()
	var _face := StyleBoxFlat.new()

	## sink is pixels below hover height, from 0 to LIP - 1. face and lip are the key's top and side.
	func _init(sink: int, face: Color, lip: Color) -> void:
		_sink = sink
		_outline.bg_color = Ramps.MAP[Ramps.MapPart.INK][0]
		_outline.set_corner_radius_all(2 + OUTLINE)
		_lip.bg_color = lip
		_face.bg_color = face
		for box: StyleBoxFlat in [_lip, _face]:
			box.set_corner_radius_all(2)
		content_margin_left = OUTLINE + PADDING.x
		content_margin_right = OUTLINE + PADDING.x
		content_margin_top = OUTLINE + PADDING.y + sink
		content_margin_bottom = OUTLINE + PADDING.y + LIP - sink

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var key := Rect2(rect.position + Vector2(0, _sink), rect.size - Vector2(0, _sink))
		_outline.draw(to_canvas_item, key)
		var inside: Rect2 = key.grow(-OUTLINE)
		_lip.draw(to_canvas_item, inside)
		inside.size.y -= LIP - _sink
		_face.draw(to_canvas_item, inside)
