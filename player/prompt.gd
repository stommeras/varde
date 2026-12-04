class_name Prompt
extends CanvasLayer
## A prompt at the bottom of the screen, such as "Kartlegg toppen", in snow-white text with a dark
## outline, so it shows over snow and rock. The F key drawn as a KeyCap stands before the text, or the
## bottom face button drawn as a PadButton while the player uses a gamepad. It starts hidden and fades
## in and out.

## Seconds the prompt takes to fade in or out.
const FADE_SECONDS: float = 0.2

var _row := HBoxContainer.new()
var _key := KeyCap.new(KEY_F)
var _button := PadButton.new(PadButton.Glyph.A)


## key is the translation key of the prompt's text.
func _init(key: String) -> void:
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 6)
	_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.position.y -= 24
	_row.modulate.a = 0.0
	_row.add_child(_key)
	_button.hide()
	_row.add_child(_button)
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_color_override("font_color", Ramps.RAMPS[Ramps.Terrain.SNOW][3])
	label.add_theme_color_override("font_outline_color", Ramps.RAMPS[Ramps.Terrain.ROCK][0])
	label.add_theme_constant_override("outline_size", 4)
	_row.add_child(label)
	add_child(_row)


## Fades the prompt toward showing if wanted is true, or toward hidden, by one frame of delta seconds.
func fade(wanted: bool, delta: float) -> void:
	_key.visible = not Gamepad.active
	_button.visible = Gamepad.active
	_row.modulate.a = move_toward(_row.modulate.a, 1.0 if wanted else 0.0, delta / FADE_SECONDS)
