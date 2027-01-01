extends RefCounted
## 만화 화면의 공용 그리기 (v7): 사선으로 기운 패널, 굵은 테두리, 딱딱한 그림자. 둥근 모서리는 쓰지 않는다.
## 광장의 화면 정보 · 저녁 정산 · 폰 바깥의 단추 · 새 동물 배너 · 엔딩 결과가 모두 이 파일로 그린다.
## 시안: docs/references/in_game_hud_spec.png · day_settlement_spec.png · discovery_toast_spec.png · ending_result_spec.png

const Ink = preload("res://scripts/ui/ink_ui.gd")
const SCREEN := Vector2(1280,720)
const BLACK := Color("#101014")
const WHITE := Color("#fffdf7")
const NAVY := Color("#27314b")
const SKY := Color("#38bdf8")
const SHADE := Color(0,0,0,.5)
const STICKER := "res://assets/ui/sfx_comic/ui_sfx_%s.png"
const PANEL := "res://assets/ui/comic_panels/ui_comic_panel_%s.png"
## 컷 그림에서 먹선 안쪽의 네 꼭짓점 (그림의 픽셀. 왼쪽 위부터 시계 방향)
const PANEL_IN := {
	"blue": [Vector2(15,51),Vector2(520,16),Vector2(470,325),Vector2(15,325)],
	"orange": [Vector2(73,9),Vector2(500,9),Vector2(500,327),Vector2(4,327)],
	"slate": [Vector2(16,9),Vector2(512,9),Vector2(443,322),Vector2(16,339)],
	"navy": [Vector2(60,9),Vector2(523,9),Vector2(523,298),Vector2(23,320)],
}
const MESH := 10                  # 그림을 칸에 맞춰 늘일 때 나누는 칸 수
static var _kept := {}

## 위쪽이 오른쪽으로 lean만큼 기운 네모. 왼쪽 위부터 시계 방향
static func slab(box: Rect2, lean := 11.) -> PackedVector2Array:
	return PackedVector2Array([box.position+Vector2(lean,0),Vector2(box.end.x,box.position.y),box.end-Vector2(lean,0),Vector2(box.position.x,box.end.y)])

## 테두리만큼 부풀리거나 줄인 모양
static func grown(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := Geometry2D.offset_polygon(points,by,Geometry2D.JOIN_MITER)
	return out[0] if not out.is_empty() else points

static func moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.,by)*points

