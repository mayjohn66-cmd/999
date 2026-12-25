extends RefCounted

const Bait = preload("res://scripts/bait_prep_visual.gd")
const BreadGrip = preload("res://scripts/bread_grip.gd")
var support_wrist := Transform3D.IDENTITY
const REST := Vector3(-.78,-.86,-.85)
var stage := Node3D.new()
var bits := Node3D.new()
var left: Node3D
var right: Node3D
var held: MeshInstance3D
var off_grip: DioramaBuilder.Fingers
var grip: DioramaBuilder.Fingers
var half := MeshInstance3D.new()
var other := MeshInstance3D.new()
var middle := MeshInstance3D.new()
var strips: Array[MeshInstance3D] = [MeshInstance3D.new(),MeshInstance3D.new(),MeshInstance3D.new()]
var portion := 0
var split_count := 0
var sounded := false
var torn_count := 0
var with_clip := false

func setup(camera: Camera3D, rig: Dictionary) -> void:
	right = rig.root
	held = rig.bait
	grip = rig.fingers
	var spare := DioramaBuilder.build_fp_hand_rig(-1)
	left = spare.root
	off_grip = spare.fingers
	camera.add_child(stage)
	stage.add_child(left)
	stage.add_child(half)
	stage.add_child(other)
	stage.add_child(middle)
	for strip in strips:
		stage.add_child(strip)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	right.add_child(bits)
	for j in Bait.SLICE_COUNT+1:
		var piece := MeshInstance3D.new()
		var r := .018*sqrt(j)
		piece.position = Vector3(r*cos(j*2.4),.026-r*.4,r*sin(j*2.4))
		piece.rotation = Vector3(j*.7,j*1.3,j*.33)
		piece.set_meta("home",piece.position)
		bits.add_child(piece)
	clear()

func clear(reset_wrist := true) -> void:
	if reset_wrist:
		grip.flick_wrist(Vector3.ZERO)
		support_wrist=off_grip.flick_wrist(Vector3.ZERO)
	for stick in snacks:
		stick.hide()
	stage.hide()
	bits.hide()
	bits.transform = Transform3D(Basis.IDENTITY,Vector3(-.015,.055,.02))
	sounded = false
	torn_count = 0
	split_count = 0
	portion = 0
	for piece in bits.get_children():
		piece.position = piece.get_meta("home")
		var j := piece.get_index()
		piece.rotation = Vector3(j*.7,j*1.3,j*.33)
		piece.show()

func animate(food: Dictionary, base: Vector3, rot: Vector3, t: float) -> void:
	var id: String = food.id
	stage.visible = right.visible and t < 1
	left.show()
	var k := int(food.size)-1
	var reach := smoothstep(0,.29,t)
	var away := smoothstep(.74,1,t)
	right.rotation_degrees = rot*(1-reach+away)
	left.rotation_degrees = Vector3.ZERO
	grip.hold_food(0,k)
	off_grip.hold_food(.5*(1-reach+away),k)
	half.hide()
	other.hide()
	middle.hide()
	for strip in strips:
		strip.hide()
	if id in Bait.BREADS:
		# Single-slot bread is halved for handling, still one throw.
		_divide(id,maxi(2,k+1),base,t)
		return
	if not sounded and t >= .36:
		sounded = true
		if id == "feed_tuna":
			Sfx.play_ui_click()
		elif id == "feed_kibble":
			Sfx.play_pocket()
		else:
			Sfx.play_bread_pop()
	if id == "feed_tuna":
		_tin(base,t,reach,away)
		return
	held.hide()
	var gather := smoothstep(.65,.78,t)
	bits.visible = gather > 0
	if bits.visible:
		for piece: MeshInstance3D in bits.get_children():
			Bait.apply(piece,id,true)
			var size := .32
			piece.scale = Vector3.ONE*size*gather*(.8+.18*(piece.get_index()%3))
	if id == "feed_kibble":
		_pack(base,t,reach,away)


