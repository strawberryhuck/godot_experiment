extends Node2D

@export var sprite_sheet: Texture2D
@export_range(32, 144, 16) var horizon_y := 96

@export var sky_color := Color("8eb6ce")
@export var far_color := Color("7898ae")
@export var near_color := Color("627f91")

@export var walk_speed := 112.0
@export var run_speed := 192.0
@export var jump_speed := 420.0
@export var gravity := 1000.0
const Controller = preload("res://scripts/player_controller.gd")
const PlayerAnimation = preload("res://scripts/player_animation.gd")
var player := Controller.new()
var animation := PlayerAnimation.new()
@export var movement_test := false
const DIRS := [Vector2(0,1), Vector2(-1,1), Vector2(-1,0), Vector2(-1,-1), Vector2(0,-1), Vector2(1,-1), Vector2(1,0), Vector2(1,1)]
@export_file("*.png") var map_path := "res://maps/world.png"
@export_range(0.75, 2.5, 0.05) var camera_zoom := 1.5
@export var follow_rate := 7.0
const TILE := 32
const PALETTE := {"52785c":[0], "88aa79":[0,64], "d0c49a":[0,64,128], "b58b58":[64], "d9a76a":[64,128], "709c9b":[64], "ffffff":[0]}
const COLORS := {0:Color("52785c"),64:Color("88aa79"),128:Color("d0c49a")}
var cells: Dictionary = {}
var map_size := Vector2i.ZERO
var spawn := Vector2(272,784)
var camera := Vector2.ZERO
var wave_time := 0.0

func _ready() -> void:
	if movement_test:
		load_test_world()
	else:
		load_world()
	reset()
	camera = player.p
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite_sheet == null and ResourceLoader.exists("res://art/player.png"):
		sprite_sheet = load("res://art/player.png")
	if sprite_sheet != null and sprite_sheet.get_size() != Vector2(192,512):
		push_warning("Expected a 192 x 512 sprite sheet; using placeholder.")
		sprite_sheet = null

func load_test_world() -> void:
	cells.clear()
	map_size = Vector2i(24,16)
	spawn = Vector2(112,240)
	for y in range(3,13):
		for x in range(2,10):
			cells[Vector2i(x,y)] = "52785c" if x < 6 else "88aa79"
	for x in range(10,14):
		cells[Vector2i(x,7)] = "b58b58"
	for y in range(4,11):
		for x in range(14,21):
			cells[Vector2i(x,y)] = "88aa79" if x < 17 else "d0c49a"

func heights_at(at: Vector2) -> Array:
	var cell := Vector2i(floori(at.x/TILE),floori(at.y/TILE))
	return PALETTE[cells[cell]] if cells.has(cell) else []

func solid_at(at: Vector2) -> float:
	var cell := Vector2i(floori(at.x/TILE),floori(at.y/TILE))
	if not cells.has(cell):
		return 0.0
	match cells[cell]:
		"88aa79": return 64.0
		"d0c49a": return 128.0
	return 0.0

func load_world() -> void:
	cells.clear()
	var tex := load(map_path) as Texture2D
	if tex == null:
		push_error("Cannot load world bitmap")
		return
	var img := tex.get_image()
	map_size = img.get_size()
	var found_spawn := false
	for y in range(map_size.y):
		for x in range(map_size.x):
			var key := img.get_pixel(x,y).to_html(false)
			if key == "000000": continue
			if not PALETTE.has(key):
				push_warning("Unknown map RGB: " + key)
				continue
			cells[Vector2i(x,y)] = key
			if key == "ffffff" and not found_spawn:
				spawn = Vector2(x*TILE+16,y*TILE+16)
				found_spawn = true
	if not found_spawn:
		for cell in cells:
			if 0 in PALETTE[cells[cell]]:
				spawn = Vector2(cell*TILE)+Vector2(16,16)
				break

func support(at: Vector2, ceiling: float) -> float:
	var cell := Vector2i(floori(at.x/TILE),floori(at.y/TILE))
	if not cells.has(cell): return -10000.0
	var best := -10000.0
	for h in PALETTE[cells[cell]]:
		if float(h) <= ceiling + 0.001: best = maxf(best,float(h))
	return best

func reset() -> void:
	player.reset(spawn)
	animation.phase = 0.0

