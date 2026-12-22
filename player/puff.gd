class_name Puff
extends CPUParticles3D
## The specks a hop kicks up as it lands: dust in the ground's colors, or drops in water. They draw
## with Ambient's draw shader, so they snap to ramp steps, take the light's tint and dither out.

## Specks in one puff. Raising it thickens the puff.
const COUNT: int = 10
## Seconds a speck lives. Raising it lets the puff hang in the air longer.
const SECONDS: float = 0.45
## World units across a speck. At zoom 40 a pixel is 0.052 units, so 0.11 draws 2 pixels.
const SIZE: float = 0.11


func _init() -> void:
	top_level = true
	emitting = false
	one_shot = true
	explosiveness = 1.0
	amount = COUNT
	lifetime = SECONDS
	# A ring around the boots, so the specks fly out from under the feet instead of through the figure.
	emission_shape = EMISSION_SHAPE_RING
	emission_ring_axis = Vector3.UP
	emission_ring_radius = 0.25
	emission_ring_inner_radius = 0.15
	emission_ring_height = 0.0
	direction = Vector3.UP
	spread = 70.0
	initial_velocity_min = 0.8
	initial_velocity_max = 1.6
	gravity = Vector3(0.0, -6.0, 0.0)
	color_ramp = Gradient.new()
	var draw := ShaderMaterial.new()
	draw.shader = Ambient.DRAW_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SIZE
	quad.material = draw
	mesh = quad


## Bursts at the world point at, in color from a ramp. The specks fade out on the dither as they fall.
func burst(at: Vector3, color: Color) -> void:
	var linear: Color = color.srgb_to_linear()
	color_ramp.colors = PackedColorArray([Color(linear, 1.0), Color(linear, 0.0)])
	position = at
	restart()
