extends SceneTree
const Elevation = preload("res://scripts/elevation_physics.gd")
const Controller = preload("res://scripts/player_controller.gd")
const PlayerAnimation = preload("res://scripts/player_animation.gd")

func _initialize() -> void:
	var failures := 0
	for c in [[ [0,64],70.0,60.0,64.0],[[0,64],60.0,70.0,Elevation.VOID],[[0,64],60.0,50.0,Elevation.VOID],[[0,64,128],140.0,0.0,128.0],[[],10.0,-10.0,Elevation.VOID]]:
		if Elevation.landing_height(c[0],c[1],c[2]) != c[3]:
			failures += 1
	var player := Controller.new()
	player.reset(Vector2.ZERO)
	var floor_at := func(_p: Vector2) -> Array: return [0]
	for direction in Controller.DIRS:
		player.reset(Vector2.ZERO)
		player.tick(0.01,direction,false,112.0,420.0,1000.0,floor_at)
		if player.facing != Controller.DIRS.find(direction) or absf(player.distance-1.12)>0.001:
			failures += 1
	var animation := PlayerAnimation.new()
	animation.advance(56.0,true,true)
	if animation.region(7) != Rect2(0,896,96,128):
		failures += 1
	print("Heightwalk failures: ",failures)
	quit(1 if failures else 0)
