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
	right.add_child(bits)
	for j in Bait.SLICE_COUNT+1:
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
const PINCHES := [Vector3(.106,.109,.014),Vector3(.112,.056,.012),Vector3(.108,-.028,.011)]
const PINCH_PARTS := ["Pinch1","Pinch2","Pinch3"]

const PALM := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(-.014,-.060,.079))

# The third pinch feeds straight into the cross-body wind-up.
# Clear the stack from the thumb side toward the heel of the palm.
const DROP_ORDER := [4,7,1,6,0,2,3,5,8,9]
const READY_POS := Vector3(-.47,-.15,-.90)
const READY_ANGLE := Vector3(-19,0,-6)
const LOADED_WRIST := Vector3(-6,14,9)
const CUPPED_OFFSET := Vector3(.014,.007,-.017)

func _cup(wrist: Vector3, load_amount: float, roll: float) -> void:
	var cupped := PALM
	cupped.origin += CUPPED_OFFSET*load_amount + Vector3(-.098,.037,-.046)*roll
	bits.transform = grip.flick_wrist(wrist)*cupped

func sweep_slice(u: float, recovery: float, base: Vector3, rot: Vector3, last: bool) -> void:
	# Follow a shallow arc, with the wrist and fingers trailing the forearm.
	var across := smoothstep(0,1,u)
	var arc := sin(PI*across)
	var whip := smoothstep(.31,.64,u)
	var settle := smoothstep(.72,1,u)
	var relax := smoothstep(0,.58,recovery)
	var pos := READY_POS.lerp(Vector3(.69,-.115,-.915),across)
	pos += Vector3(0,.028,-.178)*arc
	var angles := READY_ANGLE.lerp(Vector3(24,-39,10),across)
	var wrist := LOADED_WRIST.lerp(Vector3(12,-32,-19),whip)*(1-.52*settle)
	if with_clip:
		angles.z += 12*sin(PI*settle)
	right.position = pos.lerp(base,smoothstep(0,1,recovery))
	right.position.y -= .63*relax if last else .54*sin(PI*recovery)
	right.rotation_degrees = angles.lerp(rot,relax)
	_cup(wrist*(1-relax),1,smoothstep(.12,.75,u))
	grip.scatter_bread(smoothstep(.10,.77,u),relax)


# Sample every release, including those between two rendered frames.
func drop_slice_piece(index: int, at: float) -> Vector3:
	sweep_slice(at/Bait.SLICE_SWING,0,Vector3.ZERO,Vector3.ZERO,false)
	var crumb := bits.get_child(DROP_ORDER[index]) as Node3D
	crumb.hide()
	return crumb.global_position

func _slice(base: Vector3, t: float) -> void:
	held.hide()
	var reach := smoothstep(0,.16,t)
	var lower := smoothstep(.76,.894,t)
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
	half.basis = (right.basis*held.basis).slerp(frame,reach)
	Bait.apply_part(half,"bread_white",SLICE_PARTS[count])
	half.show()
	left.position = REST.lerp(half.position+half.basis*Vector3(-.155,-.038,-.03),reach)
	left.rotation_degrees = Vector3(-38,18,-5+4*strain)
	off_grip.hold_bread(reach)
	var contact: Vector3 = PINCHES[index].lerp(PINCHES[mini(index+1,2)],relax)
	var finger := cut+frame*contact+recoil*.45
	var retract := tug*(1-relax) if index<2 else tug
	var palm := Vector3(.253,-.094,-.626)
	var draw := smoothstep(.808,.995,t)
	var pinching := smoothstep(.03,.28,beat)*(1-smoothstep(.52,.84,beat))
	right.position = base.lerp(finger+Vector3(.069,-.025,.026),reach)
	right.position = right.position.lerp(palm,retract).lerp(READY_POS,draw)
	right.position.y -= .067*sin(PI*draw)
	right.rotation_degrees = right.rotation_degrees.lerp(Vector3(-18,10,-5).lerp(Vector3(-19,1,-6),retract),reach)
	right.rotation_degrees = right.rotation_degrees.lerp(READY_ANGLE,draw)
	_cup(LOADED_WRIST*draw,draw,0)
	grip.gather_bread(maxf(pinching,smoothstep(.72,.84,t)*.74),reach)
	if beat>=.34 and beat<.88:
		# Both sides start in the slice's local frame. Carry the detached
		# crust by its pinch point, then compress it into the curled fingers.
		var detach := smoothstep(.34,.53,beat)
		var tuck := smoothstep(.54,.86,beat)
		var pivot: Vector3 = PINCHES[index]
		var tip := right.transform*Vector3(-.072,.012,.043)
		var center := (half.transform*pivot).lerp(tip,detach)
		center = center.lerp(right.transform*bits.position,tuck)
		var twist := Basis(Vector3.BACK,-.24*detach)*Basis(Vector3.RIGHT,.86*tuck)
		other.basis = half.basis*twist*(1-.83*tuck)
		other.position = center-other.basis*pivot
		Bait.apply_part(other,"bread_white",PINCH_PARTS[index])
		other.show()
	bits.visible = count>0
	for piece: MeshInstance3D in bits.get_children():
		var j := piece.get_index()
		var collected := smoothstep(.62,.88,step-minf(2,floorf(j/3.0)))
		piece.visible = collected>0 and j<Bait.SLICE_COUNT+int(with_clip)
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
