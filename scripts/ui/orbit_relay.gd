extends Control
## 네 번째부터는 낙하가 끝날 때까지만 위성 영상을 띄운다.

const VIDEO := Vector2(320,180)
const CARD := VIDEO+Vector2(8,8)

var picture := Control.new()
var goal_width := 0.
var active := false
var _open := 0.
var _lamp := Control.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	picture.name = "Picture"
	picture.clip_contents = true
	for item: Control in [picture,_lamp]:
		item.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(item)
	_lamp.position = Vector2(17,17)
	_lamp.draw.connect(_draw_lamp)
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
	picture.position = Vector2(4,4)
	picture.size = VIDEO
	var canvas := get_viewport_rect().size
	var room := (canvas.x-goal_width)*.5-28.
	var below := room<CARD.x*.8
	scale = Vector2.ONE*minf(1.,minf(canvas.y*.31/CARD.y,(canvas.x*.27 if below else room)/CARD.x))
	position.y = 124. if below else 16.
	_slide()

func begin(small: bool) -> void:
	active = small
	_open = 0.
	_lamp.visible = small
	_layout()
	queue_redraw()

func finish() -> void:
	active = false

func update_feed(t: float, start: float, end: float) -> void:
	_open = 1.-pow(1.-smoothstep(start,start+.29,t),2.)
	_open *= 1.-smoothstep(end-.16,end,t)
	_lamp.modulate.a = .84+.16*cos(t*5.)
	_slide()

func _slide() -> void:
	position.x = roundf(lerpf(-CARD.x*scale.x-6.,16.,_open))

func _draw() -> void:
	if active:
		draw_rect(Rect2(Vector2(3,4),CARD),Color("#11162968"))
		draw_rect(Rect2(Vector2.ZERO,CARD),Color("#161d30"))
		draw_rect(Rect2(picture.position,VIDEO).grow(1.3),Color("#eee9d6"))

func _draw_lamp() -> void:
	_lamp.draw_circle(Vector2.ZERO,6.,Color("#141b2fc0"),true,-1,true)
	_lamp.draw_circle(Vector2.ZERO,4.,Color("#ff4443"),true,-1,true)
