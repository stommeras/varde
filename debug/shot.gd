extends SceneTree
## Saves frames of any game state and quits, so a look at the game needs no script of its own:
##
##   godot --path . -s debug/shot.gd -- seed=4 cell=summit hour=22 out=/tmp/varde/night.png
##
## Every argument is optional. A bad one prints the list below and exits with code 1.
##   seed=<n>       island seed, 0 by default
##   cell=<where>   where the player stands: x,y on the grid, start, summit, wreck, peak<n> or varde<n>
##                  (indexes into the island's peaks and old vardes). The start beach by default.
##   hour=<h>       the hour, 0 to 24, with the clock stopped. Sun.START_HOUR by default.
##   zoom=<cells>   cells per 540 pixels of height. One of GameCamera.STEPS brings its tilt, and any
##                  other value keeps the tilt of the nearest step, as god mode's free zoom does.
##   turn=<n>       quarter turns of the camera, counterclockwise from north, as Q makes them
##   wind=<s>      seconds on the wind's clock, which sets the heading and how stormy the spell is,
##                  with the strongest gust over the player at the first frame. wind=0 is stormy.
##   gust=<s>       seconds until that gust reaches the player, so gust=6 shows it on the way
##   god=1          god mode, as G turns it on: no fog, every zone ring and the info panel
##   glow=<x>       glow strength times x, so glow=0 turns it off and glow=2 doubles it
##   pad=<family>   gamepad prompts for xbox, playstation or nintendo, in place of keys
##   screen=<name>  pause, map, title or end, in front of the island, or new, the title screen's
##                  new-island card
##   stamina=<x>    the share of stamina left, 0 to 1, as the wait starts. Standing still refills it
##                  after Stamina.REFILL_DELAY, so pass a short wait to see the bar at x.
##   move=<how>     walk or sprint to the right of the screen through the wait, as D or Shift and D do,
##                  so the figure shows side on
##   hop=<s>        seconds into a hop, pressed as Space presses it once the wait is over, at which
##                  to take the first frame. Hop.TAKEOFF_SECONDS plus half of Hop.AIR_SECONDS is the top.
##   notes=<n>      the first n notes read, the wreck's first. The map screen shows the last of them.
##   wait=<s>       seconds to let the view settle before the first frame, 2 by default
##   frames=<n>     frames to save, one per rendered frame, 1 by default
##   out=<file>     where to save, /tmp/varde/shot.png by default. More than one frame adds _0, _1...
## When no argument sets the state you need, add one here.
## To compare values, run it once per value and join the frames with ImageMagick (PIL isn't installed):
##   for g in 0 1 2; do godot --path . -s debug/shot.gd -- seed=4 hour=22 glow=$g out=/tmp/varde/glow_$g.png; done
##   magick montage -label '%t' /tmp/varde/glow_{0,1,2}.png -tile 3x1 -geometry +4+4 /tmp/varde/glow.png
## The tool reaches into Game's private nodes on purpose, since the state it sets has no other way in.
## It never writes the player's saved run, and it plays muted. On Hyprland its window hides on the
## special workspace varde-shot.

const USAGE: String = "usage: godot --path . -s debug/shot.gd -- [seed=<n>] [cell=x,y|start|summit|wreck|peak<n>|varde<n>] [hour=<h>] [zoom=<cells>] [turn=<n>] [wind=<s>] [gust=<s>] [god=1] [glow=<x>] [pad=xbox|playstation|nintendo] [screen=pause|map|title|new|end] [stamina=<x>] [move=walk|sprint] [hop=<s>] [notes=<n>] [wait=<s>] [frames=<n>] [out=<file.png>]"
const KEYS: PackedStringArray = ["seed", "cell", "hour", "zoom", "turn", "wind", "gust", "god", "glow", "pad", "screen", "stamina", "move", "hop", "notes", "wait", "frames", "out"]
const SCREENS: PackedStringArray = ["pause", "map", "title", "new", "end"]
const MOVES: PackedStringArray = ["walk", "sprint"]
## The window the frames come from, the project's own size. GameWindow turns it into a 960×540
## picture, the frames' size, whatever screen the window lands on.
const WINDOW := Vector2i(1920, 1080)

