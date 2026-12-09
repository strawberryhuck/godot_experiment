extends RefCounted
var p := Vector2.ZERO
var z := 0.0
var vz := 0.0
var grounded := true
var swimming := false
var jump_held := false
var velocity := Vector2.ZERO
var acceleration := 24.0
var friction := 32.0
var body_height := 128.0/96.0
func reset(at: Vector2) -> void:
	p = at
	velocity = Vector2.ZERO
	z = 0.0
	vz = 0.0
	grounded = true
	swimming = false
	jump_held = false
func tick(dt: float, direction: Vector2, jump: bool, speed: float, world: RefCounted) -> void:
	if jump and not jump_held and grounded:
		vz = 5.6
		grounded = false
	jump_held = jump
	var desired := direction.normalized()*speed*(0.5 if swimming else 1.0)
	velocity = velocity.move_toward(desired,(friction if direction == Vector2.ZERO else acceleration)*dt)
	var delta := velocity*dt
	var steps := maxi(1,ceili(delta.length()/0.1))
	for i in range(steps):
		for axis in [Vector2(delta.x/steps,0),Vector2(0,delta.y/steps)]:
			var next: Vector2 = p+Vector2(axis)
			if world.can_occupy(next,z,body_height,swimming):
				p = next
			else:
				if Vector2(axis).x != 0.0: velocity.x = 0.0
				if Vector2(axis).y != 0.0: velocity.y = 0.0
	var floor_height: float = world.floor_below(p,z)
	if swimming:
		if floor_height >= 0.0 or world.floor_below(p,0.0) == 0.0:
			z = 0.0
			swimming = false
			grounded = true
		else: return
	if grounded and absf(floor_height-z)>0.0001: grounded = false
	if not grounded:
		var old := z
		vz -= 12.0*dt
		z += vz*dt
		if vz > 0.0:
			var ceiling: float = world.ceiling_above(p,old+body_height)
			if z+body_height >= ceiling:
				z = ceiling-body_height
				vz = 0.0
		if vz <= 0.0:
			var landing: float = world.floor_below(p,old)
			if landing >= z and landing > -999.0:
				z = landing
				vz = 0.0
				grounded = true
			elif z < -0.15:
				z = -0.15
				vz = 0.0
				swimming = true
