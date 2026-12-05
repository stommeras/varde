class_name Lamp
extends Node3D
## The oil lamp the figure carries at night: a small lantern with a glowing glass, a real
## OmniLight3D with shadows, and a few embers rising from it. The shaders light by it in the warm
## steps of Ramps.LAMP, added to the moonlight. Its light flickers from noise. lit sets how far it is
## out, from 0 put away to 1 fully lit, and the figure sets it from Sun.night().

## World units past which the lamp lights nothing. Godot fades the light to 0 toward it, which
## thins the dim ring out to nothing at its edge. At 20 the dithered dim ring reached across most of
## the screen. Raising it widens the pool's faint edge.
const RANGE: float = 12.0
## How fast the light falls off toward RANGE, as OmniLight3D.omni_attenuation, the power of the
## distance it divides by. At 2, a real lamp's, the pool was 2 cells across. At 0.5 the dim ring
## reached all of RANGE and tinted the whole screen. At 1 the rings end 1.2, 2 and 6 times ENERGY
## cells out. Raising it shrinks the rings, lowering it toward 0 lights the pool evenly.
const FALLOFF: float = 1.0
## The light's energy when fully lit. The shaders read only the share of it that falls on a pixel,
## through the three steps of Ramps.LAMP, so raising it widens each ring. At 1.5 the bright ring
## reaches about 2 cells, the middle one 3 and the dim one 9. At 2.5 the dim ring covered most of
## the screen at zoom 40.
const ENERGY: float = 1.5
## How far past full brightness the glass and embers draw at GLOW_ZOOM. The bloom adds up over the
## glass's pixels, so closer in the glass draws dimmer by how much wider it gets on screen, and further
## out the lantern grows to keep its pixels, since a glass under a pixel drops in and out of the
## picture. At a fixed 80 the glass bloomed into a ball that hid the lantern at zoom 30 and closer,
## and past 40 the lantern vanished. At 35 the ball came back at zoom 30, and at 12 no halo showed.
## Dimming by the pixels the glass gains, its width squared, left no halo at zoom 10, and by the
## square root of its width the ball came back. Raising it widens the halo.
const GLOW: float = 25.0
## The zoom GLOW holds at, in cells per 540 pixels of height. At 20 the lantern grew to 4 times its
## size at zoom 80 and looked bigger than the figure's chest. Lowering it grows the lantern further
## out, raising it lets the lantern shrink toward a pixel.
const GLOW_ZOOM: float = 30.0
## The share of the energy the flicker takes away at most. Raising it makes the rings breathe more.
const FLICKER: float = 0.2
## World units the flame wanders from the lamp's middle, which moves the shadows it casts a little.
const WANDER: float = 0.04
## Noise samples per second for the flicker. Raising it makes the flame nervous, lowering it calm.
const FLICKER_SPEED: float = 6.0
## Embers alive at once. A few read as a flame, many as a fire.
const EMBERS: int = 5
## World units across an ember, about one screen pixel at zoom 40.
const EMBER_SIZE: float = 0.05
## World units per second squared the wind pushes an ember in calm air. Raising it bends the embers'
## rise downwind even when the air is still.
const EMBER_WIND_CALM: float = 0.2
## The same push in a full gust. At 1.5 an ember drifts about a cell downwind before it dies. Raising
## it blows the embers flat.
const EMBER_WIND_GUST: float = 1.5
## The lift hot air gives an ember, in world units per second squared. Raising it speeds them up as
## they rise.
const EMBER_LIFT: float = 0.2

## How far out the lamp is, from 0 put away to 1 fully lit. The lantern shows above 0.
var lit: float = 0.0:
	set = set_lit
## The lantern's boxes, which grow past GLOW_ZOOM so the glass keeps its pixels.
var _lantern := Node3D.new()
var _light := OmniLight3D.new()
var _embers := GPUParticles3D.new()
var _glass: ShaderMaterial = Figure.lit(Ramps.FigurePart.BOOTS)
var _spark := StandardMaterial3D.new()
var _ember_quad := QuadMesh.new()
var _noise := FastNoiseLite.new()
var _time: float = 0.0


