extends Control
## 단계 축하 카드 (v7 만화 컷): 몇 마리에 닿았는지, 광장에 무엇이 생겼는지, 사람들이 뭐라는지. 딱 셋만 보여 준다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const TALL := 168.0
const TOP := 116.0                # 위쪽 화면 정보 바로 아래
const SLAM := .17                 # 컷이 끼어드는 시간
const NEXT := .12                 # 그 뒤에 이름표가, 또 그 뒤에 한마디가 붙는다

var _count := ""
var _title := ""
var _news := ""
var _t := -1.0
var _life := 5.2

func _ready() -> void:
	name = "MilestoneCard"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()

func open(count: String, title: String, news: String, seconds := 5.2) -> void:
	_count = count
	_title = title
	_news = news
	_life = seconds
	_t = 0.
	var wide := maxf(Comic.wide(Ink.NUMBER,_count,50)+120.,maxf(Comic.wide(Ink.BOLD,_title,24)+150.,Comic.wide(Ink.MEDIUM,_news,17)+110.))
	size = Vector2(clampf(wide,560.,1000.),TALL)
	pivot_offset = size*.5
	show()
	advance(0.)

func advance(delta: float) -> void:
	if _t<0.:
		return
	_t += delta
	var u := Comic.back(_t/SLAM)
	scale = Vector2.ONE*lerpf(1.14,1.,u)
	position = Vector2((get_parent_area_size().x-size.x)*.5-170.*(1.-u),TOP)
	modulate.a = smoothstep(0.,SLAM*.5,_t)*(1.-smoothstep(_life-.25,_life,_t))
	queue_redraw()
	if _t>=_life:
		_t = -1.
		hide()

func _draw() -> void:
	var wide := size.x
	var sheet := PackedVector2Array([Vector2(20,0),Vector2(wide,10),Vector2(wide-22,TALL),Vector2(0,TALL-12)])
	Comic.fill(self,Comic.moved(sheet,Vector2(8,9)),Comic.SHADE)
	Comic.cut(self,sheet,"orange")
	# 몇 마리
	draw_set_transform(Vector2(wide*.5,50.),-.012,Vector2.ONE*(1.+.06*sin(PI*clampf((_t-SLAM*.5)/.3,0.,1.))))
	Comic.shout(self,Ink.NUMBER,_count,Vector2(-Comic.wide(Ink.NUMBER,_count,50)*.5,0.),50,Color.WHITE,13,Vector2(5,5))
	draw_set_transform(Vector2.ZERO)
	# 무엇이 생겼는지
	var v := clampf((_t-NEXT)/.15,0.,1.)
	if v>0.:
		var w := Comic.wide(Ink.BOLD,_title,24)+56.
		draw_set_transform(Vector2(wide*.5,103.),0.,Vector2.ONE*lerpf(1.35,1.,Comic.back(v)))
		Comic.panel(self,Comic.slab(Rect2(-w*.5,-20.,w,40.),9.),Ink.YELLOW,Comic.BLACK,3.5,Vector2(4,4))
		Comic.write(self,Ink.BOLD,_title,-(w-56.)*.5,0.,24,Comic.BLACK)
		draw_set_transform(Vector2.ZERO)
	# 사람들의 한마디
	var a := smoothstep(NEXT*2.,NEXT*2.+.15,_t)
	if a>0.:
		Comic.write(self,Ink.MEDIUM,_news,(wide-Comic.wide(Ink.MEDIUM,_news,17))*.5,142.,17,Color(1,1,1,a),7)
