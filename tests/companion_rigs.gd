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
				ok = not pose.lag.is_empty() or id in ["capybara","hedgehog"]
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
				# A greeting replaces a previous gesture without carrying its offsets.
				pose.action._begin("polish")
				pose.action.advance(.45,false,true)
				actor.greet_player()
				var greeting := "greet_wings" if pose.bird else "greet_paws" if pose.upright else "greet_bow"
				ok = ok and pose.action.name==greeting and pose.action.reach==Vector3.ZERO
				for frame in 110:
					actor.advance(1./60.)
					if frame==17:
						ok = ok and pose.action.head.length()>.02
				ok = ok and pose.action.name=="" and pose.action.head==Vector3.ZERO
				var seen := {}
				var count: int = pose.action.SETS[id].size()
				for cycle in count:
					actor.perform()
					var action = pose.action
					seen[action.name] = true
					var active := false
					var rub: bool = id=="otter" and action.name=="polish"
					var high := -INF
					var low := INF
					for frame in 110:
						actor.advance(1./30.)
						if rub and frame in range(19,42):
							var left := rig.get_bone_global_pose(pose.bones.FrontLPaw).origin
							var right := rig.get_bone_global_pose(pose.bones.FrontRPaw).origin
							var gap: Vector3 = pose.axes*(right-left)
							ok = ok and gap.x>.075 and gap.x<.10 and absf(gap.z)<.01
							high = maxf(high,gap.y)
							low = minf(low,gap.y)
						if action.head.length()+action.chest.length()+action.wing>.08:
							active = true
					if rub:
						ok = ok and high>.035 and low<-.035
					ok = ok and active and action.name=="" and action.head==Vector3.ZERO
				ok = ok and seen.size()==count and not seen.has("")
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
		if id=="cat":
			var pose = actor._pose_rig
			actor.stand(false)
			for frame in 30:
				actor.advance(1./60.)
			pose.action.cat_index = 0
			for clip_name in ["oiia","maxwell","pop_cat","drum"]:
				pose.action.idle_left = 0
				pose.action.idle(id)
				ok = ok and pose.action.name==clip_name
				var largest := 0.
				for frame in 170:
					actor.advance(1./60.)
					match clip_name:
						"oiia": largest = maxf(largest,absf(pose.action.root_turn.y))
						"maxwell": largest = maxf(largest,pose.action.root_lift.y)
						"pop_cat": largest = maxf(largest,pose.action.jaw if pose.mouth.visible else 0.)
						"drum": largest = maxf(largest,pose.action.left_lift)
				ok = ok and largest>.09 and not pose.mouth.visible
				ok = ok and pose.action.root_turn==Vector3.ZERO and pose.action.root_lift==Vector3.ZERO
		if id in ["sparrow","crow","seagull","bushtit","magpie","horned_owl","earless_owl","parrot","white_duck","mallard_duck"]:
			actor.stand(false)
			actor.fly(actor.position+Vector3.FORWARD*4.,2.4,.8)
			var sampled := {}
			var coast := false
			for frame in 170:
				actor.advance(1./60.)
				if actor._pose_rig:
					var wings = actor._pose_rig.wings
					coast = coast or wings.drive<.2
					ok = ok and is_finite(wings.wing)
					if frame==60:
						ok = ok and actor._pose_rig.feathers.socket.visible
				else:
					sampled[actor._now] = true
			if actor._pose_rig:
				ok = ok and not actor._pose_rig.feathers.socket.visible
				ok = ok and coast==(actor._pose_rig.wings.strokes>0)
			else:
				ok = ok and sampled.has_all(["Takeoff","Flight","Landing","Idle"])
		if not ok:
			push_error("Missing or invalid rig for "+id)
			failures += 1
		actor.free()
	print("COMPANION_RIGS ",Cast.STAND_INS.size()," checked, ",failures," failed")
	quit(1 if failures else 0)
