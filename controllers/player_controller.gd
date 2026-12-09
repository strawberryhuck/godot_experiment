extends RefCounted
func sample(_dt: float, gamepad_deadzone: float) -> Dictionary:
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): d.y -= 1
	if Input.is_physical_key_pressed(KEY_S): d.y += 1
	if Input.is_physical_key_pressed(KEY_A): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D): d.x += 1
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	var jump := Input.is_physical_key_pressed(KEY_SPACE)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad: int = pads[0]
		var stick := Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		var magnitude := stick.length()
		if magnitude > gamepad_deadzone and d == Vector2.ZERO:
			d = stick.normalized()*clampf((magnitude-gamepad_deadzone)/(1.0-gamepad_deadzone),0.0,1.0)
		sprint = sprint or Input.is_joy_button_pressed(pad,JOY_BUTTON_X)
		jump = jump or Input.is_joy_button_pressed(pad,JOY_BUTTON_A)
	return {"direction": d, "sprint": sprint, "jump": jump, "reset": Input.is_physical_key_pressed(KEY_R)}
