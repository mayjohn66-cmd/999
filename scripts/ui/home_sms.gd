extends Control
class_name HomeSms
## ADR-038 302호 문자함: 마켓에서 신청한 무료나눔 · 동네소식 결과가 자취방에 들어온 직후 도착한다.
## MarketPhone.app(350×626) 안에 산다. 내용은 GameState.home_sms, 닫기는 done 신호로 IncHUD가 처리.

signal done(pack_bag: bool)

const UISkin = preload("res://scripts/ui_skin.gd")
const ORANGE := Color("#ff6f0f")
const BLUE := Color("#2563eb")
const INK := Color("#1e1e24")
const SUB := Color("#868b94")
const GREEN := Color("#12a150")

var status_draw: Callable          # MarketPhone.draw_status
var ok_btn: Button
var _list: VBoxContainer
var _tween: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("#f4f5f9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	var bar := Control.new()
	bar.custom_minimum_size.y = 34
	bar.draw.connect(func():
		bar.draw_string(FontScope.PHONE_BOLD, Vector2(26, 21), "21:20", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		if status_draw.is_valid():
			bar.draw_set_transform(Vector2(0, 6))
			status_draw.call(bar)
	)
	v.add_child(bar)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 40
	var title := UISkin.text("문자 메시지", 18, INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UISkin.text("302호 도착", 12, SUB))
	v.add_child(_pad(head, 16, 0))
	var line := ColorRect.new()
	line.color = Color("#e3e5ea")
	line.custom_minimum_size.y = 1
	v.add_child(line)
	var when := UISkin.text("오늘 오후 9:20", 11, SUB)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pad(when, 16, 10))
	_list = VBoxContainer.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	var lp := _pad(_list, 16, 0)
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(lp)
	ok_btn = Button.new()
	ok_btn.text = "확인하고 가방 싸기"
	ok_btn.custom_minimum_size.y = 52
	UISkin.app_button(ok_btn, INK, Color("#ffd648"), 14, 17)
	ok_btn.add_theme_font_override("font", UISkin.TITLE)
	ok_btn.pressed.connect(func(): done.emit(true))
	var bp := _pad(ok_btn, 16, 10)
	bp.add_theme_constant_override("margin_bottom", 22)
	v.add_child(bp)
	hide()

## 문자를 하나씩 톡톡 띄운다.
func open(messages: Array) -> void:
	show()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.35)
	for m in messages:
		var b := _bubble(m)
		b.modulate.a = 0.0
		_list.add_child(b)
		_tween.tween_callback(Sfx.play_bank_ding if m.won else Sfx.play_ui_click)
		_tween.tween_property(b, "modulate:a", 1.0, 0.18)
		_tween.tween_interval(0.4)

func _bubble(m: Dictionary) -> Control:
	var won: bool = m.won
	var share: bool = str(m.kind) == "share"
	var tint: Color = ORANGE if share else (BLUE if won else SUB)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.add_child(UISkin.text("[%s]" % str(m.sender), 12, tint, true))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.flat(Color.WHITE, 14, 13, BLUE if won and not share else Color("#e3e5ea"), 2))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 9)
	p.add_child(pv)
	var t := UISkin.text(str(m.text), 14, INK if won else SUB)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(t)
	if str(m.chip) != "":
		var chip := UISkin.text(str(m.chip), 12, GREEN, true)
		chip.add_theme_stylebox_override("normal", UISkin.flat(Color("#e7f8ee"), 7, 6))
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pv.add_child(chip)
	v.add_child(p)
	return _pad(v, 0, 5)

func _pad(c: Control, x: int, y: int) -> MarginContainer:
	var m := MarginContainer.new()
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, x)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, y)
	m.add_child(c)
	return m