# Three pinches. Keep the remaining slice in the left hand while the right
# thumb and index transfer each piece to the curled lower fingers.
const PALM := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(-.014,-.060,.079))

# The third pinch feeds straight into the cross-body wind-up.
# Clear the stack from the thumb side toward the heel of the palm.
const DROP_ORDER := Bait.DROP_ORDER
const READY_POS := Vector3(-.47,-.15,-.90)
const READY_ANGLE := Vector3(-19,0,-6)
const LOADED_WRIST := Vector3(-11,32,18)
const DRAWN_WRIST := Vector3(-13,37,21)
const OPEN_WRIST := Vector3(14,-41,-24)
const SNAP_CENTER := Bait.SLICE_HIT / Bait.SLICE_SWING
const CUPPED_OFFSET := Vector3(.014,.007,-.017)

func _cup(wrist: Vector3, load_amount: float, roll: float) -> void:
	var cupped := PALM
	cupped.origin += CUPPED_OFFSET*load_amount + Vector3(-.098,.037,-.046)*roll
	bits.transform = grip.flick_wrist(wrist)*cupped

func sweep_slice(u: float, recovery: float, base: Vector3, rot: Vector3, last: bool) -> void:
	# Follow a shallow arc, with the wrist and fingers trailing the forearm.
	var across := smoothstep(.035,.93,u)
	var arc := sin(PI*across)
	# Let the forearm lead. Peak wrist speed coincides with the middle crumb.
	var lag := smoothstep(0,.24,u)
	var whip := smoothstep(SNAP_CENTER-.12,SNAP_CENTER+.12,u)
	var settle := smoothstep(.68,1,u)
	var relax := smoothstep(0,.58,recovery)
	var pos := READY_POS.lerp(Vector3(.69,-.115,-.915),across)
	pos += Vector3(0,.028,-.178)*arc
	var angles := READY_ANGLE.lerp(Vector3(24,-39,10),across)
	var wrist := LOADED_WRIST.lerp(DRAWN_WRIST,lag).lerp(OPEN_WRIST,whip)
	wrist = wrist.lerp(Vector3(5,-15,-8),settle)
	if with_clip:
		angles.z += 12*sin(PI*settle)
	right.position = pos.lerp(base,smoothstep(0,1,recovery))
	right.position.y -= .63*relax if last else .54*sin(PI*recovery)
	right.rotation_degrees = angles.lerp(rot,relax)
	_cup(wrist*(1-relax),1,smoothstep(.19,.67,u))
	grip.scatter_bread(smoothstep(.17,.67,u),relax)


# Sample every release, including those between two rendered frames.
func drop_slice_piece(index: int, at: float) -> Vector3:
	sweep_slice(at/Bait.SLICE_SWING,0,Vector3.ZERO,Vector3.ZERO,false)
	var crumb := bits.get_child(DROP_ORDER[index]) as Node3D
	crumb.hide()
	return crumb.global_position

