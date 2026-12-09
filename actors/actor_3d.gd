extends CharacterBody3D
var player_scale: float = 2.0
var voxel_height: float = 0.5
var voxel_width: float = 1.0
var player_collision_radius: float = 0.5
var sprite_foot_padding: float = 7.0
var walk_frames_per_meter: float = 3.0
var direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
var sprite: Sprite3D
var visual_mesh: MeshInstance3D
var visual_material: ShaderMaterial
var visual_atlas: Texture2D
const DEPTH_SHADER = preload("res://actors/actor_depth.gdshader")
var spawn: Vector3
var previous_position: Vector3
var current_position: Vector3
var swimming: bool = false
const WATER_Y: float = -0.6
var jump_held: bool = false
var jump_buffer: float = 0.0
var coyote: float = 0.0
var facing: int = 0 # Logical S, SW, W, NW, N, NE, E, SE.
var idle_direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
const FACING_DEADZONE: float = 0.15
var elapsed: float = 0.0
@export_range(1.0, 24.0, 1.0) var idle_fps: float = 8.0
var walk_texture: Texture2D
var idle_texture: Texture2D
var playing_idle: bool = false
var playing_run: bool = false
var run_texture: Texture2D
var special_textures: Dictionary = {}
var special_rows: Dictionary = {"Jump": [0,1,2,3,4,5,6,7], "Fall": [0,1,2,3,4,5,6,7], "Swim": [0,1,2,3,4,5,6,7]}
var animation_state: String = "Walk"
var special_fps: float = 8.0
var run_direction_rows: Array[int] = [0,1,2,3,4,5,6,7]
var run_frames_per_meter: float = 3.0
var attributes: Dictionary = {"strength": 1.0, "endurance": 1.0}
var skills: Dictionary = {"athletics": 0.0, "swimming": 0.0}
var activity: String = "Idle"
var controller: RefCounted
func initialize() -> void:
	floor_snap_length = 0.12
	safe_margin = 0.005
	max_slides = 8
	floor_constant_speed = true
	floor_stop_on_slope = true
	var shape := CollisionShape3D.new()
	# Flat feet and a footprint smaller than a single voxel allow stair and bridge traversal.
	var body_shape := BoxShape3D.new()
	var diameter := minf(player_collision_radius * player_scale * 2.0, voxel_width * 0.7)
	body_shape.size = Vector3(diameter, 1.333 * player_scale, diameter)
	shape.shape = body_shape
	shape.position.y = body_shape.size.y * 0.5
	add_child(shape)
	sprite = Sprite3D.new()
	sprite.position.y = (0.6665 - sprite_foot_padding / 96.0) * player_scale
	sprite.pixel_size = player_scale/96.0
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.hframes = 8
	sprite.vframes = 8
	var tex := load_atlas("walk", "res://art/walk_smooth_8.png")
	if tex != null and tex.get_width() == 768 and tex.get_height() == 1024:
		walk_texture = tex
		sprite.texture = tex
		var run := load_atlas("run", "res://art/run_v001.png")
		if run != null and run.get_width() == 768 and run.get_height() == 1024:
			run_texture = run
		for state in ["Jump", "Fall", "Swim"]:
			var path := "res://art/%s_v001.png" % state.to_lower()
			var atlas := load_atlas(state.to_lower(), path)
			if atlas != null:
				special_textures[state] = atlas
		var idle := load_atlas("idle", "res://art/idle_v001.png")
		if idle != null and idle.get_width() == 768 and idle.get_height() == 1024:
			idle_texture = idle
			sprite.texture = idle_texture
			playing_idle = true
			animation_state = "Idle"
	else:
		sprite.hframes = 1
		sprite.vframes = 1
		sprite.position.y = 0.6665 * player_scale
		var img := Image.create(96,128,false,Image.FORMAT_RGBA8)
		img.fill(Color("d5c19a"))
		sprite.texture = ImageTexture.create_from_image(img)
	add_child(sprite)
	if sprite.hframes == 8:
		visual_mesh = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(player_scale, player_scale * 128.0 / 96.0)
		visual_mesh.mesh = quad
		visual_mesh.extra_cull_margin = player_scale * 4.0
		visual_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual_material = ShaderMaterial.new()
		visual_material.shader = DEPTH_SHADER
		visual_mesh.material_override = visual_material
		add_child(visual_mesh)
		sprite.hide()
	previous_position = position
	current_position = position
