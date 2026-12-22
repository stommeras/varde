class_name Figure
extends Node3D
## The figure the player sees walking, built from spheres, capsules and boxes and drawn by
## figure.gdshader in the colors of Ramps.FIGURE. Legs swing from the hips and bend at the knees, and
## arms swing from the shoulders and bend at the elbows. Its feet stand on the node's position, or on
## ground where it is set, and it faces -z until face() turns it.

const SHADER: Shader = preload("res://player/figure.gdshader")
## The color of the parts terrain hides, the lightest step of a ramp in Ramps.FIGURE.
const SILHOUETTE: Ramps.FigurePart = Ramps.FigurePart.COAT
## World units from the soles to the crown of the head, with the beanie a little above. Every part is
## sized in units of it, so raising it scales the whole figure. At zoom 40, where one screen pixel is
## 0.052 units and the camera looks down at 45°, it draws the figure about 25 pixels tall and 12 wide.
const HEIGHT: float = 1.5
## The render layer of the figure's parts, apart from the rest of the world, so the lamp it holds
## can leave them out of its shadows. Carried at the side, the lamp hung beside the legs, and their
## shadows cut two wedges across its pool.
const LAYER: int = 2
## Cells walked per full walk cycle, a step with each foot. Raising it slows the legs against the
## ground. At 5 cells per second, 2.4 gives about 4 steps a second, and 3.4 would give 3. Legs that kept pace with the
## ground would need 7, and at 2 cells the steps looked fast and mechanical.
const CELLS_PER_CYCLE: float = 2.4
## World units the body drops at each footfall, when the legs are furthest apart, and rises from as
## they pass. Raising it makes the walk heavier and bouncier. At zoom 40 a pixel is 0.052 units, so
## 0.1 is a dip of about 2 pixels.
const BOB: float = 0.1
## Radians the body leans forward from the feet at full walking speed. Raising it makes the figure
## push harder into its walk.
const LEAN: float = 0.12
## Radians of lean on top of LEAN for each full walking speed past it, at a sprint. Raising it makes a
## sprint push harder forward.
const SPRINT_LEAN: float = 0.3
## World units from a hip to its knee, and from the knee to the ankle at the middle of the boot.
## A share of HEIGHT, so the legs scale with the figure. Changing the share alone would lift the
## feet off the ground or sink them, since the hips stay where they are.
const LEG: float = 0.16 * HEIGHT
## How far the legs swing forward and back from the hips, in radians. Raising it lengthens the stride.
const LEG_SWING: float = 0.55
## How far a knee bends as its leg swings forward, in radians.
const KNEE_BEND: float = 0.9
## How far the arms swing from the shoulders, against the legs, in radians.
const ARM_SWING: float = 0.6
## How far the elbows bend, in radians, standing and at the front of the swing.
const ELBOW_BEND: float = 0.25
## Radians the right arm reaches forward from the shoulder while it holds the lamp out. Raising it
## lifts the lamp toward the face. At 0.9 the lantern hangs at the waist, an arm's length in front.
const HOLD_SHOULDER: float = 0.9
## Radians the elbow bends while holding the lamp, which brings the forearm near level.
const HOLD_ELBOW: float = 0.6
## Radians the held arm sways with each step, a share of ARM_SWING's swing. Raising it makes the lamp
## bob more. At ARM_SWING the lamp swung wide at the side and its pool lurched with every step.
const HOLD_SWAY: float = 0.06
## World units the body drops at the deepest squat of a hop, before it leaves and as it lands, with
## the boots on the ground. Raising it makes the hop heavier. At zoom 40 0.15 is about 3 pixels.
const CROUCH: float = 0.15
## Radians the leading thigh swings forward while a hop rises, with its shin folded back by twice
## that. The other leg trails behind. Raising it tucks the knee higher.
const TUCK: float = 0.7
## Radians both arms swing forward and up while a hop rises, as if they threw the body up. Raising it
## lifts the hands toward the head.
const JUMP_ARMS: float = 2.3
## Radians the arms spread out to the sides as a hop falls, to keep balance. Raising it lifts them
## toward level.
const FALL_ARMS: float = 1.0
## Radians the legs reach forward and down for the ground as a hop falls, with the knees a little
## bent. Raising it reaches further ahead.
const FALL_REACH: float = 0.45

