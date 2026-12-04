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


## The four common screens fill with no bars, at 2× on 1080p and 3× on 4K.
func test_common_screens_fill_at_a_whole_scale() -> void:
	var cases: Dictionary[Vector2i, Vector2i] = {
		Vector2i(1280, 720): Vector2i(1280, 720),
		Vector2i(1920, 1080): Vector2i(960, 540),
		Vector2i(2560, 1440): Vector2i(1280, 720),
		Vector2i(3840, 2160): Vector2i(1280, 720),
		Vector2i(2560, 1080): Vector2i(1280, 540),
	}
	for window: Vector2i in cases:
		var shown: Vector2i = GameWindowScript.picture(window)
		expect(shown == cases[window], "%s shows %s, not %s" % [window, shown, cases[window]])


## A window between the common sizes shows at most 1280×720 and leaves the rest to the bars, and one
## smaller than 960×540 still gets the whole base picture.
func test_odd_windows_stay_between_the_base_and_widest_picture() -> void:
	expect(GameWindowScript.picture(Vector2i(1300, 760)) == Vector2i(1280, 720), "1300×760 isn't 1280×720")
	expect(GameWindowScript.picture(Vector2i(800, 450)) == Vector2i(960, 540), "800×450 isn't 960×540")


## The web page sizes its canvas with its own copy of BASE and WIDEST, so it must match GameWindow's.
func test_web_page_sizes_the_canvas_with_the_same_picture_bounds() -> void:
	var page: String = FileAccess.get_file_as_string("res://game/web_shell.html")
	for line: String in [
		"const BASE = [%d, %d];" % [GameWindowScript.BASE.x, GameWindowScript.BASE.y],
		"const WIDEST = [%d, %d];" % [GameWindowScript.WIDEST.x, GameWindowScript.WIDEST.y],
	]:
		expect(page.contains(line), "game/web_shell.html lacks \"%s\"" % line)