func simulate(dt: float, d: Vector2, sprint: bool, jump: bool, reset: bool = false) -> void:
	previous_position = current_position
	var speed := (4.4 if sprint else 2.8)*player_scale
	if swimming: speed *= 0.5
	var target := d.limit_length(1.0)*speed
	var rate := (32.0 if d == Vector2.ZERO else 24.0)*player_scale
	velocity.x = move_toward(velocity.x,target.x,rate*dt)
	velocity.z = move_toward(velocity.z,target.y,rate*dt)
	var pressed := jump
	if pressed and not jump_held: jump_buffer = 0.12
	else: jump_buffer = maxf(0.0,jump_buffer-dt)
	jump_held = pressed
	if is_on_floor():
		coyote = 0.10
		velocity.y = -0.5
	else:
		coyote = maxf(0.0,coyote-dt)
		velocity.y -= 12.0*player_scale*dt
	if jump_buffer > 0.0 and coyote > 0.0 and not swimming:
		velocity.y = 5.6*player_scale
		jump_buffer = 0.0
		coyote = 0.0
	# Water supports the actor at a submerged foot height; the capsule remains solid.
	var water_feet := WATER_Y - 0.45*player_scale
	if position.y <= water_feet and velocity.y <= 0.0:
		swimming = true
	if swimming:
		velocity.y = clampf((water_feet-position.y)*12.0,-3.0,3.0)
		if pressed and jump_buffer > 0.0:
			velocity.y = maxf(5.6*player_scale, sqrt(2.0 * 12.0 * player_scale * (WATER_Y - position.y + 3.0 * voxel_height)))
			swimming = false
			jump_buffer = 0.0
	var stepped := false
	if d.length() > FACING_DEADZONE:
		var horizontal := Vector3(velocity.x, 0, velocity.z) * dt
		if swimming:
			stepped = try_step(horizontal, maxf(voxel_height, WATER_Y - position.y + 2.0 * voxel_height + 0.6), true)
			if stepped: swimming = false
		elif is_on_floor() and velocity.y <= 0.0:
			stepped = try_step(horizontal, step_height(sprint))
	if stepped:
		# The complete swept step already consumed horizontal motion this tick.
		apply_floor_snap()
		coyote = 0.10
	else:
		move_and_slide()
	if swimming and is_on_floor() and position.y >= WATER_Y: swimming = false
	current_position = position
	if position.y < -5 or reset:
		position = spawn
		velocity = Vector3.ZERO
		swimming = false
		previous_position = spawn
		current_position = spawn
		jump_buffer = 0.0
		coyote = 0.0
	if sprite.hframes == 8:
		var motion := get_real_velocity()
		var planar := Vector2(motion.x,motion.z)
		if stepped:
			planar = Vector2(velocity.x, velocity.z)
		var moving := planar.length() > 0.15
		# Ignore tiny stick noise and preserve facing across animation transitions.
		facing = resolve_facing(d, facing)
		var next_state := "Walk"
		if swimming:
			next_state = "Swim"
		elif not is_on_floor() and not stepped and (velocity.y > 0.1 or coyote <= 0.0):
			next_state = "Jump" if velocity.y > 0.1 else "Fall"
		elif not moving and idle_texture != null:
			next_state = "Idle"
		elif moving and sprint and d.length() > FACING_DEADZONE and run_texture != null:
			next_state = "Run"
		if next_state in ["Jump", "Fall", "Swim"] and not special_textures.has(next_state):
			next_state = "Walk"
		if next_state != animation_state:
			animation_state = next_state
			elapsed = 0.0
			playing_idle = next_state == "Idle"
			playing_run = next_state == "Run"
			sprite.texture = special_textures.get(next_state, idle_texture if playing_idle else (run_texture if playing_run else walk_texture))
		if animation_state == "Jump":
			elapsed = minf(7.0, elapsed + dt * special_fps)
		elif animation_state in ["Fall", "Swim", "Idle"]:
			elapsed = fmod(elapsed + dt * (idle_fps if playing_idle else special_fps), 8.0)
		elif moving:
			elapsed = fmod(elapsed + dt * planar.length() * (run_frames_per_meter if playing_run else walk_frames_per_meter) / player_scale, 8.0)
		else:
			elapsed = 0.0
		sprite.frame = animation_row() * 8 + int(elapsed)

	activity = "Swimming" if swimming else ("Airborne" if not is_on_floor() else ("Sprinting" if sprint and d.length() > 0.0 else ("Walking" if d.length() > 0.0 else "Idle")))
	if d.length() > 0.0:
		var skill: String = "swimming" if swimming else "athletics"
		skills[skill] += get_real_velocity().length() * dt * 0.01
