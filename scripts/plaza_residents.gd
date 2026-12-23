extends Node3D

# One actor per owned tier-4 creature. Feed and rest use the same actor so a
# unique can never appear both at the crumb and beside the bench.
const SPOTS := {
	"pigeon":Vector3(-1.54,.16,4.95), "sparrow":Vector3(-2.98,.16,5.08),
	"crow":Vector3(-4.42,.16,4.94), "seagull":Vector3(1.54,.16,4.95),
	"rat":Vector3(2.86,.16,5.08), "cat":Vector3(4.34,.16,4.98)
}
var actors := {}
var _time := 0.
var pigeon_scale: float = preload("res://scripts/plaza_layout.gd").PIGEON_SCALE   # kept in step with the flock by swarm_sim
const Shadow = preload("res://scripts/home_prop.gd")

func _ready() -> void:
	GameState.uniques_changed.connect(sync)
	sync(GameState.get_active_unique_ids())

func sync(ids: Array) -> void:
	for cid: String in actors.keys():
		if not ids.has(cid):
			actors[cid].hide()
			actors[cid].queue_free()
			actors.erase(cid)
	for cid: String in ids:
		if actors.has(cid):
			continue
		var species: String = IncData.get_creature(cid).base
		var actor := ToonFactory.build_variant_creature_visual(cid)
		add_child(actor)
		actor.name = cid
		_detail(actor,species)
		actor.set_meta("perch",SPOTS[species])
		var halo := MeshInstance3D.new()
		halo.name = "Halo"
		var ring := TorusMesh.new()
		ring.inner_radius = .305
		ring.outer_radius = .354
		ring.rings = 28
		ring.ring_segments = 6
		halo.mesh = ring
		var amber := StandardMaterial3D.new()
		amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amber.albedo_color = Color("#ffdc52")
		halo.material_override = amber
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var height := 1.74
		if species=="rat":
			height = .98
		elif species=="cat":
			height = 2.2
		halo.position = Vector3(0,height,-.23 if actor.has_meta("gait") else -.45)
		halo.set_meta("height",height)
		halo.rotation.x = -.12
		actor.add_child(halo)
		Shadow.shadow(actor,Vector3.ZERO,Vector2(.91,1.15))
		actor.get_child(-1).name = "Footprint"
		actors[cid] = actor
		rest(actor)

func _rest_scale(actor: Node3D) -> Vector3:
	return Vector3.ONE*ToonFactory.world_scale(actor.name,pigeon_scale)

func rest(actor: Node3D) -> void:
	actor.position = actor.get_meta("perch")
	actor.scale = _rest_scale(actor)
	actor.rotation = Vector3(0,PI-actor.position.x*.118,0)
	actor.set_meta("visiting",false)
	if actor.has_meta("gait"):
		ToonFactory.sample_rigged_bird(actor,&"Idle",0)
	if actor.has_meta("morsel"):
		actor.get_meta("morsel").queue_free()
		actor.remove_meta("morsel")
	actor.show()

func return_to_place(actor: Node3D, start: Vector3, initial_scale: Vector3, t: float) -> void:
	var end: Vector3 = actor.get_meta("perch")
	var advance := smoothstep(0.,1.,t)
	actor.position = start.lerp(end,advance)
	var direction := atan2(start.x-end.x,start.z-end.z)
	if actor.has_meta("gait"):
		actor.get_meta("morsel").hide()
		var flying := not actor.has_meta("flightless")
		if flying:
			actor.position.y += 1.72*sin(PI*advance)
			if t<.66:
				ToonFactory.depart_bird(actor,t)
			else:
				ToonFactory.sample_rigged_bird(actor,&"Landing",.50*(t-.66)/.34)
		else:
			ToonFactory.pose_bird(actor,start.distance_to(actor.position),1.-smoothstep(.78,1.,t))
	else:
		actor.position.y += .12*absf(sin(PI*t*6))
		actor.rotation.x = 0
	actor.scale = initial_scale.lerp(_rest_scale(actor),advance)
	actor.rotation.y = lerp_angle(direction,PI-end.x*.118,smoothstep(.60,1.,t))

func _process(delta: float) -> void:
	visible = not GameState.title_active and GameState.phase==GameState.Phase.PARK_DAY
	if not visible:
		return
	_time += delta
	for actor: Node3D in actors.values():
		var halo: MeshInstance3D = actor.get_node("Halo")
		actor.get_node("Footprint").visible = not actor.get_meta("visiting")
		var phase := _time*2.65+actor.get_index()*1.7
		halo.position.y = float(halo.get_meta("height"))+.045*sin(phase)
		if not actor.get_meta("visiting"):
			actor.scale = _rest_scale(actor)
			actor.rotation.y = PI-actor.position.x*.118+.13*sin(.73*phase)
			if actor.has_meta("rig_player"):
				var player: AnimationPlayer = actor.get_meta("rig_player")
				ToonFactory.sample_rigged_bird(actor,&"Idle",fmod(_time,player.get_animation("Idle").length))

