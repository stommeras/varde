class_name FoundCard
extends PanelContainer
## A small card of map paper that slides in from the top left corner when the player finds an old varde,
## stays a moment and slides out again. The corner keeps it clear of the figure, the prompts and an open
## note. It is clear of the map sheet too, except in a picture close to 4:3, where the sheet covers its
## right end. It takes no input. It draws the hollow cairn the map marks the varde with.

## Pixels from the screen's corner to the card at rest.
const MARGIN: int = 16
## Seconds the card takes to slide in or out.
const SLIDE_SECONDS: float = 0.25
## Seconds the card stays. Raising it gives more time to read, and a sprint along a line of vardes then
## reaches the next one before the card has left.
const STAY_SECONDS: float = 2.5
## Times the size the map draws the cairn.
const CAIRN_SCALE: float = 2.0
## Pixels between the card's border and what it holds.
const PADDING := Vector2(12, 8)

var _tween: Tween


func _init() -> void:
	var style := PaperUI.CardStyle.new()
	style.set_content_margin_all(PaperUI.CardStyle.BORDER + PADDING.y)
	style.content_margin_left += PADDING.x - PADDING.y
	style.content_margin_right += PADDING.x - PADDING.y
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var cairn := Control.new()
	cairn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cairn.custom_minimum_size.x = MapScreen.OLD_VARDE_SIZE * CAIRN_SCALE * 2.0
	cairn.draw.connect(func() -> void: MapScreen.draw_old_varde(cairn, (cairn.size / 2.0).round(), CAIRN_SCALE))
	row.add_child(cairn)
	var label := Label.new()
	label.text = tr("VARDE_FOUND")
	label.add_theme_color_override("font_color", Ramps.MAP[Ramps.MapPart.INK][0])
	row.add_child(label)
	hide()


## Slides the card in for one more varde. A card still out from the last one slides away first, so two
## finds close together show as two.
func announce() -> void:
	var away: float = -get_combined_minimum_size().x - PaperUI.CardStyle.SHADOW
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if visible:
		_tween.tween_property(self, "position:x", away, SLIDE_SECONDS)
	else:
		position = Vector2(away, MARGIN)
		show()
	_tween.tween_property(self, "position:x", float(MARGIN), SLIDE_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_interval(STAY_SECONDS)
	_tween.tween_property(self, "position:x", away, SLIDE_SECONDS)
	_tween.tween_callback(hide)
