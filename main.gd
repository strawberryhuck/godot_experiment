extends Node2D

@export var sprite_sheet: Texture2D
@export_range(32, 144, 16) var horizon_y := 96

@export var sky_color := Color("8eb6ce")
@export var far_color := Color("7898ae")
@export var near_color := Color("627f91")

@export var walk_speed := 144.0
@export var run_speed := 240.0
@export var jump_speed := 420.0
@export var gravity := 1000.0
const Controller = preload("res://scripts/player_controller.gd")
const PlayerAnimation = preload("res://scripts/player_animation.gd")
var player := Controller.new()
var animation := PlayerAnimation.new()
@export var movement_test := false
@export var migrate_legacy_bridges := false
const DIRS := [Vector2(0,1), Vector2(-1,1), Vector2(-1,0), Vector2(-1,-1), Vector2(0,-1), Vector2(1,-1), Vector2(1,0), Vector2(1,1)]
@export_file("*.png") var map_path := "res://maps/world.png"
@export var use_archipelago := true
@export_range(0.75, 2.5, 0.05) var camera_zoom := 1.2
@export var follow_rate := 7.0
const TILE := 32
const PALETTE := {"52785c":[0], "88aa79":[0,64], "d0c49a":[0,64,128], "b58b58":[0], "c69a60":[64], "d9a76a":[128], "edbd85":[192], "709c9b":[64], "ffffff":[0]}
const COLORS := {0:Color("52785c"),64:Color("88aa79"),128:Color("d0c49a"),192:Color("e8d9ba")}
var cells: Dictionary = {}
var map_size := Vector2i.ZERO
var spawn := Vector2(272,784)
var camera := Vector2.ZERO
var wave_time := 0.0
const CHUNK := 16
var terrain_chunks: Array = []
var occlusion_tiles: Dictionary = {}

func _ready() -> void:
	if movement_test:
		load_test_world()
	elif use_archipelago:
		load_archipelago()
	else:
		load_world()
	if migrate_legacy_bridges and not movement_test:
		upgrade_legacy_bridges()
	build_terrain_cache()
	reset()
	camera = player.p
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite_sheet == null and ResourceLoader.exists("res://art/player.png"):
		sprite_sheet = load("res://art/player.png")
	if sprite_sheet != null and sprite_sheet.get_size() != Vector2(384,1024):
		push_warning("Expected a 384 x 1024 sprite sheet; using placeholder.")
		sprite_sheet = null

func load_test_world() -> void:
	cells.clear()
	map_size = Vector2i(48,32)
	spawn = Vector2(224,480)
	for y in range(6,26):
		for x in range(4,20):
			cells[Vector2i(x,y)] = "52785c" if x < 12 else "88aa79"
	for x in range(20,28):
		cells[Vector2i(x,14)] = "c69a60"
		cells[Vector2i(x,15)] = "c69a60"
	for y in range(8,22):
		for x in range(28,42):
			cells[Vector2i(x,y)] = "88aa79" if x < 34 else "d0c49a"

# Deterministic small-island layout; original bitmap remains available.
func load_archipelago() -> void:
	cells.clear()
	map_size = Vector2i(200,128)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42817
	for center in [Vector2i(18,20),Vector2i(42,20),Vector2i(65,31),Vector2i(28,43),Vector2i(52,52),Vector2i(83,53),Vector2i(105,32),Vector2i(130,48),Vector2i(150,73),Vector2i(115,85),Vector2i(75,91),Vector2i(40,85),Vector2i(170,30)]:
		var rx := rng.randi_range(5,10)
		var ry := rng.randi_range(4,8)
		for y in range(-ry-1,ry+2):
			for x in range(-rx-1,rx+2):
				var d := Vector2(float(x)/rx,float(y)/ry).length()
				var edge := 1.0 + 0.12*sin(x*1.7+y*0.8) + 0.09*cos(y*1.9)
				if d > edge:
					continue
				var key := "52785c"
				if d < 0.58 and center.x != 18:
					key = "88aa79"
				if d < 0.23 and center.x != 18 and center.x != 42:
					key = "d0c49a"
				cells[center+Vector2i(x,y)] = key
	# A ground bridge connects the starting island to the next island.
	for x in range(18,43):
		for y in range(19,21):
			var cell := Vector2i(x,y)
			if not cells.has(cell):
				cells[cell] = "b58b58"
	spawn = Vector2(18*TILE+TILE/2.0,20*TILE+TILE/2.0)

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
				spawn = Vector2(x*TILE+TILE/2.0,y*TILE+TILE/2.0)
				found_spawn = true
	if not found_spawn:
		for cell in cells:
			if 0 in PALETTE[cells[cell]]:
				spawn = Vector2(cell*TILE)+Vector2(TILE/2.0,TILE/2.0)
				break

