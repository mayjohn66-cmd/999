extends Node

## Run with a display: godot --fixed-fps 60 --quit-after 600 tests/juice_market.tscn
## No disk writes. The headless path without animation is covered by impl_contract_test.gd.
var exits := 0

## Long waits skip drawing (software rendering is slow); the last frames are always drawn.
func _frames(count: int) -> void:
	for i in count:
		RenderingServer.render_loop_enabled = count - i <= 4
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true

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
	for day in [1, 2, 3]:
		GameState.day_in_cycle = day
		GameState._enter_phone_market()
		assert(hud.market_input_locked())
		# ADR-041: 직전 화면 위로 스팅어가 덮고 1초 안에 사라진다
		var sting: StingerTransition = main._stinger
		assert(sting.visible and sting.covering() and sting._words == "구구마켓" and not sting._chip.visible)
		await _frames(76)
		assert(not sting.visible and sting._before == null)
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
		await _frames(80)
		assert(GameState.phase == (GameState.Phase.PROTEST if day == 3 else GameState.Phase.HOME_PREP))
		assert(not GameState.market_exit_pending and not hud.market_input_locked())
		assert(is_zero_approx(hud.market_walk))
	print("JUICE_MARKET_OK")
	get_tree().quit()