# All cut meshes share Held's origin. Move the outer third first, then
# separate the remaining two thirds before gathering any loose crumbs.
func _divide(id: String, slots: int, base: Vector3, t: float) -> void:
	held.hide()
	var three := slots == 3
	var long_loaf := id in Bait.LONG_LOAVES
	var reach := smoothstep(0,.12,t)
	var first := smoothstep(.14,.24,t)
	var regrip := smoothstep(.225,.31,t) if three else 0.0
	var second := smoothstep(.31,.38,t) if three else 0.0
	var pickup := portion>0
	var park_at := .38 if three else .24
	var park := smoothstep(park_at,park_at+.105,t)
	var gather := .25 if pickup else park_at+.18
	var stack := smoothstep(.015 if pickup else park_at,gather,t)
	var handover := 1.0 if pickup else smoothstep(park_at+.095,gather,t)
	var bench := Vector3(.66,-.68,-.62)
	# Finish gathering, then hold the loaded palm for 110–145 ms before the swing.
	var draw := smoothstep(.83,.934,t)
	var box := Bait.part_mesh(id,"Held").get_aabb()
	var zoom := Bait.loaf_scale(id,box.size)
	var width := box.size.x*zoom.x
	var depth := box.size.z*zoom.z
	var center := Vector3(-.026,-.055,-.68-maxf(0,depth-.15)*.46)
	if long_loaf:
		center = Vector3(-.015,-.137,-.84-maxf(0,depth-.15)*.65)
	var idle := right.basis*held.basis
	var axes := Basis(Vector3.BACK,-.115 if long_loaf else .055)*Basis(Vector3.RIGHT,-.27)
	var pose := Transform3D(idle.orthonormalized().slerp(axes,reach).scaled_local(zoom),
			(base+right.basis*held.position).lerp(center,reach))
	var parts := [half,middle,other] if three else [half,other]

	var cuts := int(t>=.14)+int(three and t>=.31)
	if pickup:
		cuts = slots-1
	elif cuts > split_count:
		Sfx.play_bread_rip()
		split_count = cuts
	var beats := 3
	var step := clampf((t-gather)/(.85-gather),0,1)*beats
	var index := mini(int(step),beats-1)
	var phase := step-index
	var active := portion
	var pull := smoothstep(.29,.63,phase)
	var back := smoothstep(.72,1,phase) if index<beats-1 else 0.0
	var strain := sin(PI*smoothstep(.1,.47,phase))
	var count := index+int(phase>=.29)
	if count>torn_count:
		Sfx.play_bread_rip(true)
		torn_count = count
	var anchor := center+Vector3(-.046,-.015,.013)
	var contact := anchor+Vector3(.11,.01,depth*.26)
	var carry := Vector3(.234,-.082,center.z+.048)
	var section := parts[active] as MeshInstance3D
	var section_part := Bait.portion_part(slots,active)
	var bite_point := Vector3.ZERO
	for i in slots:
		var node: MeshInstance3D = parts[i]
		if (pickup and i!=active) or (not pickup and i>0 and park>=1) or (cuts==0 and i>0) or (three and cuts==1 and i==1):
			continue
		var part := Bait.portion_part(slots,i)
		if cuts==0:
			part = "Held"
		elif three and cuts==1 and i==0:
			part = "TwoThird"
		Bait.apply_part(node,id,part)
		var bounds := node.mesh.get_aabb()
		var pivot := bounds.get_center()
		var outer := i==slots-1
		var offset := Vector3(.085,.038,.018)*first if outer else Vector3(-.049,-.016,0)*first
		offset += Vector3(-.072,.013,0)*second if i==0 else Vector3(.052,.016,.01)*second
		if outer:
			# Cradle the first third behind the right thumb while it grips Mid.
			offset += (Vector3(-width*.36,.09,-depth*.83) if long_loaf else Vector3(-.27,.075,-.088))*regrip
		var turn := -.19*first if outer else (.13 if i==0 else -.10)*second
		var start := pose*pivot+offset
		var orientation := Basis(Vector3.BACK,turn)*pose.basis.orthonormalized()
		if i!=active:
			# The right hand carries all spare sections down beside the seat.
			node.basis = orientation.scaled_local(zoom)
			node.position = start+(bench-center-Vector3(.21,0,0))*park-node.basis*pivot
			node.show()
			continue
		if pickup:
			start = bench
			orientation = axes
		var target := anchor+Vector3(-.017,-.008,0)*strain
		var tilt := BreadGrip.tilt(id)
		node.basis = orientation.slerp(tilt,stack).scaled_local(zoom)
		node.position = start.lerp(target,stack)-node.basis*pivot
		node.show()
		if pickup or stack>0:
			var bite := Bait.tear_mesh(id,section_part,index).get_aabb()
			var following := Bait.tear_mesh(id,section_part,mini(index+1,2)).get_aabb()
			bite_point = bite.get_center()+bite.size*Vector3(.13,.08,.23)
			var next_point := following.get_center()+following.size*Vector3(.13,.08,.23)
			contact = node.transform*bite_point.lerp(next_point,back)
	var span := width*.49
	var support := center+axes*Vector3(-span,-.017,depth*.23)
	support += Vector3(-.049,-.016,0)*first+Vector3(-.072,.013,0)*second
	if id == "bread_white":
		# Keep the curled fingertips behind the thin slice.
		support.z -= .025
	elif id == "bread_soboro":
		# The round crust extends toward the wrist before the first split.
		support += Vector3(.018,.012,.057)
	if long_loaf and not pickup:
		var left_uv := Vector2(.22,.48 if id=="bread_baguette" else .39)
		support = section.transform*BreadGrip.contact(id,Bait.part_mesh(id,"Held"),zoom,left_uv)
	if pickup:
		support = REST
	var lower := Vector3(-.37,-.71,.04)*smoothstep(.83,.97,t)
	support_wrist=BreadGrip.set_left(off_grip,left,id,section,support,1.0 if pickup else reach,stack,strain,lower,long_loaf and not pickup,pickup)
	var end := center+axes*Vector3(span,0,depth*.24)+Vector3(.085,.038,.018)*first
	if id == "bread_white":
		end.x -= .013
	end += (Vector3(-width*.36,.01,.0) if long_loaf else Vector3(-.286,-.033,0))*regrip+Vector3(.101,.032,.01)*second
	var pinch := contact+Vector3(.072,-.016,.022)
	var retract := pull*(1-back)
	pinch = pinch.lerp(carry,retract)
	var start_hand := base.lerp(end,reach)+(bench-center-Vector3(.21,0,0))*park
	right.position = start_hand.lerp(pinch,handover).lerp(READY_POS,draw)
	right.position.y -= .04*sin(PI*draw)
	right.rotation_degrees = right.rotation_degrees.lerp(Vector3(-18,10-9*retract,-5-10*first*(1-stack)),reach).lerp(READY_ANGLE,draw)
	var close := smoothstep(.02,.26,phase)*(1-smoothstep(.53,.9,phase))
	# Ease out of the supporting grip as the right hand starts picking.
	var spread := 0.0
	if not pickup and id != "bread_white":
		# Keep the rear fingers clear until the spare portion leaves the hand.
		spread = .78*(1.0-handover)
	if long_loaf and not pickup:
		hold_long_loaf(id,1.0-handover,close,draw)
	else:
		grip.gather_bread(lerpf(.58,maxf(close,.74*draw),stack),reach,spread)
	_cup(LOADED_WRIST*draw,draw,0)
	if long_loaf and not pickup and handover < 1:
		var mesh := Bait.part_mesh(id,"Held")
		var height := _grip_height(id)
		var near_pad := BreadGrip.contact(id,mesh,zoom,Vector2(.63,height))
		var far_pad := BreadGrip.contact(id,mesh,zoom,Vector2(.78,height))
		var pad := (section.transform if cuts==0 else other.transform)*near_pad.lerp(far_pad,reach)
		if regrip>0:
			var mid_pad := BreadGrip.contact(id,mesh,zoom,Vector2(.53,height))
			var mid_frame := middle.transform if cuts==2 else section.transform
			pad=pad.lerp(mid_frame*mid_pad,regrip)
			pad.z+=.045*sin(PI*regrip)
		var palm := pad+Vector3(0,0,.021)-right.basis*grip.thumb_pad()
		right.position = palm.lerp(pinch,handover)
	# The unpulled pieces share the original frame and scale. The pulled
	# piece moves with the fingers until the palm closes over it.
	if count>0:
		var frame := section.transform
		section.mesh = Bait.tear_mesh(id,section_part,3)
		section.position += lower
		for j in beats:
			var segment := strips[j]
			var age := step-j
			segment.visible = age<.75
			if not segment.visible:
				continue
			segment.material_override = section.material_override
			segment.mesh = Bait.tear_mesh(id,section_part,j)
			segment.transform = frame
			if age>=.29:
				var tuck := smoothstep(.56,.78,age)
				var tip := right.transform*Vector3(-.072,.014,.026)
				var at := (frame*bite_point).lerp(tip,smoothstep(.29,.42,age))
				at = at.lerp(right.transform*bits.position,tuck)
				segment.basis = Basis(Vector3.BACK,-.21*pull)*Basis(Vector3.RIGHT,1.05*tuck)*frame.basis
				segment.position = at-segment.basis*bite_point
	bits.visible = step>=.75
	for piece: MeshInstance3D in bits.get_children():
		var j := piece.get_index()
		var beat := mini(beats-1,floori(j*float(beats)/Bait.SLICE_COUNT))
		piece.visible = step-beat>=.75 and j<Bait.SLICE_COUNT+int(with_clip)
		if piece.visible:
			Bait.apply_crumb(piece,id,j)

