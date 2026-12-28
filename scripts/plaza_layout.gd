extends RefCounted

# Shared coordinates in metres. The GLB builder exports the masonry, the game
# attaches interchangeable props and the flock reads the same contact points.
const FLOOR := .16
const PARK := "res://assets/models/park/"
const ITEMS := {
	"bench": 1.16, "tree_round": 3.72, "lamppost": 3.6, "bush_cluster": .85,
	"emblem_crest": 1.72, "car_compact": 1.41, "trash_bin": .948, "vending": 1.853,
	"fountain": 2.2, "mailbox": 1.349, "bus_stop": 2.612, "bus_sign": 2.42, "nopigeon_sign": 1.452
}
const RULE_AT := Vector3(-4.72,FLOOR,.62)      # "비둘기 먹이 금지" 표지판. 비둘기 맛집 입간판의 바로 옆이다
const RULE_TOP := RULE_AT+Vector3.UP*1.452     # 그 꼭대기에 비둘기가 뻔뻔하게 앉아 있다

static func placements(include_street := true) -> Dictionary:
	var points := {}
	for id in ITEMS:
		points[id] = []
	for side in [-1,1]:
		for j in 8:
			var point := Vector3(side*(8.005+floorf(j*.5)*1.42),.498,-2.0-j*2.16)
			if side==1 and j<2:
				point = Vector3(16.86,.248,5.96) if j==0 else Vector3(10.34,.248,-1.33)
			elif side==1 and j<4:      # 잔디 스탠드의 맨 윗단. 앞 화단은 비워 광장이 내다보인다
				point = Vector3(19.55,1.06,-6.42 if j==2 else -10.38)
			points.tree_round.append([point,side*(27*j+13*(j%2))])
		for j in 4:
			var point := Vector3(side*[5.93,7.21,6.48,6.25][j],FLOOR,[-.45,-7.995,-11.825,-18.9][j])
			points.lamppost.append([point,0])
		for j in 5:
			points.bush_cluster.append([Vector3(side*(7.65+j*1.09),.70,-18.72),side*j*8])
		for j in 4:
			var edge := Vector3(side*(8.005+j*1.42),.498,-3.08-j*4.32)
			if side==1 and j==0:
				edge = Vector3(11.58,.248,-1.68)
			points.bush_cluster.append([edge,side*j*10])
		for j in 3:
			points.bush_cluster.append([Vector3(side*(11.26+2.85*j),7.46,-23.53),0])
	points.trash_bin.append([Vector3(5.59,FLOOR,2.14),-90])
	points.emblem_crest.append([Vector3(0,2.57,-21.35),0])
	for i in [0,2,5,3]:
		points.car_compact.append([Vector3(-12.37-floorf(i*.5)*1.42,.198,-1.09-i*2.72),90])
	if include_street:
		for p in [Vector2(10.84,6.55),Vector2(13.65,-1.34),Vector2(18.26,5.76)]:
			points.tree_round.append([Vector3(p.x,.248,p.y),37])
		for p in [Vector2(9.34,8.34),Vector2(11.93,6.1),Vector2(12.16,8.1),Vector2(12.69,-1.66),Vector2(11.18,.26),Vector2(10.01,.92),Vector2(17.82,6.77)]:
			points.bush_cluster.append([Vector3(p.x,.248,p.y),25])
		points.bench.append([Vector3(18.05,.314,-2.84),0])
		points.bench.append([Vector3(20.18,.31,9.62),-90])
		points.bench.append([Vector3(17.04,.31,11.19),180])
		points.lamppost.append([Vector3(15.48,.31,11.36),0])
		# 걸어 다니는 광장이라 길 양옆에 앉을 자리와 분리수거함, 자판기를 둔다.
		for p in [Vector3(-5.62,FLOOR,4.6),Vector3(-5.62,FLOOR,9.4),Vector3(-5.5,FLOOR,-10.1)]:
			points.bench.append([p,90])
		for p in [Vector3(5.62,FLOOR,8.9),Vector3(5.5,FLOOR,-5.6),Vector3(5.5,FLOOR,-14.6)]:
			points.bench.append([p,-90])
		points.vending.append([Vector3(5.70,FLOOR,3.62),-90])
		# 동상과 마주 보는 분수대, 큰길 쪽 입구 양옆의 우체통과 버스정류장 (수달과 여우가 뒤진다)
		points.fountain.append([Vector3(3.4,FLOOR,-12.0),-90])
		points.mailbox.append([Vector3(-4.25,FLOOR,13.35),150])
		# 정류장은 광장을 본다. 큰길을 보게 돌리면 점자블록에 막혀 의자까지 걸어갈 수 없다
		points.bus_stop.append([Vector3(3.36,FLOOR,13.80),180])
		points.bus_sign.append([Vector3(1.36,FLOOR,14.22),180])
		points.nopigeon_sign.append([RULE_AT,33])
		for p in [Vector3(-5.72,FLOOR,2.62),Vector3(-5.55,FLOOR,-13.9),Vector3(5.72,FLOOR,-10.0)]:
			points.trash_bin.append([p,90 if p.x<0 else -90])
		# 큰길 건너 상점가의 가로수와 등. 간판 사이에 세운다.
		for x in [18.75,6.25,-6.25,-18.75]:
			points.tree_round.append([Vector3(x,.165,26.05),int(x*11)])
		for x in [12.5,0.,-7.6]:
			points.lamppost.append([Vector3(x,.165,25.75),0])
		for x in [15.65,19.99]:
			for dz in [-1.21,1.21]:
				points.tree_round.append([Vector3(x,.395,-15.48+dz),-108])
			points.bush_cluster.append([Vector3(x,.395,-15.48),0])
		points.bench.append([Vector3(19.05,1.06,-8.4),-90])
		for x in [-21.28,-7.52,-21.16]:
			for j in 3:
				var z := (-9.4 if x==-21.16 else 2.65)+3.96*j
				points.tree_round.append([Vector3(x,.395,z),j*56])
		for side in [-1,1]:
			for i in 5:
				points.tree_round.append([Vector3(side*(6.45+i*3.55),.365,13.92),i*73])
				points.bush_cluster.append([Vector3(side*(7.85+i*3.45),.365,13.92),i*31])
		for x in [-21.15,21.15]:
			for j in 4:
				points.tree_round.append([Vector3(x,.385,-19.68-j*3.15),j*26])
		for x in [-1.14,0,1.14]:
			points.bush_cluster.append([Vector3(x,.385,12.84),0])
		# Outside the parking stalls and lawn, away from the flock's perch list.
		for side in [-1,1]:
			for j in 7:
				if side<0 and j==1: continue
				var z := -19.0+j*4.96
				points.tree_round.append([Vector3(side*24.4,.31,z),side*j*43])
				points.bush_cluster.append([Vector3(side*24.3,.31,z+1.18),side*17*j])
				if j%2==0:
					points.lamppost.append([Vector3(side*23.55,.31,z+2.3),0])
	return points

