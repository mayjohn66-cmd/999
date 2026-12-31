extends Control
## 네 번째 호출부터 위성 영상과 광장 상공 영상을 같은 중계 창에서 잇는다.
## 창이 드나들 때도 촬영 해상도는 그대로 두고 위치만 바꾼다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const Goal = preload("res://scripts/ui/goal_bar.gd")
const VIDEO := Vector2(320,180)
const CARD := Vector2(330,222)
const TAIL := 1.05
const HAND_LAYER := 1 << 19

var picture := Control.new()
var field := TextureRect.new()
var ground := SubViewport.new()
var eye := Camera3D.new()
var active := false
var hit := 0.
var arrivals := 0
var _target := Vector3.ZERO
var _side := Vector3.ZERO
var _caption := ""
var _clock := 0.
var _open := 0.
var _badge := Control.new()
var _hands := {}
var _player: Camera3D

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for item: Control in [picture,field,_badge]:
		item.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(item)
	field.hide()
	field.position = Vector2(5,5)
	field.size = VIDEO
	field.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	field.texture_filter = TEXTURE_FILTER_LINEAR
	_badge.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_badge.draw.connect(_draw_badge)
	# 두 번째 카메라는 광장의 월드를 그대로 공유한다. 중계 전용 복제물은 없다.
	ground.size = Vector2i(VIDEO*2.)
	ground.render_target_update_mode = SubViewport.UPDATE_DISABLED
	ground.gui_disable_input = true
	ground.msaa_3d = Viewport.MSAA_2X
	field.add_child(ground)
	ground.add_child(eye)
	eye.cull_mask &= ~HAND_LAYER
	eye.fov = 44.
	eye.far = 85.
	eye.current = true
	field.texture = ground.get_texture()
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	if not active:
		scale = Vector2.ONE
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		return
	set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	size = CARD
	picture.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	picture.position = field.position
	picture.size = VIDEO
	var canvas := get_viewport_rect().size
	var room := (canvas.x-Goal.WIDTH)*.5-28.
	var below := room<CARD.x*.8
	scale = Vector2.ONE*minf(1.,minf(canvas.y*.34/CARD.y,(canvas.x*.27 if below else room)/CARD.x))
	position.y = 124. if below else 16.
	_slide()

func begin(at: Vector3, impact: float) -> void:
	picture.show()
	active = impact>0.
	hit = impact
	arrivals = 0
	_clock = 0.
	_open = 0.
	_target = at
	# 광장 안쪽에서 내려다봐, 가장자리의 건물과 가로수가 과녁을 가리지 않게 한다.
	var toward := Vector3(-at.x,0.,-at.z)
	_side = toward.normalized() if toward.length()>5. else Vector3(.62,0.,.78).normalized()
	_badge.visible = active
	_layout()
	queue_redraw()

func finish() -> void:
	ground.render_target_update_mode = SubViewport.UPDATE_DISABLED
	field.hide()
	if is_inside_tree() and get_tree().node_added.is_connected(_exclude_hand):
		get_tree().node_added.disconnect(_exclude_hand)
	for part in _hands:
		if is_instance_valid(part) and part.layers==HAND_LAYER:
			part.layers = _hands[part]
	_hands.clear()
	_player = null
	active = false

func _exit_tree() -> void:
	finish()

# 상공에서 플레이어 손과 손에 든 빵이 허공에 떠 보이지 않도록 촬영 중에만 분리한다.
func _exclude_hand(node: Node) -> void:
	if not node is VisualInstance3D or node.layers==0 or not is_instance_valid(_player):
		return
	if node.get_viewport()==get_viewport() and _player.is_ancestor_of(node):
		# 도구를 갈아 끼우며 같은 메시가 다시 연결돼도 원래의 표시 층은 한 번만 기록한다.
		if _hands.has(node):
			return
		_hands[node] = node.layers
		node.layers = HAND_LAYER
	elif _hands.has(node):
		if node.layers==HAND_LAYER:
			node.layers = _hands[node]
		_hands.erase(node)

