class_name WheelSteps
## Turns mouse wheel events into zoom steps, for the game camera and the map. A mouse sends one event
## for each notch, but a touchpad sends one every frame while the fingers move and often for a while
## after. So an event steps only when the wheel was quiet before it, or once REPEAT_MSEC has passed
## since the last step. The size of an event doesn't tell the two apart, since one notch has a factor
## of about 3.6 in Chrome, 0.9 in Firefox and 1 on the desktop, and a touchpad's cover the same range.

## Milliseconds without events after which the next one steps at once. It must be longer than a slow
## frame, or a touchpad steps every frame. Raising it drops more notches of a wheel turned fast.
const QUIET_MSEC: int = 80
## Milliseconds between steps while the events keep coming. Raising it zooms slower on a touchpad and
## on a wheel turned fast.
const REPEAT_MSEC: int = 300

static var _last_event: int = -REPEAT_MSEC
static var _last_step: int = -REPEAT_MSEC


## The zoom step event asks for at now, in milliseconds: 1 for in, -1 for out, and 0 for none. It
## remembers when events came, so call it once for each event.
static func step(event: InputEvent, now: int = Time.get_ticks_msec()) -> int:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return 0
	if button.button_index != MOUSE_BUTTON_WHEEL_UP and button.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return 0
	var quiet: bool = now - _last_event >= QUIET_MSEC
	_last_event = now
	if not quiet and now - _last_step < REPEAT_MSEC:
		return 0
	_last_step = now
	return 1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1
