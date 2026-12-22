class_name Game
extends Node3D
## One run on one island. The title screen generates the island and hands it over. Run on its own, the
## scene generates it on a background thread behind "Kartlegger øya". The island then shows through
## the game camera at GameCamera.ZOOM. Once the island shows, Escape or Start pauses the
## run behind the pause menu, Q and E turn the camera, F surveys a peak the player stands
## on or reads the note on the shipwreck or an old varde beside it, and M opens the map.
## The clock runs from Sun.START_HOUR once the island shows and stops at the second F on the summit.
## G toggles god mode in debug builds. Ending the run on the summit fades to the end screen.
## The run saves to RunSave's one slot when the player quits, closes the window or leaves the tab, after
## each note read and survey, and every SAVE_SECONDS. Ending the run deletes the save.

const TITLE_SCREEN: String = "res://game/title_screen.tscn"
## Seconds after the player first sees a cell at which a thing on it shows. The fog over a cell takes
## the terrain shader's clear_seconds, 1 s, to clear, so at 0.5 it shows as the fog thins.
const SHOW_SECONDS: float = 0.5
## The canvas layer of the fade, above the notes, the map, the pause menu and god mode's panel, so it
## covers everything.
const FADE_LAYER: int = 20
## Seconds the game takes to fade out after the final reveal. Raising it makes the last fade calmer.
const FADE_SECONDS: float = 1.5
## Seconds between saves while the player walks. It bounds what a crash or a closed browser tab can
## lose, since a tab can close without warning. Lowering it writes the save more often, about 30 KB.
const SAVE_SECONDS: float = 30.0

## The island and its terrain chunk meshes. The title screen sets them before it adds the scene.
## Running the scene on its own leaves them empty and generates seed 0.
var island: IslandData
var meshes: Array[ArrayMesh]
## The saved run to continue on the island, or null for a new run. The title screen sets it.
var save: RunSave
## False while debug/shot.gd captures frames, so a capture never overwrites the player's saved run.
var saves: bool = true
var _terrain := IslandTerrain.new()
var _camera := GameCamera.new()
var _menu := PauseMenu.new()
var _player := Player.new()
var _survey := Survey.new()
var _map := MapScreen.new()
var _god := GodMode.new()
var _reading := Reading.new()
var _sun := Sun.new()
var _glow := Glow.new()
var _wind := WindSound.new()
## False while the island generates. Leaving then would join the generator thread on the main thread
## and freeze the window for the rest of the load, about 3 s, so the menu waits for the island.
var _loaded: bool = false
## The wreck and the old vardes that still wait for the fog over them to clear, and their cells.
var _fogged: Array[Node3D] = []
var _fogged_cells := PackedInt32Array()
## RunSave.fingerprint() of the island, which every save holds.
var _island_print: int = 0
## The run's stats, recorded when the player ends the run on the summit, or null before.
var stats: RunStats
var _fade := ColorRect.new()


func _ready() -> void:
	add_child(_terrain)
	add_child(_camera)
	add_child(_sun)
	_glow.sun = _sun
	add_child(_glow)
	_terrain.ambient.sun = _sun
	# The middle of the island while it generates. The player moves the camera once it stands on it.
	_camera.place()
	_player.camera = _camera
	_player.terrain = _terrain
	_player.sun = _sun
	add_child(_player)
	_wind.player = _player
	add_child(_wind)
	_survey.player = _player
	_survey.camera = _camera
	_survey.terrain = _terrain
	add_child(_survey)
	_reading.player = _player
	add_child(_reading)
	_god.player = _player
	_god.camera = _camera
	_god.survey = _survey
	_god.terrain = _terrain
	_god.sun = _sun
	add_child(_god)
	_map.player = _player
	_map.camera = _camera
	_map.survey = _survey
	_map.reading = _reading
	add_child(_map)
	add_child(_menu)
	_survey.summit_reached.connect(_on_summit_reached)
	_survey.ended.connect(_on_ended)
	_survey.peak_surveyed.connect(_save)
	_reading.opened.connect(_save)
	_reading.opened.connect(_player.stamina.stop)
	_menu.quitting.connect(_save)
	var timer := Timer.new()
	timer.wait_time = SAVE_SECONDS
	timer.timeout.connect(_save)
	add_child(timer)
	timer.start()
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = FADE_LAYER
	_fade.color = Ramps.RAMPS[Ramps.Terrain.WATER][0]
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(_fade)
	add_child(fade_layer)
	if island != null:
		_on_loaded(island, meshes, 0)
		return
	# Made only here, since a node that never joins the tree is never freed.
	var loader := IslandLoader.new()
	loader.loaded.connect(_on_loaded)
	add_child(loader)
	loader.start(0)


func _unhandled_input(event: InputEvent) -> void:
	if not _loaded:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_player.stamina.stop()
		_menu.open()
	elif event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		_player.stamina.stop()
		_map.open()
	# A survey turns the camera itself, and holds the player still while it does.
	elif _player.frozen:
		return
	elif event.is_action_pressed("turn_left"):
		_camera.turn(-1)
	elif event.is_action_pressed("turn_right"):
		_camera.turn(1)
	# God mode zooms freely on the wheel, so the steps wait until it is off, and + and - zoom the
	# map while it is open.
	elif not _player.god and not _map.visible:
		_zoom(event)