## 가장자리까지 매끈한 다각형
static func fill(on: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	if color.a<=0.:
		return
	on.draw_colored_polygon(points,color)
	if color.a>=1.:
		var ring := points.duplicate()
		ring.append(points[0])
		on.draw_polyline(ring,color,1.,true)

## 그림자 → 테두리 → 바탕. points는 테두리까지 넣은 바깥 모양이다.
static func panel(on: CanvasItem, points: PackedVector2Array, tone: Color, rim := BLACK, wide := 4., drop := Vector2(6,6), shade := BLACK) -> void:
	if drop!=Vector2.ZERO:
		fill(on,moved(points,drop),shade)
	if wide>0.:
		fill(on,points,rim)
		fill(on,grown(points,-wide),tone)
	else:
		fill(on,points,tone)

## 사선 막대의 from ~ to만큼 (0 ~ 1). 끝도 같은 기울기로 잘린다.
static func band(on: CanvasItem, box: Rect2, lean: float, from: float, to: float, tone: Color, tail := Color.TRANSPARENT) -> void:
	if to<=from:
		return
	var run := box.size.x-lean
	var a := box.position.x+run*clampf(from,0.,1.)
	var b := box.position.x+run*clampf(to,0.,1.)
	var points := PackedVector2Array([Vector2(a+lean,box.position.y),Vector2(b+lean,box.position.y),Vector2(b,box.end.y),Vector2(a,box.end.y)])
	if tail.a>0.:
		on.draw_polygon(points,PackedColorArray([tail,tone,tone,tail]))
	else:
		on.draw_colored_polygon(points,tone)

## 만화 한 컷: 그림자 없이 굵은 먹선을 두르고, 기획이 준 컷 그림(blue · orange · slate · navy)을 네 꼭짓점에 맞춰 깐다.
static func cut(on: CanvasItem, points: PackedVector2Array, art: String, wide := 5.5) -> void:
	fill(on,points,BLACK)
	stretch(on,_art(PANEL%art),PANEL_IN[art],grown(points,-wide))

## 그림 속의 네모(from, 픽셀)를 화면의 네모(to)에 늘여 깐다.
static func stretch(on: CanvasItem, art: Texture2D, from: Array, to: PackedVector2Array, tint := Color.WHITE) -> void:
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var full := art.get_size()
	for j in MESH+1:
		for i in MESH+1:
			var u := float(i)/MESH
			var v := float(j)/MESH
			at.append(to[0].lerp(to[1],u).lerp(to[3].lerp(to[2],u),v))
			uv.append((from[0] as Vector2).lerp(from[1],u).lerp((from[3] as Vector2).lerp(from[2],u),v)/full)
	for j in MESH:
		for i in MESH:
			var k := j*(MESH+1)+i
			index.append_array([k,k+1,k+MESH+2,k,k+MESH+2,k+MESH+1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(),index,at,PackedColorArray([tint]),uv,PackedInt32Array(),PackedFloat32Array(),art.get_rid())

## 그림 뒤에 딱딱한 먹 그림자를 깐다.
static func stamp(on: CanvasItem, art: Texture2D, box: Rect2, drop := Vector2(8,8), tint := Color.WHITE) -> void:
	on.draw_texture_rect(art,Rect2(box.position+drop,box.size),false,Color(BLACK,tint.a))
	on.draw_texture_rect(art,box,false,tint)

## 먹 테두리와 딱딱한 그림자를 두른 큰 글씨. 왼쪽 가운데가 at에 온다. 쓴 너비를 돌려준다.
static func shout(on: CanvasItem, font: Font, text: String, at: Vector2, px: int, color: Color, edge := 10, drop := Vector2(4,4)) -> float:
	write(on,font,text,at.x+drop.x,at.y+drop.y,px,BLACK,edge)
	return write(on,font,text,at.x,at.y,px,color,edge)

## 기울여 내지르는 효과 글씨 (구구구!! 챠링!!). middle이 글씨 한가운데다.
static func cry(on: CanvasItem, text: String, middle: Vector2, px: int, turn: float, color := Color.WHITE, size := 1.) -> void:
	on.draw_set_transform_matrix(Transform2D(Vector2.from_angle(turn)*size,(Vector2.from_angle(turn+PI*.5)+Vector2(-.20,0.))*size,middle))
	shout(on,Ink.BOLD,text,Vector2(-wide(Ink.BOLD,text,px)*.5,0.),px,color,roundi(px*.26),Vector2(4,4))
	on.draw_set_transform_matrix(Transform2D.IDENTITY)

## 네모난 이름표: 먹선 + 딱딱한 그림자
static func tag(on: CanvasItem, box: Rect2, text: String, px: int, tone: Color, ink := BLACK, rim := BLACK, thick := 3.5, drop := Vector2(4,5)) -> void:
	on.draw_rect(Rect2(box.position+drop,box.size),BLACK)
	on.draw_rect(box,rim)
	on.draw_rect(box.grow(-thick),tone)
	write(on,Ink.BOLD,text,box.get_center().x-wide(Ink.BOLD,text,px)*.5,box.get_center().y,px,ink)

static func wide(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 너비에 들어갈 때까지 글씨를 줄인다.
static func fit(font: Font, text: String, px: int, room: float) -> int:
	while px>10 and wide(font,text,px)>room:
		px -= 1
	return px

## x에서 시작해 y가 글씨 가운데에 오게 쓴다. 쓴 너비를 돌려준다. edge가 있으면 그만큼 테두리를 두른다.
static func write(on: CanvasItem, font: Font, text: String, x: float, y: float, px: int, color: Color, edge := 0, ink := BLACK) -> float:
	var at := Vector2(x,y+(font.get_ascent(px)-font.get_descent(px))*.5)
	if edge>0:
		on.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Color(ink,color.a))
	on.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	return wide(font,text,px)

## 낱말을 줄에 나눠 담는다. 줄마다 길이가 비슷하고, 문장이나 쉼표에서 줄이 바뀌는 쪽을 고른다. 못 담으면 빈 배열
static func fold(font: Font, px: int, text: String, room: float, most := 3) -> PackedStringArray:
	var words := text.split(" ",false)
	var gap := wide(font," ",px)
	var upto := PackedFloat32Array([0.])            # 첫 낱말부터 여기까지의 너비. 글꼴에 묻는 것은 낱말마다 한 번뿐이다
	for word in words:
		upto.append(upto[-1]+wide(font,word,px)+gap)
	var best := []
	var least := INF
	for k in range(1,mini(most,words.size())+1):
		var at := range(k)+[words.size()]           # 줄마다 첫 낱말, 그리고 끝
		while true:
			var longest := 0.
			for i in k:
				longest = maxf(longest,upto[at[i+1]]-upto[at[i]]-gap)
			if longest<=room:
				var cost := k*.22
				for i in k:
					cost += pow((longest-(upto[at[i+1]]-upto[at[i]]-gap))/room,2.)
					if i+1<k:
						var last := words[at[i+1]-1][-1]
						cost -= .22 if last in "!?…—~" else .18 if last=="," else 0.
				if cost<least:
					least = cost
					best = at.duplicate()
			var j := k-1
			while j>0 and at[j]==words.size()-k+j:
				j -= 1
			if j<=0:
				break
			at[j] += 1
			for n in range(j+1,k):
				at[n] = at[n-1]+1
	var lines := PackedStringArray()
	for i in best.size()-1:
		lines.append(" ".join(words.slice(best[i],best[i+1])))
	return lines

## 아주 살짝 넘쳤다 돌아오는 곡선 (찍히고 튀어나오는 것들)
static func back(u: float) -> float:
	var v := clampf(u,0.,1.)-1.
	return 1.+2.7*v*v*v+1.7*v*v

## 만화 효과 글씨 스티커: coo · whoosh · ching · boom · fweet · stop · new · clear
static func sticker(what: String) -> Texture2D:
	return _art(STICKER%what)

## 그리는 동안 놓치지 않게 그림을 쥐고 있는다. 놓치면 하얀 네모로 나온다.
static func _art(path: String) -> Texture2D:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]

## 네모 안에 그림을 비율 그대로 꽉 차게 놓을 자리
static func inside(art: Texture2D, center: Vector2, side: float) -> Rect2:
	var full := art.get_size()
	var s := full*side/maxf(full.x,full.y)
	return Rect2(center-s*.5,s)

## 기운 먹지 단추의 바탕. Button의 모양으로 그대로 넣는다.
class Slab extends StyleBox:
	var tone := Color.WHITE
	var rim := BLACK
	var lean := 11.
	var wide := 4.
	var drop := Vector2(5,5)
	var push := Vector2.ZERO            # 눌려 내려가거나 들린 만큼

	static func make(tone_: Color, rim_ := BLACK, pad := Vector2(26,10), drop_ := Vector2(5,5), push_ := Vector2.ZERO, lean_ := 11., wide_ := 4.) -> Slab:
		var out := Slab.new()
		out.tone = tone_
		out.rim = rim_
		out.lean = lean_
		out.wide = wide_
		out.drop = drop_
		out.push = push_
		out.content_margin_left = pad.x+push_.x
		out.content_margin_right = pad.x-push_.x
		out.content_margin_top = pad.y+push_.y
		out.content_margin_bottom = pad.y-push_.y
		return out

	func _draw(to: RID, rect: Rect2) -> void:
		var points := PackedVector2Array([rect.position+Vector2(lean,0),Vector2(rect.end.x,rect.position.y),rect.end-Vector2(lean,0),Vector2(rect.position.x,rect.end.y)])
		if drop!=Vector2.ZERO:
			_paint(to,Transform2D(0.,drop)*points,BLACK)
		points = Transform2D(0.,push)*points
		_paint(to,points,rim)
		var inner := Geometry2D.offset_polygon(points,-wide,Geometry2D.JOIN_MITER)
		if not inner.is_empty():
			_paint(to,inner[0],tone)

	static func _paint(to: RID, points: PackedVector2Array, color: Color) -> void:
		RenderingServer.canvas_item_add_polygon(to,points,PackedColorArray([color]))
		var ring := points.duplicate()
		ring.append(points[0])
		RenderingServer.canvas_item_add_polyline(to,ring,PackedColorArray([color]),1.,true)

## 기운 단추: 마우스를 대면 밝아지며 들리고, 누르면 그림자 안으로 꾹 들어간다.
static func button(b: Button, tone: Color, ink: Color, px := 20, pad := Vector2(28,11), rim := BLACK, lean := 11.) -> void:
	b.add_theme_font_override("font",Ink.BOLD)
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_constant_override("outline_size",0)
	var hot := tone.lerp(Color.WHITE,.35) if tone.get_luminance()>.3 else tone.lightened(.16)
	b.add_theme_stylebox_override("normal",Slab.make(tone,rim,pad,Vector2(5,5),Vector2.ZERO,lean))
	b.add_theme_stylebox_override("hover",Slab.make(hot,rim,pad,Vector2(5,5),Vector2(-2,-2),lean))
	for what in ["pressed","hover_pressed"]:
		b.add_theme_stylebox_override(what,Slab.make(tone.darkened(.08),rim,pad,Vector2.ZERO,Vector2(4,4),lean))
	b.add_theme_stylebox_override("disabled",Slab.make(tone.lerp(Color("#8d9098"),.6),rim,pad,Vector2(5,5),Vector2.ZERO,lean))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for what in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(what,ink)
	b.add_theme_color_override("font_disabled_color",Color(ink,.5))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
