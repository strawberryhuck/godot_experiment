extends RefCounted
var scale_px := 96.0
var skew := 0.5
func project(p: Vector2, z: float) -> Vector2:
	return Vector2(p.x,p.y*skew-z*skew)*scale_px
