class_name IslandTrees
extends Node3D
## The island's trees: low-poly meshes built here from cones, cylinders and rough spheres, drawn by
## tree.gdshader. IslandData.trees says which cells grow one. A hash of the island's seed then picks
## each tree's variant, its place in the cell, its turn, lean and size. Trees of one variant in one
## region of the grid share a MultiMesh, so the camera culls whole regions it doesn't see.

const SHADER: Shader = preload("res://world/tree.gdshader")
## Cells along one side of a region. Raising it means fewer draw calls when the whole island shows,
## and less culling at the walking zoom.
const REGION: int = 128
## Mesh variants per Trees.Kind. Fewer and the same tree shows up twice side by side.
const VARIANTS: int = 5
## The meshes are the same on every island, so they take a fixed seed instead of the island's.
const MESH_SEED: int = 149
## How far a tree can stand from its cell's center, as a share of the cell. Lowering it lines the
## forest up in rows along the grid.
const JITTER: float = 0.3
## Share by which a tree's size varies either way. Raising it mixes saplings with old trees.
const SIZE_SPREAD: float = 0.2
## Radians a tree leans at most, as trees grow on uneven ground.
const LEAN: float = 0.08
## Size of a mountain birch at the tree line against one at Trees.MOUNTAIN_M, so the trees shrink
## to scrub on the way up. Lowering it makes the last trees smaller.
const LINE_SIZE: float = 0.5
## World units the trunk reaches below the foot, so a tree on a slope doesn't stand on one edge.
const SINK: float = 0.3
## Times the meshes' own height and width that every tree stands. A spruce mesh is 2.6 to 3.4 units
## tall, about twice the figure, and at 1 the forest read as bushes beside it. At 1.7 a spruce is
## about 3.4 figures tall. Raising them hides more of the ground and the figure, so lower
## Trees.FOREST_SHARE and Trees.STAND_MAX with them.
const HEIGHT: float = 1.7
const WIDTH: float = 1.3
## World units of the camera's view over 540 pixels of height, over which the trees dither out as it pulls
## back, and past which they don't draw at all. At the far end a spruce is about two pixels across, and
## drawing every tree on the island there cost 4 ms a frame on an RTX 3060 Ti in Compatibility. The
## title's zoom of 256 stays under the start, so the backdrop keeps its trees. Raising both keeps
## trees further out at the cost of frame time.
const FADE_FROM: float = 230.0
## World units of the view past which no tree draws. See FADE_FROM.
const FADE_TO: float = 320.0

## Meshes by Trees.Kind, VARIANTS each, built once.
static var _meshes: Dictionary[int, Array] = {}

var _material: ShaderMaterial


func _init() -> void:
	# The terrain node stretches heights by the summit, and a tree keeps its own shape. Set before the
	# node enters the tree, because turning top_level on inside it keeps the global transform, and with
	# it the stretch, which drew every tree 100 times as tall.
	top_level = true


## Fills the node with island's trees. terrain is the terrain's material, whose fog the trees follow.
func show_island(island: IslandData, terrain: ShaderMaterial) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("reveal_map", terrain.get_shader_parameter("reveal_map"))
	_material.set_shader_parameter("figure_ramps", Figure.ramps())
	_material.set_shader_parameter("steps", Ramps.FIGURE[Ramps.FigurePart.NEEDLES].size())
	var buffers: Dictionary[int, PackedFloat32Array] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = island.island_seed
	var regions: int = IslandData.SIZE / REGION
	for t: int in island.trees.size():
		var cell: int = island.trees[t]
		var kind: int = island.tree_kinds[t]
		var variant: int = rng.randi_range(0, VARIANTS - 1)
		var at: Vector2 = IslandData.center(cell) + Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
		var size: float = 1.0 + rng.randf_range(-SIZE_SPREAD, SIZE_SPREAD)
		if kind == Trees.Kind.MOUNTAIN_BIRCH:
			var up: float = inverse_lerp(Trees.MOUNTAIN_M, Trees.TREE_LINE_M, IslandData.meters(island.height[cell]))
			size *= lerpf(1.0, LINE_SIZE, clampf(up, 0.0, 1.0))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-LEAN, LEAN), rng.randf() * TAU, rng.randf_range(-LEAN, LEAN))).scaled(Vector3(WIDTH, HEIGHT, WIDTH) * size)
		var foot := Vector3(at.x, Player.height_at(island, at), at.y)
		var key: int = ((cell / IslandData.SIZE / REGION) * regions + (cell % IslandData.SIZE) / REGION) * 64 + kind * VARIANTS + variant
		if not buffers.has(key):
			buffers[key] = PackedFloat32Array()
		# A MultiMesh buffer holds each transform as three rows of the basis, each with its origin.
		buffers[key].append_array([basis.x.x, basis.y.x, basis.z.x, foot.x, basis.x.y, basis.y.y, basis.z.y, foot.y, basis.x.z, basis.y.z, basis.z.z, foot.z])
	for key: int in buffers:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = meshes(key % 64 / VARIANTS)[key % 64 % VARIANTS]
		multimesh.instance_count = buffers[key].size() / 12
		multimesh.buffer = buffers[key]
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = _material
		add_child(instance)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _material == null or camera == null:
		return
	# The view a 540-pixel-high picture would show, so a taller picture, which shows more at the same
	# pixel size, fades the trees at the same zoom.
	var size: float = camera.size * GameCamera.BASE_HEIGHT / get_window().content_scale_size.y
	var fade: float = clampf(inverse_lerp(FADE_TO, FADE_FROM, size), 0.0, 1.0)
	visible = fade > 0.0
	_material.set_shader_parameter("zoom_fade", fade)


