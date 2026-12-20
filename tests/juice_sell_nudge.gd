extends Node
## [JUICE] 판매 유도 넛지: 빵값 부족 → 마트/홈 상단 카드 + 동물팔기 탭 배지 + 은행 배너 →
## "팔러 가기" → 추천 기본종 판매 상세가 필요 마리수로 미리 채워짐 → 판매 후 넛지 해제.
## godot --headless --fixed-fps 60 --quit-after 600 tests/juice_sell_nudge.tscn
var fails := 0

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		push_error("FAIL: " + what)
		print("FAIL: ", what)

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var hud: IncHUD = main.get_node("IncHUD")
	await _frames(5)
	GameState.day_in_cycle = 1
	GameState.army_counts["pigeon_base"] = 500.0
	GameState.army_counts["sparrow_base"] = 120.0
	GameState.pantry_baits.clear()
	GameState._enter_phone_market()
	GameState.market_baits = ["bread_white", "bread_salt", "bread_baguette", "bread_salt"]
	GameState.money = 300
	var app: GuguMarketApp = hud._market_app
	app.refresh()
	await _frames(3)
	var n: Dictionary = GameState.get_market_sell_nudge()
	_check(n.active and n.cid == "pigeon_base", "넛지 활성 · 추천=집비둘기 (%s)" % str(n))
	var unit: int = GameState.get_creature_sell_unit_price("pigeon_base")
	_check(int(n.count) == int(ceil(float(n.shortfall) / unit)), "필요 마리수 = 부족분/단가 올림")
	_check(app._sell_badge.visible, "동물팔기 탭 배지")
	_check(app._bank_note.text.begins_with("빵값"), "은행 배너 부족 안내 (%s)" % app._bank_note.text)
	app.set_tab("mart")
	await _frames(2)
	var found: Node = app.lists.mart.find_child("SellNudge", true, false)
	_check(found != null, "마트 상단 넛지 카드")
	var hint := false
	for l in app.lists.mart.find_children("*", "Label", true, false):
		if (l as Label).text.ends_with("팔면 살 수 있어요"):
			hint = true
	_check(hint, "못 사는 빵 행에 '몇 마리 팔면' 안내")
	app.set_tab("home")
	await _frames(2)
	_check(app.lists.home.find_child("SellNudge", true, false) != null, "홈 상단 넛지 카드")
	(app.lists.home.find_child("GoSell", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(app.tab == "sell" and app.detail_open and app.detail_kind == "sell", "팔러 가기 → 판매 상세")
	_check(not app._sell_badge.visible, "동물팔기 탭에선 배지 숨김")
	var sl: HSlider = app._sell_preview_widgets.slider
	_check(int(sl.value) == int(n.count), "수량 미리 채움 %d == %d" % [int(sl.value), int(n.count)])
	# 판매 목록: 추천 종이 맨 위
	app.close_detail(false)
	await _frames(2)
	var first_row: Node = app.lists.sell.get_child(0)
	var top_txt := ""
	for l in first_row.find_children("*", "Label", true, false):
		top_txt += (l as Label).text + "|"
	_check(top_txt.contains("집비둘기") and top_txt.contains("추천"), "판매 목록 맨 위 = 추천 집비둘기 (%s)" % top_txt)
	app.go_sell_suggested()
	await _frames(2)
	app.detail_action_btn.pressed.emit()
	await _frames(3)
	var n2: Dictionary = GameState.get_market_sell_nudge()
	_check(not n2.active, "판매 후 넛지 해제 (money=%d budget=%d)" % [GameState.money, int(n2.budget)])
	app.set_tab("mart")
	await _frames(2)
	_check(app.lists.mart.find_child("SellNudge", true, false) == null and not app._sell_badge.visible, "판매 후 카드·배지 사라짐")
	print("JUICE_SELL_NUDGE_OK" if fails == 0 else "JUICE_SELL_NUDGE_FAIL %d" % fails)
	get_tree().quit()