func _init() -> void:
	RenderingServer.global_shader_parameter_set("lamp_tint_dim", _linear(Ramps.LAMP[0]))
	RenderingServer.global_shader_parameter_set("lamp_tint_mid", _linear(Ramps.LAMP[1]))
	RenderingServer.global_shader_parameter_set("lamp_tint_bright", _linear(Ramps.LAMP[2]))
	var u: float = Figure.HEIGHT
	var iron: ShaderMaterial = Figure.lit(Ramps.FigurePart.BOOTS)
	_box(Vector3(0.1, 0.02, 0.1) * u, iron, Vector3(0, -0.03 * u, 0))
	_box(Vector3(0.07, 0.09, 0.07) * u, _glass, Vector3(0, -0.095 * u, 0))
	_box(Vector3(0.1, 0.02, 0.1) * u, iron, Vector3(0, -0.16 * u, 0))
	add_child(_lantern)
	_light.position = Vector3(0, -0.095 * u, 0)
	_light.omni_range = RANGE
	_light.omni_attenuation = FALLOFF
	_light.shadow_enabled = true
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_caster_mask = 0xFFFFF & ~Figure.LAYER & ~IslandTerrain.CASTER_LAYER
	add_child(_light)
	_embers.amount = EMBERS
	# Seconds an ember lives. With the speeds below it rises 0.5 to 0.9 world units, about 7 to 12
	# pixels above the lantern at zoom 40. Raising it carries embers higher.
	_embers.lifetime = 1.2
	_embers.position = _light.position
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	# Degrees embers stray from straight up. Raising it scatters them sideways.
	process.spread = 25.0
	# World units per second an ember starts at. The spread between them keeps embers from rising in step.
	process.initial_velocity_min = 0.3
	process.initial_velocity_max = 0.6
	process.gravity = Vector3(0, EMBER_LIFT, 0)
	_embers.process_material = process
	_ember_quad.size = Vector2(EMBER_SIZE, EMBER_SIZE)
	_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_ember_quad.material = _spark
	_embers.draw_pass_1 = _ember_quad
	add_child(_embers)
	_noise.frequency = 1.0
	set_lit(0.0)


func _process(delta: float) -> void:
	if lit <= 0.0:
		return
	var zoom: float = GameCamera.ZOOM
	var camera := get_viewport().get_camera_3d() as GameCamera
	if camera != null:
		zoom = camera.zoom
	var grow: float = maxf(zoom / GLOW_ZOOM, 1.0)
	_lantern.scale = Vector3.ONE * grow
	# The flame and its embers stay in the glass as the lantern grows down from the hand, and the
	# embers grow with it, since an ember under a pixel drops in and out like the glass.
	_light.position.y = -0.095 * Figure.HEIGHT * grow
	_embers.position.y = _light.position.y
	_ember_quad.size = Vector2.ONE * EMBER_SIZE * grow
	var glow: float = glow_at(zoom)
	_glass.set_shader_parameter("glow", glow)
	_time += delta * FLICKER_SPEED
	var flicker: float = (_noise.get_noise_1d(_time) + 1.0) / 2.0
	_light.light_energy = ENERGY * lit * (1.0 - FLICKER * flicker)
	_light.position.x = WANDER * _noise.get_noise_1d(_time + 100.0)
	_light.position.z = WANDER * _noise.get_noise_1d(_time + 200.0)
	# Past full brightness, so the embers bloom like the glass. The albedo is sRGB, so the glow scales
	# the linear color.
	var ember: Color = Ramps.LAMP[2].srgb_to_linear() * glow
	_spark.albedo_color = Color(ember.r, ember.g, ember.b).linear_to_srgb()
	var push: Vector2 = Wind.direction(Wind.now) * lerpf(EMBER_WIND_CALM, EMBER_WIND_GUST, Wind.gust_at(Wind.now, Vector2(global_position.x, global_position.z)))
	(_embers.process_material as ParticleProcessMaterial).gravity = Vector3(push.x, EMBER_LIFT, push.y)


## How far past full brightness the glass draws at zoom: GLOW, divided by how much wider the glass
## gets on screen closer in than GLOW_ZOOM.
static func glow_at(zoom: float) -> float:
	return GLOW * minf(zoom, GLOW_ZOOM) / GLOW_ZOOM


## Takes the lamp out as share rises from 0 toward 1, and puts it away at 0.
func set_lit(share: float) -> void:
	lit = clampf(share, 0.0, 1.0)
	visible = lit > 0.0
	_embers.emitting = visible
	_light.light_energy = ENERGY * lit


# The boxes cast no shadow, since the lamp's light sits inside them and their shadow would block it.
func _box(size: Vector3, material: ShaderMaterial, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern.add_child(instance)


static func _linear(color: Color) -> Vector3:
	var linear: Color = color.srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b)
