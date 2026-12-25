extends Node

# godot --fixed-fps 60 tests/juice_plaza.tscn -- --capture
const Layout = preload("res://scripts/plaza_layout.gd")
const Props = preload("res://scripts/park_props.gd")
var capture := false
var camera: Camera3D

func _shot(id: String, eye: Vector3, look: Vector3, fov: float) -> void:
	if capture:
		camera.position = eye
		camera.look_at(look)
		camera.fov = fov
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://plaza-"+id+".png")

# Simulate all eight imports without touching the project or actual GLBs.
func _custom(paint: ShaderMaterial) -> void:
	var scenes := []
	for id: String in Layout.ITEMS:
		var scene := PackedScene.new()
		var source := Node3D.new()
		source.position = Vector3(20,0,1)
		var offset := Node3D.new()
		source.add_child(offset)
		offset.position = Vector3(-2,5,1)
		offset.scale = Vector3.ONE*3.7
		offset.owner = source
		for side in [-1,1]:
			var cube := MeshInstance3D.new()
			cube.position = Vector3(0,side*.5,0)
			cube.mesh = BoxMesh.new()
			offset.add_child(cube)
			cube.owner = source
		var status := scene.pack(source)
		assert(status==OK)
		source.free()
		scene.take_over_path("user://test-park/park_"+id+".glb")
		scenes.append(scene)
	var custom := Props.new()
	add_child(custom)
	custom.build(paint,"user://test-park/")
	custom.monument(custom)
	for id: String in Layout.ITEMS:
		assert(custom.sources[id]!="fallback")
		var prop := custom.get_node(NodePath(id))
		var low: MultiMesh = prop.get_child(0).multimesh
		var high: MultiMesh = prop.get_child(1).multimesh
		var a: AABB = low.get_instance_transform(0)*low.mesh.get_aabb()
		var b: AABB = high.get_instance_transform(0)*high.mesh.get_aabb()
		var target: Vector3 = Vector3(0,Layout.FLOOR,0) if id=="statue_pigeon" else Layout.placements()[id][0][0]
		var bounds := a.merge(b)
		var base := bounds.get_center()
		base.y = bounds.position.y
		assert(absf(bounds.size.y-Layout.ITEMS[id])<.0001)
		assert(base.distance_to(target)<.0001)
	custom.free()

# 빵집 사장님은 3D 모델로 서고, 먹이를 던지면 인사하고, 안 보일 때는 움직임도 멈춘다.
func _baker(npcs: Node3D) -> void:
	assert(npcs.ids().has("baker") and npcs.ids().has("rider"))
	assert(npcs._boards.has("baker")!=npcs.MODELS.has("baker"))
	if not npcs.MODELS.has("baker"):   # 입간판으로 되돌린 경우
		return
	npcs._show_for_phase()
	var her: Node3D = npcs.get_node("baker")
	var player: AnimationPlayer = npcs._actors.baker.player
	assert(npcs.visible and player.active and player.current_animation=="Idle")
	assert(player.get_animation("Idle").loop_mode==Animation.LOOP_LINEAR)
	var bounds := AABB(her.global_position,Vector3.ZERO)
	var parts := her.find_children("Baker_*","MeshInstance3D",true,false)
	var names := parts.map(func(m: Node) -> String: return str(m.name))
	for need in ["Baker_Head","Baker_Hair","Baker_Body","Baker_Line"]:   # 번이 있는 머리로 내보내면 두 개가 더 있다
		assert(names.has(need))
	var line_data: Array = (her.find_child("Baker_Line",true,false) as MeshInstance3D).mesh.surface_get_arrays(0)
	assert(line_data[Mesh.ARRAY_TEX_UV2].size()==line_data[Mesh.ARRAY_VERTEX].size())   # 외곽선 셰이더가 읽는 굵기
	for mesh: MeshInstance3D in parts:
		bounds = bounds.merge(mesh.global_transform*mesh.get_aabb())
		var line := str(mesh.name).ends_with("_Line")
		assert((mesh.material_override as ShaderMaterial).shader.resource_path.ends_with("npc_toon_line.gdshader" if line else "npc_toon.gdshader"))
		assert((mesh.material_override as ShaderMaterial).get_shader_parameter("art").get_image().has_mipmaps())
	assert(absf(bounds.position.y-Layout.FLOOR)<.02)
	assert(absf(bounds.size.y-1.67*npcs.MODEL_SCALE)<.05)
	GameState.bait_throw_resolved.emit({},[])
	assert(player.current_animation=="Greet" and Array(player.get_queue())==[&"Idle"])
	npcs.cheer()
	assert(player.get_queue().size()==1)
	GameState.title_active = true
	npcs._show_for_phase()
	assert(not npcs.visible and not player.active)
	GameState.title_active = false
	npcs._show_for_phase()

