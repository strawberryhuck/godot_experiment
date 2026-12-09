extends Node3D
@export_range(0.25, 2.0, 0.05) var cell_size: float = 1.0
@export_range(0.1, 1.0, 0.05) var height_ratio: float = 0.25
const PALETTE: Array[String] = ["587f91","b9a482","a58266","91a878","537d64","a1a184","8c929e","e1e8eb","b39777"]
@export_range(0.1, 0.5, 0.025) var player_collision_radius: float = 0.5
@export_range(0.5, 3.0, 0.1) var player_scale: float = 2.0
var swimming: bool = false
const WATER_Y: float = -0.6
@export_range(0.0, 1.0, 0.05) var ambient_energy: float = 0.35
@export var camera_angle: float = 60.0
@export var camera_size: float = 28.0
@export var camera_zoom_min: float = 8.0
@export var camera_zoom_max: float = 80.0
@export var use_bitmap: bool = false
@export var walk_frames_per_meter: float = 3.0
@export var sprite_foot_padding: float = 7.0
@export var direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
var materials: Array[StandardMaterial3D] = []
var heights: Dictionary = {}
var player: CharacterBody3D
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
	player = CharacterBody3D.new()
	player.floor_snap_length = 0.12
	player.safe_margin = 0.005
	player.max_slides = 8
	player.floor_constant_speed = true
	player.floor_stop_on_slope = true
	add_child(player)
	player.position = spawn
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = player_collision_radius * player_scale
	capsule.height = 1.333 * player_scale
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	player.add_child(shape)
	sprite = Sprite3D.new()
	sprite.position.y = (0.6665 - sprite_foot_padding / 96.0) * player_scale
	sprite.pixel_size = player_scale/96.0
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.hframes = 8
	sprite.vframes = 8
	var tex := load("res://art/walk_smooth_8.png") as Texture2D if ResourceLoader.exists("res://art/walk_smooth_8.png") else null
	if tex != null and tex.get_width() == 768 and tex.get_height() == 1024:
		sprite.texture = tex
	else:
		sprite.hframes = 1
		sprite.vframes = 1
		sprite.position.y = 0.6665 * player_scale
		var img := Image.create(96,128,false,Image.FORMAT_RGBA8)
		img.fill(Color("d5c19a"))
		sprite.texture = ImageTexture.create_from_image(img)
	player.add_child(sprite)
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
	camera.size = lerpf(camera.size,camera_size,1.0-exp(-15.0*dt))
	var interpolated := previous_position.lerp(current_position,Engine.get_physics_interpolation_fraction())
	camera_target = camera_target.lerp(interpolated,1.0-exp(-18.0*dt))
	var visual_height := (0.6665-sprite_foot_padding/96.0)*player_scale
	var camera_up := Vector3(0,cos(deg_to_rad(camera_angle)),-sin(deg_to_rad(camera_angle)))
	sprite.global_position = interpolated+camera_up*visual_height
	update_camera()
func _physics_process(dt: float) -> void:
	previous_position = current_position
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): d.y -= 1
	if Input.is_physical_key_pressed(KEY_S): d.y += 1
	if Input.is_physical_key_pressed(KEY_A): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D): d.x += 1
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	var jump := Input.is_physical_key_pressed(KEY_SPACE)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad: int = pads[0]
		var stick := Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		var magnitude := stick.length()
		if magnitude > gamepad_deadzone and d == Vector2.ZERO:
			d = stick.normalized()*clampf((magnitude-gamepad_deadzone)/(1.0-gamepad_deadzone),0.0,1.0)
		sprint = sprint or Input.is_joy_button_pressed(pad,JOY_BUTTON_X)
		jump = jump or Input.is_joy_button_pressed(pad,JOY_BUTTON_A)
	var speed := (4.4 if sprint else 2.8)*player_scale
	if swimming: speed *= 0.5
	var target := d.limit_length(1.0)*speed
	var rate := (32.0 if d == Vector2.ZERO else 24.0)*player_scale
	player.velocity.x = move_toward(player.velocity.x,target.x,rate*dt)
	player.velocity.z = move_toward(player.velocity.z,target.y,rate*dt)
	var pressed := jump
	if pressed and not jump_held: jump_buffer = 0.12
	else: jump_buffer = maxf(0.0,jump_buffer-dt)
	jump_held = pressed
	if player.is_on_floor():
		coyote = 0.10
		player.velocity.y = 0.0
	else:
		coyote = maxf(0.0,coyote-dt)
		player.velocity.y -= 12.0*player_scale*dt
	if jump_buffer > 0.0 and coyote > 0.0:
		player.velocity.y = 5.6*player_scale
		jump_buffer = 0.0
		coyote = 0.0
	# Water supports the actor at a submerged foot height; the capsule remains solid.
	var water_feet := WATER_Y - 0.45*player_scale
	if player.position.y <= water_feet and player.velocity.y <= 0.0:
		swimming = true
	if swimming:
		player.velocity.y = clampf((water_feet-player.position.y)*12.0,-3.0,3.0)
		if pressed and jump_buffer > 0.0:
			player.velocity.y = 5.6*player_scale
			swimming = false
			jump_buffer = 0.0
	player.move_and_slide()
	if swimming and player.is_on_floor() and player.position.y >= WATER_Y: swimming = false
	current_position = player.position
	if player.position.y < -5 or Input.is_physical_key_pressed(KEY_R):
		player.position = spawn
		player.velocity = Vector3.ZERO
		swimming = false
		previous_position = spawn
		current_position = spawn
		camera_target = spawn
		jump_buffer = 0.0
		coyote = 0.0
	if sprite.hframes == 8:
		var motion := player.get_real_velocity()
		var planar := Vector2(motion.x,motion.z)
		var moving := planar.length() > 0.15
		if d.length_squared() > 0.0:
			facing = posmod(roundi(atan2(-d.x,d.y)/(PI/4.0)),8)
		if moving:
			if player.is_on_floor():
				elapsed += dt*planar.length()*walk_frames_per_meter/player_scale
		else:
			elapsed = 0.0
		var row: int = direction_rows[facing] if direction_rows.size() == 8 else facing
		sprite.frame = clampi(row,0,7)*8+(int(elapsed)%8 if moving else 0)