func update_visual(pitch: float) -> void:
	var interpolated := previous_position.lerp(current_position,Engine.get_physics_interpolation_fraction())
	# Do not visually interpolate through a ledge during an upward step.
	if current_position.y - previous_position.y > voxel_height * 0.5:
		interpolated.y = current_position.y
	var visual_height := (0.6665-sprite_foot_padding/96.0)*player_scale
	var camera_up := Vector3(0,cos(deg_to_rad(pitch)),-sin(deg_to_rad(pitch)))
	sprite.global_position = interpolated+camera_up*visual_height
	if visual_mesh != null:
		visual_mesh.global_position = sprite.global_position
		visual_material.set_shader_parameter("depth_slope", tan(deg_to_rad(pitch)))
		visual_material.set_shader_parameter("foot_offset", visual_height)
		if visual_atlas != sprite.texture:
			visual_atlas = sprite.texture
			visual_material.set_shader_parameter("atlas", visual_atlas)
		visual_material.set_shader_parameter("frame_cell", Vector2(sprite.frame % 8, floori(sprite.frame / 8.0)))

static func resolve_facing(direction: Vector2, previous: int) -> int:
	if direction.length() < FACING_DEADZONE:
		return previous
	return posmod(roundi(atan2(-direction.x, direction.y) / (PI / 4.0)), 8)
func animation_row() -> int:
	var rows: Array = special_rows.get(animation_state, idle_direction_rows if playing_idle else (run_direction_rows if playing_run else direction_rows))
	return clampi(rows[facing], 0, 7) if rows.size() == 8 else facing

func step_height(sprint: bool) -> float:
	return voxel_height * (2.0 if sprint else 1.0)

func try_step(motion: Vector3, max_rise: float, exiting_water: bool = false) -> bool:
	if motion.length_squared() < 0.000001:
		return false
	var start := global_transform
	var wall := KinematicCollision3D.new()
	if not test_move(start, motion, wall):
		return false
	if wall.get_normal().y > 0.7 or not (wall.get_collider() is StaticBody3D):
		return false
	# Sweep up, forward and down without moving the body until all checks pass.
	var lift := Vector3.UP * (max_rise + 0.05)
	if test_move(start, lift, null, safe_margin, false):
		return false
	var raised := start.translated(lift)
	if test_move(raised, motion, null, safe_margin, false):
		return false
	var ahead := raised.translated(motion)
	var landing := KinematicCollision3D.new()
	if not test_move(ahead, -lift - Vector3.UP * 0.05, landing):
		return false
	if landing.get_normal().y < 0.7 or not (landing.get_collider() is StaticBody3D):
		return false
	var destination := ahead.origin + landing.get_travel()
	var rise := destination.y - start.origin.y
	if exiting_water and destination.y < WATER_Y:
		return false
	if rise <= 0.025 or rise > max_rise + 0.015:
		return false
	# Commit the exact swept destination, not an untested vertical-only move.
	global_position = destination + Vector3.UP * 0.005
	velocity.y = -0.5
	return true

# Prefer the highest numbered compatible atlas, retaining the legacy fallback.
static func load_atlas(state: String, fallback: String) -> Texture2D:
	var best: Texture2D = null
	var best_version := -1
	for file in ResourceLoader.list_directory("res://art"):
		if not file.begins_with(state + "_v") or not file.ends_with(".png"):
			continue
		var version_text := file.trim_prefix(state + "_v").trim_suffix(".png")
		if not version_text.is_valid_int():
			continue
		var version := version_text.to_int()
		if version <= best_version:
			continue
		var candidate := load("res://art/" + file) as Texture2D
		if candidate != null and candidate.get_width() == 768 and candidate.get_height() == 1024:
			best = candidate
			best_version = version
	if best == null and ResourceLoader.exists(fallback):
		best = load(fallback) as Texture2D
	return best
