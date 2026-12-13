extends Node

## Run with a display: godot --fixed-fps 60 --quit-after 600 tests/juice_market.tscn
## No disk writes. The headless path without animation is covered by impl_contract_test.gd.
var exits := 0

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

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
		await _frames(32)
		assert(not hud.market_input_locked())
		assert(hud._market_panel.get_rect().get_center().distance_to(hud._root.size * 0.5) < 1)
		assert(not hud._market_done_btn.disabled)
		hud._market_done_btn.pressed.emit()
		hud._market_done_btn.pressed.emit()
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