func _physics_process(dt: float) -> void:
	if Input.is_physical_key_pressed(KEY_R):
		reset()
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): d.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): d.y += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): d.y -= 1
	var running := Input.is_physical_key_pressed(KEY_SHIFT)
	player.tick(dt, d, Input.is_physical_key_pressed(KEY_SPACE), run_speed if running else walk_speed, jump_speed, gravity, heights_at, solid_at)
	animation.advance(player.distance, player.moving, player.grounded or player.swimming)
	camera = camera.lerp(player.p, 1.0 - exp(-follow_rate * dt))
	wave_time += dt
	queue_redraw()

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
	# Two ocean parallax layers, clipped by construction to below the horizon.
	for layer in range(2):
		var rate := 0.28 if layer == 0 else 0.65
		var spacing := 72.0 if layer == 0 else 112.0
		var offset := camera * rate * camera_zoom
		var tint := Color(0.55,0.79,0.84,0.22 if layer == 0 else 0.38)
		for iy in range(-1,ceili(view.y/spacing)+2):
			var yy := horizon + fposmod(float(iy)*spacing-offset.y,view.y-horizon)
			if yy < horizon+5 or yy > view.y-5: continue
			for ix in range(-1,ceili(view.x/spacing)+2):
				var xx := fposmod(float(ix)*spacing-offset.x+sin(float(iy)*2.1)*30.0+wave_time*(5.0+layer*4.0),view.x+spacing)-spacing/2
				draw_line(Vector2(xx,yy),Vector2(xx+18+layer*12,yy),tint,2.0)
	var origin := Vector2(view.x*0.5,horizon+(view.y-horizon)*0.56)-camera*camera_zoom
	# World geometry uses a separate transform; clip the horizon with a final sky pass.
	draw_set_transform(origin,0,Vector2.ONE*camera_zoom)
	var visible := Rect2((Vector2(0,horizon)-origin)/camera_zoom,Vector2(view.x,view.y-horizon)/camera_zoom).grow(160)
	var commands: Array = []
	for height in [0,64,128]:
		for y in range(maxi(0,floori(visible.position.y/TILE)),mini(map_size.y,ceili(visible.end.y/TILE))):
			for x in range(maxi(0,floori(visible.position.x/TILE)),mini(map_size.x,ceili(visible.end.x/TILE))):
				var cell := Vector2i(x,y)
				if not cells.has(cell): continue
				var key: String = cells[cell]
				if height not in PALETTE[key]: continue
				var r := Rect2(Vector2(cell*TILE)-Vector2(0,height),Vector2(TILE,TILE))
				var col: Color = COLORS[height]
				if key == "b58b58" or key == "d9a76a": col = Color("b58b58")
				commands.append({"depth": float((y+1)*TILE-height), "height": height, "rect": r, "color": col, "actor": false})
	var feet := player.p-Vector2(0,player.z)
	commands.append({"depth": feet.y, "height": player.z, "actor": true})
	commands.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if is_equal_approx(float(a.height),float(b.height)) and a.actor != b.actor:
			return not a.actor
		if a.height != b.height:
			return a.height < b.height
		return a.depth < b.depth)
	for cmd in commands:
		if cmd.actor:
			draw_player(origin)
		else:
			var r: Rect2 = cmd.rect
			var col: Color = cmd.color
			if cmd.height > 0: draw_rect(Rect2(r.position+Vector2(0,8),r.size),col.darkened(0.35))
			draw_rect(r,col)
			draw_rect(r,col.darkened(0.12),false,0.5)
	draw_set_transform(Vector2.ZERO)
	# Mask all world drawing above the fixed screen horizon.
	draw_rect(Rect2(0,0,view.x,horizon),sky_color)
	draw_ridge(0.15,far_color,120.0,horizon*0.20,horizon*0.53)
	draw_ridge(0.40,near_color,86.0,horizon*0.13,horizon*0.82)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(16,25),"HEIGHTWALK | Z: %d | %s" % [roundi(player.z),"SWIM" if player.swimming else ("GROUND" if player.grounded else "AIR")],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
	draw_string(font,Vector2(16,view.y-16),"WASD / arrows: move   SHIFT: run   SPACE: jump   R: reset",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)

func draw_player(origin: Vector2) -> void:
	var floor_z := support(player.p,player.z)
	if floor_z > -1000:
		draw_set_transform(origin+(player.p-Vector2(0,floor_z))*camera_zoom,0,Vector2(camera_zoom,camera_zoom*0.35))
		draw_circle(Vector2.ZERO,12,Color(0,0,0,0.3))
		draw_set_transform(origin,0,Vector2.ONE*camera_zoom)
	var feet := player.p-Vector2(0,player.z)
	if player.swimming:
		var bob := sin(wave_time * 4.0) * 3.0
		draw_arc(player.p, 13.0 + sin(wave_time * 4.0) * 2.0, 0.0, TAU, 24, Color("92c4cd"), 1.5)
		if sprite_sheet != null:
			var region := animation.region(player.facing)
			region.size.y = 32.0
			draw_texture_rect_region(sprite_sheet, Rect2(player.p + Vector2(-24,-28+bob), Vector2(48,32)), region)
		else:
			draw_circle(player.p + Vector2(0,-9+bob),9,Color("efc66c"))
		return
	if sprite_sheet != null:
		draw_texture_rect_region(sprite_sheet,Rect2(feet-Vector2(24,64),PlayerAnimation.FRAME),animation.region(player.facing))
	else:
		draw_rect(Rect2(feet-Vector2(10,34),Vector2(20,30)),Color("efc66c"))
		draw_circle(feet-Vector2(0,39),9,Color("efc66c"))
		draw_line(feet-Vector2(0,20),feet-Vector2(0,20)+DIRS[player.facing]*9,Color("473d30"),3)
