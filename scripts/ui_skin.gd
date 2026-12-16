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

## --- ADR-026~028 PNG asset helpers -------------------------------------------
const PEN = Color("#26324a")
const APP_LINE = Color("#eceef1")
const APP_SUB = Color("#868b94")
const APP_BG_SOFT = Color("#f2f3f6")
static var _tex_cache: Dictionary = {}

## Load res://assets/ui/<name>.png (or .jpg). Missing files return null.
static func tex(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var t: Texture2D = null
	for ext in [".png", ".jpg"]:
		var path := "res://assets/ui/%s%s" % [name, ext]
		if ResourceLoader.exists(path):
			t = load(path)
			break
	_tex_cache[name] = t
	return t

static func image(name: String, min_size := Vector2.ZERO, keep := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = keep
	r.custom_minimum_size = min_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Flat app label (phone and laptop screens).
static func text(t: String, size := 14, col := INK, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TITLE if title else BODY)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## Flat rounded app surface without the paper drop shadow.
static func flat(bg: Color, radius := 10, pad := 10, edge := Color(0, 0, 0, 0), width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

## Flat app button (orange CTA, gray chip ...).
static func app_button(b: Button, bg: Color, fg := Color.WHITE, radius := 10, size := 15) -> void:
	b.add_theme_font_override("font", BODY)
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var c := bg
		if state == "hover":
			c = bg.lightened(0.06)
		elif state in ["pressed", "hover_pressed"]:
			c = bg.darkened(0.08)
		elif state == "disabled":
			c = Color("#e9ebee")
		if state == "focus":
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		else:
			b.add_theme_stylebox_override(state, flat(c, radius, 8))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", Color("#a4a9b1"))

## Paper sticker button drawn with a PNG (post-it / cream card) and centered text.
static func png_button(b: Button, png: String, fsize := 22, fg := Color("#2a1f14")) -> void:
	var t := tex(png)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if state == "focus":
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			continue
		var s := StyleBoxTexture.new()
		s.texture = t
		s.content_margin_top = 18
		s.content_margin_bottom = 10
		var dy := 2.0 if state in ["pressed", "hover_pressed"] else (-2.0 if state == "hover" else 0.0)
		s.expand_margin_top = -dy
		s.expand_margin_bottom = dy
		if state == "disabled":
			s.modulate_color = Color(0.82, 0.82, 0.82, 0.85)
		b.add_theme_stylebox_override(state, s)
	b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", fsize)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", fg.lerp(Color.GRAY, 0.6))
