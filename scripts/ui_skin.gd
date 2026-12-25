extends RefCounted

const BODY = preload("res://assets/fonts/Jua-Regular.ttf")
const TITLE = preload("res://assets/fonts/BlackHanSans-Regular.ttf")
## Symbols (₩ · ● ↻ → ...) that the Korean fonts lack. Without a fallback the engine searches
## the system fonts for every label it builds, 1~3 ms each. Linked in code rather than in the
## .import files: a fresh checkout can drop the link when the fonts import in another order.
static var _linked := _link_symbols()
static func _link_symbols() -> bool:
	var medium: Array[Font] = [preload("res://assets/fonts/BilligeonSymbols-Medium.otf")]
	var bold: Array[Font] = [preload("res://assets/fonts/BilligeonSymbols-Bold.otf")]
	for f: Font in [BODY, preload("res://assets/fonts/GyeonggiTitle-Medium.ttf"), preload("res://assets/fonts/NanumGothic-Regular.ttf")]:
		f.fallbacks = medium
	for f: Font in [TITLE, preload("res://assets/fonts/GyeonggiTitle-Bold.ttf"), preload("res://assets/fonts/NanumGothic-Bold.ttf")]:
		f.fallbacks = bold
	return true

const INK = Color("#1e1e24")
const CREAM = Color("#fff8eb")
const BUTTER = Color("#ffd23f")
const MINT = Color("#38d9a9")
const PINK = Color("#ffccd5")
const ORANGE = Color("#ff6f0f")
const NOTE = Color("#fff3b0")
const KRAFT = Color("#f5ead3")
const CARTON = Color("#dfb881")
const PAPER = Color("#f8f4e8")
const NAVY = Color("#234078")
const SEAL = Color("#c92a2a")
const PEN = Color("#261e16")
const YELLOW = Color("#ffe875")
const TRAY = Color("#d9b88c")
const Paper = preload("res://scripts/paper_style.gd")

static func paper(bg: Color, pad := 8, depth := 4, edge := PEN, width := 3) -> Paper:
	return Paper.new(bg,pad,depth,edge,width)

# The phone's app, status bar, messages and bottom sheets keep their native style.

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

static func button(b: Button, color: Color, pad := 7, ink := PEN, edge := PEN, border := 3) -> void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var down: bool = state in ["pressed","hover_pressed"]
		var depth := 1 if down else (6 if state=="hover" else 4)
		var surface := Color("#dfd3bc") if state=="disabled" else color
		if state=="hover":
			surface = surface.lightened(.08)
		var dy := 3 if down else (-2 if state=="hover" else 0)
		b.add_theme_stylebox_override(state,Paper.new(surface,pad,depth,edge,border,dy))
		var key: String = "font_color" if state=="normal" else "font_"+state+"_color"
		b.add_theme_color_override(key,Color("#655745") if state=="disabled" else ink)
	b.add_theme_color_override("font_focus_color",ink)
	var focus := box(Color.TRANSPARENT,1,0,0,Color("#994d17"),2)
	focus.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus",focus)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not b.has_meta("paper"):
		b.set_meta("paper",true)
		b.mouse_entered.connect(func():
			if not b.disabled:
				b.pivot_offset = b.size*.5
				b.rotation_degrees = float(b.get_meta("tilt",0.))-.85
		)
		b.mouse_exited.connect(func(): b.rotation_degrees = float(b.get_meta("tilt",0.)))

static func tilt(host: Control, angle: float) -> void:
	host.set_meta("tilt",angle)
	host.pivot_offset = host.size*.5
	host.rotation_degrees = angle

static func badge(label: Label, color: Color, fg := PEN, phone := false) -> void:
	label.add_theme_color_override("font_color",fg)
	label.add_theme_stylebox_override("normal",box(color,8,5,0,color,0) if phone else paper(color,5,0,color,0))

