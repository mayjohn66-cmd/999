extends Node3D

const Bait = preload("res://scripts/bait_visual.gd")
const ID = "bread_baguette"
var main
var prep
var pieces := []
var crumbs := []
var camera: Camera3D

# Cut the original vertex-coloured loaf in its own coordinates.
func clip(poly: Array, y: float, sign_y: float, st: SurfaceTool, cap: bool) -> Array:
	var result := []
	var edge := []
	for i in poly.size():
		var a: Vector3 = poly[i-1]
		var b: Vector3 = poly[i]
		if (a.y < y) != (b.y < y):
			var p := a.lerp(b, (y-a.y)/(b.y-a.y))
			result.append(p)
			edge.append(p)
		if sign_y*(b.y-y) >= 0:
			result.append(b)
	if cap and edge.size()==2:
		st.set_color(Color("ffebbe") if edge[0].x > edge[1].x else Color("f7d79e"))
		for v in [Vector3(0,y,0),edge[0],edge[1]]:
			st.add_vertex(v)
	return result

func third(index: int):
	var item := MeshInstance3D.new()
	Bait.apply(item,ID)
	var data := item.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(0,indices.size(),3):
		var poly := []
		for k in 3:
			poly.append(vertices[indices[j+k]])
		var crust := colors[indices[j]]
		var cap := crust.b < .24
		poly = clip(poly,-.089+.099*index,1,st,cap and index>0)
		poly = clip(poly,.010+.099*index,-1,st,cap and index<2)
		st.set_color(crust)
		for k in range(2,poly.size()):
			for v in [poly[0],poly[k-1],poly[k]]:
				st.add_vertex(v)
	item.mesh = st.commit()
	camera.add_child(item)
	return item

func _ready():
	GameState.save_enabled=false
	GameState._setup_fresh_run(true)
	GameState.title_active=false
	GameState.intro_throw_pending=false
	GameState.bag_baits.assign([ID])
	GameState._reset_day_throw_flags()
	main=preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	main._hud.hide()
	main._title.hide()
	main._bench_baits.hide()
	main._swarm.flock.preview(0)
	camera=main._camera
	camera.position=Vector3(0,2.85,11.75)
	camera.look_at(Vector3(0,.45,-1))
	camera.fov=52
	prep=main._prep
	prep.stage.show()
	prep.right.show()
	prep.held.hide()
	prep.other.hide()
	prep.half.hide()
	for i in 3:
		pieces.append(third(i))
	for i in 45:
		var bit := MeshInstance3D.new()
		Bait.apply(bit,ID,true)
		camera.add_child(bit)
		crumbs.append(bit)
	var quick := OS.get_cmdline_user_args().has("--sample")
	main.set_process_input(false)
	main.set_process_unhandled_input(false)
	if not quick and not OS.get_cmdline_user_args().has("--capture"):
		var player := preload("res://tests/bread_playback.gd").new()
		player.duration = 5.0
		pose(0.0)
		add_child(player)
		return
	for f in 150:
		if quick and f not in [10,21,33,47,54,60,74,99,121,132]: continue
		pose(f/30.0)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if quick:
			image.resize(640,360)
			image.save_png("res://../review/baguette/%d.png"%f)
		else:
			image.save_webp("res://../review/baguette/%04d.webp"%f,true,.91)
	print("BAGUETTE_OK")
	get_tree().quit()

func pose(t: float):
	var lift := smoothstep(0,.38,t)
	var drop := smoothstep(3.83,4.35,t)
	var snap1 := smoothstep(.49,.60,t)
	var snap2 := smoothstep(.83,.94,t)
	var index := clampi(floori(t-1.45),0,2)
	var beat := t-1.45-index
	var flick := smoothstep(.12,.35,beat)
	var back := smoothstep(.42,.88,beat)
	var open := flick*(1-back)
	var pinch := sin(PI*clampf(beat/.21,0,1)*3)
	var pull := .012*pinch
	var recoil := sin(PI*snap1)+sin(PI*snap2)
	var feed := minf(2,index+smoothstep(.45,.9,beat))
	var center := Vector3(-.025,-.105+.008*sin(t*4)-.46*(1-lift+drop)-.023*recoil,-.72)
	center.x += .063*feed-.06*smoothstep(1,1.34,t)
	var axis := Basis(Vector3.BACK,.13-.15*recoil)
	var contact := Vector3.ZERO
	var stack := smoothstep(.86,1.15,t)
	var middle := Vector3(-.082,.067,-.024)*stack
	for i in 3:
		var item: MeshInstance3D = pieces[i]
		var pivot := Vector3(0,-.0395+.099*i,0)
		var split := snap1 if i==2 else (snap2 if i==0 else 0.)
		var twist := (i-1)*split
		var angle := twist*(.24+.35*recoil)
		var size := 1.0
		if i==2-index:
			for j in 3:
				size -= smoothstep(.07*j,.07*j+.052,beat)/3.
		item.visible = i<=2-index and size>.001
		var point := center+axis*Vector3((i-1)*(.142+.026*split),-.016*split,.012*split)
		if i==1: point+=middle
		var basis := axis*Basis(Vector3.UP,-angle)*Basis(Vector3.BACK,-PI/2-angle)*Basis.from_scale(Vector3(1.15,1.435,1.15)*maxf(.001,size))
		item.transform = Transform3D(basis,point-basis*pivot)
		if i==2-index: contact=point
	prep.left.position=center+axis*Vector3(-.164-.026*snap2,-.02,.01)
	prep.left.rotation_degrees=Vector3(-38,18,-5+14*snap2+13*recoil)
	prep.off_grip.hold_bread(.86+.14*recoil)
	var reach := smoothstep(.46,.89,beat)
	var hand := contact+Vector3(.063+pull,-.018,.012)
	if index<2:
		hand += (axis*Vector3(-.168,0,0)+(middle if index==0 else -middle))*reach
	else:
		hand += Vector3(.4,-.54,.06)*back
	var follow := Vector3(.39,-.053,-.98)
	prep.right.position=hand.lerp(follow,open)+Vector3(0,.052*sin(PI*flick)-.11*sin(PI*back),0)
	prep.right.rotation_degrees=Vector3(-22,12,-5-22*recoil).lerp(Vector3(19,-36,9),open)
	prep.grip.flick_wrist(Vector3(12,-28,-13)*open)
	if open>.12: prep.grip.scatter_bread(open,back)
	else: prep.grip.gather_bread(.8-.17*pinch,1.)
	for k in crumbs.size():
		var bit: MeshInstance3D=crumbs[k]
		var burst := k/9
		var j := k%9
		var age := t-([.55,.89,1.45,2.45,3.45][burst] as float)
		var chip := burst<2
		if not chip: age -= .07*floorf(j/3.)+.022
		bit.visible=age>=0 and age<(.34 if chip else .46)
		if not bit.visible: continue
		var side := sin(k*13.65)
		var spin := cos(k*21.68)
		var origin := Vector3(.045 if burst==0 else -.095,-.10,-.71) if chip else [Vector3(.092,-.08,-.70),Vector3(-.1,-.038,-.72),Vector3(-.12,-.126,-.69)][burst-2] as Vector3
		var velocity := Vector3(.5*side,.55+.46*spin,-.44) if chip else Vector3(side*3.4+.6,1.75+spin*.83,-5.6-j*.32)
		bit.position=origin+velocity*age+Vector3.DOWN*(4.9 if chip else 11.0)*age*age
		bit.rotation=Vector3(spin,side,1)*age*17
		bit.scale=Vector3.ONE*(.105 if chip else (.49 if j%2==0 else .22))*(1+.28*spin)
