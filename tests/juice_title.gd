extends Node

# godot --headless --fixed-fps 60 --quit-after 1250 tests/juice_title.tscn
func click(at: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = pressed
		get_viewport().push_input(event,true)

func wait_frames(n: int) -> void:
	for tick in n:
		await get_tree().process_frame

func _ready() -> void:
	GameState.save_enabled = false
	GameState.title_transition_failsafe_sec = 8.0
	Sfx.muted = true
	Sfx._bgm_player.stop()
	for mode in ["full","early","reading","resume"]:
		GameState._setup_fresh_run(true)
		GameState.title_active = true
		var main = preload("res://scenes/main.tscn").instantiate()
		add_child(main)
		await wait_frames(5)
		var hud: IncHUD = main._hud
		assert(hud._title_layer.visible and not hud._park_hud.visible)
		click(Vector2(630,610))
		await wait_frames(35 if mode=="early" else 140)
		assert(main._prep.right.visible and main._title.elapsed > 0 if mode=="early" else main._title.bird.visible)
		if mode=="resume":
			# Save parsing is exercised separately by impl_contract_test.
			GameState._begin_title_transition(false)
			await wait_frames(3)
			assert(main._intro_time==0)
		else:
			var start: Button = hud._title_layer.find_children("*","Button",true,false)[0]
			click(start.get_global_rect().get_center())
			assert(GameState.title_transitioning and not main._title.bird.visible)
			if mode=="early":
				await wait_frames(12)
				click(Vector2(640,360))
			else:
				await wait_frames(115)
				assert(hud._phone_sms_panel.visible and hud._cinematic_sub_lbl.visible)
				if mode=="reading":
					click(Vector2(640,360))
					await wait_frames(65)
				else:
					await wait_frames(190)
					assert(GameState.title_transitioning)
					await wait_frames(12)
		assert(not GameState.title_active and not GameState.title_transitioning)
		assert(not hud._phone.visible and not hud._cinematic_sub_lbl.visible)
		assert(hud._park_hud.visible and not main._title.knees.visible)
		assert(main._camera.fov==60 and not GameState.day_first_throw_done)
		main.queue_free()
		await wait_frames(3)
	print("JUICE_TITLE_OK")
	get_tree().quit()