# Keep small identifiers on the rig's head through take-off and pecking.
func _trim(parent: Node3D, at: Vector3, size: Vector3, color: String, taper := -1.) -> MeshInstance3D:
	var shape: Mesh
	if taper < 0:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 7
		shape = sphere
	else:
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = .5
		cylinder.top_radius = taper*.5
		cylinder.height = 1
		cylinder.radial_segments = 12
		shape = cylinder
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return ToonFactory._add_mesh(parent,shape,material,at,size)

func _detail(actor: Node3D, species: String) -> void:
	var amber := "#e9a21c"
	var ink := "#302237"
	if actor.has_meta("rig_player"):
		for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_surface_override_material(i) as StandardMaterial3D
				if mat:
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
					if species=="seagull":
						mat.albedo_color = Color("#a7afc6")
		var head := BoneAttachment3D.new()
		var skeleton: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
		skeleton.add_child(head)
		head.bone_name = "Head"
		match species:
			"pigeon":
				_trim(head,Vector3(0,.29,0),Vector3(.32,.10,.32),amber,1.22)
				_trim(head,Vector3(0,.29,-.18),Vector3.ONE*.066,"#b93234")
				for k in 6:
					var dir := Vector3(cos(k*TAU/6),0,sin(k*TAU/6))
					_trim(head,Vector3(0,.39,0)+dir*.151,Vector3(.16,.161,.16),"#ffcb42",0)
			"sparrow":
				for side in [-1,1]:
					var tuft := _trim(head,Vector3(.129*side,.294,.014),Vector3(.142,.22,.105),"#744532",0)
					tuft.rotation.z = -side*.31
			"crow":
				var lens := _trim(head,Vector3(.114,.16,-.141),Vector3(.155,.053,.155),amber,1.)
				lens.rotation.x = PI/2
				lens = _trim(head,Vector3(.114,.16,-.173),Vector3(.119,.012,.119),ink,1.)
				lens.rotation.x = PI/2
				_trim(head,Vector3(.19,.038,-.134),Vector3(.011,.21,.011),amber,1.)
			"seagull":
				_trim(head,Vector3(0,.278,.02),Vector3(.39,.058,.43),ink,1.)
				_trim(head,Vector3(0,.349,.02),Vector3(.303,.132,.289),amber,1.33)
				_trim(head,Vector3(0,.351,-.155),Vector3.ONE*.069,"#fff7bd")
		return
	# The procedural mammal fallbacks have no skull bone. Avoid assuming
	# anything about the hierarchy of a future imported mammal.
	if species=="rat" and actor.has_node("Cheese"):
		actor.get_node("Cheese").hide()
		var fur := ToonFactory.make_toon_mat(Color("#925939"),.021).duplicate()
		fur.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		for i in 3:
			actor.get_child(i).material_override = fur
		_trim(actor,Vector3(0,.36,-.256),Vector3(.57,.46,.55),"#b77c54")
		_trim(actor,Vector3(0,.32,-.493),Vector3(.324,.24,.16),"#794634")
		for side in [-1,1]:
			_trim(actor,Vector3(.15*side,.425,-.482),Vector3.ONE*.068,ink)
			_trim(actor,Vector3(.16*side,.076,-.05),Vector3(.145,.152,.34),"#633d32")
		_trim(actor,Vector3(0,.67,-.189),Vector3(.193,.17,.192),"#ff941a")
		_trim(actor,Vector3(.044,.76,-.199),Vector3(.091,.05,.053),"#609446")
	if species=="cat":
		for child in actor.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D:
				var mat: StandardMaterial3D = child.material_override
				if mat.albedo_color.b<.5 and mat.albedo_color.r>.6:
					child.material_override = mat.duplicate()
					child.material_override.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
					child.material_override.albedo_color = Color("#dc8b1f")
		_trim(actor,Vector3(0,.93,-.74),Vector3(1.02,.114,.97),"#ab3531",1.)
		_trim(actor,Vector3(0,.838,-1.243),Vector3.ONE*.232,amber)
		_trim(actor,Vector3(0,1.183,-1.319),Vector3(.117,.086,.09),ink)