func _grip_height(id: String) -> float:
	return .54 if id=="bread_pizza" else (.47 if id=="bread_baguette" else .4)

func hold_long_loaf(id: String, support := 1.0, close := 0.0, draw := 0.0) -> void:
	var spread := 0.0 if id=="bread_baguette" else (.94 if id=="bread_pizza" else .76)
	grip.gather_bread(lerpf(maxf(close,.74*draw),.58,support),1.0,spread*support,support)
	if id=="bread_baguette":
		grip.pose(4,Vector3(25,29,15).lerp(Vector3(37,38,21),support),-3*support)

func loaf_pose(id: String, slots: int) -> Transform3D:
	var bounds := Bait.part_mesh(id,"Held").get_aabb().size
	var width := bounds.x
	var zoom := Bait.loaf_scale(id,bounds)
	if id in Bait.LONG_LOAVES:
		var long_axes := (Basis(Vector3.BACK,-.18)*Basis(Vector3.RIGHT,-.24)).scaled_local(zoom)
		hold_long_loaf(id)
		var hold := BreadGrip.contact(id,Bait.part_mesh(id,"Held"),zoom,Vector2(.63,_grip_height(id)))
		return Transform3D(long_axes,grip.thumb_pad()-Vector3(0,0,.021)-long_axes*hold)
	var white := id == "bread_white"
	var axes := Basis(Vector3.BACK,.14 if white else -.40)*Basis(Vector3.RIGHT,-.29 if white else -.24).scaled_local(zoom)
	var grip_point := Vector3(width*.35,0,0 if white else bounds.z*.36)
	return Transform3D(axes,Vector3(-.045,.045,-.012 if white else .005)-axes*grip_point)

