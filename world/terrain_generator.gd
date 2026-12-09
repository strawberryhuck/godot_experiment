extends RefCounted
# Elevation indices retain the world's existing sea-level offset of eight.
const SEA := 8
const SIZE := 161
const SEED := 42817

static func generate() -> Dictionary:
	var heights: Dictionary = {}
	var biomes: Dictionary = {}
	var ranked: Array[Dictionary] = []
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.035
	var climate := FastNoiseLite.new()
	climate.seed = SEED + 1
	climate.frequency = 0.022
	for z in range(SIZE):
		for x in range(SIZE):
			var p := Vector2i(x,z)
			var offset := Vector2(x-80,z-80)
			var r := offset.length()
			var a := offset.angle()
			var n := noise.get_noise_2d(x,z)
			var inland := minf(65.0+7.0*sin(3*a)+5.0*cos(5*a)+n*8.0-r,r-19.0-n*4.0)
			for island in [Vector3(80,80,5),Vector3(69,76,3.5),Vector3(89,87,4)]:
				var spec: Vector3 = island
				var d := Vector2(x-spec.x,z-spec.y)
				inland = maxf(inland,spec.z+0.6*sin(d.angle()*3.0)+n-d.length())
			if inland < -8.0:
				continue
			if inland < 0.0:
				heights[p] = clampi(floori(SEA+inland),0,7)
				biomes[p] = 0
				continue
			# Warped elliptical ridges, plus a low isolated western hill.
			var wx := x+3.0*n
			var wz := z+2.0*noise.get_noise_2d(x+80,z+80)
			var north := exp(-pow((wx-60.0)/15.0,2)-pow((wz-35.0)/13.0,2))
			var east := 0.85*exp(-pow((wx-124.0)/12.0,2)-pow((wz-65.0)/15.0,2))
			var hill := 0.045*exp(-pow((wx-37.0)/13.0,2)-pow((wz-108.0)/10.0,2))
			var score := maxf(maxf(north,east),hill)*smoothstep(0.0,5.0,inland)
			ranked.append({"cell":p,"score":score,"inland":inland})
	ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.score == b.score:
			var pa: Vector2i = a.cell
			var pb: Vector2i = b.cell
			return pa.y*SIZE+pa.x < pb.y*SIZE+pb.x
		return a.score < b.score)
	var count := ranked.size()
	var bounds := [0,roundi(count*0.7),roundi(count*0.9),roundi(count*0.98),count]
	var lows := [2,3,8,20]
	var highs := [2,7,19,27]
	for band in range(4):
		var first: int = bounds[band]
		var last: int = bounds[band+1]
		if last <= first:
			continue
		var low_score: float = ranked[first].score
		var high_score: float = ranked[last-1].score
		for i in range(first,last):
			var entry: Dictionary = ranked[i]
			var p: Vector2i = entry.cell
			var fraction := clampf((float(entry.score)-low_score)/maxf(0.000000001,high_score-low_score),0.0,1.0)
			var elevation := roundi(lerpf(lows[band],highs[band],fraction))
			heights[p] = SEA+elevation
			# Surface classification is independent of elevation for lowlands.
			var biome := 4 if climate.get_noise_2d(p.x,p.y)>0.0 else 3
			if entry.inland < 1.5: biome = 1
			if band == 2: biome = 6
			if band == 3: biome = 7
			biomes[p] = biome
	return {"heights":heights,"biomes":biomes}
