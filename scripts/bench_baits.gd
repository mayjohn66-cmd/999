extends Node3D
class_name BenchBaits
## Camera-local tote. The park owns the camera pitch and stows the throwing hand.
const Bait = preload("res://scripts/bait_visual.gd")
const Paper = preload("res://scripts/paper_style.gd")
const EDGE := .936
const EXIT := .29
var _items: Array[Dictionary] = []
var _bag := Node3D.new()
var _bar := Node3D.new()
var _rail: Node3D
var _hands: Array[Node3D] = []
var _count := 0

var _stock: ShaderMaterial
var _progress := 0.0
var _dwell := 0.0
var _open := false


# Shared stationary grain, with a crease and turned corner on each food card.
func _card_stock() -> ShaderMaterial:
	if _stock:
		return _stock
	_stock = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D grain : source_color, repeat_enable, filter_nearest;
varying float width;
void vertex() {
	width = length(MODEL_MATRIX[0].xyz) / length(MODEL_MATRIX[1].xyz);
}
void fragment() {
	vec4 fleck = texture(grain, FRAGCOORD.xy / vec2(textureSize(grain, 0)));
	vec3 ink = OUTPUT_IS_SRGB ? pow(fleck.rgb, vec3(1.0/2.2)) : fleck.rgb;
	vec3 base = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0/2.2)) : COLOR.rgb;
	vec2 edge = min(UV,1.0-UV)*vec2(width,1.0);
	float rim = min(edge.x,edge.y);
	float fold = (1.0-UV.x)*width + UV.y;
	float shade = .90 + .10*smoothstep(.0,.13,rim) - .045*(1.0-UV.y);
	vec3 stock = base*mix(vec3(.72,.48,.23),vec3(1.),shade*1.9-0.9);
	if (fold < .175) {
		stock = base*vec3(.91,.78,.60);
		if (fold > .15) stock *= .78;
	}
	ALBEDO = mix(stock,ink,fleck.a*2.1);
}
"""
	_stock.shader = shader
	_stock.set_shader_parameter("grain",Paper.grain_texture())
	return _stock

func _panel(parent: Node3D, size: Vector3, pos: Vector3, color: Color, radius := .025, stock := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := PackedVector3Array()
	var r := minf(radius,minf(size.x,size.y)*.49)
	for corner in 4:
		var center := Vector3(1 if corner in [0,3] else -1,1 if corner < 2 else -1,0)
		center *= size*.5-Vector3.ONE*r
		for j in 5:
			var a := (corner+j*.25)*PI*.5
			edge.append(center+Vector3(cos(a),sin(a),0)*r)
	var z := Vector3.BACK*size.z*.5
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i+1)%edge.size()]
		st.set_color(color)
		for p in [z,b+z,a+z,-z,a-z,b-z]:
			st.set_uv(Vector2(p.x/size.x+.5,p.y/size.y+.5))
			st.add_vertex(p)
		st.set_color(color.darkened(.24))
		for p in [a+z,b+z,b-z,a+z,b-z,a-z]:
			st.set_uv(Vector2(p.x/size.x+.5,p.y/size.y+.5))
			st.add_vertex(p)
	if stock:
		st.set_material(_card_stock())
	else:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		st.set_material(mat)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

const FOOD_BAG := preload("res://assets/models/props/prop_food_bag.glb")
const Fingers := preload("res://scripts/finger_rig.gd")
var _grips: Array[Fingers] = []
var _shell := ShaderMaterial.new()
var _contacts := [Vector3.ZERO,Vector3.ZERO]

# The home prop includes baked baguettes. Keep its textured body below the
# mouth, drawing the movable hem and inventory separately in this instance.
func _mount_bag() -> void:
	var model := FOOD_BAG.instantiate() as Node3D
	_bag.add_child(model)
	var surface := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D fabric : source_color;
uniform float spread;
varying float h;
varying vec2 radial;
void vertex(){
	h = VERTEX.y;
	vec2 side = VERTEX.xz/vec2(.26,.18);
	float r = pow(pow(abs(side.x),3.3)+pow(abs(side.y),3.3),1.0/3.3);
	vec2 edge = side/max(.001,r);
	vec2 size = mix(vec2(.72,.046),vec2(.626,.316),spread);
	size.y = mix(.285,size.y,smoothstep(.30,.445,h));
	vec2 p = mix(VERTEX.xz*vec2(2.08,1.8),edge*size,smoothstep(.12,.40,h));
	radial = p/size;
	VERTEX = vec3(p.x,-p.y,h*1.85-.65);
}
void fragment(){
	if(h>.46 || (h>.29 && pow(abs(radial.x),3.3)+pow(abs(radial.y),3.3)<.83)) discard;
	vec3 canvas = texture(fabric,UV).rgb;
	ALBEDO = mix(canvas,vec3(.93,.71,.43),smoothstep(.32,.44,h))*mix(.62,1.,smoothstep(.02,.46,h));
}
"""
	_shell.shader = shader
	var mat := surface.get_active_material(0) as StandardMaterial3D
	_shell.set_shader_parameter("fabric",mat.albedo_texture)
	surface.material_override = _shell
	surface.custom_aabb = AABB(Vector3(-.86,-.6,-.7),Vector3(1.72,1.2,1.1))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Close the thumb against the index pad, then curl the remaining fingers.
