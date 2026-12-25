extends Node3D
class_name BenchBaits
## Camera-local tote. The park owns the camera pitch and stows the throwing hand.
const PrepBait = preload("res://scripts/bait_prep_visual.gd")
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
			var fold := .018*sin(5*a+.4)+.009*cos(11*a)+.006*sin(17*a)
			var width := lerpf(.72,.626,opening)
			var height := lerpf(.046,.316,opening)
			var lip := Vector3(x*(width+fold),y*(height+fold)+.02*sin(4*a),.225+.046*cos(2*a)+fold)
			var bottom := Vector3(.525*x, .247*y,-.063)
			if i == 19 or i == 54:
				_contacts[0 if i==19 else 1] = lip
			var point := lip
			match j:
				0: point = bottom
				1: point = Vector3((.54+fold*.45)*x,(.26+fold*.55)*y,.049+fold)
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
		_quad(st,Vector3(0,0,-.064),rings[0][i],rings[0][k],Vector3(0,0,-.064),Color("977656"))
		for j in 7:
			var shade := .09+.058*sin(i*.51)+.024*cos(i*1.46)
			_quad(st,rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i],colors[j].darkened(shade))
		# Topstitch just below the rolled rim.
		for stitch in 3:
			var a := rings[3][i].lerp(rings[3][k],stitch/3.0)
			var b := rings[3][i].lerp(rings[3][k],(stitch+.66)/3.0)
			var inset := Vector3(-a.x*.012,-a.y*.022,.012)
			var thread := Vector3(0,0,.004)
			_quad(st,a+inset,b+inset,b+inset+thread,a+inset+thread,Color("af8356"))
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
	var cloth_mat := ShaderMaterial.new()
	cloth_mat.shader = Shader.new()
	cloth_mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 uv=local.xy+local.z*vec2(.25,.76);
	float r=length(local.xy/vec2(.54,.27));
	float wall=smoothstep(-.06,.16,local.z);
	float shade=mix(1.-.34*smoothstep(.36,1.1,r),1.,wall);
	float weave=sin(uv.x*736.)*sin(uv.y*811.);
	float fade=1.-smoothstep(.002,.005,length(fwidth(uv)));
	ALBEDO=COLOR.rgb*shade*(1.+.055*weave*fade);
}
"""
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
	ALPHA = .39*(1.-smoothstep(.26,1.,dot(q,q)));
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
			for section in range(used,PrepBait.bread_slots(id)):
				ids.append(id)
				parts.append(PrepBait.portion_part(PrepBait.bread_slots(id),section))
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
		if id.begins_with("bread_") or id=="snack_shrimp":
			PrepBait.apply_part(piece,id,parts[i])
		else:
			Bait.apply_part(piece,id,parts[i])
		if piece.material_override:
			piece.material_override = _inside_mat

	# Pack pairs into shallow stacks, keeping each owner's selectable mesh.
	var stacks: Array[Array] = []
	for i in count:
		var paired := false
		for stack in stacks:
			var first: int = stack[0]
			if stack.size()==1 and ids[first]==ids[i] and parts[first]==parts[i]:
				stack.append(i)
				paired = true
				break
		if not paired:
			stacks.append([i])
	# Measure in centimetres before fitting the whole load to the lining.
	var widths: Array[float] = []
	var total := 0.0
	for stack in stacks:
		var id := ids[stack[0]]
		var width := 12.0 if id=="bread_white" else 18.0
		if stack.size()>1:
			width += 5.0
		widths.append(width)
		total += width+2.0
	# Use two rows for a full bag, balancing their widths without reordering.
	var split := stacks.size()
	var top := total
	if total>86:
		var span := 0.0
		for col in stacks.size()-1:
			span += widths[col]+2
			if absf(span-total*.5)<absf(top-total*.5):
				top = span
				split = col+1
	var bottom := total-top
	var unit := minf(.0167 if bottom==0 else .0116,1.01/maxf(1,maxf(top,bottom)))
	var x := -top*.5
	for col in stacks.size():
		if col==split:
			x = -bottom*.5
		var row_y := 0.0 if bottom==0 else (.094 if col<split else -.094)
		var stack := stacks[col]
		var center := (x+widths[col]*.5+1)*unit
		x += widths[col]+2
		var floor_z := -.062
		for layer in stack.size():
			var i: int = stack[layer]
			var piece := _pieces[i]
			var id := ids[i]
			var offset := 0.0 if stack.size()==1 else float(layer)-.5
			var lean := sin(1.3+col*3.86)
			var roll := -center*24+offset*18+lean*9
			var stagger := 6.5 if id=="snack_shrimp" else 3.5
			var xy := Vector2(center+offset*5*unit,row_y-offset*stagger*unit)
			var packet := id in ["snack_shrimp","feed_kibble"]
			var depth_scale := unit/.0167
			if packet:
				# Stand pouches on their lower seams, one tucked behind the other.
				xy.y = row_y+depth_scale*(.022+.024*lean-offset*.159)
				xy.x = center*.92+offset*unit*4
				roll = lean*9-offset*15+sin(col*2.01)*4
			else:
				xy.x *= .83 if bottom==0 else 1.0
				xy.y += depth_scale*(-.028+.049*sin(col*2.8-.9))
			var size := piece.get_aabb().size
			var dims := Vector3(18,25,7) if id=="snack_shrimp" else Vector3(12,12,1.6)
			var scale3 := dims*unit/size.max(Vector3.ONE*.001)
			var tilt := 0.0
			if id not in ["bread_white","snack_shrimp"]:
				tilt = 56.0 if id=="snack_chips" else 0.0
				var upright := Transform3D(Basis(Vector3.RIGHT,deg_to_rad(tilt)),Vector3.ZERO)*piece.get_aabb()
				var envelope := Vector3(17,23,8 if stack.size()>1 else 13)
				if upright.size.x>upright.size.y*1.45:
					roll += 90
					envelope = Vector3(envelope.y,envelope.x,envelope.z)
				var fit := envelope*unit/upright.size.max(Vector3.ONE*.001)
				scale3 = Vector3.ONE*fit[fit.min_axis_index()]
			if packet:
				tilt = 64+lean*5-offset*9
			elif id=="bread_white":
				tilt = 14+lean*7
			else:
				tilt += 7*lean
				if id=="snack_popcorn":
					tilt += 74
			piece.rotation_degrees = Vector3(tilt,lean*7,roll)
			piece.scale = scale3
			var bounds := Transform3D(piece.basis,Vector3.ZERO)*piece.get_aabb()
			# The corners of a tilted bounding box sit outside the actual mesh.
			var support := INF
			for vertex in piece.mesh.get_faces():
				support = minf(support,(piece.basis*vertex).z)
			piece.position = Vector3(xy.x,xy.y,floor_z)-Vector3(bounds.get_center().x,bounds.get_center().y,support)
			piece.set_meta("rest_z",piece.position.z)
			piece.set_meta("packed_depth",bounds.size.z)
			if not packet:
				# Offset along the sloping face instead of stacking bounding boxes.
				floor_z += (scale3.z*size.z+.004 if id=="bread_white" else bounds.size.z*.84)
			var shadow := piece.get_meta("shadow") as MeshInstance3D
			shadow.visible = layer==0 or packet
			shadow.position = Vector3(xy.x+.005,xy.y-(.069*depth_scale if packet else .012),-.058)
			shadow.scale = Vector3(bounds.size.x*1.15,bounds.size.y*(.78 if packet else 1.21),1)
			shadow.rotation.z = 0.0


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
	_bag.rotation = Vector3(lerpf(-1.13,-.89,lift)+.41*spread,.055*spread,-.084*spread)
	_sew(spread)
	for i in 2:
		_pinch(i,_progress,spread)
	# Tuck the load under the folded lip until the bottom opens into view.
	for piece in _pieces:
		if piece.visible:
			piece.position.z = float(piece.get_meta("rest_z"))-(.082+.24*smoothstep(.2,.32,piece.get_meta("packed_depth")))*(1-spread)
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