## The ground's height under the figure, as a function of a Vector2 offset from the node's position,
## x east and y south in world units. It returns world units above the node's position. Each foot
## lands on it, so on a slope the uphill knee bends and the body drops for the downhill foot. Without
## it the ground is flat.
var ground: Callable
## How deep the figure squats, from 0 standing to 1 at Hop's deepest. The feet stay on the ground.
var crouch: float = 0.0
## True while a hop holds the figure in the air, where it takes the jump or the fall pose instead of
## walking.
var airborne: bool = false
## Hop.rise() in the air, from 1 leaving the ground to -1 landing. The figure jumps while it is above
## 0 and falls below.
var rise: float = 0.0
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
## The oil lamp, hanging from the right hand. Lamp.lit takes it out, and the right arm holds it out
## in front while it is out.
var lamp := Lamp.new()
## Turns with the walking direction. The feet stand on its origin.
var _body := Node3D.new()
## Which way the figure faces, before the lean.
var _facing := Basis.IDENTITY
## Radians the body leans forward now.
var _lean: float = 0.0

## The ramps as a texture, one row per Ramps.FigurePart, built once for every figure.
static var _ramps: ImageTexture
## The silhouette pass every part shares, built once.
static var _silhouette: ShaderMaterial


func _init() -> void:
	add_child(_body)
	var u: float = HEIGHT
	var hip_y: float = 0.34 * u
	var leg: float = LEG
	# Torso and pack. The torso is flattened front to back, so the side view is slimmer than the front.
	var torso := _part(_capsule(0.13 * u, 0.36 * u), Ramps.FigurePart.COAT, _body, Vector3(0, 0.5 * u, 0))
	torso.scale = Vector3(1.0, 1.0, 0.75)
	_part(_box(Vector3(0.22, 0.24, 0.12) * u), Ramps.FigurePart.PACK, _body, Vector3(0, 0.52 * u, 0.13 * u))
	# The camera looks down at 45°, so it sees the top of the head more than the face. The cap is a
	# sphere a little higher and further back than the head, which shows only as a beanie on the crown
	# and leaves the face clear. A hemisphere over the whole crown hid the face down to the eyes.
	var head := _part(_sphere(0.15 * u), Ramps.FigurePart.SKIN, _body, Vector3(0, 0.83 * u, 0))
	(head.material_override as ShaderMaterial).set_shader_parameter("face", true)
	_part(_sphere(0.155 * u), Ramps.FigurePart.COAT, head, Vector3(0, 0.07 * u, 0.035 * u))
	for side: float in [-1.0, 1.0]:
		# Legs, each a thigh and a shin with a boot, hanging from a hip joint and a knee joint.
		var hip := _joint(_body, Vector3(side * 0.065 * u, hip_y, 0))
		_part(_capsule(0.05 * u, leg + 0.1 * u), Ramps.FigurePart.TROUSERS, hip, Vector3(0, -leg / 2.0, 0))
		var knee := _joint(hip, Vector3(0, -leg, 0))
		_part(_capsule(0.045 * u, leg + 0.09 * u), Ramps.FigurePart.TROUSERS, knee, Vector3(0, -leg / 2.0, 0))
		_part(_box(Vector3(0.09, 0.05, 0.14) * u), Ramps.FigurePart.BOOTS, knee, Vector3(0, -leg, -0.025 * u))
		_hips.append(hip)
		_knees.append(knee)
		# Arms, each an upper arm and a forearm with a hand, from a shoulder joint and an elbow joint.
		var arm: float = 0.12 * u
		var shoulder := _joint(_body, Vector3(side * 0.17 * u, 0.62 * u, 0))
		_part(_capsule(0.04 * u, arm + 0.08 * u), Ramps.FigurePart.COAT, shoulder, Vector3(0, -arm / 2.0, 0))
		var elbow := _joint(shoulder, Vector3(0, -arm, 0))
		_part(_capsule(0.037 * u, arm + 0.07 * u), Ramps.FigurePart.COAT, elbow, Vector3(0, -arm / 2.0, 0))
		_part(_sphere(0.04 * u), Ramps.FigurePart.SKIN, elbow, Vector3(0, -arm - 0.01 * u, 0))
		_shoulders.append(shoulder)
		_elbows.append(elbow)
		if side > 0.0:
			lamp.position = Vector3(0, -arm - 0.04 * u, 0)
			elbow.add_child(lamp)
	walk(0.0)


