extends RefCounted

const Bait = preload("res://scripts/bait_visual.gd")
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
var sounded := false
var torn_count := 0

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
	right.add_child(bits)
	for j in 10:
		var piece := MeshInstance3D.new()
		var r := .018*sqrt(j)
		piece.position = Vector3(r*cos(j*2.4),.026-r*.4,r*sin(j*2.4))
		piece.rotation = Vector3(j*.7,j*1.3,j*.33)
		bits.add_child(piece)
	clear()

func clear(reset_wrist := true) -> void:
	if reset_wrist:
		grip.flick_wrist(Vector3.ZERO)
	stage.hide()
	bits.hide()
	bits.transform = Transform3D(Basis.IDENTITY,Vector3(-.015,.055,.02))
	sounded = false
	torn_count = 0
	for piece in bits.get_children():
		piece.show()

func animate(food: Dictionary, base: Vector3, rot: Vector3, t: float) -> void:
	var id: String = food.id
	stage.visible = right.visible and t < 1
	var k := int(food.size)-1
	var reach := smoothstep(0,.29,t)
	var away := smoothstep(.74,1,t)
	right.rotation_degrees = rot*(1-reach+away)
	left.rotation_degrees = Vector3.ZERO
	grip.hold_food(0,k)
	off_grip.hold_food(.5*(1-reach+away),k)
	half.hide()
	other.hide()
	if id == "bread_white":
		_slice(base,t)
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
			var size := .32 if id=="feed_kibble" else .49
			piece.scale = Vector3.ONE*size*gather*(.8+.18*(piece.get_index()%3))
	if id == "feed_kibble":
		_pack(base,t,reach,away)
	else:
		_bread(id,base,t,reach,away,gather)

# Three pinches. Keep the remaining slice in the left hand while the right
# thumb and index transfer each piece to the curled lower fingers.
const SLICE_PARTS := ["Held","Torn","TornTwice","Remainder"]
const PINCHES := [Vector3(.125,.111,.014),Vector3(.122,.060,.012),Vector3(.108,-.028,.011)]

const PALM := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(-.014,-.060,.079))

func snap_slice(pull: float, u: float, recovery: float) -> void:
	# Lead with the arm, uncock over ~55 ms, then let the hand settle.
	var whip := smoothstep(.39,.72,u)
	var lag := pull*(1-whip)
	var follow := whip*(1-.57*smoothstep(.73,1,u))
	var wrist := Vector3(-7,14,12)*lag+Vector3(15,-30,-18)*follow
	var delta := grip.flick_wrist(wrist*(1-smoothstep(0,.49,recovery)))
	if bits.visible:
		# Roll the handful toward the fingers as the palm tips forward.
		var cupped := PALM
		cupped.origin += Vector3(-.047,.027,-.011)*pull
		bits.transform = delta*cupped

