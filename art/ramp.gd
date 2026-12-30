class_name Ramp
## Rows of art/ramps_*.png. The shaders use the same numbers (shaders/ramp.gdshaderinc).

enum { GROUND, FERTILE, DIRT, BANK, WATER, SHALLOW, PINE, LEAF, TRUNK, ROCK, STONE, FLESH, SKIN, METAL, GOLD, WOOD,
	AMBER, TEAL, VIOLET, CRIMSON, INK, PUFF, CLOD, ASH, TUFT, BONE, CAP, MAGIC, FLOWER,
	JADE, SAFFRON, NIGHT }

static var _pictures := {}


## The colour of one step, for signs on the screen. Shaders read the picture themselves.
static func colour(row: int, step: int, land := "meadow") -> Color:
	if not _pictures.has(land):
		_pictures[land] = (load("res://art/ramps_%s.png" % land) as Texture2D).get_image()
	return (_pictures[land] as Image).get_pixel(step, row)