func _pack(base: Vector3, t: float, reach: float, away: float) -> void:
	var tear := smoothstep(.35,.49,t)
	var dip := smoothstep(.49,.64,t)
	var lift := smoothstep(.66,.82,t)
	var center := Vector3(-.115,-.153,-.88)
	var top := center+Vector3(.138,.13,.039)
	left.position = REST.lerp(center+Vector3(-.093,-.056,0),reach-away)
	# Transfer the weight to the left hand before reaching up to the seal.
	var pouch_pos := (base+held.position).lerp(center,smoothstep(0,.22,t))
	right.position = (pouch_pos-held.position).lerp(top,smoothstep(.17,.32,t))
	right.position += Vector3(.22,.106,0)*tear
	right.position = right.position.lerp(center+Vector3(.036,.137,.008),dip)
	right.position = right.position.lerp(Vector3(.114,-.035,-.867),lift).lerp(base,away)
	right.rotation_degrees.z += 48*dip*(1-lift)
	right.rotation_degrees.x += 17*lift*(1-away)
	grip.hold_food(.46*dip*(1-lift))
	Bait.apply_part(half,"feed_kibble","Open" if t>=.35 else "Held")
	half.show()
	half.rotation_degrees = held.rotation_degrees.lerp(Vector3(15,0,0),reach)
	half.scale = held.scale
	half.position = pouch_pos
	half.position += (REST-center-Vector3(-.093,-.056,0))*away
	if t >= .35 and t < .56:
		Bait.apply_part(other,"feed_kibble","Strip")
		other.show()
		other.transform = half.transform
		other.position += Vector3(.253,.069,0)*tear
		var drop := smoothstep(.48,.56,t)
		other.position += Vector3(.19,-.8,.06)*drop
		other.rotation_degrees.z += 17*tear-90*drop

