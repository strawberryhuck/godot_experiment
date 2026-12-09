extends Node3D
const Actor = preload("res://actors/actor_3d.gd")
const PlayerInput = preload("res://controllers/player_controller.gd")
const WanderInput = preload("res://controllers/ai_controller.gd")
const PanelScript = preload("res://developer/developer_panel.gd")
var actors: Array[Actor] = []
var panel: CanvasLayer
@export_range(0.25, 2.0, 0.05) var cell_size: float = 1.0
@export_range(0.1, 1.0, 0.05) var height_ratio: float = 0.5
const PALETTE: Array[String] = ["587f91","b9a482","a58266","91a878","537d64","a1a184","8c929e","e1e8eb","b39777"]
@export_range(0.1, 0.5, 0.025) var player_collision_radius: float = 0.5
@export_range(0.5, 3.0, 0.1) var player_scale: float = 2.0
var swimming: bool = false
const WATER_Y: float = -0.6
@export_range(0.0, 1.0, 0.05) var ambient_energy: float = 0.35
@export var camera_angle: float = 60.0
@export var camera_size: float = 8.0
@export var camera_zoom_min: float = 5.0
@export var camera_zoom_max: float = 80.0
@export var use_bitmap: bool = false
@export var walk_frames_per_meter: float = 3.0
@export var sprite_foot_padding: float = 7.0
@export var direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
@export var idle_direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
@export var run_direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
@export var run_frames_per_meter: float = 3.0
var materials: Array[StandardMaterial3D] = []
var heights: Dictionary = {}
var player: Actor
var camera: Camera3D
var sprite: Sprite3D
var spawn: Vector3 = Vector3(0,2,0)
var elapsed: float = 0.0
var facing: int = 0
var shadow: MeshInstance3D
var jump_held: bool = false
@export_range(0.0, 0.5, 0.05) var gamepad_deadzone: float = 0.2
var jump_buffer: float = 0.0
var coyote: float = 0.0
var camera_target: Vector3
var previous_position: Vector3
var current_position: Vector3
func _ready() -> void:
	for level in range(64):
		var lower := floori(level/8.0)
		var upper := mini(lower+1,7)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(PALETTE[lower]).lerp(Color(PALETTE[upper]),float(level%8)/8.0)
		mat.roughness = 1.0
		materials.append(mat)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(PALETTE[8])
	wood.roughness = 1.0
	materials.append(wood)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a3bbc7")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("dce7ed")
	env.environment.ambient_light_energy = ambient_energy
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	if use_bitmap: load_map()
	else: generate_map()
	build_world()
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("587f91", 0.72)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	make_box(Vector3(80,-0.65,80),Vector3(1024,0.1,1024),water,false)
	player = spawn_actor("Player", spawn, PlayerInput.new())
	if not use_bitmap:
		for cell in [Vector2i(77,80),Vector2i(83,80),Vector2i(69,76)]:
			var level: int = heights.get(cell,8)
			var at := Vector3((cell.x+0.5)*cell_size,(level-8)*cell_size*height_ratio+0.1,(cell.y+0.5)*cell_size)
			spawn_actor("Wanderer %d" % actors.size(), at, WanderInput.new())
	panel = PanelScript.new()
	add_child(panel)
	panel.setup(actors)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.size = camera_size
	add_child(camera)
	camera_target = player.position
	previous_position = player.position
	current_position = player.position
	update_camera()
func make_box(at: Vector3, size: Vector3, mat: StandardMaterial3D, solid: bool = true) -> void:
	var mesh := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = size
	mesh.mesh = geometry
	mesh.material_override = mat
	add_child(mesh)
	mesh.position = at
	if solid:
		var body := StaticBody3D.new()
		mesh.add_child(body)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
func load_map() -> void:
	var tex := load("res://maps/world.png") as Texture2D
	if tex == null:
		generate_map()
		return
	var img := tex.get_image()
	for z in range(img.get_height()):
		for x in range(img.get_width()):
			var key := img.get_pixel(x,z).to_html(false)
			var level: int = ["d8c297","86aa65","416c46","8b9665","8d8b86","edf1f3"].find(key)
			if key == "52785c" or key == "ffffff": level = 0
			if key == "88aa79": level = 1
			if key == "d0c49a": level = 2
			for dz in range(2):
				for dx in range(2):
					if level >= 0: heights[Vector2i(x*2+dx,z*2+dz)] = 8+level*8
			if key == "ffffff": spawn = Vector3((x*2+1)*cell_size,0.1,(z*2+1)*cell_size)
