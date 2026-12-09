extends RefCounted
const COLORS = ["d8c297","86aa65","416c46","8b9665","8d8b86","edf1f3"]
const BRIDGES = ["b58b58","c69a60","d9a76a","edbd85","aa7950","f4d3a0"]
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
			if key == "88aa79": level = 1
			if key == "d0c49a": level = 2
			if level >= 0: land[cell] = level
			elif BRIDGES.has(key): bridges[cell] = BRIDGES.find(key)
			if key == "ffffff": spawn = Vector2(cell)+Vector2(0.5,0.5)
func generate() -> void:
	land.clear()
	bridges.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42817
	for center in [Vector2i(8,8),Vector2i(23,8),Vector2i(14,23),Vector2i(34,23),Vector2i(49,12),Vector2i(52,34)]:
		var radius := rng.randi_range(4,8)
		var peak := 0 if center.x == 8 else rng.randi_range(2,5)
		if center.x == 34: peak = 5
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var d := Vector2(x,y).length()/radius + 0.08*sin(x*2.1+y)
				if d <= 1.0:
					land[center+Vector2i(x,y)] = clampi(floori((1.0-d)*(peak+1)),0,peak)
	for x in range(8,24):
		var cell := Vector2i(x,8)
		if not land.has(cell): bridges[cell] = 0
	spawn = Vector2(8.5,8.5)
func footprint(p: Vector2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(floori(p.y-0.5+0.0001),floori(p.y+0.5-0.0001)+1):
		for x in range(floori(p.x-0.5+0.0001),floori(p.x+0.5-0.0001)+1):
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