func _slice(base: Vector3, t: float) -> void:
	held.hide()
	bits.transform = PALM
	var reach := smoothstep(0,.16,t)
	var lower := smoothstep(.78,.965,t)
	var step := clampf((t-.16)/.21,0,3)
	var index := mini(2,int(step))
	var beat := step-index
	var count := index+int(beat>=.34)
	if count > torn_count:
		Sfx.play_bread_pop()
		torn_count = count
	var tug := smoothstep(.28,.70,beat)
	var relax := smoothstep(.68,1,beat)
	var strain := sin(PI*smoothstep(.19,.55,beat))
	var cut := Vector3(-.112,-.095,-.669)
	var recoil := Vector3(-.023,-.009,0)*strain
	var rest := base+right.basis*held.position
	var frame := Basis(Vector3.BACK,.08+.07*strain)*Basis(Vector3.RIGHT,-.27)
	half.position = rest.lerp(cut,reach)+recoil+Vector3(-.42,-.81,.06)*lower
	half.basis = held.basis.slerp(frame,reach)
	Bait.apply_part(half,"bread_white",SLICE_PARTS[count])
	half.show()
	left.position = REST.lerp(half.position+half.basis*Vector3(-.155,-.038,-.03),reach)
	left.rotation_degrees = Vector3(-38,18,-5+4*strain)
	off_grip.hold_bread(reach)
	var contact: Vector3 = PINCHES[index].lerp(PINCHES[mini(index+1,2)],relax)
	var finger := cut+frame*contact+recoil*.45
	var retract := tug*(1-relax) if index<2 else tug
	var palm := Vector3(.253,-.094,-.626)
	var return_t := smoothstep(.85,1,t)
	var pinching := smoothstep(.03,.28,beat)*(1-smoothstep(.52,.84,beat))
	right.position = base.lerp(finger+Vector3(.069,-.025,.026),reach)
	right.position = right.position.lerp(palm,retract).lerp(base,return_t)
	right.rotation_degrees = right.rotation_degrees.lerp(Vector3(-18,10,-5).lerp(Vector3(-19,1,-6),retract),reach*(1-return_t))
	grip.gather_bread(maxf(pinching,smoothstep(.72,.84,t)*.74),reach*(1-return_t))
	if beat>=.34 and beat<.84:
		var tuck := smoothstep(.49,.84,beat)
		Bait.apply(other,"bread_white",true)
		other.show()
		other.position = (right.transform*Vector3(-.072,.008,.057)).lerp(right.transform*bits.position,tuck)
		other.rotation = Vector3(tuck,beat*3,index)
		other.scale = Vector3.ONE*(.89-.42*tuck)
	bits.visible = count>0
	for piece: MeshInstance3D in bits.get_children():
		var j := piece.get_index()
		var collected := smoothstep(.62,.88,step-floorf(j/3.0))
		piece.visible = collected>0 and j<9
		if piece.visible:
			Bait.apply(piece,"bread_white",true)
			piece.scale = Vector3.ONE*(.44+.06*(j%3))*collected


# Both halves pivot about the same cut until the hands separate.
func _seam(id: String) -> Vector3:
	return Vector3(0,.052,0) if id=="bread_baguette" else Vector3(.003,0,0)

func loaf_pose(id: String) -> Transform3D:
	var long := id == "bread_baguette"
	var turn := Basis(Vector3.BACK,deg_to_rad(9 if long else -81))
	var size := 1.16 if long else 1.19
	var axes := turn.scaled(Vector3.ONE*size)
	var seam := _seam(id)
	var center := Vector3(-.064,.096 if long else .057,.012)
	if id == "bread_white":
		return Transform3D(Basis(Vector3.BACK,.14)*Basis(Vector3.RIGHT,-.29),Vector3(-.166,.047,-.012))
	return Transform3D(axes,center-axes*seam)

func _bread(id: String, base: Vector3, t: float, reach: float, away: float, gather: float) -> void:
	var long := id=="bread_baguette"
	var seam := _seam(id)
	var gap := smoothstep(.36,.52,t)*(1-smoothstep(.55,.73,t))
	var clamp_t := smoothstep(.20,.32,t)*(1-smoothstep(.63,.78,t))
	var center := Vector3(0,-.065,-.69)
	var width := .141 if long else .114
	var idle := Transform3D(right.basis,base)*held.transform
	var flat := Basis(Vector3.BACK,-PI/2 if long else 0.0)
	var axes := idle.basis.orthonormalized().slerp(flat,reach)*Basis.from_scale(held.scale)
	var cut := (idle*seam).lerp(center,reach)
	var close := reach-away
	# Update the receiving palm first so both halves converge on the same point.
	for side in [1,-1]:
		var hand: Node3D = left if side<0 else right
		var item := half if side<0 else other
		var twist := Basis(Vector3.UP,side*.47*gap)*Basis(Vector3.BACK,-side*.18*gap)
		var split := Vector3(side*.104,.016*side,.01)*gap
		var offset := Vector3(side*width,.002,.008 if side<0 else .019)
		hand.position = (REST if side<0 else base).lerp(center+twist*offset+split,close)
		var wrist := Vector3(-38,18,-5) if side<0 else Vector3(-22,12,-5)
		hand.rotation_degrees = hand.rotation_degrees.lerp(wrist,close)
		hand.basis = twist*hand.basis
		Bait.apply_part(item,id,"Left" if side<0 else "Right")
		item.visible = gather < 1
		item.basis = (twist*axes).scaled(Vector3.ONE*(1-.95*gather))
		item.position = (cut+split).lerp(right.transform*bits.position,gather)-item.basis*seam
	grip.hold_bread((.68+.32*clamp_t)*(1-gather))
	off_grip.hold_bread(clamp_t)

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