func generate_map() -> void:
	heights.clear()
	var noise := FastNoiseLite.new()
	noise.seed = 42817
	noise.frequency = 0.035
	var center := Vector2(80,80)
	var peak_max: float = -INF
	var peak_cell := Vector2i.ZERO
	for z in range(161):
		for x in range(161):
			var offset := Vector2(x,z)-center
			var radius := offset.length()
			var angle := offset.angle()
			var n := noise.get_noise_2d(x,z)
			var coast := 65.0+7.0*sin(angle*3.0)+5.0*cos(angle*5.0)+n*8.0
			var shore := 19.0+n*4.0
			var coast_distance := coast-radius
			var lake_distance := radius-shore
			var inland := minf(coast_distance,lake_distance)
			if inland < -8.0: continue
			var p := Vector2i(x,z)
			if inland < 0.0:
				heights[p] = clampi(floori(8.0+inland),0,7)
				continue
			var taper := smoothstep(0.0,22.0,inland)
			var hills := 22.0+9.0*n+5.0*sin(x*0.075+z*0.04)
			var north := 35.0*exp(-pow(Vector2(x-62,z-36).length()/15.0,2.0))
			var east := 27.0*exp(-pow(Vector2(x-124,z-65).length()/13.0,2.0))
			var relief := 8.0+taper*(hills+north+east)
			heights[p] = clampi(floori(relief),8,63)
			if relief > peak_max:
				peak_max = relief
				peak_cell = p
	# Normalize dry-land relief so the highest summit reaches the full range.
	for key in heights:
		var level: int = heights[key]
		if level >= 8:
			heights[key] = clampi(roundi(8.0+(level-8)*55.0/maxf(1.0,minf(63.0,floorf(peak_max))-8.0)),8,63)
	heights[peak_cell] = 63
	# Irregular islands with shallow shelves and low, rounded interiors.
	for island in [Vector3(80,80,5),Vector3(69,76,3.5),Vector3(89,87,4)]:
		var spec: Vector3 = island
		for z in range(floori(spec.y-spec.z-6),ceili(spec.y+spec.z+6)):
			for x in range(floori(spec.x-spec.z-6),ceili(spec.x+spec.z+6)):
				var offset := Vector2(x-spec.x,z-spec.y)
				var angle := offset.angle()
				var edge := spec.z+0.85*sin(angle*3.0+spec.x)+0.55*cos(angle*5.0)+noise.get_noise_2d(x,z)*1.2
				var inland := edge-offset.length()
				if inland < -4.0: continue
				var level := clampi(floori(8.0+inland*1.4),0,15)
				var p := Vector2i(x,z)
				heights[p] = maxi(heights.get(p,0),level)
	# Single-cell bridge paths; only replace submerged cells.
	for x in range(69,105):
		place_bridge_cell(Vector2i(x,80))
	for z in range(76,81):
		place_bridge_cell(Vector2i(69,z))
	for z in range(80,88):
		place_bridge_cell(Vector2i(89,z))
	var spawn_level: int = heights.get(Vector2i(80,80),8)
	spawn = Vector3(80.5*cell_size,(spawn_level-8)*cell_size*height_ratio+0.1,80.5*cell_size)
func place_bridge_cell(p: Vector2i) -> void:
	if heights.get(p,-1) < 8: heights[p] = -2
func build_world() -> void:
	# Batch identical column meshes by elevation, keeping native depth and shadows.
	var groups: Dictionary = {}
	for key in heights:
		var level: int = heights[key]
		if not groups.has(level): groups[level] = []
		groups[level].append(key)
	for key in groups:
		var level: int = key
		var top: float = 0.0 if level == -2 else (level-8)*cell_size*height_ratio
		var bottom: float = -0.125 if level == -2 else minf(-0.6,top-0.25)
		var geometry := BoxMesh.new()
		geometry.size = Vector3(cell_size,top-bottom,cell_size)
		geometry.material = materials[64 if level == -2 else clampi(level,0,63)]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = geometry
		var cells: Array = groups[level]
		batch.instance_count = cells.size()
		for i in range(cells.size()):
			var p: Vector2i = cells[i]
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3((p.x+0.5)*cell_size,(top+bottom)*0.5,(p.y+0.5)*cell_size)))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		add_child(instance)
	build_merged_collision()
