class_name Painting
## The mountain of the climb, painted once, pixel by pixel: ridges with a lit and a dark side, snow above, red rock in the middle,
## woods below, a ledge for each level and the trail between them. The sky and the clouds are in shaders/dusk.gdshader.

const SIZE := Vector2i(427, 240)
const SUMMIT := Vector2(150, 48)

const CLEAR := Color(0, 0, 0, 0)
const INK := Color(0.075, 0.055, 0.125)
## Light, half light, half dark, dark.
const SNOW: Array[Color] = [Color(1.0, 0.925, 0.84), Color(0.965, 0.745, 0.69), Color(0.545, 0.49, 0.745), Color(0.36, 0.325, 0.60)]
const ROCK: Array[Color] = [Color(0.93, 0.56, 0.37), Color(0.735, 0.375, 0.29), Color(0.40, 0.235, 0.395), Color(0.255, 0.16, 0.32)]
const WOOD: Array[Color] = [Color(0.60, 0.60, 0.29), Color(0.38, 0.45, 0.27), Color(0.165, 0.265, 0.29), Color(0.10, 0.165, 0.235)]

static var _done: ImageTexture
static var _noise: FastNoiseLite


## Where the army stands on each level.
static func stop(level: int, levels: int) -> Vector2:
	const PLACES: Array[Vector2] = [Vector2(78, 197), Vector2(196, 172), Vector2(98, 143), Vector2(188, 114), Vector2(112, 85), Vector2(150, 48)]
	if levels == PLACES.size(): return PLACES[level]
	var t := float(level) / maxi(1, levels - 1) * (PLACES.size() - 1)
	return PLACES[int(t)].lerp(PLACES[mini(int(t) + 1, PLACES.size() - 1)], fmod(t, 1.0)).round()


## The trail from one level to the next, in bends.
static func trail(level: int, levels: int) -> PackedVector2Array:
	var a := stop(level, levels) + Vector2(0, -1)
	var b := stop(level + 1, levels) + Vector2(0, 3)
	var out := PackedVector2Array()
	var bends := 3
	var from := a
	for k in range(1, bends + 1):
		var t := float(k) / bends
		var to := a.lerp(b, t) + (Vector2(signf(b.x - a.x) * (15.0 if k % 2 else -9.0), 0) if k < bends else Vector2.ZERO)
		var n := maxi(2, int(from.distance_to(to)))
		for i in n: out.append(from.lerp(to, float(i) / n).round())
		from = to
	out.append(b)
	return out


static func picture(levels: int) -> ImageTexture:
	if _done: return _done
	_noise = FastNoiseLite.new()
	_noise.seed = 11
	_noise.frequency = 1.0
	var im := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	# x, y of a peak, then how far it widens to the left and to the right with each pixel down. From the back to the front.
	for c: Array in [[150, 46, 0.66, 0.60], [120, 82, 0.62, 0.55], [183, 92, 0.50, 0.66], [96, 118, 0.74, 0.52], [212, 128, 0.50, 0.74], [150, 98, 0.46, 0.42], [128, 134, 0.60, 0.55], [178, 142, 0.52, 0.58],
			[66, 158, 0.86, 0.60], [240, 166, 0.60, 0.90], [104, 170, 0.66, 0.62], [156, 172, 0.70, 0.62], [208, 182, 0.60, 0.70], [40, 192, 1.0, 0.8], [130, 202, 0.9, 0.9], [262, 204, 0.8, 1.2]]: _ridge(im, Vector2(c[0], c[1]), c[2], c[3])
	_plateau(im)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for n in 260: # the woods, thinner towards the rock
		var x := random.randi_range(8, 292)
		var y := random.randi_range(142, 236)
		if random.randf() < smoothstep(138.0, 178.0, y) and im.get_pixel(x, y).a > 0.5: _pine(im, x, y, random)
	for level in levels - 1: _draw_trail(im, trail(level, levels))
	for level in levels - 1: _ledge(im, stop(level, levels), random)
	_done = ImageTexture.create_from_image(im)
	return _done


