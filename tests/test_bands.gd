extends "res://tests/test_case.gd"


## The bands cover every row once and in order, also when they can't all be the same size.
func test_bands_cover_the_rows_in_order() -> void:
	for rows: int in [IslandData.SIZE + 1, 5]:
		var joined: PackedFloat32Array = Bands.floats(rows, func(from: int, to: int) -> PackedFloat32Array:
			return PackedFloat32Array(range(from, to)))
		expect(joined == PackedFloat32Array(range(rows)), "%d rows came back as %d, or out of order" % [rows, joined.size()])
