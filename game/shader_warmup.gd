class_name ShaderWarmup
extends SubViewport
## Draws one of everything in the run's 3D world, off screen, while the run's island generates. The Compatibility
## renderer compiles a shader the first time it draws, and in a browser that took 8 to 10 s of frozen
## page after the loading bar was full. Here the generator works on its own threads through the freezes.
## It shows one thing a frame, so the loading bar still moves between them. The shaders stay compiled
## when it is freed, since the scripts that preload them hold them.
## It builds the game's own nodes over a blank island, so a changed shader or material needs no change
## here. A new kind of node with a shader of its own does, and tests/test_shader_warmup.gd names it.

## The cell everything stands around, in the middle of the first terrain chunk.
const MIDDLE := Vector3(TerrainMesh.CHUNK / 2.0, 0.0, TerrainMesh.CHUNK / 2.0)
const MIDDLE_CELL: int = (TerrainMesh.CHUNK / 2) * (IslandData.SIZE + 1)

var _camera := GameCamera.new()
var _figure := Figure.new()
## What waits to be shown, the next one last.
var _waiting: Array[Node] = []


func _init() -> void:
	# A world of its own, so the title screen's camera and light don't see it.
	own_world_3d = true
	size = Vector2i(64, 64)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sun := Sun.new()
	# The light's hour is global to every shader, so it stays the live backdrop's.
	sun.hour = Backdrop.HOUR
	add_child(sun)
	# Glow gives the viewport the same color buffer as the game's.
	add_child(Glow.new())
	_camera.focus = MIDDLE
	add_child(_camera)

	var island: IslandData = _blank_island()
	var terrain := IslandTerrain.new()
	terrain.ambient.sun = sun
	add_child(terrain)
	terrain.show_island([_ground()], island)
	# The wind is global too. A clock of its own would stop the gusts on the live backdrop.
	terrain.ambient.time = Wind.now
	_figure.position = MIDDLE
	add_child(_figure)
	# The wreck and the vardes share the figure's shader but, unlike the figure, cast a shadow from the
	# lamp, which is a variant of its own.
	var stone := MeshInstance3D.new()
	stone.mesh = Varde.stone_mesh(Varde.BOTTOM_RADIUS)
	stone.material_override = Figure.lit(Ramps.FigurePart.STONE)
	stone.position = MIDDLE + Vector3.RIGHT
	add_child(stone)
	var ring := ZoneRing.new()
	add_child(ring)
	ring.place(island, MIDDLE_CELL, Peak.ZONE_RADIUS)
	ring.fade(1.0)

	_waiting = find_children("*", "GeometryInstance3D", true, false)
	for node: Node in _waiting:
		(node as GeometryInstance3D).hide()


func _ready() -> void:
	# Needs the window, for the size of a pixel.
	_camera.place()


func _process(_delta: float) -> void:
	if not _waiting.is_empty():
		(_waiting.pop_back() as GeometryInstance3D).show()
	elif _figure.lamp.lit == 0.0:
		# Each lit shader has one variant without the lamp's light and one with it. Drawing the second
		# here keeps the page from freezing at the first dusk.
		_figure.lamp.set_lit(1.0)
	else:
		# The nodes stay until the title screen goes, but nothing is left to draw.
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		set_process(false)


## Flat land with a tree beside the middle, and no peaks, rivers or notes.
static func _blank_island() -> IslandData:
	var cells: int = IslandData.SIZE * IslandData.SIZE
	var island := IslandData.new()
	island.height.resize(cells)
	island.height.fill(0.001)
	island.material.resize(cells)
	island.material.fill(Ramps.Terrain.GRASS)
	island.fresh_water.resize(cells)
	island.water_depth.resize(cells)
	island.river_flow.resize(cells * 2)
	island.cliff.resize(cells)
	island.trees = PackedInt32Array([MIDDLE_CELL + 2])
	island.tree_kinds = PackedByteArray([Trees.Kind.SPRUCE])
	return island


## A chunk of flat ground.
static func _ground() -> ArrayMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(TerrainMesh.CHUNK, TerrainMesh.CHUNK)
	plane.center_offset = MIDDLE
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plane.get_mesh_arrays())
	return mesh
