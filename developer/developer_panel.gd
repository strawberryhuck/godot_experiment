extends CanvasLayer
var actors: Array
var panel: PanelContainer
var selector: OptionButton
var details: Label
func setup(items: Array) -> void:
	actors = items
	panel = PanelContainer.new()
	panel.position = Vector2(12,12)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	selector = OptionButton.new()
	column.add_child(selector)
	for actor in actors:
		selector.add_item(str(actor.name))
	details = Label.new()
	column.add_child(details)
	panel.hide()
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		panel.visible = not panel.visible
		get_viewport().set_input_as_handled()
func _process(_dt: float) -> void:
	if not is_instance_valid(panel) or not panel.visible or actors.is_empty(): return
	var actor = actors[selector.selected]
	details.text = "%s\nPosition: %s\nAttributes: %s\nSkills: %s\nFacing: %s | %s row %d\nGrounded: %s | Run atlas: %s" % [actor.activity, actor.position, actor.attributes, actor.skills, ["S","SW","W","NW","N","NE","E","SE"][actor.facing], "Idle" if actor.playing_idle else ("Run" if actor.playing_run else "Walk"), actor.animation_row(), actor.is_on_floor(), actor.run_texture != null]