# Use the posed pad midpoint to keep the fabric fixed between the fingertips.
func _pinch(i: int, t: float, spread: float) -> void:
	var hand := _hands[i]
	var rig := _grips[i]
	var side := i*2-1
	var reach := smoothstep(.06+i*.095,.34+i*.095,t)
	var pinch := smoothstep(.27+i*.09,.42+i*.09,t)
	var curl := smoothstep(.32+i*.09,.51+i*.09,t)
	rig.pose(Fingers.Finger.THUMB,Vector3(-9,-8,-5).lerp(Vector3(5,7,4),pinch),-4*(1-pinch))
	rig.pose(Fingers.Finger.INDEX,Vector3(-12,-16,-8).lerp(Vector3(4,8,5) if i else Vector3(-6,-8,-3),pinch))
	rig.pose(Fingers.Finger.MIDDLE,Vector3(-8,-10,-4).lerp(Vector3(10,14,6),curl))
	rig.pose(Fingers.Finger.RING,Vector3(-6,-8,-3).lerp(Vector3(16,19,8),curl))
	rig.pose(Fingers.Finger.LITTLE,Vector3(-4,-6,-3).lerp(Vector3(21,23,11),curl),-3)
	rig.flick_wrist(Vector3(-7*pinch,side*(12*reach-18*spread),side*7*curl))
	var sk := rig.skeleton
	var thumb := sk.get_bone_global_pose(sk.find_bone("Thumb_Tip")).origin
	var index := sk.get_bone_global_pose(sk.find_bone("Index_Tip")).origin
	var pad := rig.model.transform*thumb.lerp(index,.5)
	# Counter the bag tilt so both forearms enter from below the camera.
	var aim := Vector3(side*.92,-.71,.56).normalized()
	var sleeve := rig.model.basis*Vector3(side*.86,-.19,-.21).normalized()
	var twist := deg_to_rad((-132.0 if i else -145.0)+15*reach-9*spread)
	hand.basis = _bag.basis.inverse()*Basis(aim,twist)*Basis(Quaternion(sleeve,aim))
	var approach := Vector3(side*.45,-.46,.18)*(1-reach)
	hand.position = _contacts[i]+approach-hand.basis*pad

# The lining, rolled hem and webbing share the same moving mouth.
const SEGMENTS := 64
var _cloth := MeshInstance3D.new()
var _opening := -1.0

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	st.set_color(color)
	for p in [a,b,c,a,c,d]:
		st.add_vertex(p)