## Hyprland's Lua dispatch that moves this window to the special workspace without following it.
## Single quotes, since OS.execute wraps each argument in double quotes when it reads the output.
const HYPR_MOVE: String = "hl.dsp.window.move({ workspace = 'special:varde-shot', follow = false, window = 'pid:%d' })"

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	_args = parse(OS.get_cmdline_user_args())
	if _args.has("error"):
		printerr(_args["error"])
		printerr(USAGE)
		quit(1)
		return
	# A window on a workspace nobody looks at gets no frame callbacks, and with vsync Godot then
	# draws one frame a second, so a 2 s wait took 15 s on Hyprland.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Godot can't render offscreen, and Hyprland ignores a minimize, so on Hyprland the window moves
	# itself to a special workspace, which shows only when toggled. A window rule can't do it, as it
	# can't tell this window from an F5 run.
	if OS.has_environment("HYPRLAND_INSTANCE_SIGNATURE"):
		var output: Array = []
		OS.execute("hyprctl", ["dispatch", HYPR_MOVE % OS.get_process_id()], output)
		if not output.is_empty() and not String(output[0]).begins_with("ok"):
			printerr("the window stays where Hyprland put it: %s" % output[0])
	# Muted and not turned down, so the sound still plays through every bus and the settings menu's
	# slider shows the player's volume. GameWindow's script comes in by path, since an autoload's
	# global name is unknown when the tests load this script.
	AudioServer.set_bus_mute(preload("res://game/game_window.gd").MASTER_BUS, true)
	_run()


## The arguments as a dictionary, or one with only "error" when an argument is unknown or malformed.
static func parse(args: PackedStringArray) -> Dictionary[String, String]:
	var parsed: Dictionary[String, String] = {}
	for arg: String in args:
		var key: String = arg.get_slice("=", 0)
		if not arg.contains("=") or key not in KEYS:
			return {"error": "unknown argument: %s" % arg}
		parsed[key] = arg.substr(key.length() + 1)
	if parsed.has("screen") and parsed["screen"] not in SCREENS:
		return {"error": "unknown screen: %s" % parsed["screen"]}
	if parsed.has("move") and parsed["move"] not in MOVES:
		return {"error": "unknown move: %s" % parsed["move"]}
	if parsed.has("pad") and not Gamepad.Family.has(parsed["pad"].to_upper()):
		return {"error": "unknown pad: %s" % parsed["pad"]}
	return parsed


## The cell that where names on island, or -1 when it names none.
static func cell_of(island: IslandData, where: String) -> int:
	if where == "start":
		return island.start
	if where == "summit":
		return island.peaks[Survey.SUMMIT].cell
	if where == "wreck":
		return island.wreck
	var xy: PackedStringArray = where.split(",")
	if xy.size() == 2 and xy[0].is_valid_int() and xy[1].is_valid_int():
		var x: int = xy[0].to_int()
		var y: int = xy[1].to_int()
		if x < 0 or y < 0 or x >= IslandData.SIZE or y >= IslandData.SIZE:
			return -1
		return IslandData.index(x, y)
	for kind: String in ["peak", "varde"]:
		var number: String = where.trim_prefix(kind)
		if where.begins_with(kind) and number.is_valid_int():
			var cells: Array = island.peaks.map(func(peak: Peak) -> int: return peak.cell) if kind == "peak" else Array(island.vardes)
			return cells[number.to_int()] if number.to_int() >= 0 and number.to_int() < cells.size() else -1
	return -1