## Turns the figure to face direction, x east and y south.
func face(direction: Vector2) -> void:
	_facing = Basis.looking_at(Vector3(direction.x, 0.0, direction.y))
	_turn()


## Poses the limbs for walked cells into the walk cycle at pace, the share of full walking speed.
## Limbs swing, the body bobs and leans by pace, so a figure easing to a stop settles. A pace past 1,
## a sprint, leans further. A walked of 0 stands still.
func walk(walked: float, pace: float = 1.0) -> void:
	var phase: float = walked / CELLS_PER_CYCLE * TAU
	# Every pose in the cycle has a leg in the air or a knee bent, so standing still is its own pose.
	var standing: bool = walked == 0.0
	var amount: float = 0.0 if standing else clampf(pace, 0.0, 1.0)
	# The legs are furthest apart, and the hips lowest, at sin(phase) = ±1, once per step.
	_body.position.y = -BOB * absf(sin(phase)) * amount
	_lean = LEAN * amount + SPRINT_LEAN * (0.0 if standing else maxf(pace - 1.0, 0.0))
	_turn()
	for side: int in 2:
		# The two sides swing half a cycle apart, and each arm against the leg on its own side.
		var swing: float = sin(phase + side * PI) * amount
		_hips[side].rotation.x = swing * LEG_SWING
		# A knee bends while its foot swings forward, off the ground, and straightens as it lands.
		_knees[side].rotation.x = -KNEE_BEND * maxf(0.0, cos(phase + side * PI)) * amount
		_shoulders[side].rotation.x = -swing * ARM_SWING
		_elbows[side].rotation.x = ELBOW_BEND * (1.0 + maxf(0.0, -swing))
		_shoulders[side].rotation.z = 0.0
	if airborne:
		_fly()
	else:
		_reach_ground()
	# The right arm holds the lamp out from the moment it comes out. Easing it up with the light took
	# the quarter of a minute the light takes to fade in.
	var hold: float = 1.0 if lamp.lit > 0.0 else 0.0
	var sway: float = sin(phase + PI) * amount * HOLD_SWAY
	_shoulders[1].rotation.x = lerpf(_shoulders[1].rotation.x, HOLD_SHOULDER + sway, hold)
	_elbows[1].rotation.x = lerpf(_elbows[1].rotation.x, HOLD_ELBOW, hold)
	_shoulders[1].rotation.z = lerpf(_shoulders[1].rotation.z, 0.0, hold)
	# The lantern hangs straight down from the hand, whatever angle the arm and the lean give it.
	lamp.rotation.x = _lean - _shoulders[1].rotation.x - _elbows[1].rotation.x


