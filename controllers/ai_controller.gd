extends RefCounted
var remaining: float = 0.0
var direction := Vector2.ZERO
var sprint: bool = false
var jump: bool = false
func sample(dt: float, _deadzone: float) -> Dictionary:
	remaining -= dt
	if remaining <= 0.0:
		remaining = randf_range(0.8, 3.0)
		direction = Vector2.from_angle(randf_range(0.0, TAU)) if randf() > 0.2 else Vector2.ZERO
		sprint = randf() < 0.2
		jump = randf() < 0.3
	return {"direction": direction, "sprint": sprint, "jump": jump, "reset": false}
