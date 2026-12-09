extends RefCounted

const Elevation = preload("res://scripts/elevation_physics.gd")
const DIRS := [Vector2(0,1), Vector2(-1,1), Vector2(-1,0), Vector2(-1,-1), Vector2(0,-1), Vector2(1,-1), Vector2(1,0), Vector2(1,1)]
const STEP := 16.0
var p := Vector2.ZERO
var target := Vector2.ZERO
var z := 0.0
var vz := 0.0
var grounded := true
var facing := 0
var moving := false
var jump_held := false
var distance := 0.0

func reset(spawn: Vector2) -> void:
	p = spawn
	target = spawn
	z = 0.0
	vz = 0.0
	grounded = true
	moving = false
	distance = 0.0

func tick(dt: float, direction: Vector2, jump: bool, speed: float, jump_speed: float, gravity: float, heights_at: Callable) -> void:
	if jump and not jump_held and grounded:
		vz = jump_speed
		grounded = false
	jump_held = jump
	if p.is_equal_approx(target) and direction != Vector2.ZERO:
		target = p + direction * STEP
		facing = DIRS.find(direction)
	var previous := p
	p = p.move_toward(target, speed * dt)
	distance = previous.distance_to(p)
	moving = distance > 0.001
	var heights: Array = heights_at.call(p)
	if grounded and not heights.has(roundi(z)):
		grounded = false
	if not grounded:
		var old_z := z
		vz -= gravity * dt
		z += vz * dt
		if vz <= 0.0:
			var landing := Elevation.landing_height(heights, old_z, z)
			if landing > Elevation.VOID:
				z = landing
				vz = 0.0
				grounded = true
