extends "res://tests/test_case.gd"

const FRAME: float = 1.0 / 60.0


## Runs a pressed hop over ground that changes by slope world units a second, and returns the seconds
## it spent in the air and the highest it rose above the ground.
func _fly(slope: float) -> Vector2:
	var hop := Hop.new()
	hop.press()
	var ground: float = 0.0
	var air: float = 0.0
	var highest: float = 0.0
	for frame: int in 600:
		ground += slope * FRAME
		if hop.update(FRAME, ground):
			break
		air += FRAME if hop.airborne() else 0.0
		highest = maxf(highest, hop.height())
	return Vector2(air, highest)


func _until_landed(hop: Hop) -> void:
	for frame: int in 600:
		if hop.update(FRAME, 0.0):
			return


func test_rises_to_its_height_and_lands_on_flat_ground() -> void:
	var flight: Vector2 = _fly(0.0)
	expect(absf(flight.y - Hop.HEIGHT) < 0.01, "the hop peaks at %.3f, not Hop.HEIGHT" % flight.y)
	expect(absf(flight.x - Hop.AIR_SECONDS) < 2.0 * FRAME, "the hop is in the air %.3f s, not Hop.AIR_SECONDS" % flight.x)


func test_lands_sooner_uphill_and_later_downhill() -> void:
	var flat: float = _fly(0.0).x
	var uphill: float = _fly(1.0).x
	var downhill: float = _fly(-1.0).x
	expect(uphill < flat - 0.03, "uphill the hop is in the air %.3f s, flat %.3f s" % [uphill, flat])
	expect(downhill > flat + 0.03, "downhill the hop is in the air %.3f s, flat %.3f s" % [downhill, flat])


func test_ground_rising_past_the_feet_carries_them_up() -> void:
	var hop := Hop.new()
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS + FRAME, 0.0)
	hop.update(FRAME, 2.0)
	expect(hop.height() >= 0.0, "the feet are %.3f under the ground" % hop.height())


func test_rises_then_falls() -> void:
	var hop := Hop.new()
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS + FRAME, 0.0)
	expect(hop.rise() > 0.9, "the hop leaves at a rise of %.2f, not 1" % hop.rise())
	hop.update(Hop.AIR_SECONDS * 0.85, 0.0)
	expect(hop.rise() < -0.5, "late in the hop the rise is %.2f, not falling" % hop.rise())


func test_squats_before_takeoff_and_after_landing() -> void:
	var hop := Hop.new()
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS / 2.0, 0.0)
	expect(hop.crouch() > 0.0 and hop.height() == 0.0, "the figure doesn't squat on the ground before it leaves")
	hop.update(Hop.TAKEOFF_SECONDS / 2.0 + Hop.AIR_SECONDS / 2.0, 0.0)
	expect(hop.crouch() == 0.0 and hop.height() > 0.0, "the figure squats in the air")
	_until_landed(hop)
	expect(hop.crouch() > 0.0 and hop.height() == 0.0, "the figure doesn't squat as it lands")
	hop.update(Hop.LAND_SECONDS, 0.0)
	expect(hop.crouch() == 0.0, "the figure stays squatting after the landing")


func test_buffers_a_press_just_before_landing() -> void:
	var early := Hop.new()
	early.press()
	early.update(Hop.TAKEOFF_SECONDS + 0.05, 0.0)
	early.press()
	_until_landed(early)
	early.update(Hop.TAKEOFF_SECONDS + FRAME, 0.0)
	expect(not early.airborne(), "a press early in the air hops again")
	var late := Hop.new()
	late.press()
	late.update(Hop.TAKEOFF_SECONDS + Hop.AIR_SECONDS - Hop.BUFFER_SECONDS / 2.0, 0.0)
	late.press()
	_until_landed(late)
	late.update(Hop.TAKEOFF_SECONDS + FRAME, 0.0)
	expect(late.airborne(), "a press just before landing doesn't hop again")


func test_a_press_while_landing_hops_again() -> void:
	var hop := Hop.new()
	hop.press()
	_until_landed(hop)
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS + FRAME, 0.0)
	expect(hop.airborne(), "a press in the landing squat doesn't hop")
