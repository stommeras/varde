class_name Survey
extends Node
## Surveying from a peak. Inside a peak's survey zone it shows "Kartlegg toppen", and the survey
## action walks the figure up beside the top and starts the survey: the camera pulls out and turns once around in quarter turns, the
## figure turns with it to look out over each side, and the fog clears from the survey's circle in a ring that spreads from the peak, then the figure stacks a
## varde on the peak as the camera comes back. Each peak can be surveyed once.
##
## The true summit, peaks[0], ends the run instead. Its ring is gold, its prompt says the run ends, and
## it takes a second press to confirm. Then the figure builds a varde Varde.SUMMIT_SCALE times the
## usual size, and the survey plays from the top while the camera pulls out
## to god mode's furthest zoom, and the fog clears for show as it pulls out, marking nothing
## past what the survey reached. ended fires once the reveal has held.

## Fires on the press that ends the run, before the survey from the summit marks anything, so the
## run's stats show only what the player mapped.
signal summit_reached
## Fires when the final reveal is done and the game can fade to the end screen.
signal ended
## Emitted when a survey of a peak other than the summit ends and its varde stands.
signal peak_surveyed

## Cells from a peak's top within which the player can survey it. Peak holds the value and its
## tuning notes.
const ZONE_RADIUS: float = Peak.ZONE_RADIUS
## Cells from a peak's top within which a ring floats over the edge of its zone, so the player can
## find the top. Raising it shows the ring from further down. It reaches twice the zone's radius.
const MARKER_REACH: float = 10.0
## Seconds the zone ring takes to dither in or out.
const MARKER_FADE_SECONDS: float = 0.5
## How many times the walking view radius a survey reaches. The survey marks every cell in it, so even
## at 1 it adds the valleys and slopes that ridges hide from the top. At 2 one survey marked 47 to 60%
## of the main island on seeds 0 to 4, so the first peak gave most of the map away. At 1 it marks 15
## to 21%, and surveying every peak marks 70 to 92%.
const REACH_SCALE: float = 1.0
## Seconds the figure and the camera take to turn once around, looking out. Raising it slows the
## whole reveal. At 3 s a smooth turn of the figure looked hurried.
const LOOK_SECONDS: float = 5.0
## Seconds the ring of clearing fog takes to reach the edge of the survey. Shorter than LOOK_SECONDS,
## so the fog has cleared from the farthest land before the camera comes back in.
const RING_SECONDS: float = 4.5
## Quarter turns the camera makes while the figure looks around, clockwise, so the player sees the fog clear on every side of the peak. Each side holds still for LOOK_SECONDS / 4
## less the turn. Quarter steps instead of a smooth spin, because the camera snaps to its pixel grid
## only on whole quarters, and between them the dither and the edges shimmer. 4 brings the camera
## back to the heading it started at, and 0 keeps it still.
const LOOK_TURNS: int = 4
## Seconds the stones take to go up, while the camera eases back in.
const BUILD_SECONDS: float = 1.5
## Seconds the stones of the summit's larger varde take to go up, before the camera pulls out. Longer
## than BUILD_SECONDS, so the last varde of the run reads as the biggest. Raising it slows the end.
const SUMMIT_BUILD_SECONDS: float = 3.0
## Seconds the camera takes to pull out at the start.
const ZOOM_SECONDS: float = 2.0
## Cells per 540 pixels of screen height at the furthest pull-out. At 120 it shows three
## times the walking view, and from the summit the survey's radius. At 80 the pull-out was too tame,
## and at 160 the figure and the varde shrank to a few pixels.
const SURVEY_ZOOM: float = 120.0
## Cells between the player and the varde at the least. The varde's base is about 0.6 units wide,
## so at 1 the stones stand clear of the figure.
const VARDE_GAP: float = 1.0
## Cells from a waypoint at which the walk to the top moves on to the next one. Lowering it walks the
## figure closer through each cell's middle.
const ARRIVE: float = 0.1
## Seconds the walk to the top may take before the survey starts where the player stands. It only
## runs out if something stops the figure, since the walk is a few cells at the walking speed.
const WALK_LIMIT: float = 4.0
## Cells the search for a way to the top looks at before it gives up. The zone holds about 29 cells.
const PATH_LIMIT: int = 400
## Distance bands the survey's cells are split into, each revealed at its own time. Raising it gives
## a smoother ring, and each band costs one mark_cells() call.
const RINGS: int = 48

