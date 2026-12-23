extends Node3D
## ADR-028 rev. A desk seat: full-3D overview → click the 3D laptop → zoom in → click a
## browser tab on the 3D display → ESC out → 3D bag opens the eco-bag modal → 3D box opens the
## parcel popup → 3D bed sleeps into the next day.
## godot --headless --fixed-fps 60 --quit-after 900 tests/juice_desk.tscn
var main

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		main._desk_input(e)
	await _frames(2)

func _screen_of(node: Node3D) -> Vector2:
	var a: AABB = main._desk_aabb(_id_of(node), node)
	return main._camera.unproject_position(a.get_center())

func _id_of(node: Node3D) -> String:
	for id in main.DESK_PICKS:
		if main._desk_node(id) == node:
			return id
	return ""

## UI pixel on the laptop display → window position.
func _display_to_screen(px: Vector2) -> Vector2:
	var lap: DeskLaptop = main._desk_laptop
	var uv := px / Vector2(lap.vp.size)
	var local := Vector3((uv.x - 0.5) * DeskLaptop.DISP.x, (0.5 - uv.y) * DeskLaptop.DISP.y, 0)
	return main._camera.unproject_position(lap.display.global_transform * local)

## A real mouse click through the GUI.
func _mouse(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		get_viewport().push_input(e, true)
	await _frames(2)

func _press(c: Control) -> void:
	await _mouse(c.get_global_rect().get_center())

func _button_of(host: Node, text: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	GameState.total_day = 2
	GameState.pending_parcels.append({"kind": "bait", "id": "bread_white", "label": "bread"})
	GameState.pantry_baits.append("bread_white")
	GameState._enter_home_prep()
	await _frames(50)
	var lap: DeskLaptop = main._desk_laptop
	var os: LaptopOS = main._hud.laptop_os()
	assert(main._desk_seated and main._desk_zoom == 0.0)
	assert(os.get_viewport() == lap.vp, "LaptopOS must render inside the 3D laptop SubViewport")
	assert(lap.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	print("OVERVIEW_OK")

	# 3D laptop click → LAPTOP_FOCUS in ~0.25s
	assert(main._desk_pick_at(_screen_of(lap)) == "laptop")
	await _click(_screen_of(lap))
	await _frames(20)
	assert(main._desk_zoom == 1.0)
	# click the wiki tab on the 3D display
	var wiki: Button
	for b in os._tab_bar.get_children():
		if b is Button and b.get_meta("tab", "") == "wiki":
			wiki = b
	var px: Vector2 = wiki.get_global_rect().get_center()
	await _click(_display_to_screen(px))
	assert(os.tab == "wiki", "tab click on the 3D display")
	print("FOCUS_CLICK_OK")
	# ESC → overview
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	main._desk_input(esc)
	await _frames(20)
	assert(main._desk_zoom == 0.0)
	# 3D food bag → hover hint, then the canvas eco-bag modal over the desk (ADR-037)
	var bag: Node3D = main._desk_node("bag")
	assert(main._desk_pick_at(_screen_of(bag)) == "bag")
	main._set_desk_hover("bag")
	assert(main._hud._desk_hint.text == "302호 가방 싸기 (현재 0 / 5칸)", main._hud._desk_hint.text)
	await _click(_screen_of(bag))
	await _frames(20)
	var modal: BagModal = main._hud._bag_modal
	assert(modal.visible and main._desk_zoom == 0.0 and main._hud.is_modal_blocking())
	assert(not os._pages.has("bag") and GameState.LAPTOP_TABS.size() == 2)
	GameState.pantry_baits.assign(["bread_white", "bread_salt", "bread_white", "snack_popcorn", "bread_baguette"])
	GameState.state_changed.emit()
	await _frames(2)
	# + 담기 on the first row, then a click on the packed card puts it back
	await _press(_button_of(modal, "+ 담기"))
	assert(GameState.bag_baits == ["bread_white"] and GameState.pantry_baits.size() == 4, "pack")
	await _frames(20)
	await _press(modal._slots.get_child(0))
	assert(GameState.bag_baits.is_empty() and GameState.pantry_baits.size() == 5, "unpack")
	# every button keeps working; a full bag disables + 담기; a 3-slot bait may wrap rows
	assert(not modal.get("_auto") and _button_of(modal, "자동 채우기") == null, "auto-fill is gone (ADR-040)")
	GameState.auto_fill_empty_bag_slots()
	await _frames(2)
	assert(GameState.get_bag_used_slots() == 5)
	assert(_button_of(modal, "+ 담기").disabled, "full bag")
	await _press(modal._empty)
	assert(GameState.bag_baits.is_empty() and modal._empty.disabled, "empty")
	await _press(modal._yesterday)
	assert(not GameState.bag_baits.is_empty(), "yesterday")
	GameState.base_bag_capacity = 10
	GameState.bag_baits.assign(["bread_baguette", "snack_popcorn", "bread_salt"])
	GameState.pantry_baits.clear()
	modal.refresh()
	assert(modal._count.text == "가방 8 / 10칸" and modal._slots.get_child_count() == 6, "wrapped rows")
	GameState.bag_baits.clear()
	modal.refresh()
	await _frames(2)
	await _press(_button_of(modal, "비상 식빵 1개 받기"))
	assert(GameState.bag_baits.size() == 1, "emergency rations")
	GameState.base_bag_capacity = 5
	# the bag body keeps it open; ESC, ESC X and a click outside close it
	await _mouse(modal._frame.global_position + Vector2(480, 300))
	assert(modal.visible)
	main._desk_input(esc)
	assert(not modal.visible)
	modal.open()
	await _frames(20)
	await _press(_button_of(modal, "ESC X"))
	assert(not modal.visible)
	modal.open()
	await _frames(20)
	await _mouse(Vector2(20, 20))
	assert(not modal.visible and main._desk_seated)
	print("BAG_OK")
	# 3D parcel box → popup
	var box: Node3D = main._desk_node("box")
	assert(box.visible)
	assert(main._desk_pick_at(_screen_of(box)) == "box")
	await _click(_screen_of(box))
	assert(main._hud._parcel_modal.visible)
	GameState.unbox_parcel(0)
	while not GameState.unboxed_equips.is_empty():
		GameState.discard_unboxed(0)
	main._hud.close_room_popups()
	await _frames(5)
	GameState.auto_fill_empty_bag_slots()
	await _frames(5)
	print("BOX_OK")
	# food left over and room in the bag → ask first (ADR-040)
	var ask: BagCheck = main._hud._bag_check
	var packed: Array = GameState.bag_baits.duplicate()
	GameState.bag_baits.clear()
	GameState.pantry_baits.append("bread_white")
	main._request_desk_sleep()
	await _frames(16)
	assert(ask.visible and main._sleep_t < 0.0 and main._hud.is_modal_blocking())
	await _press(ask.bag_button)
	assert(not ask.visible and modal.visible, "[에코백 열기]")
	main._desk_input(esc)
	GameState.bag_baits.append("bread_white")
	main._request_desk_sleep()
	await _frames(16)
	assert(ask.visible and ask.go_button.text == "그냥 출발")
	main._hud.close_room_popups()
	assert(not ask.visible and main._sleep_t < 0.0)
	GameState.bag_baits.assign(packed)
	GameState.pantry_baits.clear()
	await _frames(3)
	print("BAG_CHECK_OK")
	# 3D bed → sleep → next morning
	var day: int = GameState.total_day
	var bed: Node3D = main._desk_node("bed")
	assert(main._desk_pick_at(_screen_of(bed)) == "bed", main._desk_pick_at(_screen_of(bed)))
	await _click(_screen_of(bed))
	assert(main._sleep_t >= 0.0)
	await _frames(60)
	assert(lap.lid.rotation_degrees.x > 80.0, "lid closed")
	await _frames(150)
	assert(main._camera.position.x < -1.0 and main._desk_seated)
	await _frames(54)
	var seated_right := Vector3(-1,0,1).normalized()
	var feet: Array = main._bedtime.feet
	var spacing: Vector3 = feet[1].position - feet[0].position
	assert(spacing.dot(seated_right) > .32, "feet must stay apart during slipper release")
	for foot in feet:
		assert(absf(foot.basis.x.dot(seated_right)) < .2, "toes must follow the seated direction")
		assert(foot.visible and foot.get_child(0).mesh.get_surface_count() == 1)
		assert(foot.get_child(1).mesh.get_surface_count() == 1)
	await _frames(106)
	assert(main._bedtime.quilt.visible and main._camera.position.z < 78.0)
	assert(main._bedtime.quilt.mesh.get_surface_count() == 1)
	await _frames(90)
	assert(main._bedtime == null)
	assert(GameState.total_day == day + 1 and GameState.phase == GameState.Phase.PARK_DAY)
	assert(lap.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	print("JUICE_DESK_OK")
	get_tree().quit()
