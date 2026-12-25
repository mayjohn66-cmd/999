extends Control
## 광장에 거는 그림들: 입간판, 현수막, 풍선 띠, 비둘기 휘장, 덧댄 글자판.
## 화면에 그리듯 2D로 한 번 그려서 천이나 판에 입힌다. 글자는 모두 여기서 정한다.

const FONT := preload("res://assets/fonts/Jua-Regular.ttf")
const INK := Color("#22283a")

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

func _draw() -> void:
	match kind:
		"sign":       # 손으로 쓴 입간판
			draw_rect(Rect2(Vector2.ZERO,size),Color("#fbf1d8"))
			draw_rect(Rect2(15,15,size.x-30,size.y-30),Color("#e2703a"),false,8.)
			_pigeon(Vector2(size.x*.42,size.y*.235),size.x*.175)
			_toast(Vector2(size.x*.775,size.y*.325),size.x*.120)
			_line(words[0],size.y*.605,size.x*.285,Color("#c23b22"))
			_line(words[1],size.y*.835,size.x*.300,INK)
		"banner":     # 청사에 거는 현수막: 경축 / 새 / 수 / 마리 돌파!
			draw_rect(Rect2(Vector2.ZERO,size),Color("#fffaf0"))
			draw_rect(Rect2(0,0,size.x,size.y*.27),Color("#d8332f"))
			draw_rect(Rect2(0,size.y*.27,size.x,12),Color("#f2b632"))
			draw_rect(Rect2(0,size.y*.955,size.x,size.y*.045),Color("#d8332f"))
			_line("경축",size.y*.135,size.x*.33,Color("#fff3cf"))
			_line("새 "+words[0],size.y*.485,size.x*.40,Color("#d8332f"),14,Color("#ffe08a"),.92)
			_line("마리 돌파!",size.y*.785,size.x*.225,Color("#1f5fa8"),0,Color.WHITE,.92)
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
		"patch":      # 덧댄 글자판: 구포구청 → 구구구청
			draw_rect(Rect2(Vector2.ZERO,size),Color("#c98f52"))
			for k in 4:
				draw_line(Vector2(0,size.y*(.2+.2*k)),Vector2(size.x,size.y*(.21+.2*k)),Color("#a8713a"),4.)
			for p in [Vector2(.09,.09),Vector2(.91,.09),Vector2(.09,.91),Vector2(.91,.91)]:
				draw_circle(p*size,size.x*.035,Color("#5b4330"))
			_line(words[0],size.y*.52,size.x*.86,Color("#fff8e6"),10,Color("#7d4d24"))
