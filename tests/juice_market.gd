extends Node

## Run with a display: godot --fixed-fps 60 --quit-after 600 tests/juice_market.tscn
## No disk writes. The headless path without animation is covered by impl_contract_test.gd.
var exits := 0

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _click(hud: IncHUD, button: Control) -> void:
	var point: Vector2 = hud._phone.screen_transform * button.get_global_rect().get_center()
	_press(point)

func _press(point: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = which
		click.position = point
		click.pressed = pressed
		get_viewport().push_input(click, true)

func _click_screen(button: Button) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.pressed = pressed
		get_viewport().push_input(click, true)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Market motion test needs a display.")
		get_tree().quit(1)
		return
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var hud: IncHUD = main.get_node("IncHUD")
	GameState.market_exit_started.connect(func(_phase): exits += 1)
	await _frames(5)
	var m := hud._market_panel
	for day in [1, 2, 3]:
		GameState.day_in_cycle = day
		GameState._enter_phone_market()
		assert(hud.market_input_locked())
		await _frames(32)
		assert(not hud.market_input_locked())
		assert(hud._market_panel.size.is_equal_approx(Vector2(hud._phone.app.size)))
		var app: GuguMarketApp = hud._market_app
		_click(hud, hud._market_tab_sell)
		await _frames(3)
		assert(hud._market_sell_scroll.visible and app.tab == "sell")
		_click(hud, hud._market_tab_buy)
		await _frames(3)
		assert(hud._market_buy_scroll.visible and app.tab == "mart")
		GameState.money = 90000
		hud._refresh_market()
		await _frames(3)
		# Row tap opens the detail page; ESC closes it; tap again and buy (auto return).
		_click(hud, hud._market_bait_box.get_child(0))
		await _frames(3)
		assert(app.detail_open and app.detail_kind == "bait")
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		get_viewport().push_input(esc)
		await _frames(2)
		assert(not app.detail_open)
		_click(hud, hud._market_bait_box.get_child(0))
		await _frames(3)
		_click(hud, app.detail_action_btn)
		await _frames(3)
		assert(GameState.market_baits[0] == "")
		assert(not app.detail_open)
		assert(not hud._market_done_btn.disabled)
		_click_screen(hud._market_done_btn)
		_click_screen(hud._market_done_btn)
		assert(exits == day)
		await _frames(34)
		assert(GameState.market_exit_pending and hud.market_input_locked())
		assert(hud.market_walk > 0 and hud.market_walk < 1)
		await _frames(50)
		assert(GameState.phase == (GameState.Phase.PROTEST if day == 3 else GameState.Phase.HOME_PREP))
		assert(not GameState.market_exit_pending and not hud.market_input_locked())
		assert(is_zero_approx(hud.market_walk))
	print("JUICE_MARKET_OK")
	get_tree().quit()

func _key(code: Key, unicode := 0) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.unicode = unicode
	key.pressed = true
	get_viewport().push_input(key,true)

func _sheets(hud: IncHUD) -> void:
	var m := hud._market_panel
	var outside := Vector2(80,80)
	for cancel in ["esc","outside","dim","right","close"]:
		_click(hud,m.feed.get_node("food0/Details"))
		await _frames(14)
		assert(m.overlay and m.sheet.position.y==94)
		match cancel:
			"esc": _key(KEY_ESCAPE)
			"outside": _press(outside)
			"dim": _press(hud._phone.screen_transform*Vector2(170,60))
			"right": _press(hud._phone.screen_transform*Vector2(160,300),MOUSE_BUTTON_RIGHT)
			"close": _click(hud,m.sheet.get_node("Close"))
		assert(not m.overlay and not GameState.market_baits[0].is_empty(),cancel)
		await _frames(1)
	var bought: String = IncData.get_equip(GameState.market_equips[0]).name
	_click(hud,m.feed.get_node("gear0/Details"))
	await _frames(14)
	_click(hud,m.confirm)
	await _frames(2)
	assert(GameState.market_equips[0].is_empty() and not m.overlay)
	# A newly opened view must show the original listing even after its
	# purchase button is gone. No UI-side stock cache is needed.
	m.reset()
	m.refresh()
	var row: Node = m.feed.get_node("gear0")
	assert(not row.has_node("Quick") and not row.has_node("Details"))
	var words := row.find_children("*","Label",true,false).map(func(l): return l.text)
	assert(bought in words and "거래완료" in words)
	GameState.army_counts = {"pigeon_base":6420.0, "pigeon_mecha":4.0, "pigeon_emperor":1.0}
	GameState.equipped.acc1 = "acc_phone"
	_click(hud,m.sell_tab)
	await _frames(3)
	var hero := "pigeon_mecha"
	_click(hud,m.feed.find_child(hero,true,false).get_node("Sell"))
	await _frames(15)
	assert(m.animal_id==hero)
	_click(hud,m.quantity)
	await _frames(1)
	_key(KEY_2,50)
	_key(KEY_A,97)
	await _frames(2)
	assert(m.quantity.text=="2" and m.slider.value==2)
	var p := GameState.get_sell_preview(hero,2)
	assert(m.proceeds.text=="+"+IncData.fmt_won(p.money))
	var funds := GameState.money
	_click(hud,m.confirm)
	await _frames(3)
	assert(not m.overlay and GameState.market_sales_today==1)
	assert(hud._army_lbl.text.contains(IncData.fmt_num(p.army_after)))
	assert(GameState.money==funds+p.money and GameState.get_total_army()==p.army_after)
	_click(hud,m.feed.find_child("pigeon_base",true,false).get_node("Sell"))
	await _frames(15)
	_click(hud,m.quantity)
	for i in 6:
		_key(KEY_9,57)
	await _frames(2)
	assert(m.selected==GameState.army_counts.pigeon_base)
	var track := m.slider.get_global_rect()
	var grip := hud._phone.screen_transform*(track.end-Vector2(13,track.size.y/2))
	var mid := hud._phone.screen_transform*track.get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.position = grip
	press.pressed = true
	get_viewport().push_input(press,true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = mid-grip
	motion.position = mid
	get_viewport().push_input(motion,true)
	press = press.duplicate()
	press.button_mask = 0
	press.position = mid
	press.pressed = false
	get_viewport().push_input(press,true)
	await _frames(1)
	assert(m.selected==floorf(GameState.army_counts.pigeon_base/2))
	assert(m.quantity.text==str(m.selected))
	_click(hud,m.slider.get_parent().get_child(-3))
	assert(m.selected==1)
	_click(hud,m.slider.get_parent().get_child(-2))
	assert(m.selected==floorf(GameState.army_counts.pigeon_base/2))
	_click(hud,m.confirm)
	await _frames(3)
	_click(hud,m.feed.find_child("pigeon_emperor",true,false).get_node("Sell"))
	await _frames(15)
	assert(not m.slider and not m.quantity and m.confirm.text.contains("영구"))
	_click(hud,m.confirm)
	await _frames(3)
	assert(GameState.last_sale.unique_lost and GameState.get_market_sales_left()==0)
	assert(m.feed.find_child(hero,true,false).get_node("Sell").disabled)
	_click(hud,m.buy_tab)
	await _frames(2)
	print("JUICE_SHEETS_OK")
