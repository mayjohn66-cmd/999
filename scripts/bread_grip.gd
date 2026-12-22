extends RefCounted

# Pitch/roll of the portion, thumb contact on its front face (UV from lower
# left), palm Euler angles and independent thumb through little finger curls.
const POSES := {
	"bread_white":     [-22, 10, Vector2(.23,.46), Vector3(-38,18,-5), [6,-6,-3, 9,10]],
	"bread_morning":   [-27,  6, Vector2(.25,.36), Vector3(-46,31, 8), [4, 0, 4,5,12]],
	"bread_soboro":    [-31, -5, Vector2(.29,.54), Vector3(-42,31,10), [4,-4,-1, 5,11]],
	"bread_redbean":   [-24,  3, Vector2(.23,.39), Vector3(-44,33, 9), [5,-3, 1, 2, 9]],
	"bread_salt":      [-15, 28, Vector2(.32,.53), Vector3(-31,15,10), [4,-3,-1,7,12]],
	"bread_baguette":  [-12, 32, Vector2(.32,.47), Vector3(-31,19,13), [6, 3, 6,18,21]],
	"bread_croissant": [-19, 16, Vector2(.29,.43), Vector3(-40,20, 1), [7, 4, 0, 8,10]],
	"bread_twist":     [-14, 35, Vector2(.32,.34), Vector3(-30,16,15), [8, 5, 7,15,19]],
	"bread_garlic":    [-12, -4, Vector2(.27,.28), Vector3(-53,17, 9), [4,-7,-5,-1, 3]],
	"bread_pizza":     [-10, -6, Vector2(.25,.26), Vector3(-54,16,11), [3,-8,-6,-2, 2]],
	"bread_castella":  [-17,  2, Vector2(.17,.35), Vector3(-36,29, 2), [4,-4,-2, 2,12]],
	"bread_loaf":      [-20,  5, Vector2(.19,.31), Vector3(-38,31, 4), [5,-5,-2, 2,13]]
}
static var _contacts := {}

static func tilt(id: String) -> Basis:
	var style: Array = POSES[id]
	return Basis(Vector3.BACK,deg_to_rad(style[1]))*Basis(Vector3.RIGHT,deg_to_rad(style[0]))

# Sample once per portion, sliding inward if the requested point is in a gap
# between the folds of a twist or beside the narrow end of a croissant.
static func contact(id: String, mesh: Mesh, dimensions: Vector3) -> Vector3:
	if _contacts.has(mesh):
		return _contacts[mesh]
	# Work in the final grip orientation. A ray along the mesh's local Z
	# can land behind the visible crust on rolled or deeply folded pieces.
	# Keep small imported triangles above the intersection tolerance.
	var orient := tilt(id).scaled_local(dimensions) * 100.0
	var faces := Transform3D(orient,Vector3.ZERO) * mesh.get_faces()
	var b := AABB(faces[0],Vector3.ZERO)
	for v in faces:
		b = b.expand(v)
	var uv: Vector2 = POSES[id][2]
	for j in 6:
		var xy := uv.lerp(Vector2(.5,.5),j*.16)
		var start := b.position+b.size*Vector3(xy.x,xy.y,1.1)
		var end := start-Vector3.BACK*b.size.z*1.2
		var best := end
		for i in range(0,faces.size(),3):
			var hit = Geometry3D.segment_intersects_triangle(start,end,faces[i],faces[i+1],faces[i+2])
			if hit!=null and hit.z>best.z:
				best=hit
		if best!=end:
			# The thumb has width. Bridge narrow grooves or open seams where
			# the ray hits the back wall instead of the surrounding crust.
			var radius := minf(b.size.x,b.size.y)*.16
			for v in faces:
				var distance := Vector2(v.x-best.x,v.y-best.y).length()
				if distance < radius:
					best.z=maxf(best.z,v.z-distance*.45)
			_contacts[mesh]=orient.inverse()*best
			return _contacts[mesh]
	# If the mesh is open, choose a crust vertex near the desired pad.
	var aim := b.position + b.size * Vector3(uv.x,uv.y,1)
	var nearest := faces[0]
	for v in faces:
		if v.distance_squared_to(aim)<nearest.distance_squared_to(aim):
			nearest=v
	_contacts[mesh]=orient.inverse()*nearest
	return _contacts[mesh]

static func fingers(rig, id: String, part: float, squeeze: float, eating := 0.0, weight := 1.0):
	var curls: Array = POSES[id][4]
	for i in 5:
		var curl := lerpf(float(curls[i])*.45,float(curls[i]),part)
		curl += squeeze*[2.,2.5,1.6,1.,.6][i]+eating*[2.,6.,4.,-1.,-2.][i]
		var angles := Vector3(curl,1.35*curl,.72*curl)
		if i==0:
			angles=Vector3(curl,4+curl*.7,3+curl*.45)
		rig.pose(i,angles*weight,(i-2)*1.6*(1.0-.5*part)*weight)

static func set_left(rig, left: Node3D, id: String, section: MeshInstance3D,
		support: Vector3, reach: float, stack: float, strain: float, lower: Vector3) -> Transform3D:
	var style: Array = POSES[id]
	var angles: Vector3 = style[3]
	fingers(rig,id,stack,strain,0.,reach)
	var hand := Basis.from_euler((Vector3(-38,18,-5).lerp(angles,.4+.6*stack)+Vector3(0,0,4*strain))*PI/180.)
	var wrist: Transform3D = rig.flick_wrist(Vector3(angles.x+38,angles.y-18,angles.z+5)*.52*stack)
	# Recover the thumb pad before wrist rotation, after finger flexion.
	var skeleton: Skeleton3D = rig.skeleton
	var distal := skeleton.get_bone_global_pose(skeleton.find_bone("Thumb_3")).origin
	var tip := skeleton.get_bone_global_pose(skeleton.find_bone("Thumb_Tip")).origin
	var thumb: Vector3 = wrist.affine_inverse()*(rig.model.transform*distal.lerp(tip,.6))
	var target := support
	if stack>0:
		var pad := section.transform*contact(id,section.mesh,section.basis.get_scale())
		var pad_depth := .032 if id in ["bread_garlic","bread_pizza"] else .021
		target=pad+Vector3(0,0,pad_depth)-hand*thumb
	var pose := Transform3D(hand,Vector3(-.78,-.86,-.85).lerp(support.lerp(target,stack),reach)+lower)
	left.transform=pose*wrist.affine_inverse()
	return wrist
