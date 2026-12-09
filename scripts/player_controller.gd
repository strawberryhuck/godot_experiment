extends RefCounted

const Elevation = preload("res://scripts/elevation_physics.gd")
const DIRS := [Vector2(0,1), Vector2(-1,1), Vector2(-1,0), Vector2(-1,-1), Vector2(0,-1), Vector2(1,-1), Vector2(1,0), Vector2(1,1)]
const STEP := 16.0
const LAND_TOLERANCE := 8.0
const FOOT_HALF_WIDTH := 30.0
const FOOT_HALF_DEPTH := 6.0
var p := Vector2.ZERO
var target := Vector2.ZERO
var z := 0.0
var vz := 0.0
var grounded := true
var facing := 0
var moving := false
var jump_held := false
var distance := 0.0
var swimming := false
const SWIM_Z := -8.0

func reset(spawn: Vector2) -> void:
	p = spawn
	target = spawn
	z = 0.0
	vz = 0.0
	grounded = true
	moving = false
	distance = 0.0
	swimming = false
	jump_held = false

func tick(dt: float, direction: Vector2, jump: bool, speed: float, jump_speed: float, gravity: float, heights_at: Callable, solid_at: Callable = Callable()) -> void:
	if jump and not jump_held and grounded:
		vz = jump_speed
		grounded = false
	jump_held = jump
	if direction != Vector2.ZERO:
		facing = DIRS.find(direction)
	if p.is_equal_approx(target) and direction != Vector2.ZERO:
		target = p + direction * STEP
	var previous := p
	var next := p.move_toward(target, speed * dt * (0.5 if swimming else 1.0))
	if solid_at.is_valid() and next != p:
		var wall := float(solid_at.call(next))
		for offset in [Vector2(-FOOT_HALF_WIDTH,0),Vector2(FOOT_HALF_WIDTH,0),Vector2(0,-FOOT_HALF_DEPTH),Vector2(0,FOOT_HALF_DEPTH),Vector2(-FOOT_HALF_WIDTH,-FOOT_HALF_DEPTH),Vector2(FOOT_HALF_WIDTH,-FOOT_HALF_DEPTH),Vector2(-FOOT_HALF_WIDTH,FOOT_HALF_DEPTH),Vector2(FOOT_HALF_WIDTH,FOOT_HALF_DEPTH)]:
			wall = maxf(wall,float(solid_at.call(next+offset)))
		if wall > maxf(z, 0.0) + (LAND_TOLERANCE if not grounded and not swimming else 0.001):
			target = p
			next = p
	p = next
	distance = previous.distance_to(p)
	moving = distance > 0.001
	var heights: Array = heights_at.call(p)
	if swimming:
		if heights.has(0):
			swimming = false
			grounded = true
			z = 0.0
		else:
			return
	if grounded and not heights.has(roundi(z)):
		grounded = false
	if not grounded:
		var old_z := z
		vz -= gravity * dt
		z += vz * dt
		if vz <= 0.0:
			var landing := Elevation.landing_height(heights, old_z, z, LAND_TOLERANCE)
			if landing > Elevation.VOID:
				z = landing
				vz = 0.0
				grounded = true
			elif z <= SWIM_Z:
				z = SWIM_Z
				vz = 0.0
				swimming = true
