class_name PadButton
extends Control
## One gamepad button or stick drawn in pixels from the rock ramp, as KeyCap draws a key. The shapes
## follow where a button sits rather than what it is called, since Xbox, PlayStation and Steam Deck
## pads print different names on the same buttons.

## The buttons and sticks a PadButton can draw. A is the bottom face button.
enum Glyph { LEFT_STICK, RIGHT_STICK, DPAD, A, BACK, START, LB, RB, LT, RT }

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
## Pixels from the middle of the face buttons to each button's middle, and each button's radius.
const FACE_SPREAD: float = 6.0
const FACE_RADIUS: float = 4.0

var _glyph: Glyph


func _init(glyph: Glyph) -> void:
	_glyph = glyph
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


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
	match _glyph:
		Glyph.LEFT_STICK, Glyph.RIGHT_STICK:
			draw_circle(middle, 10.0, rock[0])
			draw_circle(middle, 9.0, rock[2])
			draw_circle(middle, 8.0, rock[0])
			draw_circle(middle, 7.0, rock[4])
			_letter("L" if _glyph == Glyph.LEFT_STICK else "R", middle, rock[0])
		Glyph.DPAD:
			draw_rect(Rect2(7, 0, 7, ROUND), rock[0])
			draw_rect(Rect2(0, 7, ROUND, 7), rock[0])
			draw_rect(Rect2(8, 1, 5, ROUND - 2), rock[4])
			draw_rect(Rect2(1, 8, ROUND - 2, 5), rock[4])
			draw_rect(Rect2(9, 9, 3, 3), rock[2])
		Glyph.A:
			# The bottom one of the four face buttons in the coat's red, as the mouse shows its wheel,
			# so it reads whatever the pad prints on it.
			for offset: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
				var at: Vector2 = middle + offset * FACE_SPREAD
				draw_circle(at, FACE_RADIUS, rock[0])
				draw_circle(at, FACE_RADIUS - 1.0, Ramps.FIGURE[Ramps.FigurePart.COAT][1] if offset == Vector2.DOWN else rock[4])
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
			if _glyph == Glyph.START:
				# Three lines, the menu mark printed on Start.
				for line: int in [-2, 0, 2]:
					draw_rect(Rect2(center.x - 4, center.y + line, 8, 1), rock[0])
			else:
				# Two overlapping windows, the view mark printed on Back.
				draw_rect(Rect2(center.x - 4, center.y - 3, 5, 4), rock[0], false)
				draw_rect(Rect2(center.x - 1, center.y - 1, 5, 4), rock[0], false)


# A face in rock[4] inside a dark outline, with its corners rounded by radius pixels. Rounder than a
# KeyCap's cut corners, so a bumper or a trigger doesn't read as a key with a letter on it. A flat
# bottom keeps only the top corners round, the arch of a trigger.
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