## The index in the island's peaks of the true summit, the highest peak.
const SUMMIT: int = 0
## Cells per 540 pixels of screen height at the end of a run. At 800 nearly the whole island
## fits and the ground details still give the land its texture. At 1100 the whole grid fit, but the
## details covered the land in specks, and at 400, god mode's furthest zoom, the island's edges stayed
## off screen.
const END_ZOOM: float = 800.0
## Seconds the camera takes to pull out from the summit to END_ZOOM over the middle of the grid.
## Raising it slows the whole reveal.
const END_PULL_SECONDS: float = 9.0
## Cells of clear land around the camera's focus, per cell of zoom, as the fog clears for show. The
## clearing grows with the zoom, so its edge stays near the screen's edge all through the pull-out.
## At 0.5 it reaches the top and bottom of the screen. Raising it clears the corners too, and
## lowering it keeps more fog on screen.
const END_CLEAR: float = 0.6
## Seconds the fog takes, once the camera stops, to clear from the rest of the grid. Raising it
## slows the last of the clearing.
const END_CLEAR_SECONDS: float = 2.0
## Seconds the cleared island holds on screen before ended fires. Raising it gives the player longer
## to look at the island before the fade.
const END_HOLD_SECONDS: float = 2.0

## Set these before adding the node.
var player: Player
var camera: GameCamera
var terrain: IslandTerrain
var _island: IslandData
## One byte per peak in the island's peaks, 1 once surveyed.
var surveyed := PackedByteArray()
## Where the player's varde stands on each surveyed peak, by peak index, so a saved run can stand them again.
var built: Dictionary[int, Vector3] = {}
## The index of the peak being surveyed, or -1.
var _peak: int = -1
## Seconds since the survey started.
var _time: float = 0.0
var _varde: Varde
## The WorkerThreadPool task gathering the survey's cells, or -1. From the summit it reaches 240 cells and
## takes about 45 ms natively, which would drop frames.
var _task: int = -1
## The survey's cells in RINGS bands from the peak outward, written by the task.
var _rings: Array[PackedInt32Array] = []
## How far the zone ring shows, from 0 to 1.
var _marker: float = 0.0
## The index of the peak whose zone ring shows, or -1.
var _marker_peak: int = -1
var _zone_ring := ZoneRing.new()
## The camera zoom when the survey started, which the camera pulls out from and comes back to, so a
## survey in god mode keeps the zoom the player chose.
var _base_zoom: float = GameCamera.ZOOM
## Quarter turns the camera has started in this survey.
var _turns: int = 0
## Bands marked so far. Each is marked when the ring reaches it, because marking all of them in one
## frame took 6 to 11 ms for the 60,000 to 126,000 cells of a survey.
var _marked: int = 0
var _prompt := Prompt.new("SURVEY_PEAK")
var _finish_prompt := Prompt.new("FINISH_RUN")
var _confirm_prompt := Prompt.new("CONFIRM_FINISH")
## True after the first press at the summit, until the player leaves its zone. The second press ends
## the run, so a player who expected a normal survey doesn't end it by accident.
var _confirming: bool = false
var _ended: bool = false
## The cells the figure walks through to the top before the look starts, and the index of the next.
var _path := PackedInt32Array()
var _step: int = 0
## Seconds spent walking to the top.
var _walk_time: float = 0.0


func _ready() -> void:
	add_child(_zone_ring)
	add_child(_prompt)
	add_child(_finish_prompt)
	add_child(_confirm_prompt)