static func _row(a: PackedVector3Array, center: Vector3, n: int, step := Vector3(.40,0,0)) -> void:
	for i in n:
		a.append(center + step*(i-(n-1)*.5))

## 먹이 금지 표지판, 가로등, 나무, 난간, 지붕의 비둘기 자리 600곳. 평소에는 서른 마리 남짓만 앉으므로
## 앞 번호는 광장에서 잘 보이는 곳에 고루 나누고, 나머지는 엔딩에서 다 채운다.
static func perches() -> PackedVector3Array:
	var p := placements(false)
	var lamps := PackedVector3Array()
	var trees := PackedVector3Array()
	var canopy := PackedVector3Array()
	var rail := PackedVector3Array()
	for item in p.lamppost:
		lamps.append(item[0]+Vector3.UP*3.60)
	for item in p.tree_round:
		trees.append(item[0]+Vector3(0,3.70,0))
	_row(canopy,Vector3(0,2.46,-21.12),8)
	_row(rail,Vector3(0,5.08,-21.78),50)
	# 가로등, 난간, 현관 지붕, 나무에서 하나씩 번갈아 앉는다.
	var rest := PackedVector3Array()
	var front: Array[PackedVector3Array] = [lamps,_every(rail,4,rest),_every(canopy,2,rest),_every(trees,2,rest)]
	var seats := PackedVector3Array([RULE_TOP])
	for i in rail.size():
		for list in front:
			if i<list.size():
				seats.append(list[i])
	seats.append_array(rest)
	# The office rooftop gardens and the upper wing terraces.
	for side in [-1,1]:
		_row(seats,Vector3(side*14.1,7.46,-24.65),21)
		_row(seats,Vector3(side*14.1,7.46,-25.32),10)
	_row(seats,Vector3(0,2.46,-20.43),6)
	# Front terrace and railings.
	for side in [-1,1]:
		_row(seats,Vector3(side*5.4,4.595,-23.0),12)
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
	# Additional window sills and garden terraces complete the last tier.
	for h in [8.53,12.73]:
		for side in [-1,1]:
			_row(seats,Vector3(side*6.25,h,-28.35),20)
	for side in [-1,1]:
		for z in [-26.0,-27.35]:
			_row(seats,Vector3(side*14.1,7.46,z),15)
	seats.resize(600)             # 표지판에 한 마리가 앉은 만큼 맨 뒤 정원에서 한 자리를 뺀다
	return seats

## n자리마다 하나를 고르고, 고르지 않은 자리는 rest에 넣는다.
static func _every(row: PackedVector3Array, n: int, rest: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in row.size():
		(out if i%n==n/2 else rest).append(row[i])
	return out