func build_merged_collision() -> void:
	var visited: Dictionary = {}
	var body := StaticBody3D.new()
	add_child(body)
	for key in heights:
		var p: Vector2i = key
		if visited.has(p): continue
		var level: int = heights[p]
		var width: int = 1
		var depth: int = 1
		while heights.get(p+Vector2i(width,0),-999) == level and not visited.has(p+Vector2i(width,0)):
			width += 1
		while true:
			var valid: bool = true
			for x in range(width):
				var q := p+Vector2i(x,depth)
				if heights.get(q,-999) != level or visited.has(q):
					valid = false
					break
			if not valid: break
			depth += 1
		for z in range(depth):
			for x in range(width):
				visited[p+Vector2i(x,z)] = true
		var top: float = 0.0 if level == -2 else (level-8)*cell_size*height_ratio
		var bottom: float = -0.125 if level == -2 else minf(-0.6,top-0.25)
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width*cell_size,top-bottom,depth*cell_size)
		collider.shape = box
		collider.position = Vector3((p.x+width*0.5)*cell_size,(top+bottom)*0.5,(p.y+depth*0.5)*cell_size)
		body.add_child(collider)
func update_camera() -> void:
	var pitch := deg_to_rad(camera_angle)
	var target := camera_target+Vector3(0,0.5*player_scale,0)
	var distance := maxf(32.0,camera.size)
	camera.position = target+Vector3(0,sin(pitch)*distance,cos(pitch)*distance)
	camera.look_at(target,Vector3.UP)
func _unhandled_input(event: InputEvent) -> void:
	var zoom_factor: float = 1.0
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_factor = 1.0/1.15
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_factor = 1.15
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]: zoom_factor = 1.0/1.15
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]: zoom_factor = 1.15
	if zoom_factor != 1.0:
		camera_size = clampf(camera_size*zoom_factor,camera_zoom_min,camera_zoom_max)
		get_viewport().set_input_as_handled()
func _process(dt: float) -> void:
	if not is_instance_valid(player): return
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var zoom_out := maxf(0.0, Input.get_joy_axis(pads[0], JOY_AXIS_TRIGGER_LEFT))
		var zoom_in := maxf(0.0, Input.get_joy_axis(pads[0], JOY_AXIS_TRIGGER_RIGHT))
		var zoom_input := zoom_out - zoom_in
		if absf(zoom_input) > 0.1:
			camera_size = clampf(camera_size * exp(zoom_input * 1.8 * dt), camera_zoom_min, camera_zoom_max)
	camera.size = lerpf(camera.size,camera_size,1.0-exp(-15.0*dt))
	var interpolated := previous_position.lerp(current_position,Engine.get_physics_interpolation_fraction())
	camera_target = camera_target.lerp(interpolated,1.0-exp(-18.0*dt))
	for actor in actors:
		actor.update_visual(camera_angle)
	update_camera()
func spawn_actor(label: String, at: Vector3, brain: RefCounted) -> Actor:
	var actor := Actor.new()
	actor.name = label
	actor.player_scale = player_scale
	actor.voxel_height = cell_size * height_ratio
	actor.voxel_width = cell_size
	actor.player_collision_radius = player_collision_radius
	actor.sprite_foot_padding = sprite_foot_padding
	actor.walk_frames_per_meter = walk_frames_per_meter
	actor.direction_rows = direction_rows.duplicate()
	actor.idle_direction_rows = idle_direction_rows.duplicate()
	actor.run_direction_rows = run_direction_rows.duplicate()
	actor.run_frames_per_meter = run_frames_per_meter
	actor.controller = brain
	add_child(actor)
	actor.position = at
	actor.spawn = at
	actor.initialize()
	actors.append(actor)
	return actor
func _physics_process(dt: float) -> void:
	for actor in actors:
		var command: Dictionary = actor.controller.sample(dt, gamepad_deadzone)
		actor.simulate(dt, command.direction, command.sprint, command.jump, command.reset)
	previous_position = player.previous_position
	current_position = player.current_position
	if Input.is_physical_key_pressed(KEY_R):
		camera_target = spawn
