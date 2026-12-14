extends RefCounted

const BODY = preload("res://assets/fonts/Jua-Regular.ttf")
const TITLE = preload("res://assets/fonts/BlackHanSans-Regular.ttf")
const INK = Color("#1e1e24")
const CREAM = Color("#fff8eb")
const BUTTER = Color("#ffd23f")
const MINT = Color("#38d9a9")
const PINK = Color("#ffccd5")
const ORANGE = Color("#ff6f0f")
const NOTE = Color("#fff3b0")
const KRAFT = Color("#f5ead6")
const CARTON = Color("#dfb881")
const PAPER = Color("#f8f4e8")
const NAVY = Color("#234078")
const SEAL = Color("#e03131")

static func box(bg: Color, radius := 12, pad := 8, depth := 4, edge := INK, width := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	# Extend the lower edge for an opaque shadow without blur.
	s.expand_margin_bottom = depth
	s.border_width_bottom += depth
	return s

static func button(b: Button, color: Color, pad := 7) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var down: bool = state in ["pressed", "hover_pressed"]
		var depth := 1 if down else (6 if state == "hover" else 4)
		var surface := Color("#e0ded7") if state == "disabled" else color
		var style := box(surface, 14, pad, depth)
		# Draw displaced without moving the hit area or fighting Container sorting.
		var dy := 3 if down else (-2 if state == "hover" else 0)
		style.expand_margin_top = -dy
		style.expand_margin_bottom += dy
		style.content_margin_top += dy
		style.content_margin_bottom -= dy
		b.add_theme_stylebox_override(state, style)
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(key, Color("#66636a") if state == "disabled" else INK)
	if not b.has_meta("sticker"):
		b.set_meta("sticker", true)
		b.mouse_entered.connect(func():
			b.pivot_offset = b.size * 0.5
			if not b.disabled:
				b.rotation_degrees = -1
		)
		b.mouse_exited.connect(func(): b.rotation = 0)

static func badge(label: Label, color: Color, fg := INK) -> void:
	label.add_theme_color_override("font_color", fg)
	label.add_theme_stylebox_override("normal", box(color, 8, 5, 0, color, 0))

static func decoration(host: Control, kind: String) -> void:
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(overlay)
	overlay.draw.connect(func():
		var mid := overlay.size.x / 2.0
		match kind:
			"slot":
				var end := overlay.size - Vector2(4, 4)
				var points := [Vector2(4, 4), Vector2(end.x, 4), end, Vector2(4, end.y)]
				for i in 4:
					overlay.draw_dashed_line(points[i], points[(i+1)%4], Color("#a6815b"), 2, 6)
			"pin":
				overlay.draw_circle(Vector2(mid, 1), 8, INK)
				overlay.draw_circle(Vector2(mid, -1), 6, SEAL)
				overlay.draw_circle(Vector2(mid-2, -3), 2, Color.WHITE)
			"tape":
				overlay.draw_rect(Rect2(mid-46, -6, 92, 16), Color("#f7dfa8dc"))
				overlay.draw_line(Vector2(mid-43, 2), Vector2(mid+43, 2), Color("#b98e59"), 1)
			"warning":
				for y in [0, overlay.size.y-12]:
					overlay.draw_rect(Rect2(10, y, overlay.size.x-20, 12), BUTTER)
					for x in range(14, int(overlay.size.x)-28, 24):
						overlay.draw_line(Vector2(x, y+12), Vector2(x+10, y), INK, 8)
	)


# IncData and older saves include decorative pictographs in display strings.
# Keep the underlying identifiers and data intact, including the Korean text.
static var _symbols: RegEx
static func plain(value: String) -> String:
	if not _symbols:
		_symbols = RegEx.create_from_string(r"[\x{1f000}-\x{1faff}\x{2600}-\x{2660}\x{2662}-\x{27bf}\x{fe0f}\x{200d}]+[ ]?")
	return _symbols.sub(value,"",true).strip_edges()