func _sew(opening: float) -> void:
	if _opening == opening:
		return
	_opening = opening
	_shell.set_shader_parameter("spread",opening)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for j in 8:
		var loop := PackedVector3Array()
		for i in SEGMENTS:
			var a := TAU*i/SEGMENTS
			var x := signf(cos(a))*pow(absf(cos(a)),.61)
			var y := signf(sin(a))*pow(absf(sin(a)),.61)
			var fold := .012*sin(9*a+.4)+.006*cos(15*a)
			var width := lerpf(.72,.626,opening)
			var height := lerpf(.046,.316,opening)
			var lip := Vector3(x*(width+fold),y*(height+fold)+.012*sin(5*a),.225+.033*cos(2*a)+fold)
			var bottom := Vector3(.525*x, .247*y,-.063)
			if i == 19 or i == 54:
				_contacts[0 if i==19 else 1] = lip
			var point := lip
			match j:
				0: point = bottom
				1: point = Vector3(.536*x,.254*y,.072)
				2: point = lip-Vector3(.008*x,.008*y,.047)
				3: point = lip-Vector3(.012*x,.012*y,.039)
				4: point = lip-Vector3(.015*x,.015*y,0)
				5: point = lip+Vector3(.018*x,.018*y,.002)
				6: point = Vector3(.653*x,(maxf(.308,height+.027))*y,.135)
				7: point = Vector3(.596*x,.30*y,-.018)
			loop.append(point)
		rings.append(loop)
	var colors := [Color("967457"),Color("c49f77"),Color("87684d"),Color("e6c69b"),Color("fff1cc"),Color("ecd4af"),Color("dfbf92")]
	for i in SEGMENTS:
		var k := (i+1)%SEGMENTS
		_quad(st,Vector3(0,0,-.064),rings[0][i],rings[0][k],Vector3(0,0,-.064),Color("81634d"))
		for j in 7:
			var shade := .075+.055*sin(i*.86)+.03*cos(i*1.46)
			_quad(st,rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i],colors[j].darkened(shade))
	# Soft straps flop away from the opening as the hands spread the sides.
	for side in [-1,1]:
		var prev := Vector3.ZERO
		var prev_normal := Vector3.ZERO
		for i in 33:
			var a := PI*i/32
			var bow := sin(a)
			var p := Vector3(-.31*cos(a)+.07*bow,side*(lerpf(.06,.277,opening)+.264*bow+.215*smoothstep(.0,.28,bow)*(1-opening)),.24-.25*bow+.023*sin(a*4))
			var normal := Vector3(-cos(a),side*bow,0)*.034
			if i>0:
				var edge := Vector3(0,0,.006)
				_quad(st,prev-prev_normal,prev+prev_normal,p+normal,p-normal,Color("755737"))
				_quad(st,prev-prev_normal*.91+edge,prev+prev_normal*.91+edge,p+normal*.91+edge,p-normal*.91+edge,Color("f9dfaa").darkened(.14*bow+.04*sin(a*6)))
			prev = p
			prev_normal = normal
	_cloth.mesh = st.commit()

func _ready() -> void:
	add_child(_bag)
	_mount_bag()
	add_child(_bar)
	_bar.hide()
	_bag.hide()
	_bag.add_child(_cloth)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.vertex_color_use_as_albedo = true
	cloth_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloth.material_override = cloth_mat
	_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1,1]:
		var rig := DioramaBuilder.build_fp_hand_rig(side)
		rig.bait.hide()
		_grips.append(rig.fingers)
		_bag.add_child(rig.root)
		_hands.append(rig.root)
	GameState.state_changed.connect(refresh)
	GameState.phase_changed.connect(func(_p): refresh())
	refresh()

# One address per physical slot. A spanning item draws a single frame and
# model at its first address, but every covered cell selects the same bag index.
func _add_item() -> void:
	var quick := Node3D.new()
	_bar.add_child(quick)
	# ADR-035: 선택 칸 = 노랑(#FFCE34) 3px 잉크 프레임 + 좌상단 작은 마스킹테이프
	var gold := _panel(quick,Vector3(1,.96,.009),Vector3(0,0,.007),Color("ffce34"),.035)
	var frame := _panel(gold,Vector3(1.05,1.02,.006),Vector3(0,0,-.006),Color("0e0e12"),.04)
	var tape := _panel(quick,Vector3(.34,.11,.004),Vector3(0,0,.07),Color(1,.97,.84,.72),.004)
	tape.material_override = _tape_material()
	var paper := _panel(quick,Vector3(1,.94,.008),Vector3(0,0,.018),Color("fff3d9"),.028,true)
	var empty := _panel(quick,Vector3(.964,.94,.008),Vector3(0,0,.018),Color("2a3040"),.012)
	var inset := _panel(quick,Vector3(.914,.89,.006),Vector3(0,-.018,.03),Color("3a4152"),.023)
	var lines: Array[MeshInstance3D] = []
	for j in 2:
		lines.append(_panel(quick,Vector3(.026,.86,.006),Vector3(0,0,.043),Color("bf9863"),.01))
	var icon := MeshInstance3D.new()
	quick.add_child(icon)
	_items.append({"quick":quick,"icon":icon,"gold":gold,"paper":paper,
		"empty":empty,"inset":inset,"lines":lines,"idx":-1,"id":"","span":1,"tape":tape,"frame":frame})

var _tape_mat: StandardMaterial3D
func _tape_material() -> StandardMaterial3D:
	if not _tape_mat:
		_tape_mat = StandardMaterial3D.new()
		_tape_mat.vertex_color_use_as_albedo = true
		_tape_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tape_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _tape_mat

