extends Node2D
const World = preload("res://scripts/voxel_world.gd")
const Actor = preload("res://scripts/actor_controller.gd")
const WorldProjection = preload("res://scripts/world_projection.gd")
@export var voxel_pixels := 48.0
@export_range(0.2,0.9,0.01) var camera_skew := 0.5
@export var height_skew_gain := 0.02
@export_range(0.5,2.0,0.05) var depth_multiplier := 1.5
@export var player_height := 128.0
@export var camera_zoom := 1.2
@export var walk_speed := 2.8
@export var run_speed := 4.4
@export var movement_test := false
@export var use_archipelago := true
@export_file("*.png") var map_path := "res://maps/world.png"
@export var horizon_y := 96
@export var sky_color := Color("8eb6ce")
@export var far_color := Color("7898ae")
@export var near_color := Color("627f91")
var world := World.new()
var player := Actor.new()
var projection := WorldProjection.new()
var camera := Vector2.ZERO
var wave_time := 0.0
var rows: Dictionary = {}
var row_cache: Dictionary = {}
const CACHE_UNIT := 24
const CACHE_WIDTH := 8
func _ready() -> void:
	if use_archipelago or movement_test: world.generate()
	else: world.load_bitmap(map_path)
	player.reset(world.spawn)
	camera = player.p
	for cell in world.land:
		add_row(cell,int(world.land[cell]),false)
	for cell in world.bridges:
		add_row(cell,int(world.bridges[cell]),true)
	build_row_cache()
func add_row(cell: Vector2i, level: int, bridge: bool) -> void:
	if not rows.has(cell.y): rows[cell.y] = []
	rows[cell.y].append([cell,level,bridge])
func _physics_process(dt: float) -> void:
	if Input.is_physical_key_pressed(KEY_R): player.reset(world.spawn)
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): d.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): d.y += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): d.y -= 1
	player.body_height = player_height/voxel_pixels
	player.tick(dt,d,Input.is_physical_key_pressed(KEY_SPACE),2.0*(run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed),world)
	camera = camera.lerp(player.p,1.0-exp(-7.0*dt))
	wave_time += dt
	queue_redraw()
# Cache unskewed row strips; projection scales them without rebaking.
func build_row_cache() -> void:
	row_cache.clear()
	for y in rows:
		var strips: Dictionary = {}
		for entry in rows[y]:
			var cell: Vector2i = entry[0]
			var level: int = entry[1]
			var bridge: bool = entry[2]
			var chunk := floori(float(cell.x)/CACHE_WIDTH)
			if not strips.has(chunk):
				var image := Image.create(CACHE_WIDTH*CACHE_UNIT,12*CACHE_UNIT,false,Image.FORMAT_RGBA8)
				image.fill(Color(0,0,0,0))
				strips[chunk] = image
			var img: Image = strips[chunk]
			var x := (cell.x-chunk*CACHE_WIDTH)*CACHE_UNIT
			var top := (10-level)*CACHE_UNIT
			var col := Color("b58b58") if bridge else Color(World.COLORS[level])
			if not bridge and world.bridges.has(cell) and int(world.bridges[cell]) > level:
				col = col.darkened(0.28)
			if not bridge and level > 0:
				var neighbor: int = world.land.get(cell+Vector2i.DOWN,-1)
				for h in range(maxi(0,neighbor+1),level+1):
					img.fill_rect(Rect2i(x,(11-h)*CACHE_UNIT,CACHE_UNIT,CACHE_UNIT),Color(World.COLORS[h]).darkened(0.32))
			elif bridge:
				img.fill_rect(Rect2i(x,top+CACHE_UNIT,CACHE_UNIT,12),col.darkened(0.35))
			img.fill_rect(Rect2i(x,top,CACHE_UNIT,CACHE_UNIT),col.darkened(0.12))
			img.fill_rect(Rect2i(x+1,top+1,CACHE_UNIT-1,CACHE_UNIT-1),col)
		row_cache[y] = []
		for chunk in strips:
			row_cache[y].append([chunk,ImageTexture.create_from_image(strips[chunk])])
func draw_cached_row(y: int, radius_x: int) -> void:
	for entry in row_cache.get(y,[]):
		var x: int = entry[0]*CACHE_WIDTH
		if x > camera.x+radius_x or x+CACHE_WIDTH < camera.x-radius_x: continue
		var rect := Rect2(projection.project(Vector2(x,y-10),0),Vector2(CACHE_WIDTH*voxel_pixels,12*voxel_pixels*projection.skew))
		draw_texture_rect(entry[1],rect,false)
func draw_actor() -> void:
	var feet := projection.project(player.p,player.z)
	var h := player_height
	if player.swimming:
		h *= 0.35
		feet.y += sin(wave_time*4.0)*3.0
	var body := actor_rect(feet,h)
	draw_rect(body,Color("efc66c"))
	draw_rect(body,Color("473d30"),false,1.0)
