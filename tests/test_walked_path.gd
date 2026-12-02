extends "res://tests/test_case.gd"


func test_a_point_every_four_cells() -> void:
	var path := WalkedPath.new()
	path.record(Vector2(10, 10))
	path.record(Vector2(12, 10))
	path.record(Vector2(13.9, 10))
	expect(path.points.size() == 1, "%d points before 4 cells" % path.points.size())
	path.record(Vector2(14.5, 10))
	expect(path.points == PackedVector2Array([Vector2(10, 10), Vector2(14, 10)]), "points are %s" % path.points)


func test_fast_travel_fills_the_gap() -> void:
	var path := WalkedPath.new()
	path.record(Vector2(0, 0))
	path.record(Vector2(0, 13))
	expect(path.points == PackedVector2Array([Vector2(0, 0), Vector2(0, 4), Vector2(0, 8), Vector2(0, 12)]), "points are %s" % path.points)


func test_recent_keeps_the_last_600_cells() -> void:
	var path := WalkedPath.new()
	for step: int in 1000:
		path.record(Vector2(step, 0))
	var recent: PackedVector2Array = path.recent()
	expect(recent.size() == 151, "%d recent points" % recent.size())
	expect(recent[-1] == Vector2(996, 0) and recent[0] == Vector2(396, 0), "recent runs from %s to %s" % [recent[0], recent[-1]])