## The material IslandTerrain updates with the fog's clock, god mode and the end's reveal.
func material() -> ShaderMaterial:
	return _material


## The VARIANTS meshes of a Trees.Kind.
static func meshes(kind: int) -> Array:
	if _meshes.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = MESH_SEED
		for k: int in Trees.Kind.values():
			var list: Array = []
			for i: int in VARIANTS:
				list.append(_build(k, rng))
			_meshes[k] = list
	return _meshes[kind]


static func _build(kind: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Every face its own normal, so the facets catch the light at different steps, like the stones.
	st.set_smooth_group(0xFFFFFFFF)
	match kind:
		Trees.Kind.SPRUCE:
			# Each cone overlaps the one below by 30% of its height, so the crown is tiers * 0.7 + 0.3 cones tall.
			var height: float = rng.randf_range(2.6, 3.4)
			var tiers: int = rng.randi_range(3, 4)
			_add(st, _cylinder(0.09, 0.07, 0.6 + SINK), Vector3(0, (0.6 - SINK) / 2.0, 0), Ramps.FigurePart.BARK)
			var bottom: float = 0.4
			var tier_height: float = (height - bottom) / (tiers * 0.7 + 0.3)
			for tier: int in tiers:
				var radius: float = lerpf(rng.randf_range(0.6, 0.72), 0.32, float(tier) / tiers)
				var y: float = bottom + tier * tier_height * 0.7
				_add(st, _cylinder(0.0, radius, tier_height, 7), Vector3(0, y + tier_height / 2.0, 0), Ramps.FigurePart.NEEDLES, rng.randf() * TAU)
		Trees.Kind.BIRCH:
			var trunk: float = rng.randf_range(1.4, 1.8)
			_add(st, _cylinder(0.05, 0.07, trunk + SINK + 0.4), Vector3(0, (trunk + 0.4 - SINK) / 2.0, 0), Ramps.FigurePart.BIRCH_BARK)
			for ball: int in rng.randi_range(3, 5):
				var radius: float = rng.randf_range(0.35, 0.55)
				var around := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 0.35)
				_add(st, _ball(radius), Vector3(around.x, trunk + rng.randf_range(0.1, 0.8), around.y), Ramps.FigurePart.LEAVES, rng.randf() * TAU)
		Trees.Kind.MOUNTAIN_BIRCH:
			for stem: int in rng.randi_range(2, 3):
				var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
				var length: float = rng.randf_range(0.8, 1.1)
				var top := Vector3(lean.x * length, length, lean.z * length)
				var stem_basis := Basis(Quaternion(Vector3.UP, top.normalized()))
				_add_basis(st, _cylinder(0.03, 0.05, length + SINK), Transform3D(stem_basis, top * 0.5 - top.normalized() * SINK / 2.0), Ramps.FigurePart.BIRCH_BARK)
				for ball: int in rng.randi_range(1, 2):
					_add(st, _ball(rng.randf_range(0.22, 0.32)), top + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.05, 0.15), rng.randf_range(-0.15, 0.15)), Ramps.FigurePart.LEAVES, rng.randf() * TAU)
	st.generate_normals()
	return st.commit()


static func _cylinder(top: float, bottom: float, height: float, segments: int = 5) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	# No caps: a trunk's ends hide in the ground and the crown, and a cone's base faces away from a
	# camera that looks down. Without them a tree has half the vertices.
	mesh.cap_top = false
	mesh.cap_bottom = false
	return mesh


static func _ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.7
	mesh.radial_segments = 6
	mesh.rings = 3
	return mesh


static func _add(st: SurfaceTool, mesh: PrimitiveMesh, at: Vector3, part: Ramps.FigurePart, turn: float = 0.0) -> void:
	_add_basis(st, mesh, Transform3D(Basis(Vector3.UP, turn), at), part)


static func _add_basis(st: SurfaceTool, mesh: PrimitiveMesh, transform: Transform3D, part: Ramps.FigurePart) -> void:
	var arrays: Array = mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# tree.gdshader reads the red channel back as the part's ramp row.
	st.set_color(Color8(part, 0, 0))
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		st.add_vertex(transform * vertices[index])
