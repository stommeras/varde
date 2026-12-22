class_name StaminaBar
extends CanvasLayer
## A small bar under the figure's feet that shows the stamina left, in the prompts' snow white
## inside an ink outline. It shows only while the bar isn't full, and fades out LINGER_SECONDS after
## it fills.

## Pixels across and down the white fill, inside a one-pixel outline. Raising it makes the bar
## easier to read and covers more of the ground under the figure.
const FILL := Vector2i(12, 2)
## Pixels between the feet and the top of the outline. Raising it moves the bar further down.
const BELOW: int = 4
## Seconds the bar takes to fade in or out. Raising it softens the bar's arrival and exit.
const FADE_SECONDS: float = 0.2
## Seconds a full bar stays before it fades, so a sprint that tops up again doesn't blink. Raising
## it keeps the full bar on screen longer.
const LINGER_SECONDS: float = 1.0

var _bar := Control.new()
var _level: float = 1.0
var _full_seconds: float = LINGER_SECONDS


func _init() -> void:
	_bar.modulate.a = 0.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)


## Shows level, the share of stamina left, under feet, a point on screen, for one frame of delta
## seconds.
func show_level(level: float, feet: Vector2, delta: float) -> void:
	_full_seconds = _full_seconds + delta if level >= 1.0 else 0.0
	_bar.modulate.a = move_toward(_bar.modulate.a, 1.0 if _full_seconds < LINGER_SECONDS else 0.0, delta / FADE_SECONDS)
	_bar.position = (feet + Vector2(-FILL.x / 2.0 - 1.0, BELOW)).round()
	if level != _level:
		_level = level
		_bar.queue_redraw()


func _draw_bar() -> void:
	var outline := Rect2(Vector2.ZERO, FILL + Vector2i(2, 2))
	_bar.draw_rect(outline, Ramps.MAP[Ramps.MapPart.INK][0])
	_bar.draw_rect(Rect2(1, 1, roundf(FILL.x * _level), FILL.y), Ramps.RAMPS[Ramps.Terrain.SNOW][3])
