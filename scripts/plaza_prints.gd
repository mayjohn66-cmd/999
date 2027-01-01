extends Control
## 광장에 거는 그림들: 입간판, 현수막, 풍선 띠, 비둘기 휘장, 덧댄 글자판.
## 화면에 그리듯 2D로 한 번 그려서 천이나 판에 입힌다. 글자는 모두 여기서 정한다.

const FONT := preload("res://assets/fonts/Jua-Regular.ttf")
const INK := Color("#22283a")
## 거리 간판 (plaza_street.gd): [글자, 바탕, 글자색, 그림]
const SHOPS := [["중앙서점","2f6d94","fff6dc","book"],["봄날 꽃집","fff5f3","d8566c","flower"],["구구커피","4a3428","f5dfb4","cup"],["동네 빵집","8a5226","fff0c8","toast"],
	["광장국수","b8342a","fff6dc","bowl"],["행복약국","2f9461","ffffff","cross"],["참새문구","f6c23a","2b3a5c","pencil"],["둥지 부동산","4f4390","fff6dc","house"]]
const STALLS := [["생선","2c5f86","ffffff"],["채소","4f8a34","fffbe6"],["꽃","fff3f4","d8566c"],["과일","d2452f","fff6dc"],["떡","fff6e4","8a5226"],["새 모이","e9a22e","3a2a18"]]
const CORNERS := [["사진관","2d3a52","ffe08a"],["세탁소","3f86b8","ffffff"],["만두","c23b2c","fff0c8"],["미용실","f0a5b4","6b2436"],["철물점","e8b23a","2b3040"],["안경","fdfaf0","1f5fa8"],
	["떡볶이","d9472f","fff6dc"],["과일나라","5f9a3a","fffbe6"],["수선집","7a5aa0","fff3dc"],["분식","f2c94c","a02c20"],["화장품","f7d9df","a83a5c"],["문구","2f8f86","ffffff"]]

var kind := ""
var words := PackedStringArray()

## 그림을 그려 재질의 paint에 입힌다. 멀리서도 자글거리지 않게 줄인 그림(밉맵)까지 만든 뒤 화가는 치운다.
static func wear(mat: ShaderMaterial, host: Node, what: String, size_px: Vector2i, lines := PackedStringArray()) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var view := SubViewport.new()
	view.size = size_px
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.disable_3d = true
	var paper: Control = new()
	paper.kind = what
	paper.words = lines
	paper.size = size_px
	view.add_child(paper)
	host.add_child(view)
	mat.set_shader_parameter("paint",view.get_texture())
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view) or not view.is_inside_tree():
		return
	var image := view.get_texture().get_image()
	if image:
		image.generate_mipmaps()
		mat.set_shader_parameter("paint",ImageTexture.create_from_image(image))
	view.queue_free()

