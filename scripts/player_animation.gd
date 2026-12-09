extends RefCounted

const FRAME := Vector2(96,128)
const SHEET := Vector2(384,1024)
var phase := 0.0

func advance(distance: float, moving: bool, grounded: bool) -> void:
	if not grounded:
		return
	if moving:
		phase = fposmod(phase + distance / 14.0, 4.0)
	else:
		phase = 0.0

func region(facing: int) -> Rect2:
	return Rect2(Vector2(int(phase) * FRAME.x, facing * FRAME.y), FRAME)