static func _tones(x: float, y: float) -> Array[Color]:
	var edge := _noise.get_noise_2d(x * 0.055, y * 0.09) * 15.0 + _noise.get_noise_2d(x * 0.31, y * 0.27) * 6.0
	return SNOW if y + edge < 92.0 else ROCK if y + edge < 152.0 else WOOD


static func _ridge(im: Image, peak: Vector2, left: float, right: float) -> void:
	for y in range(int(peak.y), SIZE.y):
		var down := y - peak.y
		var rough := _noise.get_noise_2d(peak.x, y * 0.22) * minf(down, 26.0) * 0.32
		var crest := peak.x + rough + _noise.get_noise_2d(peak.x + 40.0, y * 0.07) * down * 0.22
		var from := peak.x - down * left - 2.0 + _noise.get_noise_2d(peak.x + 9.0, y * 0.35) * 3.0
		var to := peak.x + down * right + 2.0 + _noise.get_noise_2d(peak.x - 9.0, y * 0.35) * 3.0
		for x in range(maxi(0, int(from)), mini(SIZE.x, int(to) + 1)):
			var tones := _tones(x, y)
			var lit := x > crest # the sun is low on the right
			var out := (x - crest) / maxf(1.0, to - crest) if lit else (crest - x) / maxf(1.0, crest - from)
			# gullies run down the slope, away from the crest
			var gully := _noise.get_noise_2d((x - crest) * 0.30 - down * 0.10 * (1.0 if lit else -1.0) + peak.x, down * 0.045)
			var tone := (0 if out + gully * 0.85 < 0.46 else 1) if lit else (2 if out - gully * 0.9 > 0.30 else 3)
			if lit and gully > 0.42: tone = 2
			var c := tones[tone]
			if x <= int(from) + 1 or x >= int(to): c = tones[3].darkened(0.25) if not lit else tones[1]
			im.set_pixel(x, y, c)


## The top is flat, so a giant can stand on it.
static func _plateau(im: Image) -> void:
	for y in range(48, 58):
		var half := 21 - absi(y - 50) * 2 if y > 50 else 21
		for x in range(150 - half, 151 + half): im.set_pixel(x, y, SNOW[0] if y < 50 else SNOW[1] if x > 150 else SNOW[2])
	for x in range(129, 172): im.set_pixel(x, 47, CLEAR)


static func _pine(im: Image, x: int, y: int, random: RandomNumberGenerator) -> void:
	var high := random.randi_range(6, 10)
	for j in high:
		var half := int((j % 3 + j * 0.42) * 0.62)
		for i in range(-half, half + 1): _dot(im, x + i, y - high + j, Color(0.30, 0.38, 0.27) if i > 0 and i >= half - 1 else Color(0.105, 0.18, 0.22) if i > -half else Color(0.07, 0.12, 0.18))
	_dot(im, x, y, INK)


static func _ledge(im: Image, at: Vector2, random: RandomNumberGenerator) -> void:
	var tones := SNOW if at.y < 92 else ROCK if at.y < 152 else WOOD
	const HALF := 21
	for x in range(-HALF, HALF + 1):
		var deep := int((1.0 - pow(absf(x) / float(HALF), 2.0)) * 9.0) + random.randi_range(0, 3)
		for y in range(0, deep + 3):
			var c := tones[0].lightened(0.12) if y == 0 else tones[0] if y < 2 else tones[1] if y < 3 else ROCK[2] if x > 4 and y < deep else ROCK[3] if y < deep + 1 else INK
			_dot(im, int(at.x) + x, int(at.y) + y, c)
	for side: int in [-1, 1]: # posts for the torches
		for y in 6: _dot(im, int(at.x) + side * (HALF - 2), int(at.y) - 1 - y, Color(0.23, 0.13, 0.15))


static func _draw_trail(im: Image, way: PackedVector2Array) -> void:
	for k in way.size():
		var x := int(way[k].x)
		var y := int(way[k].y)
		_dot(im, x, y + 1, INK)
		_dot(im, x + 1, y + 1, INK)
		if k % 4 == 3: continue
		_dot(im, x, y, Color(0.965, 0.80, 0.56))
		_dot(im, x + 1, y, Color(0.80, 0.57, 0.42))


static func _dot(im: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y: im.set_pixel(x, y, c)