static func tape(host: Control, fraction := .5, width := 78., angle := -6., height := 21.) -> void:
	# Draw on the sheet itself. No extra Container child to change minimum size.
	host.draw.connect(func():
		var center := Vector2(host.size.x*fraction,1)
		if host is Button:
			if host.get_draw_mode()==BaseButton.DRAW_PRESSED:
				center.y += 3
			elif host.is_hovered() and not host.disabled:
				center.y -= 2
		host.draw_set_transform(center,deg_to_rad(angle))
		var points := PackedVector2Array()
		for side in [-1,1]:
			for i in 9:
				var tooth := 1.7 if i%2==1 else 0.
				points.append(Vector2(side*(width*.5-tooth),side*height*(i/8.-.5)))
		host.draw_colored_polygon(points,Color("#f8e59bc9"))
		host.draw_polyline(points,Color("#ac7e3866"),1.,true)
		host.draw_line(points[-1],points[0],Color("#b6893d7c"),1.,true)
		for row in [-.27,-.07,.18]:
			host.draw_line(Vector2(-width*.47,row*height),Vector2(width*.47,row*height),Color("#fff7d93f"),1.)
		host.draw_set_transform(Vector2.ZERO)
	)

static func seal(diameter: float, words: String, angle := 12.) -> Label:
	var seal_label := Label.new()
	seal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_label.size = Vector2.ONE*diameter
	seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal_label.add_theme_font_override("font",TITLE)
	seal_label.add_theme_font_size_override("font_size",int(diameter*.229))
	seal_label.add_theme_constant_override("line_spacing",-2)
	seal_label.add_theme_color_override("font_color",SEAL)
	var disc := box(Color("#fff0d4"),int(diameter*.5),0,0,SEAL,3)
	disc.corner_detail = 14
	seal_label.add_theme_stylebox_override("normal",disc)
	seal_label.text = words
	tilt(seal_label,angle)
	seal_label.draw.connect(func():
		var r := diameter*.5
		var center := Vector2(r,r)
		for i in 4:
			seal_label.draw_arc(center,r-5.5,PI*.5*i+.035,PI*.5*(i+1)-.055,24,Color("#c92a2aaf"),1.,true)
		for side in [-1,1]:
			seal_label.draw_circle(center+Vector2(r*.71*side,0),1.55,SEAL)
	)
	return seal_label

static func decoration(host: Control, kind: String) -> void:
	if kind=="tape":
		tape(host,.5,107,-4,23)
		return
	host.draw.connect(func():
		var mid := host.size.x*.5
		match kind:
			"slot":
				var end := host.size - Vector2(4,4)
				var points := [Vector2(4,4),Vector2(end.x,4),end,Vector2(4,end.y)]
				for i in 4:
					host.draw_dashed_line(points[i],points[(i+1)%4],Color("#967446"),2,6)
			"pin":
				host.draw_circle(Vector2(mid+2,3),8,Color("#36190c80"))
				host.draw_circle(Vector2(mid,1),8,PEN)
				host.draw_circle(Vector2(mid,-1),6,SEAL)
				host.draw_circle(Vector2(mid-2,-3),2,Color.WHITE)
			"warning":
				for y in [0,host.size.y-12]:
					host.draw_rect(Rect2(10,y,host.size.x-20,12),BUTTER)
					for x in range(14,int(host.size.x)-24,22):
						host.draw_line(Vector2(x,y+12),Vector2(x+10,y),INK,7)
			"carton":
				for i in range(6,int(host.size.x)-3,7):
					host.draw_line(Vector2(i,3),Vector2(i,host.size.y-3),Color("#834e2e28"),2.)
					host.draw_line(Vector2(i+3,3),Vector2(i+3,host.size.y-3),Color("#ffeec146"))
				host.draw_rect(Rect2(6,5,host.size.x-12,host.size.y-10),Color("#6436144d"),false,1.5)
	)

# IncData and older saves include decorative pictographs in display strings.
# Keep the underlying identifiers and data intact, including the Korean text.
static var _symbols: RegEx
static func plain(value: String) -> String:
	if not _symbols:
		_symbols = RegEx.create_from_string(r"[\x{1f000}-\x{1faff}\x{231a}-\x{23ff}\x{2b00}-\x{2bff}\x{25aa}\x{25ab}\x{20e3}\x{2600}-\x{2660}\x{2662}-\x{27bf}\x{fe0f}\x{200d}]+[ ]?")
	return _symbols.sub(value,"",true).strip_edges()
## --- ADR-026~028 PNG asset helpers -------------------------------------------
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

## 한글이 낱말 중간에서 줄바꿈되지 않게 글자 사이를 보이지 않는 이음표로 묶는다.
static func keep(words: String) -> String:
	var out := ""
	for i in words.length():
		out += words[i]
		if i + 1 < words.length() and not words[i] in " \n" and not words[i + 1] in " \n":
			out += "\u2060"
	return out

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
