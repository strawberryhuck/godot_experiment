extends SceneTree
const World = preload("res://scripts/voxel_world.gd")
const Actor = preload("res://scripts/actor_controller.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	var w := World.new()
	w.land[Vector2i(0,0)] = 0
	w.land[Vector2i(1,0)] = 1
	check(w.can_occupy(Vector2(0.5,0.5),0,1.333),"Exact cell fits")
	check(not w.can_occupy(Vector2(0.6,0.5),0,1.333),"Side wall blocks overlap")
	check(w.can_occupy(Vector2(1.5,0.5),1,1.333),"Hill top is walkable")
	w.bridges[Vector2i(0,0)] = 2
	check(w.can_occupy(Vector2(0.5,0.5),0,1.333),"Walk under high bridge")
	check(not w.can_occupy(Vector2(0.5,0.5),1,1.333),"Bridge underside blocks body")
	check(is_equal_approx(w.ceiling_above(Vector2(0.5,0.5),1.333),1.88),"Bridge ceiling")
	var a := Actor.new()
	a.reset(Vector2(1.5,0.5))
	a.z = 1
	for i in range(120):
		a.tick(1.0/60,Vector2(-1,1),false,2.8,w)
	check(a.p.y > 1.5,"Diagonal corner permits movement")
	check(a.swimming,"Fall into ocean enters swim state")
	print("Voxel regression failures: ",failures)
	quit(0 if failures == 0 else 1)
