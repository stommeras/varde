extends "res://tests/test_case.gd"

## Each test starts this many milliseconds after the last, so the wheel is quiet before it.
const APART: int = 10000

static var _start: int = 0


## A touchpad sends an event every frame, and each one used to zoom a full step.
func test_a_touchpad_swipe_zooms_a_few_steps() -> void:
	var times: Array = range(0, 600, 16)
	expect(_steps(times) == 2, "a swipe of %d events zoomed %d steps" % [times.size(), _steps(times)])


func test_every_notch_of_a_mouse_wheel_steps() -> void:
	expect(_steps([0, 100, 200, 300]) == 4, "a notch was dropped")


func test_the_wheel_steps_both_ways_and_ignores_the_rest() -> void:
	_start += APART
	expect(WheelSteps.step(_wheel(MOUSE_BUTTON_WHEEL_LEFT), _start) == 0, "a sideways scroll zoomed")
	expect(WheelSteps.step(_wheel(MOUSE_BUTTON_WHEEL_UP, false), _start) == 0, "a release zoomed")
	expect(WheelSteps.step(_wheel(MOUSE_BUTTON_WHEEL_UP), _start) == 1, "wheel up didn't zoom in")
	expect(WheelSteps.step(_wheel(MOUSE_BUTTON_WHEEL_DOWN), _start + APART / 2) == -1, "wheel down didn't zoom out")


func _steps(times: Array) -> int:
	_start += APART
	var steps: int = 0
	for time: int in times:
		steps += WheelSteps.step(_wheel(MOUSE_BUTTON_WHEEL_UP), _start + time)
	return steps


func _wheel(button: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event
