class_name IslandTerrain
extends Node3D
## Holds three MeshInstance3D per terrain chunk: the ground drawn by the terrain shader, the same mesh
## again casting the sun's shadow, and the ground details standing on it. It also holds the island's
## trees. Its y scale is the summit height.

## World units from sea level to the highest cell, chosen by eye in milestone 2. Raising it makes the
## mountains steeper and their shadows longer, lowering it flattens the island. Walkability holds the
## value, because the slope the player can climb depends on it and the generator can't read a node.
const SUMMIT_HEIGHT: float = Walkability.SUMMIT_UNITS
## The render layer of the meshes that cast the terrain's shadow, so the lamp can leave them out. The
## lamp is held at the waist, so every bump in the ground shadows it at a grazing angle, and the
## shadow broke up into boxes along the faces of its cube map.
const CASTER_LAYER: int = 4
const SHADOW_SHADER: Shader = preload("res://world/terrain_shadow.gdshader")
## Draws the dark line along each ridge that stands in front of farther land.
const RIDGE_LINES: Shader = preload("res://world/ridge_lines.gdshader")

## What the player knows about the island. A new island starts with all of it unknown.
var knowledge: Knowledge
var _material: ShaderMaterial
var _details: ShaderMaterial
var _ridges: ShaderMaterial
var _trees := IslandTrees.new()
## The wind and the particles in the air over the island.
var ambient := Ambient.new()


func _init() -> void:
	scale.y = SUMMIT_HEIGHT
	# After the default 0, so the upload in _process sees this frame's marks: the player's, and the
	# start's cast marked when the loader emits from its own _process. Otherwise the first frame of an
	# island draws all of it as flat fog.
	process_priority = 1
	add_child(_trees)
	add_child(ambient)


## Replaces the terrain with a new island's chunk meshes.
func show_island(meshes: Array[ArrayMesh], island: IslandData) -> void:
	for chunk: Node in get_children():
		if chunk == _trees or chunk == ambient:
			continue
		# Removed now, so _apply_lod_bias doesn't also walk the chunks waiting to be freed.
		remove_child(chunk)
		chunk.queue_free()
	knowledge = Knowledge.new()
	_material = TerrainMaterial.create(island, knowledge)
	_details = GroundDetails.create(_material, island.island_seed)
	var shadow := ShaderMaterial.new()
	shadow.shader = SHADOW_SHADER
	for mesh: ArrayMesh in meshes:
		var chunk := MeshInstance3D.new()
		chunk.mesh = mesh
		chunk.material_override = _material
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chunk)
		var caster := MeshInstance3D.new()
		caster.mesh = mesh
		caster.material_override = shadow
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.layers = CASTER_LAYER
		add_child(caster)
	for i: int in meshes.size():
		var details := MeshInstance3D.new()
		details.mesh = GroundDetails.mesh()
		details.material_override = _details
		# The shader builds each quad facing the view, which in the shadow pass is the sun's, so its
		# shadow wouldn't match the sprite.
		details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		details.position = Vector3(i % TerrainMesh.CHUNKS, 0, i / TerrainMesh.CHUNKS) * TerrainMesh.CHUNK
		add_child(details)
	_ridges = _ridge_material()
	add_child(_ridge_lines())
	_trees.show_island(island, _material)
	ambient.show_island(island, _material, scale.y)
	_apply_lod_bias()


func _process(delta: float) -> void:
	if knowledge == null:
		return
	knowledge.now += delta
	knowledge.upload()
	for material: ShaderMaterial in _fog_materials():
		material.set_shader_parameter("reveal_now", knowledge.now)


## Hides the fog everywhere while on is true, as god mode does, without marking any cell known.
## Call it after show_island(), which makes a new material with the fog shown.
func show_all(on: bool) -> void:
	for material: ShaderMaterial in _fog_materials():
		material.set_shader_parameter("show_all", on)


## Hides the fog within radius cells of center, as show_all() does everywhere, without marking any cell
## known. A radius below 0 hides nothing.
func show_within(center: Vector2, radius: float) -> void:
	for material: ShaderMaterial in _fog_materials():
		material.set_shader_parameter("show_from", center)
		material.set_shader_parameter("show_within", radius)


# Every material that draws the fog or hides things under it.
func _fog_materials() -> Array[ShaderMaterial]:
	var list: Array[ShaderMaterial] = [_material, _details, _ridges, _trees.material()]
	list.append_array(ambient.materials())
	return list


## The terrain shader's material, whose grid textures the map screen draws from too.
func ground_material() -> ShaderMaterial:
	return _material


## Stretches the terrain so the highest cell stands height world units above sea level.
func set_summit_height(height: float) -> void:
	scale.y = height
	_apply_lod_bias()


# Godot scales a mesh's level-of-detail distances by the node's largest scale, which is the summit
# height here. That only stretches heights, so the bias cancels it and the level follows the zoom.
func _apply_lod_bias() -> void:
	for chunk: Node in get_children():
		if chunk is MeshInstance3D:
			(chunk as MeshInstance3D).lod_bias = 1.0 / maxf(scale.y, 1.0)


# The ridge lines' material, with the terrain's grids, so it draws no line where the terrain draws fog.
func _ridge_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = RIDGE_LINES
	for parameter: String in GroundDetails.SHARED:
		material.set_shader_parameter(parameter, _material.get_shader_parameter(parameter))
	material.set_shader_parameter("line_color", Ramps.RAMPS[Ramps.Terrain.CLIFF][0])
	# Before the other transparent things, the ground details among them, so they draw over the lines.
	material.render_priority = -1
	return material


# A quad whose shader covers the screen and draws the ridge lines where the fog has cleared. Its own
# size and place don't matter, only that it is never culled.
func _ridge_lines() -> MeshInstance3D:
	var lines := MeshInstance3D.new()
	lines.mesh = QuadMesh.new()
	lines.material_override = _ridges
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lines.extra_cull_margin = 16384.0
	return lines