func _set_icon(icon: MeshInstance3D, id: String, part: String, span: int) -> void:
	Bait.apply_part(icon,id,part)
	var flat := id in ["snack_chips","snack_shrimp"]
	var rotation := Basis.from_euler(Vector3(deg_to_rad(56 if flat else 12),-.19,.08))
	var bounds := Transform3D(rotation,Vector3.ZERO)*icon.get_aabb()
	if span>1 and bounds.size.y>bounds.size.x:
		rotation = Basis(Vector3.BACK,PI*.5)*rotation
		bounds = Transform3D(rotation,Vector3.ZERO)*icon.get_aabb()
	var fit := minf((span-.23)/bounds.size.x,.766/bounds.size.y)
	# Compress only camera depth so outer slots stay aligned in perspective.
	var sx := minf((span-.23)/bounds.size.x,fit*(1.0 if span==1 else 1.36))
	var sz := minf(fit,.082/bounds.size.z)
	icon.basis = rotation.scaled(Vector3(sx,fit,sz))
	icon.position = Vector3(0,0,.064)-Vector3(bounds.get_center().x*sx,bounds.get_center().y*fit,bounds.position.z*sz)

func refresh() -> void:
	visible = GameState.phase == GameState.Phase.PARK_DAY and not GameState.title_active and not GameState.title_transitioning
	if not visible:
		_progress = 0
		_dwell = 0
		_open = false
		_bag.hide()
		_bar.hide()
		return
	_pack()
	var capacity := GameState.get_bag_capacity()
	if capacity != _count:
		_count = capacity
		if _rail:
			_rail.hide()
			_rail.queue_free()
		# A continuous rim behind every cell keeps the bar intact on hover.
		# ADR-035: 다크 먹지 트레이(#1A1E2A) + 4px 잉크 테두리 + 블러 없는 하드 그림자.
		_rail = Node3D.new()
		_bar.add_child(_rail)
		_panel(_rail,Vector3(_count+.25,1.25,.02),Vector3(.06,-.07,-.05),Color("050507"),.07)
		_panel(_rail,Vector3(_count+.25,1.25,.03),Vector3(0,0,-.035),Color("0e0e12"),.07)
		_panel(_rail,Vector3(_count+.17,1.17,.035),Vector3(0,0,-.02),Color("1a1e2a"),.055)
	while _items.size() < _count:
		_add_item()
	for i in _items.size():
		var it := _items[i]
		it.quick.visible = i<_count
		it.idx = -1
		it.span = 1
		it.id = ""
	for i in GameState.bag_baits.size():
		if not GameState._is_bait_throwable(i):
			continue
		var id: String = GameState.bag_baits[i]
		var size := int(IncData.get_bait(id).size)
		var used := GameState.bread_used(i)
		var start := GameState.get_bag_slot_start(i)
		for j in range(used,size):
			if start+j >= _count:
				break
			var cell := _items[start+j]
			cell.idx = i
			cell.id = id
			cell.span = size if used==0 and j==0 else 1
			cell.quick.visible = used>0 or j==0
			if cell.quick.visible:
				var part := Bait.portion_part(size,j) if used>0 else "Held"
				_set_icon(cell.icon,id,part,cell.span)
				cell.rest_y = cell.icon.position.y
	for i in _count:
		var it := _items[i]
		var empty: bool = it.idx<0
		var selected: bool = not empty and it.idx==GameState.selected_bag_idx
		it.icon.visible = not empty
		it.empty.visible = empty
		it.inset.visible = empty
		it.gold.visible = selected
		it.tape.visible = selected
		it.tape.position = Vector3(-it.span*.5+.17,.43,.07)
		it.tape.rotation.z = .5
		it.paper.visible = not empty
		it.gold.scale.x = it.span-.028
		it.paper.scale = Vector3(it.span-(.166 if selected else .036),.86 if selected else 1.0,1)
		it.quick.position.x = i+(it.span-_count)*.5
		for j in 2:
			it.lines[j].visible = j<it.span-1
			it.lines[j].position.x = j+1-it.span*.5

