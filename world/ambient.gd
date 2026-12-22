class_name Ambient
extends Node3D
## The air over the island, which means the wind and the particles that show it. Each Kind is one
## GPUParticles3D that follows the camera. ambient.gdshader spawns its particles only on clear cells
## of the right ground, and ambient_draw.gdshader draws them in ramp steps under the light's tint.
## The node keeps the wind's clock and hands the wind to every shader through Wind.apply().

const PROCESS_SHADER: Shader = preload("res://world/ambient.gdshader")
const DRAW_SHADER: Shader = preload("res://world/ambient_draw.gdshader")

## The kinds of particle, in the order ambient.gdshader's `kind` reads them.
enum Kind { WIND_LINE, LEAF, SPINDRIFT, SPRAY, FIREFLY, FLUFF }

## Particles per kind. Each spawn that finds no fitting cell stays empty, so the count on screen
## follows how much of the view has the kind's ground. Raising one fills the view more densely.
const AMOUNTS: Dictionary[Kind, int] = {
	Kind.WIND_LINE: 40, Kind.LEAF: 240, Kind.SPINDRIFT: 300, Kind.SPRAY: 200, Kind.FIREFLY: 80, Kind.FLUFF: 60,
}
## Seconds each kind of particle lives. Raising one lets it travel further and stay longer.
const LIFETIMES: Dictionary[Kind, float] = {
	Kind.WIND_LINE: 1.5, Kind.LEAF: 6.0, Kind.SPINDRIFT: 1.5, Kind.SPRAY: 0.8, Kind.FIREFLY: 5.0, Kind.FLUFF: 8.0,
}
## World units across each kind's quad. A pixel at the walking zoom of 40 is about 0.075 units, so
## 0.15 draws a 2-pixel speck. A wind line is this wide and up to LINE_LENGTH long.
const SIZES: Dictionary[Kind, float] = {
	Kind.WIND_LINE: 0.075, Kind.LEAF: 0.15, Kind.SPINDRIFT: 0.11, Kind.SPRAY: 0.11, Kind.FIREFLY: 0.15, Kind.FLUFF: 0.11,
}
## World units a wind line's middle bows out to one side at most. See ambient_draw.gdshader's bow.
const BOW: float = 0.3
## World units of a wind line at its longest. At 5 it reaches about 65 pixels at zoom 40. Raising it
## draws longer streaks.
const LINE_LENGTH: float = 5.0
## Spawns a calm wind still gives leaves and spray, as a share of a full gust's. Raising one makes
## that kind busier in calm air.
const CALM_LEAVES: float = 0.4
const CALM_SPRAY: float = 0.4
## How far the spawn area reaches each way from the camera's focus, as a share of the camera's
## view height. At the 45° tilt, the ground on screen reaches about 0.7 of it up and down and 0.9
## to the sides, so 1.0 also covers the edges a turn brings into view.
const REACH: float = 1.0
const GameWindowScript := preload("res://game/game_window.gd")
## The largest picture's area over the base picture's. Each system holds this many times its amount
## and draws the share the current picture needs, so a taller picture, which spreads the spawn area
## wider, shows the particles as densely.
const MOST_AREA: float = (float(GameWindowScript.WIDEST.x * GameWindowScript.WIDEST.y)
		/ (GameWindowScript.BASE.x * GameWindowScript.BASE.y))
## Hours of wind clock the island's seed can move the start by. Any number of hours works, since the
## wind's noise doesn't repeat.
const SEED_HOURS: int = 1000
## Tenths of a world unit from the foot to the middle of the crown, where a tree drops its leaves,
## before IslandTrees.HEIGHT stretches the tree. IslandTrees builds a birch's crown at 1.5 to 2.6 units
## and a mountain birch's at 0.8 to 1.3.
const CROWNS: Dictionary[Trees.Kind, int] = { Trees.Kind.BIRCH: 20, Trees.Kind.MOUNTAIN_BIRCH: 9 }

## The sun, whose clock picks the kinds that show by day and by night. Without one it is always noon.
var sun: Sun
## Seconds on the wind's clock. show_island() starts it from the island's seed, so runs open in
## different winds.
var time: float = 0.0
var _materials: Dictionary[Kind, ShaderMaterial] = {}


func _init() -> void:
	top_level = true


## The share of full spawning, from 0 to 1, for kind at gust strength gust and hour of the day hour.
## Snow and wind lines need a gust, leaves and spray come in calm air and more in a gust, fluff drifts
## by day and fireflies come out at dusk. ambient.gdshader blends rate(kind, 0, hour) and
## rate(kind, 1, hour) by the gust over each spawn, so a change to how a kind follows the gust
## changes there too.
static func rate(kind: Kind, gust: float, hour: float) -> float:
	var phase: Sun.Phase = Sun.phase(hour)
	match kind:
		Kind.WIND_LINE:
			return gust
		Kind.SPINDRIFT:
			return gust * gust
		Kind.LEAF:
			return lerpf(CALM_LEAVES, 1.0, gust)
		Kind.SPRAY:
			return lerpf(CALM_SPRAY, 1.0, gust)
		Kind.FLUFF:
			return 1.0 if phase == Sun.Phase.DAY else 0.0
		Kind.FIREFLY:
			return 1.0 if phase == Sun.Phase.DUSK or phase == Sun.Phase.NIGHT else 0.0
	return 0.0


