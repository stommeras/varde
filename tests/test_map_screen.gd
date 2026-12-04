extends "res://tests/test_case.gd"


func test_notes_are_named_in_the_order_read() -> void:
	var wreck: int = 40
	var titles: PackedStringArray = MapScreen.note_titles(PackedInt32Array([7, wreck, 9]), wreck)
	expect(titles == PackedStringArray(["Lapp 1", "Skipsloggen", "Lapp 2"]), "the notes are named %s" % ", ".join(titles))


func test_the_dpad_steps_through_the_notes_and_stops_at_the_ends() -> void:
	var notes := PackedInt32Array([7, 40, 9])
	expect(MapScreen.step_note(notes, -1, 1) == 7, "down with no note shown doesn't show the first")
	expect(MapScreen.step_note(notes, -1, -1) == 9, "up with no note shown doesn't show the last")
	expect(MapScreen.step_note(notes, 40, 1) == 9, "down doesn't show the next note")
	expect(MapScreen.step_note(notes, 40, -1) == 7, "up doesn't show the note before")
	expect(MapScreen.step_note(notes, 9, 1) == 9, "down past the last note moves on")
	expect(MapScreen.step_note(notes, 7, -1) == 7, "up past the first note moves on")
	expect(MapScreen.step_note(PackedInt32Array(), -1, 1) == -1, "a step with no notes shows one")