func _ready() -> void:
	capture = OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless"
	GameState.save_enabled = false
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState._setup_fresh_run(true)
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var refs: Dictionary = main._landmark_refs
	var plaza := main.get_node("MapoVistaDiorama/Plaza")
	var props: Node3D = plaza.get_node("ParkProps")
	assert(props.sources.size()==8)
	var points := Layout.placements()
	for id: String in points:
		if id!="statue_pigeon":
			assert(props.get_node(NodePath(id)).get_child(0).multimesh.instance_count==points[id].size())
	assert(Layout.perches().size()==600)
	assert(points.trash_bin.size()==1 and points.bench.size()==3)
	for seat in points.bench:
		assert(seat[0].x>6.0)
	for id in refs:
		assert(not refs[id].has_node("Signboard"))
	# Check the real assets, then exercise both replacement and missing paths.
	for id in Layout.ITEMS:
		var path := Layout.PARK+"park_"+str(id)+".glb"
		if ResourceLoader.exists(path,"PackedScene"):
			assert(props.sources[id]==path,id)
	var backup := Props.new()
	add_child(backup)
	backup.build(plaza.get_meta("paint"),"user://empty-test-park/")
	for id in Layout.ITEMS:
		assert(backup.sources[id]=="fallback")
	backup.free()
	_custom(plaza.get_meta("paint"))
	GameState.title_active = true
	main.set_process(false)
	main._hud.hide()
	main._title.knees.hide()
	main._hand_rig.hide()
	camera = main._camera
	var eye := Vector3(0,2.85,11.75)
	await _shot("fpv",eye,eye+Vector3.FORWARD,46)
	await _shot("overview",Vector3(4,18,20),Vector3(0,3.3,-13),57)
	await _shot("props",Vector3(18.05,1.66,2.55),Vector3(18.05,1.47,-2.8),49)
	for removed in ["Bakery","Stage","Ramen","Station"]:
		assert(not plaza.has_node(NodePath(removed)))
	for removed in ["yeonnam_bakery","hongdae_stage","hanriver_ramen","hongdae_exit"]:
		assert(not refs.has(removed))
		DioramaBuilder.pigeonify_landmark(refs,removed)
	assert(plaza.has_node("Office") and refs.has("mapo_office"))
	for id in refs:
		DioramaBuilder.pigeonify_landmark(refs,id)
		DioramaBuilder.pigeonify_landmark(refs,id)
		assert(refs[id].has_node("PigeonifiedCrown"))
		assert(refs[id].get_node("PigeonifiedCrown/Signboard/Name").text.contains("구구"))
	assert(refs.plaza_statue.has_node("PigeonifiedCrown/statue_pigeon"))
	assert(props._crest[0].material_override==props._gold)
	await _shot("victory",Vector3(0,3.5,3),Vector3(0,8,-25),48)
	DioramaBuilder.reset_landmarks(refs)
	for id in refs:
		assert(not refs[id].has_node("PigeonifiedCrown"))
		assert(not refs[id].has_node("Signboard"))
	assert(props._crest[0].material_override!=props._gold)
	GameState.title_active = false
	_baker(main.get_node("NpcStandees"))
	main._swarm.flock.hide()
	var residents = main._swarm.residents
	for c in IncData.CREATURES:
		if c.tier==4:
			GameState.army_counts[c.id] = 1.
	GameState.uniques_changed.emit(GameState.get_active_unique_ids())
	assert(residents.actors.size()==6)
	for id in residents.actors:
		var actor = residents.actors[id]
		main._swarm._spawn_visitor_animal(id,Vector3(1,.16,0),"",true,0.)
		assert(main._swarm._visitors.back().node==actor)
		assert(actor.get_meta("visiting") and actor.has_node("Halo"))
		if id=="seagull_penguin":
			assert(actor.get_meta("run_in"))
	for i in 246:
		main._swarm._process(1./60.)
	for actor in residents.actors.values():
		assert(actor.position==actor.get_meta("perch") and not actor.get_meta("visiting"))
	assert(main._swarm._visitors.is_empty())
	main._swarm.flock.set_process(false)
	await _shot("residents",eye,Vector3(0,1,3),60)
	GameState.army_counts.clear()
	GameState.uniques_changed.emit(GameState.get_active_unique_ids())
	assert(residents.actors.is_empty())
	print("JUICE_PLAZA_OK")
	get_tree().quit()
