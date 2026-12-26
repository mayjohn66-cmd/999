extends SceneTree

const Cast = preload("res://scripts/companion_cast.gd")

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var failures := 0
	for id: String in Cast.STAND_INS:
		var actor = Cast.add(root,id)
		var rigs := actor.find_children("*","Skeleton3D",true,false)
		var ok := not rigs.is_empty()
		if Cast.file(id)!="":
			var pose = actor._pose_rig
			ok = ok and pose!=null
			if ok:
				var rig: Skeleton3D = pose.skeleton
				ok = not pose.lag.is_empty() or id=="capybara"
				var moved := {}
				pose.wag = 0.
				for frame in 24:
					actor.position.z -= actor.tall*.025
					actor.yaw += .02
					actor.advance(1./60.)
					for i in pose.lag.size():
						var bone := rig.find_bone("Tail%d" % i)
						var turn := rig.get_bone_pose_rotation(bone)
						if turn.is_finite() and absf(turn.w)<.99999:
							moved[i] = true
				ok = ok and moved.size()==pose.lag.size()
				for i in rig.get_bone_count():
					ok = ok and rig.get_bone_global_pose(i).is_finite()
				var seen := {}
				for cycle in 3:
					actor.perform()
					var action = pose.action
					seen[action.name] = true
					var active := false
					for frame in 110:
						actor.advance(1./30.)
						if action.head.length()+action.chest.length()+action.wing>.08:
							active = true
					ok = ok and active and action.name=="" and action.head==Vector3.ZERO
				ok = ok and seen.size()==3
				pose.action.idle_left = 0
				actor._wait = 0.
				actor.rest(.1)
				actor.advance(.25)
				ok = ok and pose.action.name==pose.action.GAGS[id]
				actor.stand(true)
				actor.munch()
				for frame in 16:
					actor.advance(1./60.)
				ok = ok and actor.hand().is_finite() and pose.action.name==""
		elif actor is Cast.Fur:
			actor.yaw += .75
			actor.advance(1./60.)
			ok = ok and actor._tail.joints.size()==4 and actor._tail.lag[0]>0.
		if Cast.file(id)=="":
			ok = ok and actor._look_layer!=null
			actor._gesture.idle_left = 0
			actor._look_wait = 0.
			if actor is Cast.Fur:
				actor._nap = 3.
			for frame in 25:
				actor.rest(1./60.)
				actor.advance(1./60.)
			ok = ok and actor._gesture.name==actor._gesture.GAGS[id]
		var clip = actor._gesture
		clip.advance(4.,false,false)
		clip.idle_left = 0
		clip.idle(id)
		var peak := 0.
		for frame in 90:
			clip.advance(1./30.,false,false)
			peak = maxf(peak,clip.head.length())
		ok = ok and peak>.15 and clip.name=="" and clip.neck==Vector3.ZERO
		ok = ok and clip.left_lift==0. and clip.right_lift==0. and clip.focus==0.
		ok = ok and clip.idle_left>=3 and clip.idle_left<=5
		if not ok:
			push_error("Missing or invalid rig for "+id)
			failures += 1
		actor.free()
	print("COMPANION_RIGS ",Cast.STAND_INS.size()," checked, ",failures," failed")
	quit(1 if failures else 0)