# Entries are individual pieces, including the unthrown sections of a split loaf.
# Positions follow the folds of the lining. Neighbouring pieces lean together.
const PLACEMENTS := [
	[],
	[Vector2(-.08,-.034)],
	[Vector2(-.185,-.022),Vector2(.153,.018)],
	[Vector2(-.292,.026),Vector2(-.012,-.054),Vector2(.285,.026)],
	[Vector2(-.33,.02),Vector2(-.084,.085),Vector2(.065,-.087),Vector2(.316,.036)],
	[Vector2(-.307,.026),Vector2(-.199,-.035),Vector2(.026,.092),Vector2(.076,-.080),Vector2(.305,.022)],
	[Vector2(-.358,.077),Vector2(-.271,-.105),Vector2(-.099,.106),Vector2(.014,-.101),Vector2(.166,.09),Vector2(.349,-.044)]
]
var _pieces: Array[MeshInstance3D] = []
var _signature := ""
var _shadow_mat: ShaderMaterial
var _inside_mat: ShaderMaterial

func _new_piece() -> void:
	if not _inside_mat:
		_inside_mat = ShaderMaterial.new()
		var inside := Shader.new()
		inside.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex(){
	if (OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(1./2.2));
}
void fragment(){
	float light = max(0.,dot(NORMAL,normalize(vec3(-.35,.62,.72))));
	ALBEDO = COLOR.rgb * vec3(1.,.95,.85) * (.58+.36*light);
}
"""
		_inside_mat.shader = inside
	var piece := MeshInstance3D.new()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bag.add_child(piece)
	_pieces.append(piece)
	if not _shadow_mat:
		_shadow_mat = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 q = UV*2.-1.;
	ALBEDO = vec3(.035,.012,.005);
	ALPHA = .29*(1.-smoothstep(.34,1.,dot(q,q)));
}
"""
		_shadow_mat.shader = shader
	var shadow := MeshInstance3D.new()
	shadow.mesh = QuadMesh.new()
	shadow.material_override = _shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bag.add_child(shadow)
	piece.set_meta("shadow",shadow)

func _pack() -> void:
	var ids: Array[String] = []
	var parts: Array[String] = []
	var owners: Array[int] = []
	for i in GameState.bag_baits.size():
		if not GameState._is_bait_throwable(i):
			continue
		var id: String = GameState.bag_baits[i]
		var used := GameState.bread_used(i)
		if used == 0:
			ids.append(id)
			parts.append("Held")
		else:
			for section in range(used,Bait.bread_slots(id)):
				ids.append(id)
				parts.append(Bait.portion_part(Bait.bread_slots(id),section))
		while owners.size()<ids.size():
			owners.append(i)
	var key := str(ids,parts,owners)
	if key == _signature:
		return
	_signature = key
	var count := ids.size()
	while _pieces.size()<count:
		_new_piece()
	for i in _pieces.size():
		var piece := _pieces[i]
		var shadow := piece.get_meta("shadow") as MeshInstance3D
		piece.visible = i<count
		shadow.visible = i<count
		if i>=count:
			continue
		var id := ids[i]
		piece.set_meta("bag_index",owners[i])
		Bait.apply_part(piece,id,parts[i])
		if piece.material_override:
			piece.material_override = _inside_mat
		var xy: Vector2
		if count<=6:
			xy = PLACEMENTS[count][i]
		else:
			var row := i%2
			var columns := ceili((count-row)*.5)
			xy = Vector2((floorf(i*.5)-(columns-1)*.5)*(.92/columns)+.018*(1-2*row),(.103+.018*sin(i*5.1))*(1-2*row))
		var tilt := 56.0 if id in ["snack_shrimp","snack_chips"] else 0.0
		var roll := float([-19,11,-26,21,-14,12,25,-15,10,-22][i])
		piece.rotation_degrees = Vector3(tilt+sin(i*3.75)*11,xy.x*39,roll)
		var bounds := Transform3D(Basis(piece.quaternion),Vector3.ZERO)*piece.get_aabb()
		var width := float([0,.43,.398,.36,.32,.354,.268,.23,.218,.193,.184][count])
		var factor := minf(width/maxf(.001,bounds.size.x),minf(.41,width*1.18)/maxf(.001,bounds.size.y))
		factor = minf(factor,.21/maxf(.001,bounds.size.z))
		piece.scale = Vector3.ONE*factor
		var thickness := bounds.size.z*factor
		var floor_z := -.062
		if count==5 and i==1:
			floor_z += minf(.084,float(_pieces[0].get_meta("height"))*.72)
		elif count>=4 and i%2==1:
			floor_z += minf(.027,thickness*.22)
		piece.set_meta("height",thickness)
		piece.position = Vector3(xy.x,xy.y,floor_z)-Vector3(bounds.get_center().x,bounds.get_center().y,bounds.position.z)*factor
		piece.set_meta("rest_z",piece.position.z)
		shadow.position = Vector3(xy.x+.005,xy.y+.014,-.059)
		shadow.scale = Vector3(bounds.size.x*factor*1.15,bounds.size.y*factor*1.13,1)
		shadow.rotation.z = deg_to_rad(roll)

