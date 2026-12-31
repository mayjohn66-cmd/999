extends CanvasLayer
class_name PlazaHud
## 광장 화면 (v6.9). 늘 떠 있는 정보: 모은 비둘기 / 10억, 가진 돈, 남은 먹이, 그리고 한가운데의 조준점 ( · ).
## 나머지는 필요할 때만 잠깐 나온다: 가까이 있는 것의 이름, 처음 해 보는 조작, 피버, 선물, 축하.
## 새 손님 소개와, 이웃이 끼어들어 스킬 개조를 권하는 대화는 광장을 멈추고 나온다.

const Ink = preload("res://scripts/ui/ink_ui.gd")
const UISkin = preload("res://scripts/ui_skin.gd")
const TitleMenu = preload("res://scripts/title_menu.gd")
const Money = preload("res://scripts/ui/plaza_money.gd")
const Goal = preload("res://scripts/ui/goal_bar.gd")
const BaitBar = preload("res://scripts/ui/bait_bar.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const MilestoneCard = preload("res://scripts/ui/milestone_card.gd")
const Toast = preload("res://scripts/ui/discovery_toast.gd")
const Talk = preload("res://scripts/ui/npc_talk.gd")
const Crosshair = preload("res://scripts/ui/crosshair.gd")
const SideNote = preload("res://scripts/ui/side_note.gd")
const LENS: Texture2D = preload("res://assets/ui/ui_hud_rummage.png")

signal phone_toggled(open: bool)

const CARD_SECONDS := 3.6          # 단계 축하 카드가 떠 있는 시간

var phone := preload("res://scripts/market_phone.gd").new()
var market := GuguMarket.new()
var goal: Control
var money: Control
var baits: Control
var hints: Control
var cross: Control                # 조준점: 왼쪽 반원은 모아 던지기, 오른쪽 반원은 휘파람
var notes: Control                # 오른쪽 아래 한 줄 소식 (선물 · 자동 재주문 · 살포기를 채우면 새 친구까지 남은 먹이)
var settings_panel: SettingsPanel
var phone_open := false
var call_focus := 0.          # 호출기와 주먹을 바라보는 동안 조준점과 안내를 잠시 걷는다
var hold_celebrations := false   # 궤도 연출부터 바게트가 부스러질 때까지 새 알림을 대기시킨다
var cinematic := false            # 엔딩과 인트로: 정보를 모두 감춘다
var _root: Control
var _play: Control
var _title: TitleMenu
var _dim: ColorRect
var _sms: Control
var _close: Button
var _subtitle: Label
var _prompt: Control
var _guide: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_text: Label
var _banner_queue: Array = []
var _cheered := 0                 # 마지막으로 축하한 단계
var _banner_left := 0.0
var _card: Control
var toast: Control                # 새 동물 발견. 떠 있는 동안 광장이 멈춘다
var talk: Control                 # 이웃이 끼어들어 스킬 개조 셋을 권한다. 고를 때까지 광장이 멈춘다
var calm := func() -> bool: return true       # 이웃이 끼어들어도 되는 때인지 (바게트가 떨어지는 중이면 기다린다)
var _after := 0.0                 # 던져 넣은 빵이 다 들어갈 때까지 소개를 미루는 초
var _phone_tween: Tween
var _opening_sms := false
var _aim := ""
var _lens := false                # 조준한 것이 뒤질 곳이면 안내에 돋보기를 보인다

func _ready() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_play()
	_build_phone()
	_build_menu()
	GameState.title_pickup_started.connect(_on_title_pickup)
	GameState.title_dismissed.connect(_on_title_dismissed)
	_title.visible = GameState.title_active
	_play.visible = not GameState.title_active

## ---------------------------------------------------------------------------
## 늘 떠 있는 정보
## ---------------------------------------------------------------------------
func _build_play() -> void:
	_play = Control.new()
	_play.name = "Play"
	_play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_play)
	goal = Goal.new()
	_play.add_child(goal)
	money = Money.new()
	_play.add_child(money)
	baits = BaitBar.new()
	_play.add_child(baits)
	hints = KeyHints.new()
	hints.market = market
	_play.add_child(hints)
	cross = Crosshair.new()
	_play.add_child(cross)
	notes = SideNote.new()
	_play.add_child(notes)
	GameState.bait_reordered.connect(func(id: String, n: int) -> void:
		notes.add(ModelPhoto.bait(id),"자동 재주문","%s +%s"%[IncData.get_bait(id).name,IncData.comma(n)]))
	GameState.tank_fed.connect(_on_fed)

	_prompt = _build_prompt()
	_play.add_child(_prompt)
	_guide = _chip(19,Color(Ink.SHEET,.92),Ink.OFFWHITE)
	_guide.name = "Guide"
	_play.add_child(_guide)

	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel",Ink.sheet(Ink.YELLOW,18,5,4))
	_banner.hide()
	_play.add_child(_banner)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation",2)
	_banner.add_child(words)
	_banner_title = Ink.label("",30,Ink.INK)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(_banner_title)
	_banner_text = Ink.label("",17,Color("#4a3a16"),Ink.MEDIUM)
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(_banner_text)

	_card = MilestoneCard.new()
	_play.add_child(_card)
	toast = Toast.new()
	_play.add_child(toast)
	talk = Talk.new()
	_play.add_child(talk)
	talk.opened.connect(_step_back.bind(true))
	talk.closed.connect(_step_back.bind(false))

	_subtitle = _chip(20,UISkin.INK,UISkin.BUTTER)
	_subtitle.name = "Subtitle"
	_root.add_child(_subtitle)