func _line(text: String, y: float, tall: float, color: Color, edge := 0, edge_color := Color.WHITE, wide := .90) -> void:
	var px := int(tall)
	while px>8 and FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>size.x*wide:
		px -= 2
	var w := FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var at := Vector2((size.x-w)*.5,y+px*.36)
	if edge>0:
		draw_string_outline(FONT,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,edge_color)
	draw_string(FONT,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _oval(c: Vector2, r: Vector2, color: Color, tilt := 0.) -> void:
	draw_set_transform(c,tilt,Vector2(1,r.y/r.x))
	draw_circle(Vector2.ZERO,r.x,color)
	draw_set_transform(Vector2.ZERO)

## 멍한 비둘기 얼굴
func _pigeon(c: Vector2, r: float, crown := false) -> void:
	_oval(c+Vector2(0,r*1.25),Vector2(r*1.18,r*.95),Color("#557ca9"))
	_oval(c+Vector2(0,r*.72),Vector2(r*.86,r*.34),Color("#3fb39a"))
	_oval(c,Vector2(r,r*.94),Color("#7ba3cc"))
	for s in [-1.,1.]:
		_oval(c+Vector2(s*r*.52,-r*.12),Vector2.ONE*r*.40,INK)
		_oval(c+Vector2(s*r*.52,-r*.12),Vector2.ONE*r*.34,Color.WHITE)
		_oval(c+Vector2(s*r*.46+r*.05,-r*.06),Vector2.ONE*r*.18,INK)
		_oval(c+Vector2(s*r*.46,-r*.13),Vector2.ONE*r*.06,Color.WHITE)
	draw_colored_polygon(PackedVector2Array([c+Vector2(-r*.20,r*.12),c+Vector2(r*.20,r*.12),c+Vector2(0,r*.58)]),Color("#f3a43a"))
	_oval(c+Vector2(0,r*.12),Vector2(r*.22,r*.12),Color("#f6ead8"))
	if crown:
		var top := c+Vector2(0,-r*.86)
		var spikes := PackedVector2Array([top+Vector2(-r*.55,r*.12)])
		for k in 5:
			spikes.append(top+Vector2(-r*.55+r*.275*k,-r*(.48 if k%2==0 else .02)))
		spikes.append(top+Vector2(r*.55,r*.12))
		draw_colored_polygon(spikes,Color("#ffc832"))
		for k in 3:
			_oval(top+Vector2(-r*.55+r*.55*k,-r*.50),Vector2.ONE*r*.09,Color("#e8483c"))

## 식빵 한 조각
func _toast(c: Vector2, r: float) -> void:
	for row: Array in [[1.,"#8a4f1d"],[.90,"#cf8a3c"],[.70,"#fff0c8"]]:
		var k: float = r*float(row[0])
		var tone := Color(row[1])
		draw_rect(Rect2(c+Vector2(-k*.86,-k*.25),Vector2(k*1.72,k*1.20)),tone)
		for s in [-1.,0.,1.]:
			_oval(c+Vector2(s*k*.50,-k*.38),Vector2(k*.52,k*.52),tone)

## 간판에 곁들이는 작은 그림. c가 가운데, r이 절반 크기
func _icon(what: String, c: Vector2, r: float, tone: Color, back: Color) -> void:
	match what:
		"book":
			for s in [-1.,1.]:
				draw_colored_polygon(PackedVector2Array([c+Vector2(0,-r*.52),c+Vector2(s*r*.95,-r*.78),c+Vector2(s*r*.95,r*.52),c+Vector2(0,r*.80)]),tone)
				for k in 3:
					draw_line(c+Vector2(s*r*.20,-r*.24+k*r*.32),c+Vector2(s*r*.78,-r*.40+k*r*.32),back,r*.09)
			draw_line(c+Vector2(0,-r*.52),c+Vector2(0,r*.80),back,r*.10)
		"flower":
			for k in 6:
				_oval(c+Vector2.from_angle(TAU*k/6)*r*.55,Vector2.ONE*r*.36,tone)
			_oval(c,Vector2.ONE*r*.34,Color("#ffc94a"))
		"cup":
			draw_rect(Rect2(c+Vector2(-r*.72,-r*.25),Vector2(r*1.24,r*.98)),tone)
			draw_arc(c+Vector2(r*.56,r*.16),r*.30,-PI*.5,PI*.5,14,tone,r*.16)
			for s in [-.36,0.,.36]:
				draw_line(c+Vector2(s*r-r*.10,-r*.42),c+Vector2(s*r+r*.02,-r*.86),tone,r*.13)
		"toast":
			_toast(c,r)
		"bowl":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-r,-r*.02),c+Vector2(r,-r*.02),c+Vector2(r*.62,r*.76),c+Vector2(-r*.62,r*.76)]),tone)
			for s in [-.5,-.17,.17,.5]:
				draw_arc(c+Vector2(s*r,-r*.10),r*.22,PI,TAU,10,tone,r*.11)
			draw_line(c+Vector2(r*.15,-r*.12),c+Vector2(r*.95,-r*.95),tone,r*.12)
			draw_line(c+Vector2(r*.36,-r*.12),c+Vector2(r*1.12,-r*.80),tone,r*.12)
		"cross":
			draw_rect(Rect2(c-Vector2(r*.30,r*.88),Vector2(r*.60,r*1.76)),tone)
			draw_rect(Rect2(c-Vector2(r*.88,r*.30),Vector2(r*1.76,r*.60)),tone)
		"pencil":
			draw_set_transform(c,PI*.25,Vector2.ONE)
			draw_rect(Rect2(-r*.26,-r*.95,r*.52,r*1.35),tone)
			draw_rect(Rect2(-r*.26,-r*.95,r*.52,r*.26),Color("#e06a5a"))
			draw_colored_polygon(PackedVector2Array([Vector2(-r*.26,r*.40),Vector2(r*.26,r*.40),Vector2(0,r*.98)]),Color("#fff3dc"))
			draw_colored_polygon(PackedVector2Array([Vector2(-r*.10,r*.76),Vector2(r*.10,r*.76),Vector2(0,r*.98)]),tone)
			draw_set_transform(Vector2.ZERO)
		"house":
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-r*.92),c+Vector2(r,-r*.02),c+Vector2(-r,-r*.02)]),tone)
			draw_rect(Rect2(c+Vector2(-r*.70,-r*.04),Vector2(r*1.40,r*.86)),tone)
			_oval(c+Vector2(0,r*.36),Vector2.ONE*r*.28,back)
		"bus":
			draw_rect(Rect2(c-Vector2(r*.78,r*.86),Vector2(r*1.56,r*1.5)),tone)
			draw_rect(Rect2(c-Vector2(r*.60,r*.62),Vector2(r*1.20,r*.62)),back)
			for s in [-1.,1.]:
				_oval(c+Vector2(s*r*.46,r*.32),Vector2.ONE*r*.13,back)
				draw_rect(Rect2(c+Vector2(s*r*.50-r*.16,r*.60),Vector2(r*.32,r*.30)),tone)