## Starts a new island with no peak surveyed.
func start(island: IslandData) -> void:
	_finish_task()
	_island = island
	surveyed.resize(island.peaks.size())
	surveyed.fill(0)
	built.clear()
	_peak = -1
	_confirming = false
	_ended = false
	player.frozen = false
	_marker = 0.0
	_marker_peak = -1
	_zone_ring.fade(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _island == null or _peak >= 0 or not event.is_action_pressed("survey"):
		return
	var peak: int = peak_in_reach(_island, player.grid_position, surveyed)
	if peak < 0:
		return
	get_viewport().set_input_as_handled()
	if peak == SUMMIT and not _confirming:
		_confirming = true
		return
	_peak = peak
	if peak == SUMMIT:
		summit_reached.emit()
	else:
		surveyed[peak] = 1
	_time = 0.0
	_marked = 0
	# The step's zoom, not the camera's, in case a step is still easing toward it.
	_base_zoom = GameCamera.STEPS[camera.step] if not player.god else camera.zoom
	_turns = 0
	player.frozen = true
	var cell: int = _island.peaks[peak].cell
	var island: IslandData = _island
	_task = WorkerThreadPool.add_task(func() -> void: _rings = rings(island, cell))
	# The figure walks up beside the top first, so the survey happens on the summit and the varde
	# stands on the top cell itself.
	_path = path_to_top(island, IslandData.index(int(player.grid_position.x), int(player.grid_position.y)), cell)
	_step = 0
	_walk_time = 0.0
	_place_varde(cell, Varde.SUMMIT_SCALE if peak == SUMMIT else 1.0)


# Stands the player's varde, still unbuilt and scale times the usual size, on the top of the peak at
# cell, or beside the figure's last step if the top is the only cell it can stand on.
func _place_varde(cell: int, scale: float) -> void:
	_varde = Varde.new(cell)
	_varde.scale = Vector3.ONE * scale
	var top: Vector2 = _center(cell)
	var stand: Vector2 = player.grid_position if _path.is_empty() else _center(_path[-1])
	# When the only open cell is the top itself, the stones would go up around the figure's feet, so
	# the varde goes up VARDE_GAP away instead, to the north if the figure stands right on the center.
	var away: Vector2 = top - stand
	if away.length() < VARDE_GAP:
		top = stand + (away.normalized() if away != Vector2.ZERO else Vector2.UP) * VARDE_GAP * scale
	_varde.position = Vector3(top.x, Player.height_at(_island, top), top.y)
	terrain.get_parent().add_child(_varde)
	built[_peak] = _varde.position


## Stands the player's finished vardes at where, by peak index, as a saved run left them, and counts
## those peaks as surveyed.
func restore(where: Dictionary[int, Vector3]) -> void:
	for peak: int in where:
		surveyed[peak] = 1
		built[peak] = where[peak]
		var varde := Varde.new(_island.peaks[peak].cell)
		varde.position = where[peak]
		terrain.get_parent().add_child(varde)
		varde.build(1.0)


func _process(delta: float) -> void:
	if _island == null:
		return
	var near: int = peak_in_reach(_island, player.grid_position, surveyed) if _peak < 0 else -1
	_confirming = _confirming and near == SUMMIT
	_prompt.fade(near >= 0 and near != SUMMIT, delta)
	_finish_prompt.fade(near == SUMMIT and not _confirming, delta)
	_confirm_prompt.fade(_confirming, delta)
	_update_marker(delta)
	if _peak < 0:
		return
	if _walking(delta):
		return
	_time += delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
	# The task takes about 45 ms, so the first frames after it catch up on the bands it held back.
	while _task < 0 and _marked < RINGS and _time >= RING_SECONDS * _marked / RINGS:
		terrain.knowledge.mark_cells(_rings[_marked], Knowledge.Level.SEEN)
		_marked += 1
	if _peak == SUMMIT:
		if _time < SUMMIT_BUILD_SECONDS:
			_build(_time / SUMMIT_BUILD_SECONDS)
		else:
			# A long last frame of the build can leave its top stones unlaid, so the reveal lays them all.
			_varde.build(1.0)
			_end_reveal(_time - SUMMIT_BUILD_SECONDS)
		return
	if _time < LOOK_SECONDS:
		camera.zoom = lerpf(_base_zoom, SURVEY_ZOOM, smoothstep(0.0, ZOOM_SECONDS, _time))
		# Away from the camera, over the side it shows, turning as the camera turns. A smooth turn of
		# the figure clockwise with the camera only swung it within a quarter of facing the camera.
		player.face(Player.walk_direction(Vector2.UP, camera.heading))
		# Each turn starts so that it ends on its quarter of the look, and the last one as the look ends.
		while _turns < LOOK_TURNS and _time >= LOOK_SECONDS * (_turns + 1) / LOOK_TURNS - GameCamera.TURN_SECONDS:
			camera.turn(-1)
			_turns += 1
		return
	var build: float = (_time - LOOK_SECONDS) / BUILD_SECONDS
	camera.zoom = lerpf(SURVEY_ZOOM, _base_zoom, smoothstep(0.0, 1.0, build))
	_build(build)
	if build >= 1.0 and _marked == RINGS:
		_peak = -1
		player.frozen = false
		peak_surveyed.emit()


# Turns the figure to the varde and lays its stones up to amount, from 0 to 1.
func _build(amount: float) -> void:
	var top := Vector2(_varde.position.x, _varde.position.z)
	if top != player.grid_position:
		player.face(top - player.grid_position)
	_varde.build(amount)


# Pulls the camera out from the summit over the whole island, time seconds after the pull-out began.
func _end_reveal(time: float) -> void:
	var pull: float = smoothstep(0.0, END_PULL_SECONDS, time)
	# Each second scales the view by the same factor, so the pull-out keeps one pace from 40 cells to
	# END_ZOOM. A lerp would cover most of the change in the zoom's first second.
	camera.zoom = _base_zoom * pow(END_ZOOM / _base_zoom, pull)
	var top: Vector2 = _center(_island.peaks[SUMMIT].cell)
	var middle := Vector2.ONE * IslandData.SIZE / 2.0
	# The pan follows the zoom, not the clock. Paced by the clock it ran ahead of the zoom, which grows
	# most at the end, so the camera slid off the summit before it pulled out. Paced by the zoom, the
	# summit stays on screen and drifts from the middle while the island's middle comes in.
	var pan: float = (camera.zoom - _base_zoom) / (END_ZOOM - _base_zoom)
	var at: Vector2 = top.lerp(middle, pan)
	camera.focus = Vector3(at.x, lerpf(camera.focus.y, 0.0, pan), at.y)
	camera.place()
	# From the summit, out past the focus as it pans, so the circle only grows and no cell fogs over again.
	var near: float = top.distance_to(at) + camera.zoom * END_CLEAR
	# Past the grid corner farthest from the summit, since far out the screen shows sea beyond the grid,
	# where the shader reads the edge cells' fog.
	var far: float = Vector2(maxf(top.x, IslandData.SIZE - top.x), maxf(top.y, IslandData.SIZE - top.y)).length() + IslandData.SIZE / 2.0
	var rest: float = smoothstep(END_PULL_SECONDS, END_PULL_SECONDS + END_CLEAR_SECONDS, time)
	terrain.show_within(top, lerpf(near, far, rest))
	if not _ended and time >= END_PULL_SECONDS + END_CLEAR_SECONDS + END_HOLD_SECONDS and _marked == RINGS:
		_ended = true
		ended.emit()


# Steers the figure along _path. Returns true while it is still on its way.
func _walking(delta: float) -> bool:
	_walk_time += delta
	while _step < _path.size() and _center(_path[_step]).distance_to(player.grid_position) < ARRIVE:
		_step += 1
	if _step >= _path.size() or _walk_time > WALK_LIMIT:
		player.steer = Vector2.ZERO
		return false
	var gap: Vector2 = _center(_path[_step]) - player.grid_position
	# Full speed through the cells on the way, slowing into the last one so it stops on its middle.
	player.steer = gap.limit_length(1.0) if _step == _path.size() - 1 else gap.normalized()
	return true


## The cells the player walks through from cell from to stand beside the peak's top at cell top,
## starting with from and ending on a cell next to the top. It ends on the top itself if no cell
## beside it can be reached, and it is empty if the top can't be reached either.
static func path_to_top(island: IslandData, from: int, top: int) -> PackedInt32Array:
	var size: int = IslandData.SIZE
	var came := {from: from}
	var queue := PackedInt32Array([from])
	var head: int = 0
	var fallback: int = -1
	while head < queue.size() and queue.size() < PATH_LIMIT:
		var cell: int = queue[head]
		head += 1
		if cell == top:
			fallback = cell
		elif absi(cell % size - top % size) <= 1 and absi(cell / size - top / size) <= 1:
			return _trace(came, cell)
		for to: int in Walkability.steps(island, cell):
			if not came.has(to):
				came[to] = cell
				queue.append(to)
	return _trace(came, fallback) if fallback >= 0 else PackedInt32Array()


# The cells from the search's first cell to cell, following came back.
static func _trace(came: Dictionary, cell: int) -> PackedInt32Array:
	var path := PackedInt32Array([cell])
	while came[cell] != cell:
		cell = came[cell]
		path.append(cell)
	path.reverse()
	return path


static func _center(cell: int) -> Vector2:
	return Vector2(cell % IslandData.SIZE + 0.5, cell / IslandData.SIZE + 0.5)


## The index of the peak under survey, or -1.
func surveying() -> int:
	return _peak


## The cells of the peaks the player has surveyed, each of which has one of the player's vardes. The
## peak under survey is left out until its varde stands.
func varde_cells() -> PackedInt32Array:
	var cells := PackedInt32Array()
	if _island != null:
		for i: int in surveyed.size():
			if surveyed[i] != 0 and i != _peak:
				cells.append(_island.peaks[i].cell)
	return cells


# Dithers in the zone ring of the nearest unsurveyed peak within MARKER_REACH, and out once the player
# leaves or surveys it. Another peak's ring shows only after the old one has gone.
func _update_marker(delta: float) -> void:
	var near: int = -1 if _peak >= 0 else peak_in_reach(_island, player.grid_position, surveyed, MARKER_REACH)
	if _marker <= 0.0 and near != _marker_peak:
		_marker_peak = near
		if near >= 0:
			_zone_ring.place(_island, _island.peaks[near].cell, ZONE_RADIUS, near == SUMMIT)
	_marker = move_toward(_marker, 1.0 if near >= 0 and near == _marker_peak else 0.0, delta / MARKER_FADE_SECONDS)
	_zone_ring.fade(_marker)


func _finish_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	# The task writes to this node, so it must end before the node is freed.
	_finish_task()


## The index in island.peaks of the peak not yet surveyed whose top lies within reach cells of point,
## the nearest if several do, or -1. surveyed holds a byte per peak, 1 once surveyed.
static func peak_in_reach(island: IslandData, point: Vector2, surveyed: PackedByteArray, reach: float = ZONE_RADIUS) -> int:
	var nearest: int = -1
	var best: float = reach
	for i: int in island.peaks.size():
		if surveyed[i] != 0:
			continue
		var cell: int = island.peaks[i].cell
		var distance: float = point.distance_to(Vector2(cell % IslandData.SIZE + 0.5, cell / IslandData.SIZE + 0.5))
		if distance <= best:
			best = distance
			nearest = i
	return nearest


## The cells a survey from cell reaches, every cell within its reach, hidden or not, split into RINGS
## bands by distance, nearest first. Line of sight alone left the valleys and slopes behind the ridges
## around a peak fogged inside the survey's circle. It only reads island, so it can run on a worker
## thread.
static func rings(island: IslandData, cell: int) -> Array[PackedInt32Array]:
	var reach: float = LineOfSight.radius(maxf(island.height[cell], 0.0)) * REACH_SCALE
	# Plain arrays while filling, because appending to a packed array inside an Array appends to a copy.
	var bands: Array[Array] = []
	for i: int in RINGS:
		bands.append([])
	var x: int = cell % IslandData.SIZE
	var y: int = cell / IslandData.SIZE
	var span: int = ceili(reach)
	for cy: int in range(maxi(y - span, 0), mini(y + span + 1, IslandData.SIZE)):
		for cx: int in range(maxi(x - span, 0), mini(x + span + 1, IslandData.SIZE)):
			var distance: float = Vector2(cx - x, cy - y).length()
			if distance <= reach:
				bands[mini(int(distance / reach * RINGS), RINGS - 1)].append(IslandData.index(cx, cy))
	var result: Array[PackedInt32Array] = []
	for band: Array in bands:
		result.append(PackedInt32Array(band))
	return result
