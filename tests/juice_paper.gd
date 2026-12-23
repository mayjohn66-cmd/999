extends Node

# godot --fixed-fps 60 --quit-after 550 tests/juice_paper.tscn -- --capture
const UI = preload("res://scripts/ui_skin.gd")
var main
var hud: IncHUD
var capture := false
var symbols := RegEx.create_from_string(r"[\x{1f000}-\x{1faff}\x{2600}-\x{2660}\x{2662}-\x{27bf}\x{2b00}-\x{2bff}\x{fe0f}\x{200d}]")

## Long waits skip drawing (software rendering is slow); the last frames are always drawn.
func frames(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = n - i <= 4
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true

func shot(tag: String) -> void:
	await frames(4)
	for node in hud.find_children("*","Control",true,false):
		if (node is Label or node is Button) and node.is_visible_in_tree():
			assert(not symbols.search(node.text),tag+" "+node.text)
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://paper-"+tag+".png")

func click(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		get_viewport().push_input(event,true)

func _phase(p: int) -> void:
	GameState.phase = p
	GameState.phase_changed.emit(p)

func _ready() -> void:
	capture = OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless"
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.has_saved_run = false
	GameState.title_active = true
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main._hud
	await shot("title")
	assert(hud._title_continue_btn.disabled)
	var tickets := hud._title_layer.find_children("*","Button",true,false)
	assert(tickets.size()==4 and not hud._title_layer.has_node("ThrowHint"))
	for b: Button in tickets:
		# ADR-035: 대화창 선택지 3상태 PNG + 경기천년제목 Bold, 반듯하게
		assert(b.get_theme_stylebox("normal") is StyleBoxTexture)
		assert(b.get_theme_stylebox("pressed").texture.resource_path.ends_with("ui_dlg_choice_pressed.png"))
		assert(b.get_theme_font("font").resource_path.ends_with("GyeonggiTitle-Bold.ttf"))
	# ADR-036: BILLIGEON + 999,999,999! 만 (긴 부제 · 한글 칩 없음)
	var words := []
	for l: Label in hud._title_layer.get_node("Wordmark").find_children("*","Label",true,false):
		words.append(l.text)
	assert(words == ["BILLIGEON","999,999,999!"])
	assert(ProjectSettings.get_setting("application/config/name") == "Billigeon")
	click(tickets[2].get_global_rect().get_center())
	await shot("settings")
	assert(hud._settings_panel.visible and main._title.elapsed<0)
	# ADR-035 설정 UI v3: 프레임 PNG · 세그 2/3/3 · 볼륨 85/70/90 → 버스 dB
	var sp: SettingsPanel = hud._settings_panel
	assert(sp.get_theme_stylebox("panel").texture.resource_path.ends_with("ui_settings_frame.png"))
	assert(sp.segs.window_mode.size()==2 and sp.segs.resolution.size()==3 and sp.segs.swarm_density.size()==3)
	assert(sp.segs.window_mode[0].button_pressed and sp.segs.resolution[0].button_pressed)
	assert(sp.sliders.master_vol.value==85 and sp.sliders.bgm_vol.value==70 and sp.sliders.sfx_vol.value==90)
	assert(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("BGM"))-linear_to_db(.7))<.01)
	sp.sliders.sfx_vol.value = 40
	assert(GameState.get_setting("sfx_vol")==40 and sp.values.sfx_vol.text=="40%")
	assert(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))-linear_to_db(.4))<.01)
	sp.sliders.sfx_vol.value = 90
	assert(sp.board_button.text.contains("30종") and sp.close_button.text.contains("닫기"))
	click(tickets[0].get_global_rect().get_center())
	assert(hud._settings_panel.visible and not GameState.title_transitioning)
	hud.close_room_popups()
	click(Vector2(606,524))
	assert(main._title.elapsed>=0)
	main._title.cancel()
	main._title.knees.hide()
	GameState.title_active = false
	_phase(GameState.Phase.PARK_DAY)
	main._swarm.flock.preview(1)
	await frames(66)      # the stinger (ADR-041) blocks clicks while it covers the screen
	assert(not main._stinger.visible)
	await shot("day1")
	assert(hud._counter.visible and hud._counter.pill_text().contains("1차"))
	# ADR-033: 수첩 배경 없음 · 슬림 게이지 210×14
	assert(not hud.find_children("*","KraftNote",true,false).size() and hud._counter._track.size == Vector2(210,14))
	GameState.base_bag_capacity = 6
	GameState.bag_baits.assign(["bread_white","snack_chips","bread_baguette"])
	GameState._reset_day_throw_flags()
	GameState.selected_bag_idx = 2
	GameState.money = 1245000
	GameState.deadline_idx = 3
	GameState.army_counts.pigeon_base = 7620
	GameState.police_warnings = 1
	main._show_food(GameState.get_selected_bait_def())
	hud._refresh_all()
	await shot("hud")
	main._bench_baits.refresh()
	var cells: Array = main._bench_baits._items
	assert(cells[1].span == 2 and cells[2].idx == 1)
	assert(cells[3].id == "bread_baguette" and cells[3].span == 3)
	assert(cells[4].idx == 2 and cells[5].idx == 2 and not cells[5].quick.visible)
	assert(hud._counter._shown_army == 7620 and hud._counter.pill_text().contains("4차") and hud._counter._dots[0].visible)
	click(Vector2(1132,42))
	await shot("gear")
	assert(hud._equip_popover.visible)
	click(Vector2(1132,42))
	GameState.deadline_idx = 8
	GameState.day_in_cycle = 3
	GameState.base_bag_capacity = GameState.BAG_CAPACITY_MAX
	GameState.bag_baits.clear()
	for i in GameState.BAG_CAPACITY_MAX:
		GameState.bag_baits.append("feed_kibble")
	GameState._reset_day_throw_flags()
	GameState.money = 123456789012
	GameState.army_counts.pigeon_base = 999999998
	main._show_food(GameState.get_selected_bait_def())
	hud._refresh_all()
	await frames(40)
	await shot("limit")
	# 9자리여도 숫자가 왼쪽 영역 안에 머문다 (박스 터짐 0)
	assert(hud._counter._army.text == "999,999,998")
	assert(hud._counter._army.get_minimum_size().x <= OpenCounter.MAX_NUMBER_W + 2)
	assert(hud._counter.pill_text().contains("9차") and hud._counter.pill_text().contains("D-DAY"))
	main._bench_baits.refresh()
	assert(main._bench_baits._count == 10)
	for i in 10:
		assert(cells[i].idx == i and cells[i].quick.visible and cells[i].span == 1)
	GameState.base_bag_capacity = 5
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	assert(GameState.get_bag_used_slots()<=GameState.get_bag_capacity())
	GameState.money = 74500
	GameState.army_counts.pigeon_base = 62
	GameState.army_counts.sparrow_base = 25
	GameState.army_counts.crow_base = 14
	GameState._enter_phone_market()
	await frames(76)
	await shot("market")
	assert(hud._counter.visible and hud._market_done_btn.visible)
	var app: GuguMarketApp = hud._market_app
	app.open_detail("equip", GameState.get_market_shop_model().equips[0])
	await shot("detail")
	app.close_detail()
	app.set_tab("sell")
	await shot("sell-list")
	var row: Dictionary = GameState.get_market_sell_model().rows[0]
	app.open_detail("sell", row)
	await frames(18)
	app.set_sell_count(31)
	await shot("sell")
	assert((app._sell_preview_widgets.edit as LineEdit).text == "31")
	GameState.home_use_hallway_cutscene = true
	_phase(GameState.Phase.HOME_PREP)
	# ADR-041: 직전 화면 위로 스팅어가 덮고, 다 열리면 흔적 없이 사라진다
	var sting: StingerTransition = main._stinger
	assert(sting.visible and sting.covering() and sting._words == "302호 자취방" and not sting._chip.visible)
	await frames(66)
	assert(not sting.visible and sting._before == null and sting.offset == Vector2.ZERO)
	assert(main._focused_target_id == "hall_door")
	main._trigger_home_interaction()
	await frames(160)
	assert(main._home_entered_room and not GameState.home_input_locked)
	for kind in ["bag","rack","board","parcel"]:
		hud.open_room_popup(kind)
		await shot(kind)
		if kind=="board":
			for c in IncData.CREATURES:
				GameState.discovered[c.id] = true
			GameState.discovered.erase("pigeon_base")
			hud._board_tab_codex.pressed.emit()
			await shot("codex")
			assert(hud._board_codex_grid.get_child_count()==30)
		hud.close_room_popups()
	await shot("home")
	GameState.current_event = {"title":"돌발 이벤트","desc":"오늘은 어느 길로 돌아갈까?","opt_a_label":"골목길","opt_b_label":"큰길"}
	_phase(GameState.Phase.EVENT)
	await shot("event")
	GameState.last_protest_result = {"success":false,"warnings":2,"max_warnings":3,"army":18,"target":19}
	_phase(GameState.Phase.PROTEST)
	await shot("warn")
	assert(hud._protest_panel.pill.text.contains("실패") and hud._protest_panel._color == ResultCard.CORAL)
	GameState.last_protest_result.merge({"success":true,"army":24,"title":"구트럴파크","quote":"구구단의 승리!"},true)
	hud._refresh_all()
	await shot("win")
	assert(hud._protest_panel.pill.text.contains("성공") and hud._protest_panel._color != ResultCard.CORAL)
	_phase(GameState.Phase.GAME_OVER)
	await shot("over")
	GameState._init_empty_army()
	GameState.army_counts.pigeon_base = 999999999
	_phase(GameState.Phase.VICTORY)
	await shot("ending")
	print("JUICE_PAPER_OK")
	get_tree().quit()

func _escape() -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	return key
