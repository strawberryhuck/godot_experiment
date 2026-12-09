extends SceneTree
const VoxelWorld = preload("res://scripts/voxel_world.gd")
const Actor = preload("res://scripts/actor_controller.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	var w := VoxelWorld.new()
	w.generate()
	check(w.can_occupy(w.spawn,0,128.0/48.0),"Spawn must be clear")
	var a := Actor.new()
	a.reset(w.spawn)
	for i in range(240):
		a.tick(1.0/60.0,Vector2.RIGHT,false,5.6,w)
	check(a.p.x > w.spawn.x+15,"Spawn east route must be walkable")
	check(a.grounded and not a.swimming,"Bridge route must support actor")
	w.land.clear()
	w.bridges.clear()
	for y in range(2):
		for x in range(2):
			w.land[Vector2i(x,y)] = 0
			w.land[Vector2i(x+2,y)] = 2
	check(w.can_occupy(Vector2(1,1),0,2.666),"Two-cell actor fits")
	check(not w.can_occupy(Vector2(1.1,1),0,2.666),"Wall blocks overlap")
	w.bridges[Vector2i(0,0)] = 4
	check(w.can_occupy(Vector2(1,1),0,2.666),"High bridge clearance")
	check(not w.can_occupy(Vector2(1,1),2,2.666),"Bridge underside blocks body")
	print("Voxel regression failures: ",failures)
	quit(0 if failures == 0 else 1)
