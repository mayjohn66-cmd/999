extends Node3D

var camera: Camera3D
var prep
var parts := []
var flakes := []
var centers := []
var rng := RandomNumberGenerator.new()
var targets := []
var previous_time := 0.0
const SOURCE := "res://tests/croissant_source.bin"

func build_parts():
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_buffer(FileAccess.get_file_as_bytes(SOURCE), "res://tests/", state)
	assert(err == OK)
	var root := doc.generate_scene(state)
	var model := root as MeshInstance3D
	if not model:
		model = root.find_children("*","MeshInstance3D",true,false)[0]
	var arrays := model.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var crust := StandardMaterial3D.new()
	crust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crust.cull_mode = BaseMaterial3D.CULL_DISABLED
	crust.albedo_texture = model.mesh.surface_get_material(0).albedo_texture
	var inside := StandardMaterial3D.new()
	inside.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inside.cull_mode = BaseMaterial3D.CULL_DISABLED
	inside.vertex_color_use_as_albedo = true
	var axes := Basis(Vector3(.79949,.29298,-.52439),Vector3(-.60038,.4174,-.68214),Vector3(.01903,.8602,.50961)).orthonormalized().transposed()
	for i in vertices.size():
		vertices[i] = axes*vertices[i]*.31
	var clusters := []
	for i in 8: clusters.append([])
	for i in range(0,indices.size(),3):
		var p := (vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.
		var col := clampi(floori((p.x+.15+.012*sin(90*p.y)+.12*p.z)/.075),0,3)
		var row := int(p.y > .036-.48*absf(p.x)+.009*sin(103*p.x))
		clusters[col+row*4].append(i)
	for tris in clusters:
		var center := Vector3.ZERO
		for i in tris:
			for k in 3: center += vertices[indices[i+k]]
		center /= 3.*tris.size()
		centers.append(center)
		var item := MeshInstance3D.new()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(crust)
		var edges := {}
		for i in tris:
			for k in 3:
				var v := indices[i+k]
				var a := vertices[v]-center
				var b := vertices[indices[i+(k+1)%3]]-center
				tool.set_uv(uv[v])
				tool.add_vertex(a)
				var edge := [a,b] if a<b else [b,a]
				if edges.has(edge): edges.erase(edge)
				else: edges[edge]=true
		var mesh := tool.commit()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(inside)
		for edge in edges:
			tool.set_color(Color("ffe2a0").darkened(rng.randf_range(0,.18)))
			for point in [edge[0],edge[1],Vector3.ZERO]: tool.add_vertex(point)
		tool.commit(mesh)
		item.mesh=mesh
		camera.add_child(item)
		parts.append(item)
	root.free()

func _ready():
	rng.seed=521
	GameState.save_enabled=false
	GameState._setup_fresh_run(true)
	GameState.title_active=false
	GameState.intro_throw_pending=false
	var main=preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	main._hud.hide()
	main._title.hide()
	main._bench_baits.hide()
	main._swarm.flock.preview(0)
	camera=main._camera
	camera.position=Vector3(0,2.85,11.75)
	camera.look_at(Vector3(0,-.2,1))
	camera.fov=49
	prep=main._prep
	prep.stage.show()
	prep.right.show()
	prep.held.hide()
	prep.other.hide()
	prep.half.hide()
	build_parts()
	for i in 8:
		targets.append(Vector3((i%4-1.5)*1.34+.6*(i/4)-.3,.23,3.5-rng.randf_range(0,3.)))
	for i in 100:
		var chip := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size=Vector3(.012,.004,.009)*rng.randf_range(.25,1.45)
		var mat := StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=[Color("ffc35e"),Color("fff0bb"),Color("d97922")][i%3]
		mesh.material=mat
		chip.mesh=mesh
		camera.add_child(chip)
		flakes.append(chip)
	var quick := OS.get_cmdline_user_args().has("--sample")
	main.set_process_input(false)
	main.set_process_unhandled_input(false)
	if not quick and not OS.get_cmdline_user_args().has("--capture"):
		var player := preload("res://tests/bread_playback.gd").new()
		player.duration = 3.6
		pose(0.0)
		add_child(player)
		return
	for f in 108:
		if quick and f not in [22,37,42,47,51,55,60,75]: continue
		pose(f/30.)

		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if quick:
			image.resize(640,360)
			image.save_png("res://../review/croissant/%d.png"%f)
		else:
			image.save_webp("res://../review/croissant/%04d.webp"%f,true,.9)
	print("CROISSANT_OK")
	get_tree().quit()

func pose(t: float):
	if previous_time < 2.5 and t >= 2.5:
		get_node("Main")._swarm.flock.attract(Vector3(0,.2,2),targets)
	previous_time = t
	var rise := smoothstep(.02,.48,t)
	var squeeze := smoothstep(.97,1.25,t)
	var crack := smoothstep(1.24,1.32,t)
	var fall := smoothstep(2.03,2.68,t)
	var home := Vector3(-.015,-.088-.44*(1-rise)-.03*squeeze+.016*crack+.004*sin(t*6),-.67)
	var frame := Basis(Vector3.BACK,.08-.19*(1-rise)-.09*squeeze)*Basis(Vector3.RIGHT,-.29)
	var pressure := Vector3(1-.25*squeeze,1-.17*squeeze,1+.07*squeeze)
	for side in [-1,1]:
		var hand: Node3D=prep.left if side<0 else prep.right
		var fingers=prep.off_grip if side<0 else prep.grip
		var beat := t-1.43-(.235 if side<0 else 0.)
		var toss := smoothstep(-.075,.17,beat)
		var wrist := smoothstep(-.022,.095,beat)
		var wind := sin(PI*smoothstep(-.20,.0,beat))
		var reach := smoothstep(.10,.56,t) if side>0 else rise
		hand.position=home+Vector3(side*(.152-.043*squeeze+.018*crack+.164*toss+.14*fall+.29*(1-reach)),-.045+.014*side-.043*wind+.075*toss-.47*fall,.018-.19*toss+.044*wind+.21*fall)
		hand.rotation_degrees=Vector3(-31+9*side+41*toss-20*fall,-side*(14+12*toss),-side*(7-12*squeeze+16*wind))
		fingers.flick_wrist(Vector3(13,-side*24,-side*17)*wrist)
		if wrist>.01: fingers.scatter_bread(wrist,fall)
		else: fingers.hold_bread(.45+.55*squeeze)
	for i in 8:
		var item: MeshInstance3D=parts[i]
		var side := 1 if i%4>=2 else -1
		var delay := .235 if side<0 else 0.
		var age := t-1.43-delay-.016*(i%2+2*(i/4))
		var center: Vector3=centers[i]
		var palm := home+frame*(center*pressure)+Vector3(side*.018,.008*sin(i*7),0)*crack
		var turn := frame*Basis(Vector3.UP,.19*side*crack)*Basis(Vector3.BACK,.18*sin(i*5)*crack)
		if age<0:
			palm+=Vector3(0,-.043,.044)*sin(PI*smoothstep(-.2,0,t-1.43-delay))
			item.transform=Transform3D(turn*Basis.from_scale(pressure*(1-.19*crack)),palm)
		else:
			var u := minf(age/.79,1)
			var dst := camera.to_local(targets[i])
			var arc := 1.55+.38*(i%4)+.38*sin(i*3.7)
			var move := palm.lerp(dst,u)+camera.basis.inverse()*Vector3.UP*arc*u*(1-u)
			var spin := Basis(Vector3(.3,side,.48).normalized(),u*(7+i))
			item.transform=Transform3D(turn*spin*Basis.from_scale(pressure*(.81-.26*smoothstep(0,.24,u))),move)
	for j in flakes.size():
		var bit: MeshInstance3D=flakes[j]
		var side := 1 if j%2 else -1
		var burst := j<26
		var age := t-(1.26 if burst else (1.43 if side==1 else 1.665))-.012*(j%8)
		var life := .36 if burst else .65
		bit.visible=age>0 and age<life
		if not bit.visible: continue
		var v := Vector3(1.32*sin(j*32.2)+side*.51,1.22+.81*cos(j*76.),-2.4-.9*sin(j*17))
		if burst: v*=.44
		bit.position=home+Vector3(.083*side if not burst else .02*sin(j),.01,0)+v*age+Vector3.DOWN*4.9*age*age
		bit.rotation=Vector3(j*.7,age*24,j+age*18)
		bit.scale=Vector3.ONE*(1-smoothstep(life-.12,life,age))
