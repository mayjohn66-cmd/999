extends StyleBox

## A reusable paper style. Draw the shadow as a solid offset sheet so the
## edge stays hard at every UI scale. The grain is tiled once, never per frame.
static var _grain: ImageTexture
var paper := StyleBoxFlat.new()
var shadow := StyleBoxFlat.new()
var lift := 0.0
var depth := 4.0
var fibers := true

func _init(color := Color.WHITE, pad := 8, offset := 4, ink := Color("#261e16"), width := 3, dy := 0) -> void:
	paper.bg_color = color
	paper.border_color = ink
	paper.set_corner_radius_all(2)
	paper.set_border_width_all(width)
	paper.anti_aliasing = true
	shadow.bg_color = Color("#19120c73")
	shadow.set_corner_radius_all(2)
	depth = offset
	lift = dy
	set_content_margin_all(pad)
	content_margin_top = maxi(0,pad+dy)
	content_margin_bottom = maxi(0,pad-dy)
	grain_texture()

static func grain_texture() -> ImageTexture:
	if not _grain:
		_grain = _make_grain()
	return _grain

static func _make_grain() -> ImageTexture:
	# Tiny stipple, wood-pulp flecks and ink pinholes. Private RNG keeps the
	# same sheet across frames without touching reward rolls.
	var rng := RandomNumberGenerator.new()
	rng.seed = 19024
	var tile := Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var dot := Vector2(x%8-4,y%8-4).length_squared()
			var fleck := rng.randf()
			var pigment := Color("#995d31") if fleck<.53 else Color.WHITE
			pigment.a = rng.randf_range(.0,.049)
			if dot<=1:
				pigment = Color("#7f46160e") if dot>0 else Color("#613b1719")
			tile.set_pixel(x,y,pigment)
	for i in 23:
		var x := rng.randi_range(0,121)
		var y := rng.randi_range(0,127)
		for j in rng.randi_range(2,5):
			tile.set_pixel(x+j,y,Color("#8048170d"))
	var atlas := Image.create(1024,768,false,Image.FORMAT_RGBA8)
	for y in 6:
		for x in 8:
			atlas.blit_rect(tile,Rect2i(0,0,128,128),Vector2i(x*128,y*128))
	return ImageTexture.create_from_image(atlas)

func _draw(item: RID, rect: Rect2) -> void:
	rect.position.y += lift
	if depth>0:
		var base := rect
		base.position += Vector2(minf(depth,4),depth)
		shadow.draw(item,base)
	paper.draw(item,rect)
	var surface := rect.grow(-3)
	if fibers and surface.has_area():
		_grain.draw_rect_region(item,surface,Rect2(Vector2.ZERO,surface.size))
