extends RefCounted

const VOID := -10000.0

static func landing_height(heights: Array, previous: float, current: float, tolerance: float = 0.0) -> float:
	var best := VOID
	if current > previous:
		return best
	for height in heights:
		var h := float(height)
		if h <= previous + tolerance + 0.001 and h >= current - 0.001:
			best = maxf(best, h)
	return best
