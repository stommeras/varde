extends "res://tests/test_case.gd"


## The shader reads every part's ramp from one texture as wide as the first ramp.
func test_figure_ramps_have_the_same_steps() -> void:
	var steps: int = Ramps.FIGURE[Ramps.FigurePart.SKIN].size()
	for part: Ramps.FigurePart in Ramps.FigurePart.values():
		expect(Ramps.FIGURE.has(part) and Ramps.FIGURE[part].size() == steps, "part %d has no ramp of %d steps" % [part, steps])


func test_stands_straight_and_swings_its_legs_apart() -> void:
	var figure := Figure.new()
	figure.walk(0.0)
	for side: int in 2:
		expect(figure._hips[side].rotation.x == 0.0 and figure._knees[side].rotation.x == 0.0, "standing bends leg %d" % side)
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0)
	expect(figure._hips[0].rotation.x > 0.0 and figure._hips[1].rotation.x < 0.0, "a quarter cycle in, the legs don't swing apart")
	expect(figure._shoulders[0].rotation.x < 0.0, "an arm doesn't swing against the leg on its side")
	figure.free()


## The figure's front is -z, so facing east turns it toward +x.
func test_faces_the_walking_direction() -> void:
	var figure := Figure.new()
	figure.face(Vector2.RIGHT)
	expect((-figure._body.basis.z).is_equal_approx(Vector3.RIGHT), "facing east points the figure along %s" % -figure._body.basis.z)
	figure.free()


## The hips are lowest with the legs furthest apart, and the body leans by the share of full speed.
func test_bobs_and_leans_with_pace() -> void:
	var figure := Figure.new()
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0, 1.0)
	expect(figure._body.position.y < 0.0, "the body doesn't drop at a footfall")
	expect(figure._body.basis.y.z < 0.0, "the body doesn't lean toward its front")
	var full_lean: float = figure._lean
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0, 0.5)
	expect(is_equal_approx(figure._lean, full_lean / 2.0), "half pace doesn't lean half as far")
	figure.walk(0.0)
	expect(figure._body.position.y == 0.0 and figure._lean == 0.0, "standing still doesn't stand upright")
	figure.free()


func test_leans_further_when_sprinting() -> void:
	var figure := Figure.new()
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0, 1.0)
	var walking: float = figure._lean
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0, Player.SPRINT)
	expect(figure._lean > walking, "a sprint leans no further than a walk")
	figure.free()


## On a slope each boot lands as high above the ground under it as it would on flat ground.
func test_feet_follow_the_ground_on_a_slope() -> void:
	for heading: Vector2 in [Vector2.UP, Vector2.RIGHT]:
		_check_feet_on_slope(heading)


func _check_feet_on_slope(heading: Vector2) -> void:
	var flat := Figure.new()
	var sloped := Figure.new()
	flat.face(heading)
	sloped.face(heading)
	sloped.ground = func(offset: Vector2) -> float: return offset.dot(heading) * tan(PI / 6.0)
	for walked: float in [0.0, Figure.CELLS_PER_CYCLE / 4.0, Figure.CELLS_PER_CYCLE * 0.4]:
		flat.walk(walked)
		sloped.walk(walked)
		for side: int in 2:
			var want: float = flat.ankle(side).y
			var foot: Vector3 = sloped.ankle(side)
			var above: float = foot.y - sloped.ground.call(Vector2(foot.x, foot.z))
			expect(absf(above - want) < 0.001, "facing %s at %.2f cells foot %d stands %.3f above the slope, not %.3f" % [heading, walked, side, above, want])
	flat.free()
	sloped.free()


func test_squats_with_its_feet_on_the_ground() -> void:
	var standing := Figure.new()
	var squatting := Figure.new()
	for figure: Figure in [standing, squatting]:
		figure.ground = func(_offset: Vector2) -> float: return 0.0
	squatting.crouch = 1.0
	standing.walk(0.0)
	squatting.walk(0.0)
	expect(squatting._body.position.y < standing._body.position.y, "a squat doesn't lower the body")
	for side: int in 2:
		expect(squatting._knees[side].rotation.x < 0.0, "a squat doesn't bend knee %d" % side)
		expect(absf(squatting.ankle(side).y - standing.ankle(side).y) < 0.001, "a squat lifts foot %d off the ground" % side)
	standing.free()
	squatting.free()


func test_jumps_with_its_arms_up_and_falls_with_them_out() -> void:
	var figure := Figure.new()
	figure.ground = func(_offset: Vector2) -> float: return -1.0
	figure.airborne = true
	figure.rise = 1.0
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0)
	var tucked: float = figure.ankle(0).y
	expect(figure._knees[0].rotation.x < -1.0, "the leading knee doesn't tuck as the hop rises")
	for side: int in 2:
		expect(figure._shoulders[side].rotation.x > 1.0, "arm %d doesn't swing up as the hop rises" % side)
		expect(figure.ankle(side).y > -0.5, "foot %d reaches for the ground in the air" % side)
	figure.rise = -1.0
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0)
	expect(figure.ankle(0).y < tucked, "the leading foot doesn't reach down as the hop falls")
	for side: int in 2:
		expect(absf(figure._shoulders[side].rotation.z) > 0.5, "arm %d doesn't spread as the hop falls" % side)
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0)
	figure.airborne = false
	figure.walk(Figure.CELLS_PER_CYCLE / 4.0)
	expect(figure._shoulders[0].rotation.z == 0.0, "the arm stays spread after landing")
	figure.free()
