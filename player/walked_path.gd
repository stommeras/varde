class_name WalkedPath
extends RefCounted
## The way the player has walked this run, as points SPACING cells apart along it. The map screen
## draws the last RECENT_CELLS of it as a dotted line, and the end screen draws all of it.

## Cells between points. Each point is one dot on the map, so raising it spaces the dots wider
## apart. At 4 they sit 4 pixels apart at 1 screen pixel per cell and blend into a line at the zoom
## that fits the whole island.
const SPACING: float = 4.0
## Cells of the path the map screen shows. A cap on distance keeps the line as long whether the
## player hurried or stood still to read a note. Raising it shows more of the way back.
const RECENT_CELLS: float = 600.0

## The points in the order walked, in grid cells, x east and y south.
var points := PackedVector2Array()


## Adds a point for every SPACING cells between the last point and at, along the straight line
## between them, so a jump such as god mode's fast travel draws as evenly spaced dots too.
func record(at: Vector2) -> void:
	if points.is_empty():
		points.append(at)
		return
	var last: Vector2 = points[-1]
	while last.distance_to(at) >= SPACING:
		last = last.move_toward(at, SPACING)
		points.append(last)


## The last RECENT_CELLS of the path, oldest first. The points stand exactly SPACING apart, so the
## stretch is a fixed count of them.
func recent() -> PackedVector2Array:
	return points.slice(maxi(points.size() - int(RECENT_CELLS / SPACING) - 1, 0))