## Fills the air over island, whose terrain draws with terrain. The particles read the terrain's
## grids and fog, and summit is the terrain's height in world units.
func show_island(island: IslandData, terrain: ShaderMaterial, summit: float) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_materials.clear()
	time = float(island.island_seed % SEED_HOURS) * 3600.0
	var crowns := PackedByteArray()
	crowns.resize(IslandData.SIZE * IslandData.SIZE)
	for t: int in island.trees.size():
		crowns[island.trees[t]] = roundi(CROWNS.get(island.tree_kinds[t], 0) * IslandTrees.HEIGHT)
	var crown_map := ImageTexture.create_from_image(Image.create_from_data(IslandData.SIZE, IslandData.SIZE, false, Image.FORMAT_R8, crowns))
	var ramps: Dictionary[Kind, PackedColorArray] = {
		Kind.WIND_LINE: Ramps.RAMPS[Ramps.Terrain.FOAM],
		Kind.LEAF: Ramps.FALLEN_LEAF,
		Kind.SPINDRIFT: Ramps.RAMPS[Ramps.Terrain.SNOW],
		Kind.SPRAY: Ramps.RAMPS[Ramps.Terrain.FOAM],
		Kind.FIREFLY: Ramps.GLOW,
		Kind.FLUFF: Ramps.FIGURE[Ramps.FigurePart.BIRCH_BARK],
	}
	for kind: Kind in Kind.values():
		var material := ShaderMaterial.new()
		material.shader = PROCESS_SHADER
		for parameter: String in GroundDetails.SHARED:
			material.set_shader_parameter(parameter, terrain.get_shader_parameter(parameter))
		material.set_shader_parameter("crown_map", crown_map)
		material.set_shader_parameter("kind", kind)
		material.set_shader_parameter("summit", summit)
		material.set_shader_parameter("line_length", LINE_LENGTH)
		material.set_shader_parameter("snow_ground", Ramps.Terrain.SNOW)
		material.set_shader_parameter("marsh_ground", Ramps.Terrain.MARSH)
		material.set_shader_parameter("grass_ground", Ramps.Terrain.GRASS)
		var colors := PackedVector3Array()
		for color: Color in ramps[kind]:
			var linear: Color = color.srgb_to_linear()
			colors.append(Vector3(linear.r, linear.g, linear.b))
		colors.resize(5)
		material.set_shader_parameter("colors", colors)
		material.set_shader_parameter("color_count", ramps[kind].size())
		_materials[kind] = material
		add_child(_particles(kind, material))


func _process(delta: float) -> void:
	time += delta
	Wind.apply(time)
	var camera := get_viewport().get_camera_3d() as GameCamera
	if camera == null:
		return
	var hour: float = sun.hour if sun != null else 12.0
	var center := Vector2(camera.focus.x, camera.focus.z)
	for kind: Kind in _materials:
		var material: ShaderMaterial = _materials[kind]
		material.set_shader_parameter("rate_calm", rate(kind, 0.0, hour))
		material.set_shader_parameter("rate_gust", rate(kind, 1.0, hour))
		material.set_shader_parameter("area_center", center)
		material.set_shader_parameter("area_reach", camera.size * REACH)
	var picture: Vector2 = Vector2(get_window().content_scale_size)
	var area: float = picture.x * picture.y / (GameWindowScript.BASE.x * GameWindowScript.BASE.y)
	for particles: GPUParticles3D in get_children():
		particles.amount_ratio = clampf(area / MOST_AREA, 0.0, 1.0)


## The process materials, which IslandTerrain updates with the fog's clock, god mode and the end's
## reveal, as it does the terrain's.
func materials() -> Array[ShaderMaterial]:
	var list: Array[ShaderMaterial] = []
	list.assign(_materials.values())
	return list


func _particles(kind: Kind, material: ShaderMaterial) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = ceili(AMOUNTS[kind] * MOST_AREA)
	particles.lifetime = LIFETIMES[kind]
	particles.process_material = material
	# The particles live in world coordinates over the whole island, wherever the camera looks.
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(0, -10, 0), Vector3(IslandData.SIZE, 200, IslandData.SIZE))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var draw := ShaderMaterial.new()
	draw.shader = DRAW_SHADER
	draw.set_shader_parameter("billboard", kind != Kind.WIND_LINE)
	draw.set_shader_parameter("glows", kind == Kind.FIREFLY)
	var mesh: PrimitiveMesh
	if kind == Kind.WIND_LINE:
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, SIZES[kind])
		# Enough segments that the bow curves smoothly.
		plane.subdivide_width = 16
		draw.set_shader_parameter("bow", BOW)
		draw.set_shader_parameter("full_length", LINE_LENGTH)
		# The line drapes over the ground, so the draw pass reads the same heights as the particles.
		draw.set_shader_parameter("height_map", material.get_shader_parameter("height_map"))
		draw.set_shader_parameter("summit", material.get_shader_parameter("summit"))
		mesh = plane
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * SIZES[kind]
		mesh = quad
	mesh.material = draw
	particles.draw_pass_1 = mesh
	return particles