# Legacy brown bridge components inherit the lowest adjacent solid top.
# Disable migration for maps authored with explicit bridge colors.
func upgrade_legacy_bridges() -> void:
	var visited: Dictionary = {}
	for cell in cells:
		if cells[cell] != "b58b58" or visited.has(cell):
			continue
		var pending: Array = [cell]
		var component: Array = []
		var level := 192
		visited[cell] = true
		while not pending.is_empty():
			var current: Vector2i = pending.pop_back()
			component.append(current)
			for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var neighbor: Vector2i = current + offset
				var key: String = cells.get(neighbor,"")
				if key == "b58b58":
					if not visited.has(neighbor):
						visited[neighbor] = true
						pending.append(neighbor)
				elif key in ["52785c","ffffff","88aa79","d0c49a"]:
					level = mini(level,int(PALETTE[key].back()))
		if level == 64 or level == 128:
			for member in component:
				cells[member] = "c69a60" if level == 64 else "d9a76a"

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

# Bake static terrain into small transparent textures once per map load.
func build_terrain_cache() -> void:
	terrain_chunks.clear()
	occlusion_tiles.clear()
	var started := Time.get_ticks_msec()
	var side := CHUNK * TILE
	for height in [0,64,128,192]:
		for cy in range(ceili(float(map_size.y)/CHUNK)):
			for cx in range(ceili(float(map_size.x)/CHUNK)):
				var img: Image = null
				for y in range(cy*CHUNK,mini((cy+1)*CHUNK,map_size.y)):
					for x in range(cx*CHUNK,mini((cx+1)*CHUNK,map_size.x)):
						var cell := Vector2i(x,y)
						if not cells.has(cell):
							continue
						var key: String = cells[cell]
						if height not in PALETTE[key]:
							continue
						if img == null:
							img = Image.create(side,side+8,false,Image.FORMAT_RGBA8)
							img.fill(Color(0,0,0,0))
						var col: Color = COLORS[height]
						if key in ["b58b58","c69a60","d9a76a","edbd85"]:
							col = Color("b58b58")
						var local := Vector2i((x-cx*CHUNK)*TILE,(y-cy*CHUNK)*TILE)
						if height > 0:
							occlusion_tiles[Vector3i(x,y,height)] = col
						if height > 0:
							img.fill_rect(Rect2i(local+Vector2i(0,8),Vector2i(TILE,TILE)),col.darkened(0.35))
						img.fill_rect(Rect2i(local,Vector2i(TILE,TILE)),col.darkened(0.12))
						img.fill_rect(Rect2i(local+Vector2i.ONE,Vector2i(TILE-1,TILE-1)),col)
				if img != null:
					var bounds := Rect2(Vector2(cx*side,cy*side-height),Vector2(side,side+8))
					terrain_chunks.append({"height":height,"rect":bounds,"texture":ImageTexture.create_from_image(img)})
	print("Terrain cache: %d chunks in %d ms" % [terrain_chunks.size(),Time.get_ticks_msec()-started])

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
	for height in [0,64,128,192]:
		for chunk in terrain_chunks:
			if chunk.height == height and visible.intersects(chunk.rect):
				draw_texture(chunk.texture,chunk.rect.position)
	draw_player(origin)
	draw_foreground()
	draw_set_transform(Vector2.ZERO)
	# Mask all world drawing above the fixed screen horizon.
	draw_rect(Rect2(0,0,view.x,horizon),sky_color)
	draw_ridge(0.15,far_color,120.0,horizon*0.20,horizon*0.53)
	draw_ridge(0.40,near_color,86.0,horizon*0.13,horizon*0.82)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(16,25),"HEIGHTWALK | FPS: %d | Z: %d | %s" % [Engine.get_frames_per_second(),roundi(player.z),"SWIM" if player.swimming else ("GROUND" if player.grounded else "AIR")],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
	draw_string(font,Vector2(16,view.y-16),"WASD / arrows: move   SHIFT: run   SPACE: jump   R: reset",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)

# Redraw only nearby foreground tiles that can overlap the actor.
func draw_foreground() -> void:
	var feet := player.p-Vector2(0,player.z)
	var body := Rect2(feet-Vector2(48,128),Vector2(96,128))
	for height in [64,128,192]:
		if float(height) <= player.z + 0.001:
			continue
		for y in range(floori(player.p.y/TILE),ceili((body.end.y+height)/TILE)+1):
			for x in range(floori(body.position.x/TILE),ceili(body.end.x/TILE)):
				if float((y+1)*TILE) <= player.p.y:
					continue
				var key := Vector3i(x,y,height)
				if not occlusion_tiles.has(key):
					continue
				var rect := Rect2(Vector2(x*TILE,y*TILE-height),Vector2(TILE,TILE))
				if not rect.grow(8).intersects(body):
					continue
				var col: Color = occlusion_tiles[key]
				draw_rect(Rect2(rect.position+Vector2(0,8),rect.size),col.darkened(0.35))
				draw_rect(rect,col)
				draw_rect(rect,col.darkened(0.12),false,1.0)

func draw_player(_origin: Vector2) -> void:
	var feet := player.p-Vector2(0,player.z)
	var body := Rect2(feet-Vector2(48,128),Vector2(96,128))
	if player.swimming:
		var bob := sin(wave_time * 4.0) * 3.0
		body = Rect2(player.p+Vector2(-48,-48+bob),Vector2(96,48))
		draw_arc(player.p, 50.0 + bob, 0.0, TAU, 32, Color("92c4cd"), 1.5)
	draw_rect(body,Color("efc66c"))
	draw_rect(body,Color("473d30"),false,1.0)
