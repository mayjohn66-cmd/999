extends Control

## Shared paper HUD. Reparent the entire layer when the phone comes out so
## the counter stays sharp outside the depth-of-field pass.
const UI = preload("res://scripts/ui_skin.gd")
var army := Label.new()
var target := Label.new()
var headline := Label.new()
var funds := Label.new()
var wallet := Panel.new()
var sticker := Panel.new()
var gauge := ProgressBar.new()
var seal: Label
var _money := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_sheet(sticker,Vector2(32,31),Vector2(377,132),UI.KRAFT,-1.5)
	UI.tape(sticker,.16,80,-9,22)
	UI.tape(sticker,.81,64,10,20)
	_label(sticker,headline,Vector2(21,18),19,UI.BODY)
	_label(sticker,army,Vector2(20,47),48,UI.TITLE)
	_label(sticker,target,Vector2(159,65),23,UI.BODY)
	target.add_theme_color_override("font_color",Color("#654632"))
	seal = UI.seal(80,"1차\nD-2",12)
	sticker.add_child(seal)
	seal.position = Vector2(309,-13)

	sticker.add_child(gauge)
	gauge.position = Vector2(21,102)
	gauge.size = Vector2(334,14)
	gauge.mouse_filter = MOUSE_FILTER_IGNORE
	gauge.show_percentage = false
	gauge.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	gauge.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	gauge.draw.connect(_draw_gauge)

	_sheet(wallet,Vector2.ZERO,Vector2(270,94),UI.YELLOW,1.6)
	UI.tape(wallet,.34,73,-7,21)
	_label(wallet,Label.new(),Vector2(19,16),18,UI.BODY).text = "보유 자금"
	_label(wallet,funds,Vector2(17,40),37,UI.TITLE)
	in_market(false)

func _sheet(sheet: Panel, at: Vector2, extent: Vector2, color: Color, angle: float) -> void:
	add_child(sheet)
	sheet.position = at
	sheet.size = extent
	sheet.add_theme_stylebox_override("panel",UI.paper(color,0,5))
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	UI.tilt(sheet,angle)

func _label(parent: Control, label: Label, at: Vector2, px: int, font: Font) -> Label:
	label.position = at
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",UI.PEN)
	parent.add_child(label)
	return label

func in_market(active: bool) -> void:
	wallet.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	wallet.offset_right = -31 if active else -178
	wallet.offset_left = wallet.offset_right-270
	wallet.offset_top = 31
	wallet.offset_bottom = 125

func _fit(label: Label, width: int, max_px: int) -> void:
	var text_width := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,max_px).x
	var px := clampi(floori(max_px*width/maxf(text_width,1.)),14,max_px)
	if label.get_theme_font_size("font_size")!=px:
		label.add_theme_font_size_override("font_size",px)
	label.size = label.get_minimum_size()

func refresh(value: float, deadline: Dictionary) -> void:
	var left := 3-GameState.day_in_cycle
	seal.add_theme_font_size_override("font_size",15 if left<=0 else 18)
	seal.text = "%d차\n%s"%[int(deadline.num),"D-DAY" if left<=0 else "D-%d"%left]
	headline.text = "구포구청 점령 군단   ·   경고 %d/%d"%[GameState.police_warnings,GameState.get_max_police_warnings()]
	headline.add_theme_color_override("font_color",UI.SEAL if GameState.police_warnings+1>=GameState.get_max_police_warnings() else UI.PEN)
	target.text = "/  "+IncData.fmt_target(deadline.target)
	update_army(value,deadline.target)
	if _money!=GameState.money:
		_money = GameState.money
		funds.text = IncData.fmt_won(_money)
		_fit(funds,235,39)
		funds.position.y = 61-funds.size.y*.5

func update_army(value: float, goal: float) -> void:
	var formatted := IncData.fmt_num(value)
	if army.text!=formatted:
		army.text = formatted
		_fit(army,174,48)
		army.position.y = 69-army.size.y*.5
	target.position.x = army.position.x+army.size.x+12
	_fit(target,int(316-target.position.x),23)
	target.position.y = 73-target.size.y*.5
	gauge.value = clampf(value/maxf(1.,goal)*100.,0.,100.)

func _draw_gauge() -> void:
	var w := gauge.size.x
	gauge.draw_rect(Rect2(0,0,w,14),UI.PEN)
	gauge.draw_rect(Rect2(2,2,w-4,10),Color("#d2bda0"))
	var extent := (w-4)*gauge.ratio
	gauge.draw_rect(Rect2(2,2,extent,10),Color("#d8541f"))
	# Clip each stripe analytically so the warning colour never sticks
	# out past the actual amount, including goals near one billion.
	for x in range(-6,ceili(extent),12):
		var start := maxf(x,0.)
		var stop := minf(x+7,extent)
		if start<stop:
			var a := Vector2(2+start,12-(start-x)*10./7.)
			var b := Vector2(2+stop,12-(stop-x)*10./7.)
			gauge.draw_line(a,b,Color("#99351f9e"),2.,true)
