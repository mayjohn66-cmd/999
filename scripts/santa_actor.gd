extends "res://scripts/clay_actor.gd"
## 숨은 도감 동물: 산타 비둘기. 늘 쓰는 비둘기 모델에 모자와 흰 수염을 씌우고 두 배로 키웠다.

const SANTA := {"size":1.9,"eye":0.,"step":.5,"lid":0.,"act":1.6,"lid_color":"#ffffff","call":""}
const PIGEON_SCALE := preload("res://scripts/plaza_layout.gd").PIGEON_SCALE

func setup(kind: String, at := Vector3.ZERO, facing := 0.0) -> void:
	id = kind
	name = "Santa"
	look = SANTA
	body = ToonFactory.build_bird_visual("pigeon")
	body.scale = Vector3.ONE*PIGEON_SCALE*float(look.size)
	add_child(body)
	var hat: Node3D = body.find_child("SantaHat",true,false)
	hat.remove_from_group(&"santa_hat")
	hat.show()
	var chin: Node3D = hat.get_parent()
	var white := ToonFactory.make_toon_mat(Color("#fffdf7"),.012)
	for row: Array in [[0.,-.085,-.205,.075],[-.075,-.055,-.185,.062],[.075,-.055,-.185,.062],[-.04,-.150,-.185,.060],[.04,-.150,-.185,.060],[0.,-.205,-.165,.046]]:
		var puff := SphereMesh.new()
		puff.radius = row[3]
		puff.height = row[3]*2.
		puff.radial_segments = 14
		puff.rings = 7
		ToonFactory._add_mesh(chin,puff,white,Vector3(row[0],row[1],row[2]))
	Shadow.add(self,Vector2(.62,1.05)*float(look.size),Vector3(0,.012,0),.44)
	position = at
	yaw = facing
	rotation.y = yaw
	_last_at = at

func height() -> float:
	return .92*float(look.size)*PIGEON_SCALE*1.3

func _shape(flying: bool) -> void:
	body.position.y = .10*absf(sin(_clock*9.))*(sin(PI*act_t) if act_t>=0. else 0.) if _hop<=0. else body.position.y
	if flying or act_t>=0.:
		var clip: StringName = &"Flight" if flying else &"Flap"
		var player: AnimationPlayer = body.get_meta("rig_player")
		ToonFactory.sample_rigged_bird(body,clip,fposmod(_clock*(1. if flying else 1.4),player.get_animation(clip).length))
	else:
		ToonFactory.pose_bird(body,_phase*float(look.step)/PI,_walk)
		if _walk<.01:
			var player: AnimationPlayer = body.get_meta("rig_player")
			ToonFactory.sample_rigged_bird(body,&"Idle",fposmod(_clock,player.get_animation(&"Idle").length))
