extends SceneTree
const Actor = preload("res://actors/actor_3d.gd")
const AI = preload("res://controllers/ai_controller.gd")
func _initialize() -> void:
	var a := Actor.new()
	var b := Actor.new()
	a.skills["athletics"] = 5.0
	assert(b.skills["athletics"] == 0.0)
	var brain := AI.new()
	var command := brain.sample(0.1, 0.2)
	assert(command.has("direction") and command.has("jump") and command.has("sprint"))
	var directions := [Vector2.DOWN, Vector2(-1,1), Vector2.LEFT, Vector2(-1,-1), Vector2.UP, Vector2(1,-1), Vector2.RIGHT, Vector2(1,1)]
	for i in range(8):
		assert(Actor.resolve_facing(directions[i], 0) == i)
		assert(Actor.resolve_facing(Vector2.ZERO, i) == i)
		assert(Actor.resolve_facing(Vector2(0.01,0), i) == i)
		a.facing = i
		a.playing_run = false
		a.playing_idle = false
		assert(a.animation_row() == i)
		a.playing_idle = true
		assert(a.animation_row() == i)
		a.playing_idle = false
		a.playing_run = true
		assert(a.animation_row() == i)
	assert(is_equal_approx(a.step_height(false), 0.5))
	assert(is_equal_approx(a.step_height(true), 1.0))
	for state in ["Jump", "Fall", "Swim"]:
		a.animation_state = state
		for i in range(8):
			a.facing = i
			assert(a.animation_row() == i)
	a.free()
	b.free()
	print("Actor state and command smoke tests passed")
	quit()
