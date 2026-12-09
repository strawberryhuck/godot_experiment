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
	a.free()
	b.free()
	print("Actor state and command smoke tests passed")
	quit()