# Seconds relative to the start of the sweep. The pouch stays in the
# supporting hand until both trips back to the mouth are complete.
const SNACK_END := 2.56
const SNACK_RELEASE := .135

var snacks: Array[MeshInstance3D] = []

func _fill_pouch(removed: int) -> void:
	if snacks.is_empty():
		for x in [.012,.045,-.019,-.049,.021,-.027,0.0]:
			var stick := MeshInstance3D.new()
			Bait.apply(stick,"snack_shrimp",true)
			half.add_child(stick)
			var j := snacks.size()
			stick.position = Vector3(x,.072 if j<4 else .066,.01 if j%2 else -.009)
			stick.rotation.z = (1.25 if j%2 else 1.88) if j<6 else .13
			stick.scale = Vector3(.39,.39,.56)
			snacks.append(stick)
	for j in snacks.size():
		snacks[j].visible = j>=removed

func snack(base: Vector3, rot: Vector3, t: float) -> void:
	stage.visible = right.visible
	held.hide()
	middle.hide()
	for strip in strips:
		strip.hide()
	var take := smoothstep(-1.34,-1.01,t)
	var tear := smoothstep(-.91,-.71,t)
	var draw := smoothstep(-.41,-.12,t)

	var back := smoothstep(.32,.66,t)
	var finish := smoothstep(2.23,SNACK_END,t)
	var second := t >= 1.44
	var phase := (t-1.44)/.92 if second else (t-.54)/.90
	var dip := smoothstep(.1,.32,phase)*(1-smoothstep(.39,.56,phase))
	var pick := smoothstep(.34,.41,phase)
	var eat := smoothstep(.46,.74,phase)*(1-smoothstep(.80,1.0,phase))
	var rummage := sin(phase*43)*dip
	# Settle the open pouch near the lap. Only the picking hand rises.
	var lower := draw*(1-back)
	var center := (base+held.position).lerp(Vector3(-.118,-.202,-.904),take)
	center += Vector3(-.055,-.151,.02)*smoothstep(-.85,-.50,t)
	center += Vector3(-.145,-.149,.01)*lower + Vector3(-.3,-.6,0)*finish
	center.y -= .045*back+.013*eat
	center += Vector3(.006*rummage,-.012*dip,0)
	Bait.apply_part(half,"snack_shrimp","Held" if t<-.91 else "Pouch")
	if t>=-.91:
		_fill_pouch((4 if t>=-.42 else 0)+int(t>=.873)+int(t>=1.78))
	half.show()
	half.rotation_degrees = held.rotation_degrees.lerp(Vector3(10,-5,-4),take)
	half.scale = held.scale
	half.position = center
	# Press the front seam with the thumb and fan the other fingers behind it.
	var pressure := sin(PI*tear)+.45*dip
	left.position = REST.lerp(center+half.basis.orthonormalized()*Vector3(-.207,-.052,.005),take)
	left.rotation_degrees = Vector3(-11,-6,-4-3*pressure)*take
	off_grip.pose(0,Vector3(-3,-4,-3).lerp(Vector3(4,7,4),take)+Vector3.ONE*pressure)
	for digit in range(1,5):
		var bend := lerpf(-7,float([-7,-5,1,6][digit-1])+pressure,take)
		off_grip.pose(digit,Vector3(bend,1.35*bend,.75*bend),(digit-2.5)*2.5)
	other.visible = t>=-.91 and t<-.49
	if other.visible:
		Bait.apply_part(other,"snack_shrimp","Strip")
		other.transform = half.transform
		var fall := smoothstep(-.71,-.49,t)
		other.position += Vector3(.392,.094,0)*tear+Vector3(.23,-.72,0)*fall
		other.rotation_degrees.z += 12*tear-90*fall
	var rim := center+Vector3(.07,.291,.035)
	var hand := base.lerp(center-held.position,take)
	hand = hand.lerp(center+Vector3(.201,.212,.049),smoothstep(-1.04,-.91,t))
	hand += Vector3(.392,.094,0)*tear
	hand = hand.lerp(rim,smoothstep(-.71,-.53,t))
	var scoop := smoothstep(-.56,-.43,t)*(1-smoothstep(-.41,-.25,t))
	hand += Vector3(-.043,-.065,-.022)*scoop

	var angle := rot.lerp(Vector3(0,0,26),scoop)
	if t<.32:
		right.position = hand.lerp(READY_POS,draw)
		right.rotation_degrees = angle.lerp(READY_ANGLE,draw)
		grip.gather_bread(.55-.42*scoop,.65)
		_cup(LOADED_WRIST*draw,draw,0)
		if t>=0:
			sweep_slice(minf(1,t/Bait.SLICE_SWING),0,base,rot,false)
	else:
		var aim := rim+Vector3((-.075 if second else -.04)+.016*rummage,-.063,-.025)*dip
		aim = aim.lerp(Vector3(.036,-.195,-.19),eat)
		right.position = Vector3(.69,-.115,-.915).lerp(aim,back).lerp(base,finish)
		right.position.y += .06*sin(PI*eat)+.016*sin(PI*back)-.36*sin(PI*finish)
		right.rotation_degrees = Vector3(24,-39,10).lerp(Vector3(-8,0,23*dip-12*eat),back).lerp(rot,finish)
		var pinch := pick*(1-smoothstep(.73,.84,phase))
		grip.gather_bread(.16+.76*pinch,.82*(1-finish))
		var wrist := grip.flick_wrist(Vector3(5,-15,-8).lerp(Vector3(-9*dip,12*eat,14*dip-15*eat),back))
		bits.transform = wrist*Transform3D(Basis(Vector3.BACK,-.68),Vector3(-.062,.018,.03))
	# Use the same four sticks as the airborne cluster, then one per pinch.
	var handful := t>=-.42 and t<SNACK_RELEASE
	bits.visible = handful or (phase>=.37 and phase<.745)
	if bits.visible:
		for piece: MeshInstance3D in bits.get_children():
			var j := piece.get_index()
			piece.visible = j < (4 if handful else 1)
			if piece.visible:
				Bait.apply(piece,"snack_shrimp",true)
				piece.position = piece.get_meta("home") if handful else Vector3.ZERO
				piece.rotation = Vector3(j*.7,j*1.3,j*.33) if handful else Vector3.ZERO
				piece.scale = Vector3.ONE*(.88 if handful else 1.08)


func _tin(base: Vector3, t: float, reach: float, away: float) -> void:
	right.position = base.lerp(Vector3(.073,-.208,-.9),reach-away)
	var lift := smoothstep(.35,.68,t)
	var lid := right.transform*held.transform
	var tab := Vector3(-.025,.075,0)
	var anchor := lid*tab + Vector3(-.20,.128,.015)*lift
	left.position = REST.lerp(anchor+Vector3(-.092,-.025,0),reach-away)
	if t >= .35:
		Bait.apply_part(held,"feed_tuna","Open")
		Bait.apply_part(other,"feed_tuna","Lid")
		other.show()
		other.transform = lid
		other.rotation_degrees.z -= 55*lift
		other.position = left.position+Vector3(.092,.025,0)-other.basis*tab
