extends "res://tests/test_case.gd"


## A shader the warm-up leaves out freezes the web build the first time it draws in a run.
func test_warmup_draws_every_shader_of_the_world() -> void:
	var warmup := ShaderWarmup.new()
	var drawn: Dictionary[String, bool] = {}
	for node: GeometryInstance3D in warmup._waiting:
		var materials: Array[Material] = [node.material_override]
		if node is MeshInstance3D:
			materials.append((node as MeshInstance3D).mesh.surface_get_material(0))
		elif node is GPUParticles3D:
			materials.append((node as GPUParticles3D).process_material)
			materials.append((node as GPUParticles3D).draw_pass_1.surface_get_material(0))
		for material: Material in materials:
			while material != null:
				if material is ShaderMaterial:
					drawn[(material as ShaderMaterial).shader.resource_path] = true
				material = material.next_pass
	for dir: String in ["res://world", "res://player"]:
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gdshader"):
				expect(drawn.has(dir.path_join(file)), "ShaderWarmup never draws %s" % file)
	warmup.free()


## The figure is left out of the lamp's shadows, so a thing with its shader that isn't must stand by it.
## Without one, the shadow's variant of the shader compiles at the first dusk beside a wreck or a varde.
func test_warmup_casts_a_lamp_shadow_with_the_figures_shader() -> void:
	var warmup := ShaderWarmup.new()
	var casters: Array[Node] = warmup._waiting.filter(func(node: GeometryInstance3D) -> bool:
		var material := node.material_override as ShaderMaterial
		return material != null and material.shader == Figure.SHADER and node.layers & warmup._figure.lamp._light.shadow_caster_mask != 0 \
			and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	expect(not casters.is_empty(), "nothing with the figure's shader casts a shadow from the lamp")
	warmup.free()
