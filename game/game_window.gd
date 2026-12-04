extends Node
## The window around every scene, loaded as the GameWindow autoload. It fills the bars around the
## game with the darkest sea, and F11 toggles fullscreen. The desktop builds remember fullscreen
## between runs. The web build always starts windowed, since a browser enters fullscreen only on a
## key press or a click.

const SETTINGS: String = "user://settings.cfg"

## A tiny viewport stretched over the whole window and drawn before the game. The game scales by
## whole numbers, and Godot clears the rest of the window to black, a color no project setting
## changes. This viewport clears to the default clear color instead, the sea beyond the island's edge.
var _bars: RID
## The window size the bars last covered.
var _covered := Vector2i.ZERO


func _ready() -> void:
	# F11 works in the pause menu too.
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.set_default_clear_color(Ramps.RAMPS[Ramps.Terrain.WATER][0])
	if not OS.has_feature("web") and saved_fullscreen(SETTINGS):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# Compatibility, the web build's renderer, blits the bars over the game whatever the order, so
	# there the bars stay black.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	_bars = RenderingServer.viewport_create()
	# Godot draws nothing for a 1×1 viewport, so the bars use 4×4.
	RenderingServer.viewport_set_size(_bars, 4, 4)
	RenderingServer.viewport_set_update_mode(_bars, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_set_active(_bars, true)
	# Viewports reach the screen in the order they became active, so the root goes again after the bars.
	var root: RID = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_active(root, false)
	RenderingServer.viewport_set_active(root, true)


func _exit_tree() -> void:
	if _bars.is_valid():
		RenderingServer.free_rid(_bars)


# Checked every frame, since the root viewport keeps its size as the window resizes and so never
# emits size_changed, and NOTIFICATION_WM_SIZE_CHANGED doesn't reach an autoload.
func _process(_delta: float) -> void:
	var window: Vector2i = DisplayServer.window_get_size()
	if _bars.is_valid() and window != _covered:
		_covered = window
		RenderingServer.viewport_attach_to_screen(_bars, Rect2(Vector2.ZERO, window))


func _shortcut_input(event: InputEvent) -> void:
	if not event.is_action_pressed("fullscreen"):
		return
	get_viewport().set_input_as_handled()
	var fullscreen: bool = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not OS.has_feature("web"):
		save_fullscreen(SETTINGS, fullscreen)


## Whether the settings file at path asks for fullscreen. False when there is no file yet.
static func saved_fullscreen(path: String) -> bool:
	var file := ConfigFile.new()
	file.load(path)
	return file.get_value("window", "fullscreen", false)


## Writes the fullscreen choice to the settings file at path, keeping any other settings in it.
static func save_fullscreen(path: String, fullscreen: bool) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("window", "fullscreen", fullscreen)
	file.save(path)