func _run() -> void:
	# After the first frame, since GameWindow's _ready runs after _initialize and would go fullscreen
	# when the player's settings ask for it.
	await process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(WINDOW)
	var game: Game = null
	if _args.get("screen") in ["title", "new"]:
		var title: Control = load(Game.TITLE_SCREEN).instantiate()
		root.add_child(title)
		if _args["screen"] == "new":
			title._show_new(true)
	else:
		game = await _load_game()
		if game == null:
			return
		await _set_up(game)
	await create_timer(float(_args.get("wait", "2"))).timeout
	if game != null and _args.has("hop"):
		game._player.hop.press()
		await create_timer(float(_args["hop"])).timeout
	_save_frames()


func _load_game() -> Game:
	var loader := IslandLoader.new()
	root.add_child(loader)
	loader.start(int(_args.get("seed", "0")))
	var loaded: Array = await loader.loaded
	loader.queue_free()
	var game: Game = load("res://game/game.tscn").instantiate()
	game.island = loaded[0]
	game.meshes = loaded[1]
	game.saves = false
	root.add_child(game)
	var cell: int = cell_of(game.island, _args.get("cell", "start"))
	if cell < 0:
		printerr("no such cell on island %d: %s" % [game.island.island_seed, _args["cell"]])
		quit(1)
		return null
	# The hour before the player, since the night shortens how far the player sees on arrival.
	game._sun.running = false
	game._sun.hour = float(_args.get("hour", str(Sun.START_HOUR)))
	game._player.place(game.island, cell)
	return game


func _set_up(game: Game) -> void:
	var camera: GameCamera = game._camera
	var zoom: float = float(_args.get("zoom", str(GameCamera.ZOOM)))
	var nearest: int = 0
	for i: int in GameCamera.STEPS.size():
		if absf(GameCamera.STEPS[i] - zoom) < absf(GameCamera.STEPS[nearest] - zoom):
			nearest = i
	camera.resume(int(_args.get("turn", "0")), nearest)
	camera.zoom = zoom
	if _args.has("wind"):
		game._terrain.ambient.time = float(_args["wind"])
		Wind.advance(game._terrain.ambient.time)
		# The wait runs the clock too, so the gust starts that much further upwind.
		Wind.place_gust(game._player.grid_position, float(_args.get("gust", "0")) + float(_args.get("wait", "2")))
	if _args.has("glow"):
		var glow: Glow = game._glow
		glow.sun = null
		glow.environment.glow_intensity = Glow.intensity(game._sun.hour) * float(_args["glow"])
	if _args.get("god") == "1":
		game._god.toggle()
	if _args.has("pad"):
		Gamepad.active = true
		Gamepad.family = Gamepad.Family[_args["pad"].to_upper()]
	if _args.has("stamina"):
		game._player.stamina.level = clampf(float(_args["stamina"]), 0.0, 1.0)
	if _args.has("move"):
		Input.action_press("move_right")
		if _args["move"] == "sprint":
			Input.action_press("sprint")
			game._player.stamina.start()
	var reading: Reading = game._reading
	for cell: int in game.island.notes.keys().slice(0, int(_args.get("notes", "0"))):
		reading.read_notes.append(cell)
	match _args.get("screen", ""):
		"pause":
			game._menu.open()
		"map":
			game._map.open()
			if not reading.read_notes.is_empty():
				# After a frame, so the list has buttons to mark.
				await process_frame
				game._map._show_note(reading.read_notes[-1])
		"end":
			# As the second F on the summit records the run, without the walk up and the pull-out.
			game.stats = RunStats.record(game.island, game._terrain.knowledge, game._survey.varde_cells().size() + 1, game._reading.found_vardes.size())
			game._show_end()


func _save_frames() -> void:
	var out: String = _args.get("out", "/tmp/varde/shot.png")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var count: int = int(_args.get("frames", "1"))
	for i: int in count:
		var path: String = out if count == 1 else "%s_%d.png" % [out.get_basename(), i]
		root.get_texture().get_image().save_png(path)
		print(path)
		await process_frame
	quit()