func _chip(px: int, bg: Color, fg: Color) -> Label:
	var l := Ink.label("",px,fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box := Ink.sheet(bg,0,3,3)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8
	box.content_margin_bottom = 9
	l.add_theme_stylebox_override("normal",box)
	l.hide()
	return l

## 조준한 것에 할 수 있는 일: [E] 돋보기 뒤지기
func _build_prompt() -> Control:
	var chip := Control.new()
	chip.name = "Prompt"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chip.hide()
	var paper := Ink.sheet(Ink.YELLOW,0,3,3)
	chip.draw.connect(func() -> void:
		chip.draw_style_box(paper,Rect2(Vector2.ZERO,chip.size))
		Ink.key(chip,Vector2(16.,11.),"E")
		var x := 16.+Ink.key_wide("E")+11.
		if _lens:
			chip.draw_texture_rect(LENS,Rect2(x-3.,2.,40.,40.),false)
			x += 41.
		chip.draw_string(Ink.BOLD,Vector2(x,30.),_aim,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK))
	return chip

## 이웃과 이야기하는 동안은 늘 떠 있던 정보를 치운다. 흐린 글씨가 대화와 겹쳐 보이지 않게.
func _step_back(on: bool) -> void:
	for part: Control in [goal,money,baits,hints,cross,notes,_prompt,_guide]:
		part.modulate.a = 0. if on else 1.

## 가운데 정렬한 글자 상자. y는 위에서부터, 음수면 아래에서부터.
func _put(l: Control, y: float) -> void:
	var full := _root.size
	l.reset_size()
	l.position = Vector2((full.x-l.size.x)*.5,y if y>=0. else full.y+y-l.size.y)

## 가까이 있는 것에 조준했을 때: "뒤지기" "쓰다듬기" "빵통 채우기"
func aim(words: String, lens := false) -> void:
	if words==_aim and lens==_lens:
		return
	_aim = words
	_lens = lens
	cross.aim_at(words!="")
	_prompt.visible = words!=""
	if words!="":
		var wide := Ink.BOLD.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		_prompt.size = Vector2(32.+Ink.key_wide("E")+11.+(41. if lens else 0.)+wide,46.)
		_prompt.position = Vector2((_root.size.x-_prompt.size.x)*.5,_root.size.y*.5+46.)
		_prompt.queue_redraw()

## 처음 해 보는 조작을 한 줄로 알려 준다.
func guide(words: String) -> void:
	if _guide.text==words and _guide.visible==(words!=""):
		return
	_guide.text = words
	_guide.visible = words!=""
	if words!="":
		_put(_guide,-128.)

## 동물 친구가 선물을 물어다 주었다.
func gift(id: String, what: Dictionary) -> void:
	var from: String = IncData.get_companion(id).name+"의 선물"
	if what.has("coins"):
		notes.add(ModelPhoto.creature(id),from,"+"+IncData.fmt_won_short(what.coins.reduce(func(a: int, b: int) -> int: return a+b,0)))
	else:
		notes.add(ModelPhoto.creature(id),from,"%s +%s"%[IncData.get_bait(what.bait).name,IncData.comma(what.n)])

## 살포기를 손으로 채웠다: 대신 채워 줄 친구가 올 때까지 얼마나 더 넣으면 되는지 알려 준다.
func _on_fed(id: String, _n: int) -> void:
	var friend := IncData.get_companion(IncData.get_dispenser(id).helper)
	var left: int = friend.need-GameState.companion_progress(friend.id)
	if friend.by=="hopper_filled" and left>0 and not GameState.has_companion(friend.id):
		notes.add(ModelPhoto.gear(id),"새 친구까지","먹이 %s개 더"%IncData.comma(left))

## 입으로 내는 소리: "휘이이익~". 아래에서 떠올랐다 사라진다.
func say(words: String) -> void:
	var l := Ink.label(words,34,Color("#fff7dd"))
	Ink.outline(l,10,Ink.INK,3)
	_play.add_child(l)
	_play.move_child(l,_card.get_index())       # 축하 카드와 새 손님 소개보다 뒤
	l.reset_size()
	l.pivot_offset = l.size*.5
	l.position = Vector2((_root.size.x-l.size.x)*.5-randf_range(90,190),_root.size.y*.60)
	l.rotation = randf_range(-.09,.09)
	l.scale = Vector2.ONE*.5
	var tween := create_tween()
	tween.tween_property(l,"scale",Vector2.ONE,.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l,"position:y",l.position.y-46.,1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l,"modulate:a",0.,.35).set_delay(.8)
	tween.tween_callback(l.queue_free)

## 콰과광!! 궤도 바게트가 꽂힌 순간: 화면이 하얗게 번쩍하고 큼직한 글씨가 쿵 찍힌다.
func boom(words: String, size := 92) -> void:
	var flash := ColorRect.new()
	flash.color = Color("#fff3cf",.42)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play.add_child(flash)
	_play.move_child(flash,0)
	create_tween().tween_property(flash,"color:a",0.,.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).finished.connect(flash.queue_free)
	var l := Ink.label(words,size,Color("#ffe04a"))
	Ink.outline(l,roundi(size*.24),Ink.INK,5)
	_play.add_child(l)
	_play.move_child(l,_card.get_index())
	l.reset_size()
	l.pivot_offset = l.size*.5
	l.position = Vector2((_root.size.x-l.size.x)*.5,_root.size.y*.20)
	l.rotation = -.06
	l.scale = Vector2.ONE*1.8
	var tween := create_tween()
	tween.tween_property(l,"scale",Vector2.ONE,.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(l,"scale",Vector2.ONE*1.10,.07)
	tween.tween_property(l,"scale",Vector2.ONE,.12)
	tween.tween_interval(.55)
	tween.tween_property(l,"modulate:a",0.,.28)
	tween.tween_callback(l.queue_free)

func subtitle(words: String) -> void:
	if _subtitle.text==words and _subtitle.visible==(words!=""):
		return
	_subtitle.text = words
	_subtitle.visible = words!=""
	if words!="":
		_put(_subtitle,-24.)

## 축하: 큰 글씨 한 줄과 설명 한 줄
func celebrate(title: String, text: String, seconds := 4.2) -> void:
	_banner_queue.append([title,text,seconds])

## 처음 온 동물이나 처음 온 종류의 비둘기를 알린다. after초 동안은 하던 일이 끝나기를 기다린다.
func discover(id: String, after := 0.) -> void:
	toast.add(id)
	_after = maxf(_after,after)

## 단계 축하: 큰 카드 다음에 새로 열린 것을 알린다.
func milestone(stage: int) -> void:
	var row: Dictionary = IncData.MILESTONES[stage-1]
	_cheered = stage
	toast.step_aside()
	_banner.hide()
	_banner_queue.push_front(["비둘기 %s 돌파!"%IncData.fmt_birds(row.at),row.title,CARD_SECONDS,row.news])
	_banner_queue.insert(1,["","",2.2])         # 새로 생긴 것을 볼 틈
	var fresh := IncData.unlocks(stage)
	if not fresh.is_empty():
		_banner_queue.insert(2,["구구마켓에 새 먹이!",", ".join(fresh),4.6])
	_next_banner()

func _next_banner() -> void:
	if _banner_queue.is_empty():
		_banner.hide()
		return
	var row: Array = _banner_queue.pop_front()
	if row[0]=="":
		_banner.hide()
		_banner_left = row[2]
		return
	if row.size()>3:
		_banner.hide()
		_banner_left = row[2]
		_card.open(row[0],row[1],row[3],row[2])
		return
	_banner_title.text = row[0]
	_banner_text.text = row[1]
	_banner_text.visible = row[1]!=""
	_banner_left = row[2]
	_banner.show()
	_put(_banner,132.)
	_banner.pivot_offset = _banner.size*.5
	_banner.scale = Vector2.ONE*.6
	_banner.modulate.a = 0.
	var tween := create_tween().set_parallel()
	tween.tween_property(_banner,"scale",Vector2.ONE,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner,"modulate:a",1.,.16)

## 겹치면 한 번에 하나씩: 단계 카드 → 끼어드는 이웃 → 새로 온 동물 → 축하 글. 폰이나 메뉴를 보는 동안은 기다린다.
func _process(delta: float) -> void:
	_play.modulate.a = 1. - call_focus
	_play.visible = not GameState.title_active and not cinematic
	if not _play.visible or talk.advance(delta) or toast.advance(delta) or GameState.paused or phone_open:
		return
	if _banner_left>0.:
		_banner_left -= delta
		_card.advance(delta)
		if _banner_left<.3:
			_banner.modulate.a = minf(_banner.modulate.a,smoothstep(0.,.3,_banner_left))
		if _banner_left>0.:
			return
		_banner.hide()
	if hold_celebrations:
		return
	_after = maxf(0.,_after-delta)
	# 곧 나올 단계 카드나 엔딩이 있으면 이웃과 새 손님은 그 뒤에 나온다.
	var last := IncData.MILESTONES.size()
	var due := mini(GameState.stage,last-1)>_cheered or GameState.stage>=last and not GameState.ending_seen
	var next: Array = _banner_queue[0] if not _banner_queue.is_empty() else []
	if next.size()>3 or not next.is_empty() and next[0]=="" or due or _after>0.:
		_next_banner()
	elif calm.call() and (talk.start(delta) or talk.near()):
		pass                          # 끼어들었거나 곧 끼어든다. 새 손님과 축하 글은 그 뒤에
	elif not toast.start():
		_next_banner()

## ---------------------------------------------------------------------------
## 스마트폰
## ---------------------------------------------------------------------------
func _build_phone() -> void:
	_dim = ColorRect.new()
	_dim.name = "PhoneDim"
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.hide()
	_root.add_child(_dim)
	_root.add_child(phone)
	phone.hide()
	market.status_draw = phone.draw_status
	phone.app.add_child(market)
	phone.clicked_outside.connect(func() -> void:
		if phone_open:
			close_phone())
	_sms = _build_sms()
	phone.app.add_child(_sms)
	_close = Button.new()
	_close.name = "ClosePhone"
	_close.text = "광장으로  Tab"
	Ink.dark_button(_close,18,14)
	_close.pressed.connect(close_phone)
	_close.hide()
	_root.add_child(_close)

func open_phone() -> void:
	if phone_open or not GameState.in_play():
		return
	phone_open = true
	_sms.hide()
	market.show()
	if toast.holding():               # 새 손님을 보다가 열면 그 동물부터 보여 준다
		market.look_up(toast.row.id)
	toast.dismiss()
	market.opened()
	_close.reset_size()
	_close.position = Vector2(_root.size.x*.5+232.,_root.size.y-_close.size.y-34.)
	_close.show()
	phone.mouse_filter = Control.MOUSE_FILTER_STOP
	_raise(true)
	phone_toggled.emit(true)

func close_phone() -> void:
	if not phone_open:
		return
	phone_open = false
	market.put_away()
	_close.hide()
	phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raise(false)
	phone_toggled.emit(false)

func _raise(up: bool) -> void:
	if _phone_tween:
		_phone_tween.kill()
	if up:
		Sfx.cue("phone_open", -15.)
	else:
		Sfx.play_pocket()
	get_viewport().gui_release_focus()
	phone.show()
	_dim.material = phone.focus
	_dim.show()
	_phone_tween = create_tween()
	if up:
		_pocket(maxf(phone.pocket,.98) if phone.pocket<=0. else phone.pocket)
		_phone_tween.tween_method(_pocket,phone.pocket,0.,.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_phone_tween.tween_method(_pocket,phone.pocket,1.,.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_phone_tween.tween_callback(func() -> void:
			phone.hide()
			_dim.hide())

func _pocket(t: float) -> void:
	phone.pocket = t
	phone._pose()

## 새로 시작할 때 읽는 47번째 불합격 문자
func rejection(progress: float) -> void:
	var on := progress>.01
	_sms.visible = on
	market.visible = not on
	phone.visible = on
	_dim.visible = on
	_dim.material = phone.focus
	phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		_pocket(1.-clampf(progress,0.,1.))
	else:
		phone.pocket = 1.

func _build_sms() -> Control:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.hide()
	panel.add_theme_stylebox_override("panel",UISkin.box(Color("#dfe9f6"),0,16,0,UISkin.INK,0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	panel.add_child(col)
	var status := UISkin.text("   14:02",14)
	status.custom_minimum_size.y = 24
	status.draw.connect(phone.draw_status.bind(status))
	col.add_child(status)
	col.add_child(UISkin.text("‹    메시지",23,UISkin.NAVY))
	for old in ["구포물산    ·    이번 전형에서는 아쉽게도…","은빛상사    ·    서류 심사 결과 불합격…"]:
		var row := UISkin.text(old,14)
		UISkin.badge(row,Color("#f5f8fd"),Color("#53657b"),true)
		col.add_child(row)
	var when := UISkin.text("오늘  오후 2:02   ·   방금",14,UISkin.NAVY)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(when)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",UISkin.box(Color.WHITE,20,16,0,UISkin.INK,0))
	col.add_child(card)
	var message := VBoxContainer.new()
	message.add_theme_constant_override("separation",10)
	card.add_child(message)
	message.add_child(UISkin.text("[한울테크 인사팀]",17,UISkin.NAVY))
	message.add_child(UISkin.text("서류 전형 결과 안내",22))
	var body := UISkin.text("귀하의 뛰어난 역량에도 불구하고\n아쉽게도 이번 채용에는\n함께하지 못하게 되었습니다.",17)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_child(body)
	var total := UISkin.text("47연속 서류 탈락",21,UISkin.SEAL)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UISkin.badge(total,UISkin.PINK,Color("#a72134"),true)
	col.add_child(total)
	return panel

## ---------------------------------------------------------------------------
## 타이틀 · 메뉴
## ---------------------------------------------------------------------------
func _build_menu() -> void:
	_title = TitleMenu.new()
	_root.add_child(_title)
	_title.settings_requested.connect(toggle_menu)
	settings_panel = SettingsPanel.new()
	_root.add_child(settings_panel)
	settings_panel.close_requested.connect(close_menu)
	# 창이 타이틀 로고를 반쯤 가리지 않게, 열려 있는 동안 로고를 치운다.
	settings_panel.visibility_changed.connect(func() -> void: _title.wordmark.visible = not settings_panel.visible)
	settings_panel.title_requested.connect(func() -> void:
		close_menu()
		GameState.return_to_title())
	settings_panel.quit_requested.connect(func() -> void:
		GameState.save_before_leaving()
		get_tree().quit())

func menu_open() -> bool:
	return settings_panel.visible

func toggle_menu() -> void:
	if settings_panel.visible:
		close_menu()
	else:
		settings_panel.show()
		GameState.paused = not GameState.title_active

func close_menu() -> void:
	settings_panel.hide()
	GameState.paused = false

## 폰이나 메뉴, 새 손님 소개, 끼어든 이웃이 떠서 광장 조작을 막는지
func blocking() -> bool:
	return phone_open or settings_panel.visible or toast.holding() or talk.holding()

func _on_title_pickup() -> void:
	_opening_sms = GameState.title_opening_sms
	if not _opening_sms:
		_title.hide()
		return
	for button: Button in _title.find_children("*","Button",true,false):
		button.disabled = true
	var tween := create_tween().set_parallel()
	for node: Control in _title.get_children():
		var first := node.get_index()==0
		tween.tween_property(node,"position:y",node.position.y+(-48 if first else 48),.23).set_delay(0. if first else .08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tween.tween_property(node,"modulate:a",0.,.19).set_delay(.05 if first else .12)
	tween.chain().tween_callback(_title.hide)

func _on_title_dismissed() -> void:
	_title.hide()
	rejection(0.)
	subtitle("")
	toast.clear()
	talk.clear()
	_step_back(false)
	_after = 0.
	_banner_queue.clear()
	_banner_left = 0.
	_cheered = GameState.stage
	notes.clear()
	cross.snap()
	goal.snap()
	money.snap()
	baits.refresh()