func draw_ridge(rate: float, color: Color, spacing: float, amplitude: float, base: float) -> void:
	var points := PackedVector2Array([Vector2(0,horizon_y)])
	var offset := camera.x * rate * camera_zoom
	var first := floori(offset / spacing) - 1
	for i in range(first, first + ceili(get_viewport_rect().size.x / spacing) + 4):
		var x := i * spacing - offset
		var y := clampf(base + sin(float(i)*2.37)*amplitude, 0.0, float(horizon_y))
		points.append(Vector2(x,y))
	points.append(Vector2(points[-1].x,horizon_y))
	points[0].x = points[1].x
	draw_colored_polygon(points,color)

func _draw() -> void:
	var view := get_viewport_rect().size
	var horizon := float(horizon_y)
	draw_rect(Rect2(0,horizon,view.x,view.y-horizon),Color("315b70"))
	for y in range(0,ceili((view.y-horizon)/42.0)+1):
		for x in range(ceili(view.x/90.0)+1):
			var at := Vector2(fposmod(x*90.0-camera.x*20.0+wave_time*8.0,view.x),horizon+fposmod(y*42.0-camera.y*12.0,view.y-horizon))
			draw_line(at,at+Vector2(20,0),Color(0.55,0.79,0.84,0.25),2.0)
	projection.scale_px = voxel_pixels
	projection.skew = clampf((1.0-camera_skew-maxf(player.z,0.0)*0.5*height_skew_gain)*depth_multiplier,0.2,1.0)
	var origin := Vector2(view.x*0.5,horizon+(view.y-horizon)*0.56)-projection.project(camera,0)*camera_zoom
	draw_set_transform(origin,0,Vector2.ONE*camera_zoom)
	var radius_x := ceili(view.x/(voxel_pixels*camera_zoom))+2
	var radius_y := ceili(view.y/(voxel_pixels*projection.skew*camera_zoom))+12
	for y in range(floori(camera.y)-radius_y,ceili(camera.y)+radius_y):
		for entry in rows.get(y,[]):
			if not entry[2]: continue
			var cell: Vector2i = entry[0]
			if absf(cell.x-camera.x)>radius_x or world.land.has(cell): continue
			if int(entry[1]) > 0:
				draw_rect(Rect2(projection.project(Vector2(cell),-0.3),Vector2(voxel_pixels,voxel_pixels*projection.skew)),Color(0.05,0.08,0.1,0.26))
	for y in range(floori(camera.y)-radius_y,ceili(camera.y)+radius_y):
		draw_cached_row(y,radius_x)
	draw_actor_shadow()
	draw_actor()
	draw_actor_occluders()
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,0,view.x,horizon),sky_color)
	draw_ridge(0.15,far_color,120.0,horizon*0.20,horizon*0.53)
	draw_ridge(0.40,near_color,86.0,horizon*0.13,horizon*0.82)
	draw_string(ThemeDB.fallback_font,Vector2(16,25),"HEIGHTWALK | FPS: %d | Z: %.2f m" % [Engine.get_frames_per_second(),player.z*0.5],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)

# Supporting and lower surfaces never paint over the actor.
# Only higher geometry on the camera-facing side can occlude it.
func draw_actor_occluders() -> void:
	var feet := projection.project(player.p,player.z)
	var body := actor_rect(feet,player_height)
	var size := Vector2(voxel_pixels,voxel_pixels*projection.skew)
	for y in range(floori(player.p.y),ceili(player.p.y)+12):
		if float(y+1) <= player.p.y: continue
		for entry in rows.get(y,[]):
			var cell: Vector2i = entry[0]
			var level: int = entry[1]
			var bridge: bool = entry[2]
			if float(level) <= player.z+0.0001: continue
			if absf(float(cell.x)+0.5-player.p.x) > 2.0: continue
			var pos := projection.project(Vector2(cell),level)
			var col := Color("b58b58") if bridge else Color(World.COLORS[level])
			if not bridge:
				var neighbor: int = world.land.get(cell+Vector2i.DOWN,-1)
				for h in range(maxi(0,neighbor+1),level+1):
					var face := Rect2(projection.project(Vector2(cell)+Vector2(0,1),h),size)
					if face.intersects(body):
						draw_rect(face,Color(World.COLORS[h]).darkened(0.32))
			else:
				var slab := Rect2(pos+Vector2(0,size.y),Vector2(size.x,size.y*0.12))
				if slab.intersects(body): draw_rect(slab,col.darkened(0.35))
			var top := Rect2(pos,size)
			if top.intersects(body):
				draw_rect(top,col)
				draw_rect(top,col.darkened(0.12),false,1.0)

func draw_actor_shadow() -> void:
	var floor_height: float = world.floor_below(player.p,player.z)
	if floor_height < -999.0: floor_height = -0.3
	var center := projection.project(player.p,floor_height)
	var points := PackedVector2Array()
	for i in range(32):
		var angle := TAU*float(i)/32.0
		points.append(center+Vector2(cos(angle)*voxel_pixels*0.84,sin(angle)*voxel_pixels*0.60*projection.skew))
	draw_colored_polygon(points,Color(0.08,0.10,0.12,0.32))

func actor_rect(feet: Vector2, height: float) -> Rect2:
	return Rect2(feet-Vector2(voxel_pixels,height),Vector2(voxel_pixels*2,height))
