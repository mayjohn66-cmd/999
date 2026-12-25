extends Control
## 단계 축하 카드: 몇 마리에 닿았는지, 광장에 무엇이 생겼는지, 사람들이 뭐라는지. 딱 셋만 보여 준다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const WIDE := 620.0

var _count := ""
var _title := ""
var _news := ""
var _t := -1.0
var _life := 5.2
var _size := Vector2(WIDE,176)

func _ready() -> void:
	name = "MilestoneCard"
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func open(count: String, title: String, news: String, seconds := 5.2) -> void:
	_count = count
	_title = title
	_news = news
	_life = seconds
	_t = 0.
	var wide := maxf(_wide(Ink.BOLD,_title,29),_wide(Ink.MEDIUM,_news,18))+96.
	_size = Vector2(clampf(maxf(wide,_wide(Ink.NUMBER,_count,46)+150.),440.,900.),172)
	size = _size
	pivot_offset = _size*.5
	show()
	advance(0.)

func advance(delta: float) -> void:
	if _t<0.:
		return
	_t += delta
	var full := get_parent_area_size()
	var u := minf(1.,_t/.42)
	var back := 1.+2.7*pow(u-1.,3.)+1.7*pow(u-1.,2.)
	scale = Vector2.ONE*lerpf(.55,1.,back)
	rotation = -.018+.05*(1.-u)
	position = Vector2((full.x-_size.x)*.5,126.)
	modulate.a = smoothstep(0.,.12,_t)*(1.-smoothstep(_life-.3,_life,_t))
	queue_redraw()
	if _t>=_life:
		_t = -1.
		hide()

static func _wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func _middle(font: Font, words: String, y: float, px: int, color: Color, edge := 0, edge_color := Color.BLACK) -> void:
	var at := Vector2((_size.x-_wide(font,words,px))*.5,y)
	if edge>0:
		draw_string_outline(font,at+Vector2(0,3),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,edge_color)
		draw_string_outline(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,edge_color)
	draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	var sheet := Rect2(0,34,_size.x,_size.y-34)
	draw_rect(Rect2(sheet.position+Vector2(6,7),sheet.size),Ink.INK)
	draw_rect(sheet,Ink.INK)
	draw_rect(sheet.grow(-4),Color("#fff3cf"))
	# 빛살
	var c := Vector2(_size.x*.5,36)
	for k in 9:
		var a := PI*(k+.5+.5*sin(_t*.5))/9.
		var far := 300.
		var p := PackedVector2Array([c])
		for w: float in [-.075,.075]:
			var d := Vector2(cos(a+w),sin(a+w))
			var stop := minf(far,minf((sheet.end.y-4.-c.y)/maxf(.01,d.y),(sheet.size.x*.5-4.)/maxf(.01,absf(d.x))))
			p.append(c+d*stop)
		draw_colored_polygon(p,Color("#ffe08a",.75))
	# 붉은 리본
	var w := _wide(Ink.NUMBER,_count,46)+92.
	var left := (_size.x-w)*.5
	var ribbon := Rect2(left,0,w,64)
	for s in [-1.,1.]:
		var x := ribbon.position.x if s<0. else ribbon.end.x
		draw_colored_polygon(PackedVector2Array([Vector2(x-s*10,14),Vector2(x+s*34,14),Vector2(x+s*20,44),Vector2(x+s*34,74),Vector2(x-s*10,74)]),Ink.INK)
		draw_colored_polygon(PackedVector2Array([Vector2(x-s*8,18),Vector2(x+s*26,18),Vector2(x+s*13,44),Vector2(x+s*26,70),Vector2(x-s*8,70)]),Color("#a92a24"))
	draw_rect(ribbon.grow(3),Ink.INK)
	draw_rect(ribbon,Color("#e8433a"))
	draw_rect(Rect2(ribbon.position+Vector2(0,5),Vector2(ribbon.size.x,3)),Color(1,1,1,.28))
	_middle(Ink.NUMBER,_count,47,46,Color("#fff6da"),9,Color("#5c100c"))
	_middle(Ink.BOLD,_title,110,29,Ink.INK)
	_middle(Ink.MEDIUM,_news,143,18,Color("#6b4a1c"))
