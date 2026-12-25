extends Node

func _ready() -> void:
	Sfx.muted = true
	Sfx._bgm_player.stop()
	var roster: Array[Node3D] = []
	for data in IncData.CREATURES:
		roster.append(ToonFactory.build_variant_creature_visual(data.id))
	roster.append(ToonFactory.build_bird_visual("king_chicken_pigeon",true,true))
	for animal in roster:
		add_child(animal)
		var hats := animal.find_children("SantaHat","Node3D",true,false)
		var beards := animal.find_children("SantaBeard","Node3D",true,false)
		assert(hats.size()==1 and beards.size()==1)
		var socket := hats[0].get_parent()
		assert(socket==beards[0].get_parent())
		if animal.has_meta("rig_player") or animal.has_meta("mammal"):
			assert(socket is BoneAttachment3D and socket.bone_name=="Head" and socket.bone_idx>=0)
		if animal.has_meta("rig_player"):
			ToonFactory.sample_rigged_bird(animal,&"Peck",.13)
		elif animal.has_meta("mammal"):
			ToonFactory.mammal_motion(animal,&"Eat")
	await get_tree().process_frame
	await get_tree().process_frame
	for animal in roster:
		var socket := animal.find_child("SantaHat",true,false).get_parent()
		if socket is BoneAttachment3D:
			assert(socket.transform.is_equal_approx(socket.get_parent().get_bone_global_pose(socket.bone_idx)))
	print("JUICE_SANTA_OK ",roster.size())
	get_tree().quit()
