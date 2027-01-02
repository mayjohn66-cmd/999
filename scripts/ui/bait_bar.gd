extends Control
## 한가운데 아래: 지금 던지는 먹이(끝없이 던진다)와 필살기 [Q] 궤도 바게트의 칸 (v7 시안 in_game_hud_spec.png).
## 먹이를 바꾸는 것은 저녁의 구구마켓에서 한다. 필살기 칸은 사고 나면 나타나고, 쉬는 동안 부채꼴 덮개가 시계 방향으로 걷힌다.

const Comic = preload("res://scripts/ui/comic.gd")
const Ink = preload("res://scripts/ui/ink_ui.gd")
const TALL := 69.0
const LEAN := 11.0
const SLOT := 79.0                # 필살기 칸의 너비

var _bump := 0.0                  # 던질 때마다 톡
var _ready_pop := 0.0             # 필살기가 다 찼다: 통!
var _nope := 0.0                  # 아직 못 쓴다: 도리도리
var _clock := 0.0
var _bread: Texture2D             # 그리는 동안만 들고 있으면 화면에 나오기 전에 지워져 하얀 네모가 된다
var _caller: Texture2D

func _ready() -> void:
	name = "Baits"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	offset_left = -400
	offset_right = 400
	offset_top = -130
	offset_bottom = -23
	GameState.ultimate_ready.connect(func() -> void:
		_ready_pop = 1.
		Sfx.cue("rummage_coin_find",-14.,1.3))
	GameState.ultimate_grew.connect(func(_level: int) -> void:
		_ready_pop = 1.
		queue_redraw())
	GameState.bait_changed.connect(func(_id: String) -> void: queue_redraw())
	GameState.bait_throw_started.connect(func(_ctx: Dictionary) -> void: _bump = 1.)

func refresh() -> void:
	queue_redraw()

## Q를 눌렀지만 아직 쉬는 중이다.
func busy() -> void:
	_nope = 1.
	Sfx.cue("phone_tab_tap",-12.,.7,200)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if GameState.ultimate>0:
		_clock = fposmod(_clock+delta,60.)
		_ready_pop = maxf(0.,_ready_pop-delta*2.2)
		_nope = maxf(0.,_nope-delta*2.6)
		queue_redraw()
	if _bump>0.:
		_bump = maxf(0.,_bump-delta*5.)
		queue_redraw()

## 먹이 칸의 너비. 이름이 길면 그만큼 늘어난다.
func _card_wide() -> float:
	return maxf(192.,84.+Comic.wide(Ink.BOLD,GameState.selected_def().name,20)+30.)

func _draw() -> void:
	var def := GameState.selected_def()
	var w := _card_wide()
	var all := w+(SLOT+3. if GameState.ultimate>0 else 0.)
	var box := Rect2((size.x-all)*.5,size.y-TALL,w,TALL)
	Comic.panel(self,Comic.slab(box,LEAN),Comic.WHITE,Comic.BLACK,4.,Vector2(5,5))
	_bread = ModelPhoto.bait(def.id)
	draw_texture_rect(_bread,Comic.inside(_bread,box.position+Vector2(46.,TALL*.5),58.*(1.-.12*sin(PI*_bump))),false)
	Comic.write(self,Ink.BOLD,"TIER %d · 무한 투척"%def.tier,box.position.x+79.,box.position.y+24.,12,Color("#c8500f"))
	Comic.write(self,Ink.BOLD,def.name,box.position.x+79.,box.position.y+44.,20,Comic.BLACK)
	if GameState.ultimate>0:
		_draw_call(Rect2(box.end.x+3.,box.position.y,SLOT,TALL))

## 필살기 칸: 쉬는 동안에는 어둡게 덮인 부채꼴이 시계 방향으로 걷히고 남은 초를 적는다. 다 차면 금빛 테두리가 숨을 쉰다.
func _draw_call(box: Rect2) -> void:
	var left := GameState.ultimate_left
	var ready := left<=0.
	box.position.x += sin(_nope*28.)*5.*_nope
	box = box.grow(4.*sin(PI*_ready_pop)*_ready_pop)
	var breath := .5+.5*sin(_clock*3.6)
	var shape := Comic.slab(box,LEAN)
	if ready:
		Comic.fill(self,Comic.grown(shape,4.+2.*breath),Color("#ffc52e",.25+.25*breath))
	Comic.panel(self,shape,Comic.BLACK,Ink.YELLOW if ready else Color("#8b8f9a"),3.,Vector2(5,5))
	_caller = ModelPhoto.gear(IncData.ultimate().id)
	draw_texture_rect(_caller,Comic.inside(_caller,box.get_center()+Vector2(0.,1.),box.size.y-13.),false,Color.WHITE if ready else Color(.66,.66,.70))
	if not ready:
		draw_colored_polygon(_shutter(Comic.grown(shape,-3.),clampf(left/GameState.ultimate_cooldown(),0.,1.)),Color(.04,.05,.08,.62))
		var words := str(ceili(left))
		Comic.write(self,Ink.NUMBER,words,box.get_center().x-Comic.wide(Ink.NUMBER,words,27)*.5,box.get_center().y,27,Color.WHITE.lerp(Color("#ff8f78"),minf(1.,_nope*2.)),9)
	var cap := Rect2(box.position+Vector2(5.,-8.),Vector2(30.,21.))
	Comic.panel(self,Comic.slab(cap,4.),Ink.YELLOW if ready else Color("#d9d6cd"),Comic.BLACK,3.,Vector2.ZERO)
	Comic.write(self,Ink.BOLD,"Q",cap.get_center().x-Comic.wide(Ink.BOLD,"Q",14)*.5,cap.get_center().y,14,Comic.BLACK)

## 네 변 안에서 위쪽부터 시계 방향으로 걷히는 부채꼴. part만큼 남았다.
static func _shutter(shape: PackedVector2Array, part: float) -> PackedVector2Array:
	if part>.9995:
		return shape               # 한 바퀴를 다 도는 부채꼴은 처음과 끝이 겹쳐 그려지지 않는다
	var c := Vector2.ZERO
	for p in shape:
		c += p/shape.size()
	var fan := PackedVector2Array([c])
	var from := (1.-part)*TAU
	var steps := maxi(3,ceili(part*40.))
	for i in steps+1:
		var a := lerpf(from,TAU,float(i)/steps)
		var way := Vector2(sin(a),-cos(a))*400.
		for k in shape.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(c,c+way,shape[k],shape[(k+1)%shape.size()])
			if hit!=null:
				fan.append(hit)
				break
	return fan
