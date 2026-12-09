extends RefCounted
const COLORS = ["d8c297","c5bd83","86aa65","709450","416c46","567b49","8b9665","91916e","8d8b86","b8b9b6","edf1f3"]
const BRIDGES = ["b58b58","ba925b","c69a60","cf9d65","d9a76a","e3b477","edbd85","bc8b60","aa7950","d8b78a","f4d3a0"]
var land: Dictionary = {}
var bridges: Dictionary = {}
var spawn := Vector2(0.5,0.5)
func load_bitmap(path: String) -> void:
	land.clear()
	bridges.clear()
	var tex := load(path) as Texture2D
	if tex == null:
		return
	var img := tex.get_image()
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var key := img.get_pixel(x,y).to_html(false)
			var cell := Vector2i(x,y)
			var level := COLORS.find(key)
			if key == "52785c" or key == "ffffff": level = 0
			if key == "88aa79": level = 2
			if key == "d0c49a": level = 4
			for dy in range(2):
				for dx in range(2):
					var fine := cell*2+Vector2i(dx,dy)
					if level >= 0: land[fine] = level
					elif BRIDGES.has(key): bridges[fine] = BRIDGES.find(key)
			if key == "ffffff": spawn = Vector2(cell*2)+Vector2.ONE
func generate() -> void:
	land.clear()
	bridges.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42817
	var noise := FastNoiseLite.new()
	noise.seed = 42817
	noise.frequency = 0.14
	var centers: Array[Vector2i] = [Vector2i(16,16),Vector2i(46,16),Vector2i(28,46),Vector2i(68,46),Vector2i(98,24),Vector2i(104,68)]
	for center in centers:
		var rx := rng.randi_range(9,15)
		var ry := rng.randi_range(8,13)
		var peak := rng.randi_range(4,9)
		if center == centers[3]: peak = 10
		for y in range(-ry-2,ry+3):
			for x in range(-rx-2,rx+3):
				var cell := center+Vector2i(x,y)
				var n := noise.get_noise_2d(cell.x,cell.y)
				var d := Vector2(float(x)/rx,float(y)/ry).length()
				if d > 1.0+n*0.22: continue
				var relief := (1.0-d)*peak+n*3.5+sin(x*0.43)*cos(y*0.37)*1.3
				land[cell] = clampi(roundi(relief),0,10)
	land[centers[3]] = 10
	# Two-cell-wide routes preserve the original actor width.
	for index in range(centers.size()-1):
		var start: Vector2i = centers[index]
		var finish: Vector2i = centers[index+1]
		var cursor := start
		while cursor.x != finish.x:
			add_bridge_pair(cursor,Vector2i.DOWN)
			cursor.x += 1 if finish.x > cursor.x else -1
		while cursor.y != finish.y:
			add_bridge_pair(cursor,Vector2i.RIGHT)
			cursor.y += 1 if finish.y > cursor.y else -1
		add_bridge_pair(finish,Vector2i.RIGHT)
	# Flat spawn pad, connected to the first route.
	for y in range(15,19):
		for x in range(15,19):
			land[Vector2i(x,y)] = 0
			bridges.erase(Vector2i(x,y))
	spawn = Vector2(17,17)
func add_bridge_pair(cell: Vector2i, side: Vector2i) -> void:
	# Four-cell-wide junctions give a two-cell actor room to turn.
	for dy in range(-1,3):
		for dx in range(-1,3):
			var tile := cell+Vector2i(dx,dy)
			var ground: int = land.get(tile,-1)
			if ground >= 0:
				land[tile] = 0
				bridges.erase(tile)
			else:
				bridges[tile] = 0
func footprint(p: Vector2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(floori(p.y-1.0+0.0001),floori(p.y+1.0-0.0001)+1):
		for x in range(floori(p.x-1.0+0.0001),floori(p.x+1.0-0.0001)+1):
			result.append(Vector2i(x,y))
	return result
func wall(p: Vector2) -> float:
	var top := -1000.0
	for cell in footprint(p):
		top = maxf(top,float(land.get(cell,-1000)))
	return top
func floor_below(p: Vector2, ceiling: float) -> float:
	var top := -1000.0
	for cell in footprint(p):
		for source in [land,bridges]:
			var h := float(source.get(cell,-1000))
			if h <= ceiling+0.0001: top = maxf(top,h)
	return top

# Solid columns and thin bridge slabs are distinct occupancy types.
func can_occupy(p: Vector2, z: float, height: float, swimming: bool = false) -> bool:
	if wall(p) > (maxf(z,0.0) if swimming else z)+0.0001:
		return false
	for cell in footprint(p):
		if bridges.has(cell):
			var top := float(bridges[cell])
			if z < top-0.0001 and z+height > top-0.12+0.0001:
				if not (swimming and top == 0.0):
					return false
	return true
func ceiling_above(p: Vector2, head: float) -> float:
	var ceiling := 1000.0
	for cell in footprint(p):
		if bridges.has(cell):
			var bottom := float(bridges[cell])-0.12
			if bottom >= head-0.0001: ceiling = minf(ceiling,bottom)
	return ceiling
