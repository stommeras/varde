extends Node
## The window around every scene, loaded as the GameWindow autoload. It sizes the game's picture to
## the window, fills the bars around it with the darkest sea, and F11 toggles fullscreen. The desktop
## builds remember fullscreen between runs. The web build always starts windowed, since a browser
## enters fullscreen only on a key press or a click. It also sets the saved volume at launch, so the
## title screen plays at it too.

const SETTINGS: String = "user://settings.cfg"
## Godot's master bus. Every sound plays through it, so the volume setting sets them all.
const MASTER_BUS: int = 0
## The smallest picture the game draws, in game pixels. Every layout fits it, and GameCamera's zoom
## counts cells over its height.
const BASE := Vector2i(960, GameCamera.BASE_HEIGHT)
## The largest picture the game draws. A bigger window scales up by whole numbers instead, so a 4K
## screen shows 1280×720 at 3× and not 1920×1080 at 2×. Raising it lets big screens see more of the
## island in smaller pixels.
const WIDEST := Vector2i(1280, 720)

## A tiny viewport stretched over the whole window and drawn before the game. The game scales by
## whole numbers, and Godot clears the rest of the window to black, a color no project setting
## changes. This viewport clears to the default clear color instead, the sea beyond the island's edge.
var _bars: RID
var _covered := Vector2i.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.set_default_clear_color(Ramps.RAMPS[Ramps.Terrain.WATER][0])
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	AudioServer.set_bus_volume_linear(MASTER_BUS, settings.get_value("sound", "volume", 1.0))
	if not OS.has_feature("web") and saved_fullscreen(SETTINGS):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# Compatibility, the web build's renderer, blits the bars over the game whatever the order. On the
	# web, game/web_shell.html sizes the canvas to the picture instead, and the page's sea shows around it.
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
	if window == _covered:
		return
	_covered = window
	get_tree().root.content_scale_size = picture(window)
	if _bars.is_valid():
		RenderingServer.viewport_attach_to_screen(_bars, Rect2(Vector2.ZERO, window))


## The picture, in game pixels, that fills window at a whole scale. It shows more of the island in a
## window wider or taller than BASE times the scale, up to WIDEST, and the bars take what is left.
static func picture(window: Vector2i) -> Vector2i:
	# The largest scale that still shows all of BASE, and the smallest that keeps the picture
	# within WIDEST. The smaller of the two keeps the most of the window filled.
	var fits: int = mini(window.x / BASE.x, window.y / BASE.y)
	var stays_within: int = maxi(ceili(float(window.x) / WIDEST.x), ceili(float(window.y) / WIDEST.y))
	var scale: int = maxi(1, mini(fits, stays_within))
	return (window / scale).clamp(BASE, WIDEST)


func _shortcut_input(event: InputEvent) -> void:
	if not event.is_action_pressed("fullscreen"):
		return
	get_viewport().set_input_as_handled()
	toggle_fullscreen()


## Switches between fullscreen and a window, and remembers the choice in the desktop builds. F11 and
## the "Fullskjerm" checkbox both call it.
static func toggle_fullscreen() -> void:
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


## Sets the master volume, from 0 to 1, and saves it for the next launch.
static func set_volume(volume: float) -> void:
	AudioServer.set_bus_volume_linear(MASTER_BUS, volume)
	var file := ConfigFile.new()
	file.load(SETTINGS)
	file.set_value("sound", "volume", volume)
	file.save(SETTINGS)