func _start_field() -> void:
	_player = get_viewport().get_camera_3d()
	if _player:
		for part in _player.find_children("*","VisualInstance3D",true,false):
			_exclude_hand(part)
		get_tree().node_added.connect(_exclude_hand)
	field.show()

func update_feed(t: float, start: float, handoff: float, caption: String) -> void:
	_clock = t
	_caption = caption
	_open = 1.-pow(1.-smoothstep(start,start+.33,t),2.)
	_open *= 1.-smoothstep(hit+TAIL-.22,hit+TAIL,t)
	_slide()
	if t>=handoff:
		if not field.visible:
			_start_field()
		ground.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var after := t-hit
		var track := smoothstep(handoff,hit,t)
		var kick := maxf(0.,after)
		var recoil := sin(kick*24.)*exp(-kick*7.)
		var pull := smoothstep(0.,.62,kick)
		var height := 18.5-7.5*track+4.*pull+.58*recoil
		eye.position = _target+_side*(11.+track+2.5*pull)+Vector3.UP*height
		eye.look_at(_target+Vector3.UP*(.55+1.70*track-.23*recoil),Vector3.UP)
	queue_redraw()
	_badge.queue_redraw()

func _slide() -> void:
	position.x = roundf(lerpf(-CARD.x*scale.x-6.,16.,_open))

func _draw() -> void:
	if not active:
		return
	draw_rect(Rect2(Vector2(3,4),CARD),Color("#11162980"))
	draw_rect(Rect2(Vector2.ZERO,CARD),Ink.INK)
	draw_rect(Rect2(Vector2(3,3),CARD-Vector2(6,6)),Ink.SHEET)
	draw_rect(Rect2(field.position,VIDEO).grow(1.),Color("#e9e5cf"))
	# 금색 띠와 남은 시간은 실제 착탄 시계에 고정한다.
	var left := maxf(0.,hit-_clock)
	var width := VIDEO.x*(1.-left/hit)
	draw_rect(Rect2(5,185,VIDEO.x,3),Color("#51586a"))
	draw_rect(Rect2(5,185,width,3),Ink.YELLOW)
	var text := "착탄 완료" if left<=0. else _caption
	draw_colored_polygon(PackedVector2Array([Vector2(15,196),Vector2(20,196),Vector2(16,212),Vector2(11,212)]),Ink.YELLOW)
	draw_string(Ink.BOLD,Vector2(26,210),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.OFFWHITE)
	if left>0.:
		draw_string(Ink.MEDIUM,Vector2(174,209),"착탄까지",HORIZONTAL_ALIGNMENT_RIGHT,76,14,Color("#c8d6e6"))
		draw_string(Ink.BOLD,Vector2(254,210),"%.1f초" % (ceilf(left*10.)*.1),HORIZONTAL_ALIGNMENT_RIGHT,62,18,Ink.YELLOW)
	elif arrivals>0:
		var label := "+%s마리" % IncData.comma(arrivals)
		var wide := Ink.BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var side := 24.+4.*sin(PI*clampf((_clock-hit)/.24,0.,1.))
		Ink.icon(self,Goal.ART,Rect2(Vector2(298.-wide,203.)-Vector2.ONE*side*.5,Vector2.ONE*side),1.)
		draw_string(Ink.BOLD,Vector2(316.-wide,210),label,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Ink.YELLOW)

func _draw_badge() -> void:
	_badge.draw_colored_polygon(PackedVector2Array([Vector2(5,5),Vector2(75,5),Vector2(66,29),Vector2(5,29)]),Color("#e53b37"))
	_badge.draw_circle(Vector2(17,17),4.,Color(Color.WHITE,.82+.18*cos(_clock*5.)),true,-1,true)
	_badge.draw_string(Ink.BOLD,Vector2(26,22),"LIVE",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	for k in 4:
		var b := Rect2(300.+4.*k,20.-k*3.,3.,4.+k*3.)
		_badge.draw_rect(b.grow(1.),Color("#10172a88"))
		_badge.draw_rect(b,Ink.OFFWHITE)