# Steps the camera's zoom on the mouse wheel or + and -, which zoom the map too while it is open.
func _zoom(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if event.is_action_pressed("zoom_in") or (wheel != null and wheel.pressed and wheel.button_index == MOUSE_BUTTON_WHEEL_UP):
		_camera.step_zoom(-1)
	elif event.is_action_pressed("zoom_out") or (wheel != null and wheel.pressed and wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_camera.step_zoom(1)


func _process(_delta: float) -> void:
	var knowledge: Knowledge = _terrain.knowledge
	for i: int in range(_fogged.size() - 1, -1, -1):
		if knowledge.now >= knowledge.revealed_at(_fogged_cells[i]) + SHOW_SECONDS:
			_fogged[i].show()
			_fogged.remove_at(i)
			_fogged_cells.remove_at(i)
		else:
			# God mode hides the fog, so what stands under it shows too, until god mode ends.
			_fogged[i].visible = _player.god


# Adds thing, standing on cell, hidden until the player has seen cell. Drawn over the fog, it would
# give away land the player hasn't seen.
func _hide_in_fog(thing: Node3D, cell: int) -> void:
	thing.hide()
	_fogged.append(thing)
	_fogged_cells.append(cell)
	add_child(thing)


func _on_loaded(loaded_island: IslandData, loaded_meshes: Array[ArrayMesh], _msec: int) -> void:
	island = loaded_island
	_island_print = RunSave.fingerprint(loaded_island)
	_terrain.show_island(loaded_meshes, loaded_island)
	_player.place(loaded_island, loaded_island.start)
	if loaded_island.wreck >= 0:
		var wreck := Wreck.new()
		# Bow first up the beach, toward the start.
		wreck.place(loaded_island, loaded_island.wreck, loaded_island.start)
		_hide_in_fog(wreck, loaded_island.wreck)
	for i: int in loaded_island.vardes.size():
		var varde := OldVarde.new(loaded_island.varde_kinds[i], loaded_island.island_seed + i)
		varde.place(loaded_island, loaded_island.vardes[i])
		_hide_in_fog(varde, loaded_island.vardes[i])
	_reading.start(loaded_island)
	_menu.show_seed(loaded_island.island_seed)
	_survey.start(loaded_island)
	_god.start(loaded_island)
	_map.start(_terrain)
	_wind.start(loaded_island)
	_loaded = true
	_sun.hour = Sun.START_HOUR
	if save != null and save.fits(loaded_island):
		_restore(save)
	_sun.running = true


# Puts the run back as save left it. The island and the nodes on it are already placed for a new run.
func _restore(from: RunSave) -> void:
	_terrain.knowledge.restore(from.levels)
	_player.resume(from.position, from.facing, from.walked)
	_camera.resume(from.quarters, from.zoom_step)
	_sun.hour = from.hour
	var built: Dictionary[int, Vector3] = {}
	for i: int in from.built_peaks.size():
		built[from.built_peaks[i]] = from.built_at[i]
	_survey.restore(built)
	_reading.found_vardes = from.found_vardes
	_reading.read_notes = from.read_notes


func _notification(what: int) -> void:
	# Leaving the tab is the last sure chance to save in the web build, which can close without a word.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save()


# Writes the run to the save slot. Before the island shows there is nothing to save, and once the run
# has ended there is nothing to continue. A survey under way counts as not started, since it can't
# resume halfway, so the player surveys that peak again.
func _save() -> void:
	if not saves or not _loaded or stats != null:
		return
	var to := RunSave.new()
	to.island_seed = island.island_seed
	to.island_print = _island_print
	to.levels = _terrain.knowledge.levels
	to.hour = _sun.hour
	to.position = _player.grid_position
	to.facing = _player.facing_direction
	for peak: int in _survey.built:
		if _survey.surveying() != peak:
			to.built_peaks.append(peak)
			to.built_at.append(_survey.built[peak])
	to.found_vardes = _reading.found_vardes
	to.read_notes = _reading.read_notes
	to.walked = _player.walked_path.points
	to.quarters = _camera.quarters()
	to.zoom_step = _camera.step
	to.write()


func _on_summit_reached() -> void:
	# The build, the pull-out and the reveal play in the light the run ended in.
	_sun.running = false
	RunSave.erase()
	# One more for the varde the player is about to build on the summit.
	stats = RunStats.record(island, _terrain.knowledge, _survey.varde_cells().size() + 1, _reading.found_vardes.size())


func _on_ended() -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_callback(_show_end)


# Pauses the run under the end screen, so Escape, M and the player stop working behind it.
func _show_end() -> void:
	get_tree().paused = true
	var end := EndScreen.new()
	end.stats = stats
	end.terrain = _terrain
	end.island = island
	end.my_vardes = _survey.varde_cells()
	end.found_vardes = _reading.found_vardes
	end.walked = _player.walked_path.points
	add_child(end)