## The pose in a hop, blended from the jump to the fall around the top of the arc.
func _fly() -> void:
	_body.position.y = 0.0
	var fall: float = smoothstep(0.3, -0.3, rise)
	for side: int in 2:
		var outward: float = -1.0 if side == 0 else 1.0
		var lead: bool = side == 0
		var jump_hip: float = TUCK if lead else -0.3 * TUCK
		var jump_knee: float = -2.0 * TUCK if lead else -1.2 * TUCK
		var fall_hip: float = FALL_REACH if lead else 0.3 * FALL_REACH
		_hips[side].rotation.x = lerpf(jump_hip, fall_hip, fall)
		_knees[side].rotation.x = lerpf(jump_knee, -FALL_REACH, fall)
		_shoulders[side].rotation.x = lerpf(JUMP_ARMS, 0.7, fall)
		_shoulders[side].rotation.z = outward * FALL_ARMS * fall
		_elbows[side].rotation.x = lerpf(ELBOW_BEND, 2.0 * ELBOW_BEND, fall)


## Where the ankle of the leg on side stands, 0 left and 1 right, in the figure's space.
func ankle(side: int) -> Vector3:
	return _body.transform * _hips[side].transform * _knees[side].transform * Vector3(0, -LEG, 0)


func _reach_ground() -> void:
	if not ground.is_valid():
		return
	var feet: Array[Vector3] = []
	var drop: float = 0.0
	for side: int in 2:
		var foot: Vector3 = ankle(side)
		var rise: float = ground.call(Vector2(foot.x, foot.z))
		feet.append(foot + Vector3(0.0, rise, 0.0))
		drop = minf(drop, rise)
	# A leg is straight at a footfall and can't reach further down, so the body drops to the lower foot.
	_body.position.y += drop - CROUCH * crouch
	for side: int in 2:
		# The body turns about y and leans about its x, so a vertical move stays in the leg's y-z plane.
		var reach: Vector3 = _body.transform.affine_inverse() * feet[side] - _hips[side].position
		var length: float = clampf(Vector2(reach.y, reach.z).length(), 0.001, 2.0 * LEG)
		# Two bones of the same length LEG make an isosceles triangle, with the thigh opened by bend
		# from the line hip to foot and the shin folded back by twice that.
		var bend: float = acos(length / (2.0 * LEG))
		_hips[side].rotation.x = atan2(-reach.z, -reach.y) + bend
		_knees[side].rotation.x = -2.0 * bend


## Hides the silhouette below the world height waterline, where the figure stands in water. A
## waterline of -INF shows all of it, as on dry land.
func wade(waterline: float) -> void:
	silhouette().set_shader_parameter("waterline", waterline)


# Rotating about the body's x axis by a negative angle tips its top toward -z, its front. The feet
# stand on the origin, so the body pivots on them.
func _turn() -> void:
	_body.basis = _facing * Basis(Vector3.RIGHT, -_lean)


## A joint under parent at position, which rotates the limb parts added under it.
func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


## Adds mesh under parent at position in the ramp of part.
func _part(mesh: Mesh, part: Ramps.FigurePart, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.layers = LAYER
	var material: ShaderMaterial = lit(part)
	material.next_pass = silhouette()
	instance.material_override = material
	parent.add_child(instance)
	return instance


## A material that lights a mesh in the ramp of part, as the figure's parts are lit.
static func lit(part: Ramps.FigurePart) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("ramps", ramps())
	material.set_shader_parameter("steps", Ramps.FIGURE[part].size())
	material.set_shader_parameter("part", part)
	return material


static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## The pass that draws the parts terrain hides in one flat color.
static func silhouette() -> ShaderMaterial:
	if _silhouette == null:
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = preload("res://player/silhouette.gdshader")
		_silhouette.set_shader_parameter("color", Ramps.FIGURE[SILHOUETTE][2])
	return _silhouette


## Ramps.FIGURE as a texture, one row per part with its steps from darkest on the left.
static func ramps() -> ImageTexture:
	if _ramps == null:
		_ramps = ImageTexture.create_from_image(Ramps.image(Ramps.FIGURE))
	return _ramps
