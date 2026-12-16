extends Node3D
## ADR-028 rev. A desk seat: full-3D overview → click the 3D laptop → zoom in → click a
## browser tab on the 3D display → ESC out → 3D bag opens the bag tab → 3D box opens the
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
	# 3D food bag → bag tab, zoomed
	var bag: Node3D = main._desk_node("bag")
	assert(main._desk_pick_at(_screen_of(bag)) == "bag")
	await _click(_screen_of(bag))
	await _frames(20)
	assert(main._desk_zoom == 1.0 and os.tab == "bag")
	# 자동 채우기 button on the 3D display fills the bag from the pantry
	for b in os._pages.bag.find_children("*", "Button", true, false):
		if b.text == "자동 채우기":
			await _click(_display_to_screen(b.get_global_rect().get_center()))
			break
	print("bag after auto-fill: ", GameState.bag_baits)
	assert(not GameState.bag_baits.is_empty(), "auto-fill via the display")
	# right click → out
	await _click(Vector2(10, 10), MOUSE_BUTTON_RIGHT)
	await _frames(20)
	assert(main._desk_zoom == 0.0)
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
	# 3D bed → sleep → next morning
	var day: int = GameState.total_day
	var bed: Node3D = main._desk_node("bed")
	assert(main._desk_pick_at(_screen_of(bed)) == "bed", main._desk_pick_at(_screen_of(bed)))
	await _click(_screen_of(bed))
	assert(main._sleep_t >= 0.0)
	await _frames(30)
	assert(lap.lid.rotation_degrees.x > 80.0, "lid closed")
	await _frames(70)
	assert(GameState.total_day == day + 1 and GameState.phase == GameState.Phase.PARK_DAY)
	assert(lap.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	print("JUICE_DESK_OK")
	get_tree().quit()
