extends "res://tests/test_case.gd"


func test_rises_to_its_height_and_lands() -> void:
	var hop := Hop.new()
	hop.press()
	var highest: float = 0.0
	var landings: int = 0
	for frame: int in 120:
		landings += 1 if hop.update(1.0 / 60.0) else 0
		highest = maxf(highest, hop.height())
	expect(absf(highest - Hop.HEIGHT) < 0.01, "the hop peaks at %.3f, not Hop.HEIGHT" % highest)
	expect(landings == 1, "one hop lands %d times" % landings)
	expect(hop.height() == 0.0 and not hop.airborne(), "the hop doesn't end on the ground")


## The figure squats on the ground before it leaves and again as it lands, and stands straight in
## the air.
func test_squats_before_takeoff_and_after_landing() -> void:
	var hop := Hop.new()
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS / 2.0)
	expect(hop.crouch() > 0.0 and hop.height() == 0.0, "the figure doesn't squat on the ground before it leaves")
	hop.update(Hop.TAKEOFF_SECONDS / 2.0 + Hop.AIR_SECONDS / 2.0)
	expect(hop.crouch() == 0.0 and hop.height() > 0.0, "the figure squats in the air")
	var landed: bool = hop.update(Hop.AIR_SECONDS / 2.0 + 0.01)
	expect(landed and hop.crouch() > 0.0 and hop.height() == 0.0, "the figure doesn't squat as it lands")
	hop.update(Hop.LAND_SECONDS)
	expect(hop.crouch() == 0.0, "the figure stays squatting after the landing")


## A press early in the air does nothing, but one in the last Hop.BUFFER_SECONDS before landing hops
## again as the feet touch down.
func test_buffers_a_press_just_before_landing() -> void:
	var early := Hop.new()
	early.press()
	early.update(Hop.TAKEOFF_SECONDS + 0.05)
	early.press()
	early.update(Hop.AIR_SECONDS)
	early.update(Hop.TAKEOFF_SECONDS)
	expect(not early.airborne(), "a press early in the air hops again")
	var late := Hop.new()
	late.press()
	late.update(Hop.TAKEOFF_SECONDS + Hop.AIR_SECONDS - Hop.BUFFER_SECONDS / 2.0)
	late.press()
	expect(late.update(Hop.BUFFER_SECONDS), "the buffered hop doesn't land first")
	late.update(Hop.TAKEOFF_SECONDS + 0.01)
	expect(late.airborne(), "a press just before landing doesn't hop again")


func test_a_press_while_landing_hops_again() -> void:
	var hop := Hop.new()
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS + Hop.AIR_SECONDS + 0.01)
	hop.press()
	hop.update(Hop.TAKEOFF_SECONDS)
	expect(hop.airborne(), "a press in the landing squat doesn't hop")
