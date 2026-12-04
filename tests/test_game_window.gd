extends "res://tests/test_case.gd"

const GameWindowScript := preload("res://game/game_window.gd")
const PATH: String = "user://test_settings.cfg"


func test_fullscreen_is_off_without_a_settings_file() -> void:
	DirAccess.remove_absolute(PATH)
	expect(not GameWindowScript.saved_fullscreen(PATH), "fullscreen is on with no settings file")


func test_fullscreen_choice_survives_a_restart() -> void:
	GameWindowScript.save_fullscreen(PATH, true)
	expect(GameWindowScript.saved_fullscreen(PATH), "fullscreen on was not read back")
	GameWindowScript.save_fullscreen(PATH, false)
	expect(not GameWindowScript.saved_fullscreen(PATH), "fullscreen off was not read back")
	DirAccess.remove_absolute(PATH)
