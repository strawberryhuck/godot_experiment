extends RefCounted
var p := Vector2.ZERO
var z := 0.0
var vz := 0.0
var grounded := true
var swimming := false
var jump_held := false
func reset(at: Vector2) -> void:
	p = at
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
	var delta := direction.normalized()*speed*dt*(0.5 if swimming else 1.0)
	var steps := maxi(1,ceili(delta.length()/0.1))
	for i in range(steps):
		for axis in [Vector2(delta.x/steps,0),Vector2(0,delta.y/steps)]:
			var next := p+axis
			if world.wall(next) <= maxf(z,0.0)+0.0001:
				p = next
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
		if vz <= 0.0:
			var landing: float = world.floor_below(p,old)
			if landing >= z:
				z = landing
				vz = 0.0
				grounded = true
			elif z < -0.15:
				z = -0.15
				vz = 0.0
				swimming = true
