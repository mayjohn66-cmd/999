extends Node
## ADR-034 대화창: godot --fixed-fps 60 --quit-after 900 tests/juice_dialogue.tscn [-- --capture]
const Ink = preload("res://scripts/ui/ink_ui.gd")
var main
var hud: IncHUD
var capture := false

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(tag: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://dialogue-"+tag+".png")

func click(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		get_viewport().push_input(event,true)
	await frames(2)

func _ready() -> void:
	capture = OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless"
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	hud = main._hud
	await frames(5)

	# 칩 규칙: 획득 '+' 접두 · 정중앙 정렬
	var chip := Ink.reward_chip("소금빵 2개", Color.YELLOW)
	assert(chip.text == "+소금빵 2개" and chip.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and chip.vertical_alignment == VERTICAL_ALIGNMENT_CENTER)
	assert(Ink.reward_chip("-₩2,500", Color.RED).text == "-₩2,500")
	chip.free()

	# 1) 보온백 이벤트: 돈이 모자라면 A 비활성, 대사 넘기기 → 선택지
	GameState.money = 1000
	GameState.deadline_idx = 2
	GameState._trigger_return_home_event()
	await frames(3)
	var d: DialogueBox = hud._dialogue
	assert(hud._event_panel.visible and d.current_speaker() == "rider")
	assert(d._portraits.right.visible and not d._portraits.left.visible)
	assert(d._card.visible or d._card_id == "ui_bizcard_rider")
	assert(d._choice_buttons[0].disabled and not d._choice_buttons[1].disabled)
	await click(Vector2(640,300))   # 타자 중 → 즉시 완성
	assert(not d._typing and d.index == 0)
	await click(Vector2(640,300))   # 다음 대사: 주인공 독백 → 명함 숨김, NPC 딤
	assert(d.current_speaker() == "gugu")
	await frames(20)
	assert(d._portraits.right.modulate.r < .6 and d._card_id == "")
	d.skip()
	assert(d.is_waiting_choice() and d.index == d.lines.size()-1 and d._log.size() == d.lines.size())
	await shot("choices")
	var parcels := GameState.pending_parcels.size()
	d._choice_buttons[1].pressed.emit()
	await frames(3)
	assert(GameState.phase == GameState.Phase.HOME_PREP and GameState.pending_parcels.size() == parcels+1)
	assert(not hud._event_panel.visible)

	# 2) 2인 티키타카: 좌 빵장인 · 우 야쿠르트 소녀, 화자 밝음 1.04 / 청자 0.55 · 0.96
	GameState.phase = GameState.Phase.EVENT
	GameState.current_event = {"id":"duo_preview"}
	hud._event_panel.visible = true
	d.play({
		"cast": {"left":"baker","right":"rider"},
		"lines": [
			{"speaker":"baker","expr":"smug","text":"\"민트초코 마늘 발효 바게트... 또 실패했는데.\"\n\"저기 비둘기들한테 먹이고 반응 보고서 써와... 대신 하나 고르게 해줄게.\""},
			{"speaker":"rider","expr":"surprised","text":"\"사장님, 민초 마늘 바게트 냄새가 전동카트 풍속을 뚫고 들어오는데요?!\""},
		],
		"choices": [
			{"text":"실험용 장바구니 받기","chips":[["가방 영구 +1칸","green"]]},
			{"text":"괴식 시제품 빵 챙기기","chips":[["소금빵 +2개","gold"]]},
		],
	})
	await frames(30)
	assert(d._portraits.left.modulate.r > .95 and d._portraits.right.modulate.r < .6)
	assert(d._portraits.left.scale.x > 1.03 and d._portraits.right.scale.x < .97)
	assert(d._card.visible and d._card.texture.resource_path.ends_with("ui_bizcard_baker.png"))
	await frames(150)
	await shot("baker")
	await click(Vector2(640,300))
	await frames(30)
	assert(d.current_speaker() == "rider" and d._portraits.right.modulate.r > .95 and d._portraits.left.modulate.r < .6)
	assert(d._portraits.right.texture.resource_path.ends_with("npc_rider_surprised.png"))
	await frames(150)
	await shot("rider")
	print("JUICE_DIALOGUE_OK")
	get_tree().quit()
