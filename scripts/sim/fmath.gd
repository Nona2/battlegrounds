class_name FMath
## Integer-only math for the simulation, so every machine (desktop or browser) computes exactly
## the same thing. Rollback depends on that: no floats ever touch game state.
##   Positions / speeds: 1/256 px ("sub" units), ONE sub units per pixel.
##   Angles: 0..255 for a full turn (64 = a quarter turn, down the screen).
##   Trig: the hand-written SIN table, scaled by TRIG (4096 = 1.0). Never sin() / cos().

const ONE := 256
const TRIG := 4096

const SIN := [
	0, 101, 201, 301, 401, 501, 601, 700, 799, 897, 995, 1092, 1189, 1285, 1380, 1474,
	1567, 1660, 1751, 1842, 1931, 2019, 2106, 2191, 2276, 2359, 2440, 2520, 2598, 2675, 2751, 2824,
	2896, 2967, 3035, 3102, 3166, 3229, 3290, 3349, 3406, 3461, 3513, 3564, 3612, 3659, 3703, 3745,
	3784, 3822, 3857, 3889, 3920, 3948, 3973, 3996, 4017, 4036, 4052, 4065, 4076, 4085, 4091, 4095,
	4096, 4095, 4091, 4085, 4076, 4065, 4052, 4036, 4017, 3996, 3973, 3948, 3920, 3889, 3857, 3822,
	3784, 3745, 3703, 3659, 3612, 3564, 3513, 3461, 3406, 3349, 3290, 3229, 3166, 3102, 3035, 2967,
	2896, 2824, 2751, 2675, 2598, 2520, 2440, 2359, 2276, 2191, 2106, 2019, 1931, 1842, 1751, 1660,
	1567, 1474, 1380, 1285, 1189, 1092, 995, 897, 799, 700, 601, 501, 401, 301, 201, 101,
	0, -101, -201, -301, -401, -501, -601, -700, -799, -897, -995, -1092, -1189, -1285, -1380, -1474,
	-1567, -1660, -1751, -1842, -1931, -2019, -2106, -2191, -2276, -2359, -2440, -2520, -2598, -2675, -2751, -2824,
	-2896, -2967, -3035, -3102, -3166, -3229, -3290, -3349, -3406, -3461, -3513, -3564, -3612, -3659, -3703, -3745,
	-3784, -3822, -3857, -3889, -3920, -3948, -3973, -3996, -4017, -4036, -4052, -4065, -4076, -4085, -4091, -4095,
	-4096, -4095, -4091, -4085, -4076, -4065, -4052, -4036, -4017, -3996, -3973, -3948, -3920, -3889, -3857, -3822,
	-3784, -3745, -3703, -3659, -3612, -3564, -3513, -3461, -3406, -3349, -3290, -3229, -3166, -3102, -3035, -2967,
	-2896, -2824, -2751, -2675, -2598, -2520, -2440, -2359, -2276, -2191, -2106, -2019, -1931, -1842, -1751, -1660,
	-1567, -1474, -1380, -1285, -1189, -1092, -995, -897, -799, -700, -601, -501, -401, -301, -201, -101,
]


static func sin_a(a: int) -> int:
	return SIN[a & 255]


static func cos_a(a: int) -> int:
	return SIN[(a + 64) & 255]


## Floor of the square root of n (n >= 0).
static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var x := n
	var y := (x + 1) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x


## Unit vector (scaled by TRIG) from (dx, dy). Straight left if the two points coincide.
static func unit(dx: int, dy: int) -> Array:
	var len := isqrt(dx * dx + dy * dy)
	if len == 0:
		return [-TRIG, 0]
	return [dx * TRIG / len, dy * TRIG / len]


## Rotates a TRIG-scaled vector by angle a.
static func rotate(v: Array, a: int) -> Array:
	var c := cos_a(a)
	var s := sin_a(a)
	return [(v[0] * c - v[1] * s) / TRIG, (v[0] * s + v[1] * c) / TRIG]


static func dist2(ax: int, ay: int, bx: int, by: int) -> int:
	var dx := ax - bx
	var dy := ay - by
	return dx * dx + dy * dy


## True if circles (a, ra) and (b, rb) overlap. All in sub units.
static func circles_touch(ax: int, ay: int, ra: int, bx: int, by: int, rb: int) -> bool:
	var r := ra + rb
	return dist2(ax, ay, bx, by) <= r * r


## True if a circle (px, py, r) touches a beam: a ray from (ox, oy) along the TRIG-scaled
## direction (cx, cy), `length` long and `half_width` thick on each side.
static func beam_hits(ox: int, oy: int, cx: int, cy: int, length: int, half_width: int, px: int, py: int, r: int) -> bool:
	var rx := px - ox
	var ry := py - oy
	var t := (rx * cx + ry * cy) / TRIG
	if t < -r or t > length + r:
		return false
	return absi(rx * cy - ry * cx) / TRIG <= half_width + r


## Small integer hash, non-negative. Deterministic across machines (no randf).
static func hash2(x: int, y: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	h ^= h >> 16
	return h & 0x7FFFFFFF


## Moves `value` toward `target` by at most `step`.
static func approach(value: int, target: int, step: int) -> int:
	if value < target:
		return mini(value + step, target)
	return maxi(value - step, target)


## Angle (0..255, 0 = right, 64 = down the screen) of the vector (dx, dy). 0 for a zero vector.
static func angle_of(dx: int, dy: int) -> int:
	if dx == 0 and dy == 0:
		return 0
	var ax := absi(dx)
	var ay := absi(dy)
	# Smallest a in 0..64 with sin(a) * ax >= cos(a) * ay (binary search; tan grows with a).
	var lo := 0
	var hi := 64
	while lo < hi:
		var mid := (lo + hi) / 2
		if SIN[mid] * ax >= SIN[mid + 64] * ay:
			hi = mid
		else:
			lo = mid + 1
	var a := lo
	if dx < 0 and dy >= 0:
		a = 128 - a
	elif dx < 0 and dy < 0:
		a = 128 + a
	elif dx >= 0 and dy < 0:
		a = 256 - a
	return a & 255


## Signed smallest difference b - a between two angles, -128..127.
static func angle_diff(a: int, b: int) -> int:
	return ((b - a + 128) & 255) - 128


## Turns angle a toward b by at most step.
static func turn_toward(a: int, b: int, step: int) -> int:
	var d := angle_diff(a, b)
	return (a + clampi(d, -step, step)) & 255
