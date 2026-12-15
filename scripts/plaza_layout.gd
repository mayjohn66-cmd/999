extends RefCounted

# Shared coordinates in metres. The GLB builder exports the masonry, the game
# attaches interchangeable props and the flock reads the same contact points.
const FLOOR := .16
const PARK := "res://assets/models/park/"
const ITEMS := {
	"bench": 1.16, "tree_round": 3.72, "lamppost": 3.6, "bush_cluster": .85,
	"emblem_crest": 1.72, "car_compact": 1.41, "trash_bin": 1.03, "statue_pigeon": 2.55
}
const SKYLINE := [Vector3(-39,13,-53),Vector3(-33,15,-52),Vector3(-27,16,-55),
	Vector3(27,15,-55),Vector3(33,14,-52),Vector3(39,17,-53)]

# GLB node, world position, yaw, title and local sign center. Internal keys
# are permanent save IDs even after the districts were renamed.
const STREETS := {
	"yeonnam_bakery": ["Bakery",Vector3(-21,0,-8.5),26,"모이동 소금빵집",Vector3(0,5.67,3.49)],
	"hongdae_stage": ["Stage",Vector3(21,0,-8.5),-26,"구포 버스킹 광장",Vector3(0,5.48,2.87)],
	"hanriver_ramen": ["Ramen",Vector3(-29.8,0,-19.5),20,"은빛강 라면집",Vector3(0,5.47,3.59)],
	"hongdae_exit": ["Station",Vector3(29.8,0,-19.5),-18,"구포역 9번출구",Vector3(0,3.65,2.81)]
}

static func street_transform(key: String) -> Transform3D:
	var spec: Array = STREETS[key]
	return Transform3D(Basis(Vector3.UP,deg_to_rad(spec[2])),spec[1])

static func _ledge(a: PackedVector3Array, key: String, center: Vector3, n: int) -> void:
	var tr := street_transform(key)
	_row(a,tr*center,n,tr.basis.x*.40)

static func placements() -> Dictionary:
	var points := {}
	for id in ITEMS:
		points[id] = []
	for side in [-1,1]:
		for j in 5:
			# A bench faces local +Z. The first row is on the player side.
			var point := Vector3(side*(5.74+.65*j),FLOOR,-2.25-j*3.83)
			points.bench.append([point,-side*90])
			if j==0 or j==3:
				points.trash_bin.append([point+Vector3(.2*side,0,-1.55),-side*90])
		for j in 8:
			var point := Vector3(side*(7.65+j*.71),.50,-2-j*2.16)
			if side==1 and j<2:
				point += Vector3(6,0,4.1)
			points.tree_round.append([point,side*27*j])
		for j in 4:
			var point := Vector3(side*(6.05+j*1.33),FLOOR,-.52-j*5.30)
			points.lamppost.append([point,0])
		for j in 5:
			points.bush_cluster.append([Vector3(side*(7.65+j*1.09),.70,-18.72),side*j*8])
			var edge := Vector3(side*(7.81+j*1.30),.50,-3.09-j*3.87)
			if side==1 and j==0:
				edge += Vector3(6,0,4.1)
			points.bush_cluster.append([edge,side*j*10])
		for j in 3:
			points.bush_cluster.append([Vector3(side*(11.26+2.85*j),7.46,-23.53),0])
	points.bench.append([Vector3(0,FLOOR,11.85),180])
	points.emblem_crest.append([Vector3(0,2.57,-21.35),0])
	for i in 3:
		points.car_compact.append([Vector3(-12.50-i*1.45,FLOOR,-2.35-i*4.4),76])
	return points

static func _row(a: PackedVector3Array, center: Vector3, n: int, step := Vector3(.40,0,0)) -> void:
	for i in n:
		a.append(center + step*(i-(n-1)*.5))

static func perches() -> PackedVector3Array:
	var seats := PackedVector3Array()
	var p := placements()
	# The first 100 start on the shops and stage, then spread into the park.
	_ledge(seats,"yeonnam_bakery",Vector3(0,2.875,4.32),15)
	_ledge(seats,"hongdae_stage",Vector3(0,5.785,2.49),15)
	_ledge(seats,"yeonnam_bakery",Vector3(0,6.025,2.97),12)
	for i in 10:
		_row(seats,p.bench[i][0]+Vector3(signf(p.bench[i][0].x)*.40,1.16,0),2,Vector3(0,0,.43))
	for item in p.lamppost:
		_row(seats,item[0]+Vector3(0,3.60,0),2)
	for item in p.tree_round:
		seats.append(item[0]+Vector3(0,3.70,0))
	_row(seats,Vector3(0,2.46,-20.43),6)
	# 160 additional seats at the station, restaurant and office terraces.
	_ledge(seats,"hanriver_ramen",Vector3(0,5.825,2.96),12)
	_ledge(seats,"hongdae_exit",Vector3(0,4.037,2.36),12)
	_row(seats,Vector3(0,5.08,-21.78),50)
	for side in [-1,1]:
		_row(seats,Vector3(side*14.1,8.01,-22.75),25)
		_row(seats,Vector3(side*19.04,8.01,-25.25),11,Vector3(0,0,.40))
		_row(seats,Vector3(side*6.25,5.08,-24.10),7)
	# 200 high seats on the tower, solar panels, roof and garden parapets.
	for z in [-28.72,-35.28]:
		_row(seats,Vector3(0,16.47,z),55)
	for side in [-1,1]:
		_row(seats,Vector3(side*11.12,16.47,-32),15,Vector3(0,0,.40))
		_row(seats,Vector3(side*14.1,8.01,-28.71),15)
	for x in [-5,2]:
		_row(seats,Vector3(x,17.22,-31),15)
	# Additional window sills and six skyline rooftops complete the last tier.
	for h in [8.53,12.73]:
		for side in [-1,1]:
			_row(seats,Vector3(side*6.25,h,-28.35),20)
	for point in SKYLINE:
		_row(seats,point+Vector3(0,.02,1.97),10)
	assert(seats.size()==600)
	return seats
