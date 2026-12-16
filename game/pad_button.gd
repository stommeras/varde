class_name PadButton
extends Control
## One gamepad button or stick drawn in pixels from the rock ramp, as KeyCap draws a key. The face
## button and Back and Start show the labels the last pad used prints on them (Gamepad.family), so
## the bottom face button reads A on Xbox and Steam Deck, a cross on PlayStation and B on Nintendo,
## and the top one Y, a triangle and X.

## The buttons and sticks a PadButton can draw. A is the bottom face button and Y the top one.
enum Glyph { LEFT_STICK, RIGHT_STICK, L3, DPAD, A, Y, BACK, START, LB, RB, LT, RT }

## Pixels down every glyph, the same as a KeyCap, so they line up with the keys and labels in a row.
const HEIGHT: int = KeyCap.FACE + KeyCap.DEPTH + 2
## Pixels across a stick, the D-pad and the face buttons.
const ROUND: int = 21
## Pixels across and down a bumper. Wider than tall, so it reads as a shoulder button.
const BUMPER := Vector2i(26, 14)
## Pixels across a trigger, which runs the whole HEIGHT.
const TRIGGER: int = 16
## Pixels across and down Start and Back, the small buttons in the middle of a pad.
const SMALL := Vector2i(18, 11)
## Pixels from the middle of the drawn cross to the end of each arm. Raising it draws a bigger cross.
const CROSS: float = 3.0

var _glyph: Glyph
## The family the glyph was last drawn for.
var _drawn: Gamepad.Family = Gamepad.Family.XBOX


func _init(glyph: Glyph) -> void:
	_glyph = glyph
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _process(_delta: float) -> void:
	if _drawn != Gamepad.family:
		queue_redraw()


func _get_minimum_size() -> Vector2:
	match _glyph:
		Glyph.LB, Glyph.RB:
			return Vector2(BUMPER.x, HEIGHT)
		Glyph.LT, Glyph.RT:
			return Vector2(TRIGGER, HEIGHT)
		Glyph.BACK, Glyph.START:
			return Vector2(SMALL.x, HEIGHT)
	return Vector2(ROUND, HEIGHT)


func _draw() -> void:
	var rock: PackedColorArray = Ramps.RAMPS[Ramps.Terrain.ROCK]
	var middle := Vector2(size.x, HEIGHT) / 2.0
	_drawn = Gamepad.family
	match _glyph:
		Glyph.LEFT_STICK, Glyph.RIGHT_STICK:
			draw_circle(middle, 10.0, rock[0])
			draw_circle(middle, 9.0, rock[2])
			draw_circle(middle, 8.0, rock[0])
			draw_circle(middle, 7.0, rock[4])
			_letter("L" if _glyph == Glyph.LEFT_STICK else "R", middle, rock[0])
		# A flat button without the stick's rim, which left "L3" no room.
		Glyph.L3:
			draw_circle(middle, 10.0, rock[0])
			draw_circle(middle, 9.0, rock[4])
			_letter("L3", middle, rock[0])
		Glyph.DPAD:
			draw_rect(Rect2(7, 0, 7, ROUND), rock[0])
			draw_rect(Rect2(0, 7, ROUND, 7), rock[0])
			draw_rect(Rect2(8, 1, 5, ROUND - 2), rock[4])
			draw_rect(Rect2(1, 8, ROUND - 2, 5), rock[4])
			draw_rect(Rect2(9, 9, 3, 3), rock[2])
		Glyph.A:
			draw_circle(middle, 10.0, rock[0])
			draw_circle(middle, 9.0, rock[4])
			match _drawn:
				Gamepad.Family.PLAYSTATION:
					# The pixel font has no cross glyph.
					var ends := Vector2(CROSS, CROSS)
					draw_line(middle.floor() - ends, middle.floor() + ends + Vector2.ONE, rock[0], 2.0)
					draw_line(middle.floor() + Vector2(CROSS + 1.0, -CROSS), middle.floor() + Vector2(-CROSS, CROSS + 1.0), rock[0], 2.0)
				Gamepad.Family.NINTENDO:
					_letter("B", middle, rock[0])
				_:
					_letter("A", middle, rock[0])
		Glyph.Y:
			draw_circle(middle, 10.0, rock[0])
			draw_circle(middle, 9.0, rock[4])
			match _drawn:
				Gamepad.Family.PLAYSTATION:
					# The pixel font has no triangle glyph either.
					var top: Vector2 = middle.floor() + Vector2(0.5, -CROSS - 1.0)
					var left: Vector2 = middle.floor() + Vector2(-CROSS - 0.5, CROSS)
					var right: Vector2 = middle.floor() + Vector2(CROSS + 1.5, CROSS)
					draw_polyline(PackedVector2Array([top, left, right, top]), rock[0], 1.0)
				Gamepad.Family.NINTENDO:
					_letter("X", middle, rock[0])
				_:
					_letter("Y", middle, rock[0])
		Glyph.LB, Glyph.RB:
			var bumper := Rect2(Vector2(0, (HEIGHT - BUMPER.y) / 2), BUMPER)
			_rounded(bumper, BUMPER.y / 2, false, rock)
			_letter("L" if _glyph == Glyph.LB else "R", bumper.get_center(), rock[0])
		Glyph.LT, Glyph.RT:
			var trigger := Rect2(0, 0, TRIGGER, HEIGHT)
			_rounded(trigger, TRIGGER / 2, true, rock)
			_letter("L" if _glyph == Glyph.LT else "R", trigger.get_center(), rock[0])
		Glyph.BACK, Glyph.START:
			var button := Rect2(Vector2(0, (HEIGHT - SMALL.y) / 2), SMALL)
			_rounded(button, SMALL.y / 2, false, rock)
			var center: Vector2 = button.get_center().floor()
			if _drawn == Gamepad.Family.NINTENDO:
				# Nintendo prints a minus on Back and a plus on Start.
				draw_rect(Rect2(center.x - 3, center.y, 7, 1), rock[0])
				if _glyph == Glyph.START:
					draw_rect(Rect2(center.x, center.y - 3, 1, 7), rock[0])
			elif _glyph == Glyph.START:
				for line: int in [-2, 0, 2]:
					draw_rect(Rect2(center.x - 4, center.y + line, 8, 1), rock[0])
			else:
				draw_rect(Rect2(center.x - 4, center.y - 3, 5, 4), rock[0], false)
				draw_rect(Rect2(center.x - 1, center.y - 1, 5, 4), rock[0], false)


# Rounder than a KeyCap's cut corners, so a bumper or a trigger doesn't read as a key with a letter
# on it.
func _rounded(rect: Rect2, radius: int, flat_bottom: bool, rock: PackedColorArray) -> void:
	for inset: int in [0, 1]:
		var color: Color = rock[0] if inset == 0 else rock[4]
		var box: Rect2 = rect.grow(-inset)
		var round_by: float = radius - inset
		draw_rect(box.grow_individual(-round_by, 0, -round_by, 0), color)
		draw_rect(box.grow_individual(0, -round_by, 0, -round_by), color)
		for corner: Vector2 in [box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
			draw_circle(corner + (box.get_center() - corner).sign() * round_by, round_by, color)
		if flat_bottom:
			draw_rect(box.grow_individual(0, -box.size.y / 2.0, 0, 0), color)


func _letter(text: String, center: Vector2, color: Color) -> void:
	var font: Font = get_theme_default_font()
	var font_size: int = get_theme_default_font_size()
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := Vector2(center.x - text_size.x / 2.0, center.y - text_size.y / 2.0 + font.get_ascent(font_size))
	draw_string(font, baseline.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