func _sign(part: Rect2, row: Array, px: int, edge := 0.) -> void:
	var back := Color(row[1])
	var tone := Color(row[2])
	draw_rect(part,back)
	if edge>0.:
		draw_rect(part.grow(-edge*1.6),tone,false,edge)
	var w := FONT.get_string_size(row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var icon := part.size.y*.33 if row.size()>3 else 0.
	var x := part.get_center().x-(w+icon*2.9)*.5
	if icon>0.:
		_icon(row[3],Vector2(x+icon,part.get_center().y),icon,tone,back)
	draw_string(FONT,Vector2(x+icon*2.9,part.get_center().y+px*.355),row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

## 거리 간판을 모두 한 장에 (자리는 plaza_street.gd의 _signs와 같다)
func _street() -> void:
	for k in 8:
		_sign(Rect2(0,k*124,1024,124),SHOPS[k],108)
	for i in 6:
		_sign(Rect2(4+i%3*340,1000+floorf(i/3.)*118,336,114),STALLS[i],84,5.)
	var blue := Color("#2f7fb8")
	draw_rect(Rect2(4,1244,200,200),blue)
	_icon("bus",Vector2(104,1318),62.,Color.WHITE,blue)
	_sign(Rect2(4,1388,200,56),["버스","2f7fb8","ffffff"],50)
	draw_rect(Rect2(212,1244,290,200),Color("#fffdf4"))
	_sign(Rect2(212,1250,290,92),["중앙 광장","fffdf4","22283a"],62)
	_sign(Rect2(226,1350,262,80),["1번 버스","86c452","22283a"],56)
	_sign(Rect2(510,1244,510,84),["1  중앙 광장","263246","ffd75a"],66)
	_sign(Rect2(510,1336,510,97),["도심 마을버스","86c452","fff6dc"],72)
	for n in 12:
		_sign(Rect2(2+n%2*512,1460+floorf(n/2.)*66,508,58),CORNERS[n],50)
	draw_rect(Rect2(0,1856,708,112),Color("344654"))
	_sign(Rect2(2,1862,700,98),["종합민원실","344654","fff6dc"],78)
	_sign(Rect2(712,1862,230,98),["안내","2f7fb8","ffffff"],76)
	draw_rect(Rect2(0,1972,526,214),Color("b77b45"))
	_sign(Rect2(2,1974,520,210),["앉았다 가세요","b77b45","fff6dc"],82)

func _draw() -> void:
	match kind:
		"street":
			_street()
		"sign":       # 손으로 쓴 입간판
			draw_rect(Rect2(Vector2.ZERO,size),Color("#fbf1d8"))
			draw_rect(Rect2(15,15,size.x-30,size.y-30),Color("#e2703a"),false,8.)
			_pigeon(Vector2(size.x*.42,size.y*.235),size.x*.175)
			_toast(Vector2(size.x*.775,size.y*.325),size.x*.120)
			_line(words[0],size.y*.605,size.x*.285,Color("#c23b22"))
			_line(words[1],size.y*.835,size.x*.300,INK)
		"banner":     # 본관에 거는 현수막: 경축 / 비둘기 / 수 / 마리 돌파!
			draw_rect(Rect2(Vector2.ZERO,size),Color("#fffaf0"))
			draw_rect(Rect2(0,0,size.x,size.y*.27),Color("#d8332f"))
			draw_rect(Rect2(0,size.y*.27,size.x,12),Color("#f2b632"))
			draw_rect(Rect2(0,size.y*.955,size.x,size.y*.045),Color("#d8332f"))
			_line("경축",size.y*.135,size.x*.33,Color("#fff3cf"))
			_line("비둘기",size.y*.385,size.x*.235,Color("#1f5fa8"),0,Color.WHITE,.92)
			_line(words[0],size.y*.605,size.x*.42,Color("#d8332f"),14,Color("#ffe08a"),.92)
			_line("마리 돌파!",size.y*.845,size.x*.225,Color("#1f5fa8"),0,Color.WHITE,.92)
		"takeover":   # 10억 마리 뒤의 현수막
			draw_rect(Rect2(Vector2.ZERO,size),Color("#c5262b"))
			draw_rect(Rect2(14,14,size.x-28,size.y-28),Color("#ffd24a"),false,10.)
			_pigeon(Vector2(size.x*.5,size.y*.33),size.x*.20,true)
			_line(words[0],size.y*.79,size.x*.26,Color("#fff0c0"),0,Color.WHITE,.86)
		"streamer":   # 풍선에 매단 띠: 한 글자씩 세로로
			draw_rect(Rect2(Vector2.ZERO,size),Color("#fffaf0"))
			for x in [0.,size.x-16.]:
				draw_rect(Rect2(x,0,16,size.y),Color(words[1]))
			var text := words[0]
			var step := size.y/(text.length()+.6)
			for i in text.length():
				_line(text[i],step*(i+.80),minf(size.x*.78,step*.96),Color(words[1]) if i%2==0 else INK)
		"crest":      # 비둘기 휘장
			var c := size*.5
			var r := size.x*.49
			for row: Array in [[1.,"#a86a14"],[.955,"#ffd24a"],[.84,"#17605e"],[.80,"#1f8a80"],[.70,"#fff3cf"]]:
				draw_circle(c,r*float(row[0]),Color(row[1]))
			_pigeon(c+Vector2(0,-r*.02),r*.38,true)
		"patch":      # 덧댄 글자판: 중앙광장 → 구구광장
			draw_rect(Rect2(Vector2.ZERO,size),Color("#c98f52"))
			for k in 4:
				draw_line(Vector2(0,size.y*(.2+.2*k)),Vector2(size.x,size.y*(.21+.2*k)),Color("#a8713a"),4.)
			for p in [Vector2(.09,.09),Vector2(.91,.09),Vector2(.09,.91),Vector2(.91,.91)]:
				draw_circle(p*size,size.x*.035,Color("#5b4330"))
			_line(words[0],size.y*.52,size.x*.86,Color("#fff8e6"),10,Color("#7d4d24"))