func busy() -> bool:
	return _open or _progress>0.0

func inspect_bag(delta: float, mouse: Vector2, free: bool) -> float:
	var vp := get_viewport().get_visible_rect().size
	free = free and visible and GameState.get_remaining_baits_count()>0
	if not free:
		_open = false
		_dwell = 0
		_progress = 0
		_bag.hide()
		_bar.hide()
		return 0
	var y := mouse.y/vp.y
	if _open:
		if y < EXIT:
			_open = false
			_dwell = 0
	else:
		_dwell = _dwell+delta if y>=EDGE and Rect2(Vector2.ZERO,vp).has_point(mouse) else 0.0
		_open = _dwell>=.16
	_progress = move_toward(_progress,1.0 if _open else 0.0,delta/(1.04 if _open else .67))
	_bag.visible = busy()
	_bar.visible = not busy()
	if not busy():
		var step := _spacing()
		var hot := _quick_index(mouse)
		var span := .8*tan(deg_to_rad((get_parent() as Camera3D).fov*.5))
		_bar.position = Vector3(0,-.363*span,-.4)
		_bar.scale = Vector3.ONE*step*span
		for i in _count:
			var it := _items[i]
			var hovered: bool = hot>=i and hot<i+it.span and it.idx>=0
			if it.quick.visible and it.idx>=0:
				it.icon.position.y = it.rest_y+(.045 if hovered else 0.0)
		return 0
	var lift := smoothstep(0,.48,_progress)
	var spread := smoothstep(.51,.98,_progress)
	_bag.position = Vector3(0,lerpf(-1.28,-.102,lift)+.032*spread,-1.40)
	_bag.rotation.x = lerpf(-1.13,-.89,lift)+.62*spread
	_sew(spread)
	for i in 2:
		_pinch(i,_progress,spread)
	# Tuck the load under the folded lip until the bottom opens into view.
	for piece in _pieces:
		if piece.visible:
			piece.position.z = float(piece.get_meta("rest_z"))-.082*(1-spread)
	return smoothstep(0,.71,_progress)

# Only run triangle tests on clicks. Compare in bag space across different scales.
func pick(cam: Camera3D, screen_pos: Vector2) -> int:
	if not visible or _progress<.9 or not cam:
		return -1
	var ray := _bag.global_transform.basis.inverse()*cam.project_ray_normal(screen_pos)
	var origin := _bag.to_local(cam.global_position)
	var closest := INF
	var picked := -1
	for piece in _pieces:
		if not piece.visible:
			continue
		var inv := piece.transform.affine_inverse()
		var start := inv*origin
		var dir := (inv.basis*ray).normalized()
		if piece.get_aabb().intersects_ray(start,dir)==null:
			continue
		var faces := piece.mesh.get_faces()
		for j in range(0,faces.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(start,dir,faces[j],faces[j+1],faces[j+2])
			if hit != null:
				var d := origin.distance_squared_to(piece.transform*hit)
				if d<closest:
					closest = d
					picked = piece.get_meta("bag_index")
	return picked

func try_click(cam: Camera3D, screen_pos: Vector2) -> bool:
	if not visible or not (_bar.visible or busy()):
		return false
	var index := _quick_index(screen_pos)
	if _bar.visible and index >= 0:
		var idx := int(_items[index].idx)
		if idx>=0:
			GameState.select_bag_bait(idx)
			Sfx.play_ui_click()
		return true
	if screen_pos.y >= get_viewport().get_visible_rect().size.y*EDGE and not busy():
		_open = true
		return true
	if not busy():
		return false
	var picked := pick(cam,screen_pos)
	if picked>=0:
		GameState.select_bag_bait(picked)
		Sfx.play_ui_click()
	return true


func _spacing() -> float:
	var vp := get_viewport().get_visible_rect().size
	return minf(.12,vp.x/vp.y*.85/maxi(1,_count))

func _quick_index(mouse: Vector2) -> int:
	var vp := get_viewport().get_visible_rect().size
	var step := _spacing()
	var index := floori((mouse.x-vp.x*.5)/vp.y/step+_count*.5)
	if index<0 or index>=_count or absf(mouse.y/vp.y-.863)>step*.55:
		return -1
	return index
