extends Node
## [JUICE] ADR-038 동네생활 한 바퀴 + ADR-039 책상 배지: 실제 클릭으로
## 피드 → 상세 → 신청 → 확인 팝업 → 302호 문자 → "확인하고 가방 싸기" → 가방 창.
## xvfb-run godot --fixed-fps 60 --quit-after 900 tests/juice_community.tscn [-- market|home]   (저장은 하지 않음)
var main: Node3D
var hud: IncHUD
var app: GuguMarketApp
var finished := 0
var shot_dir := OS.get_environment("SHOT_DIR")

## Long waits skip drawing (software rendering is slow); the last frames are always drawn.
func _frames(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = n - i <= 4
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true

func _shot(name: String) -> void:
	if shot_dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, name])

func _press(point: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = point
		e.pressed = down
		get_viewport().push_input(e, true)
	await _frames(3)

func _escape() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.pressed = down
		get_viewport().push_input(e, true)
	await _frames(3)

func _tap(c: Control) -> void:
	await _press(hud._phone.screen_transform * c.get_global_rect().get_center())

func _row(id: String) -> Control:
	for c in app.lists.comm.get_children():
		if c.get_meta("post", "") == id:
			return c
	return null

func _claim(cat: String, idx: int, name: String) -> void:
	for b in app._comm_chips.get_children():
		if b.get_meta("cat") == cat:
			await _tap(b)
	var id: String = GameState.get_community_model(cat).posts[idx].id
	await _tap(_row(id))
	assert(app.detail_open and app.detail_kind == "comm", "row opens the post")
	await _shot(name + "_detail")
	await _tap(app.detail_action_btn)
	assert(app.popup_open(), "claim popup")
	await _frames(14)
	await _shot(name + "_popup")
	assert(app.detail_action_btn.disabled)
	await _tap(app._popup.find_child("Ok", true, false))
	assert(not app.popup_open() and app.detail_open, "popup closes, post stays")
	app.go_back()
	await _frames(2)
	assert(not app.detail_open)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Needs a display.")
		get_tree().quit(1)
		return
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main.get_node("IncHUD")
	app = hud._market_app
	await _frames(5)
	# 소프트웨어 렌더링은 느려서 두 부분을 따로 돌릴 수 있다: -- market | -- home (인자 없으면 둘 다)
	var part: PackedStringArray = OS.get_cmdline_user_args()
	if part.is_empty() or part[0] == "market":
		await _market()
	if part.is_empty() or part[0] == "home":
		await _home()
	# assert는 그 함수만 멈추므로, 끝까지 간 부분만 센다
	print("JUICE_COMMUNITY_%s " % ("OK" if finished == (2 if part.is_empty() else 1) else "FAIL"), " ".join(part))
	get_tree().quit()

func _market() -> void:
	GameState.total_day = 2
	assert(GameState.get_community_model("news").posts.size() == 3)
	GameState.army_counts.pigeon_base = 52
	GameState.army_counts.pigeon_emperor = 1
	GameState._enter_phone_market()
	await _frames(76)
	await _tap(app.nav_buttons.comm)
	await _shot("feed")
	assert(app.lists.comm.get_child_count() == 2 * 10)
	# 잡담 글: 신청 버튼 없음 · 공감만
	var chat: String = GameState.get_community_model("chat").posts[0].id
	app.open_detail("comm", GameState.get_community_model("chat").posts[0])
	await _frames(2)
	assert(app.detail_action_btn == null)
	await _tap(app._detail_bar.get_node("Like"))
	assert(GameState._community_liked.has(chat))
	await _shot("chat")
	app.close_detail(false)
	await _claim("share", 0, "share")
	await _claim("news", 0, "news")
	assert(GameState.pending_free_bait == "bread_white" and GameState.pending_news_event_id != "")
	await _tap(app._comm_chips.get_child(0))
	await _shot("feed_after")
	# 동물 팔기 상세: + · 전체 · 직접 입력
	app.set_tab("sell")
	for r in GameState.get_market_sell_model().rows:
		app.open_detail("sell", r)
		await _frames(3)
		await _shot("sell_" + str(r.cid))
		if r.cid == "pigeon_base":
			await _tap(app._detail_body.find_child("Plus", true, false))
			assert(app.sell_count() == 2.0)
			await _tap(app._detail_body.find_child("Minus", true, false))
			await _tap(app._detail_body.find_child("Minus", true, false))
			assert(app.sell_count() == 1.0, "never below one")
			await _tap(app._detail_body.find_child("All", true, false))
			assert(app.sell_count() == 52.0 and not app._sell_preview_widgets.warn.visible)
		else:
			assert(app._sell_preview_widgets.warn.visible)
		app.close_detail(false)
	# ADR-039: 상세 → ESC = 목록, 목록 → ESC = 메뉴, 한 번 더 = 닫힘. [메뉴] 버튼도 같은 창
	app.set_tab("home")
	app.open_detail("comm", GameState.get_community_model("chat").posts[0])
	await _frames(2)
	await _escape()
	assert(not app.detail_open and not hud._settings_panel.visible)
	await _escape()
	assert(hud._settings_panel.visible)
	await _escape()
	assert(not hud._settings_panel.visible and hud._market_panel.visible)
	await _press(hud._menu_btn.get_global_rect().get_center())
	assert(hud._settings_panel.visible and hud._settings_panel.title_button.visible)
	hud.toggle_settings()
	finished += 1

func _home() -> void:
	# 302호 (평소 밤 = 책상 착석)
	GameState.total_day = 2
	GameState.bag_baits.clear()
	GameState.pantry_baits.clear()
	GameState.pending_free_bait = "bread_white"
	GameState.pending_share_id = "share_bread_01"
	GameState.pending_news_event_id = "news_02"
	GameState.pending_parcels.append({"kind": "bait", "id": "bread_white", "label": "bread"})
	GameState._enter_home_prep()
	assert(GameState.pantry_baits[0] == "bread_white" and GameState.home_sms.size() == 2)
	await _frames(110)
	assert(hud._home_sms.visible and hud._phone.visible and hud.is_modal_blocking())
	assert(not hud._desk_badges.bag.visible and not hud._desk_sleep_btn.visible)
	await _shot("sms")
	# 수신함 → 대화 → 뒤로 (‹ 메시지, ESC) → 수신함
	var box = hud._home_sms
	assert(box.thread == "" and box.rows.get_child_count() >= 2)
	var first: Button = box.rows.find_children("*", "Button", true, false)[0]
	await _press(hud._phone.screen_transform * first.get_global_rect().get_center())
	assert(box.thread != "", "tap a row to read it")
	await _frames(16)
	await _shot("sms_thread")
	await _press(hud._phone.screen_transform * box.back_btn.get_global_rect().get_center())
	assert(box.thread == "" and box.visible)
	box.open_thread("구구마켓 무료나눔")
	await _escape()
	assert(box.thread == "" and box.visible, "ESC goes back one step")
	await _frames(16)
	await _press(hud._phone.screen_transform * box.ok_btn.get_global_rect().get_center())
	await _frames(40)
	assert(not hud._home_sms.visible and not hud._phone.visible and GameState.home_sms.is_empty())
	assert(hud._bag_modal.visible, "OK opens the bag")
	hud.close_room_popups()
	await _frames(5)
	await _shot("desk")
	# 책상 배지: 물건 위에 뜨고, 누르면 그 물건이 열린다
	assert(hud._desk_badges.box.visible and hud._desk_badges.box.text == "! 1개")
	assert(hud._desk_badges.bag.visible and hud._desk_badges.bag.text == "0 / 5칸")
	for id in ["box", "bag"]:
		var b: Button = hud._desk_badges[id]
		await _press(b.get_global_rect().get_center())
		assert((hud._parcel_modal if id == "box" else hud._bag_modal).visible, id)
		assert(not b.visible, "badges hide behind a popup")
		hud.close_room_popups()
		await _frames(3)
	GameState.unbox_parcel(0)
	await _frames(3)
	assert(not hud._desk_badges.box.visible, "no parcel, no badge")
	# 고개를 왼쪽으로 돌리면 침대 위에 [내일 출격]
	get_viewport().warp_mouse(Vector2(8, 380))
	await _frames(100)
	await _shot("bed")
	assert(hud._desk_badges.bed.visible)
	finished += 1
