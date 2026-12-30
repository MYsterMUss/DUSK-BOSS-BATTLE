class_name Painting
## The picture behind the climb: floating islands, one for each level, and the bridges between them. tools/paint_spire.mjs paints it.

const SIZE := Vector2i(352, 240)
## Where the army stands on each level. The same places as `route` in tools/paint_spire.mjs.
const PLACES: Array[Vector2] = [Vector2(216, 213), Vector2(92, 181), Vector2(212, 149), Vector2(100, 116), Vector2(222, 84), Vector2(160, 47)]


static func picture() -> Texture2D:
	return preload("res://ui/spire.png")


static func stop(level: int, levels: int) -> Vector2:
	if levels == PLACES.size(): return PLACES[level]
	var t := float(level) / maxi(1, levels - 1) * (PLACES.size() - 1)
	return PLACES[int(t)].lerp(PLACES[mini(int(t) + 1, PLACES.size() - 1)], fmod(t, 1.0)).round()


## Over the bridge from one level to the next. It hangs down a little.
static func trail(level: int, levels: int) -> PackedVector2Array:
	var a := stop(level, levels)
	var b := stop(level + 1, levels)
	var out := PackedVector2Array()
	var steps := maxi(2, int(a.distance_to(b)))
	for i in steps + 1:
		var t := float(i) / steps
		out.append((a.lerp(b, t) + Vector2(0, 6.0 * sin(t * PI))).round())
	return out
