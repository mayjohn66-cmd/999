extends Node3D
## 광장 둘레의 거리: 상점과 장터의 간판, 구청 둘레를 도는 자동차와 마을버스.
## 건물과 가판은 tools/plaza_street.py가 광장 GLB에 굽고, 글자와 움직이는 것은 여기서 더한다.

const Prints = preload("res://scripts/plaza_prints.gd")
const LowPoly = preload("res://scripts/low_poly.gd")
const Bus = preload("res://assets/models/park/plaza_bus.glb")
const SHEET := Vector2i(1024,2190)
const SHOP_W := 6.25
## 안쪽 길은 서쪽으로, 바깥쪽 길은 동쪽으로 돈다: [x 절반, 남쪽 z, 북쪽 z, 모퉁이 반지름, 도는 방향]
const RINGS := [[27.15,17.7,-38.0,3.2,-1.],[30.25,23.7,-41.0,5.0,1.]]
const CARS := [4,3]
const PACE := 5.4
const STOP_X := -13.0              # 버스가 서는 곳
const LONG := {"car":3.3,"bus":5.6}

var _roads: Array = []             # [자리들, 방향들, 한 바퀴 길이]
var _cars: Array[Dictionary] = []  # 길마다 앞차가 다음 번호다
var _batches: Array = []
var _bus: Node3D

func setup(plaza: Node3D) -> void:
	name = "PlazaStreet"
	_signs(plaza)
	for row: Array in RINGS:
		_roads.append(_road(row))
	var props: Node3D = plaza.get_node("ParkProps")
	var source := Bus.instantiate()
	_bus = Node3D.new()
	for skin: Dictionary in LowPoly.weld(source,LowPoly.SUN)[0].skins:
		var mesh := MeshInstance3D.new()
		mesh.mesh = skin.mesh
		mesh.material_override = props.skin("bus",skin.kind,skin.art)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bus.add_child(mesh)
	source.free()
	add_child(_bus)
	_bus_words()
	preload("res://scripts/soft_shadow.gd").add(_bus,Vector2(2.7,6.4),Vector3.UP*.012,.42)
	var many := 0
	for lane in RINGS.size():
		var long: float = _roads[lane][2]
		var all: int = CARS[lane]+lane            # 바깥쪽 길에는 버스가 한 대 더 있다
		for k in all:
			var kind := "bus" if lane==1 and k==0 else "car"
			_cars.append({"lane":lane,"s":long*(k+.35)/all,"v":PACE,"kind":kind,"slot":many,"wish":PACE*(1.+.05*sin(k*2.3+lane)),"wait":0.,"left":true})
			if kind=="car":
				many += 1
	_batches = props.fleet(self,"car_compact",many,"street_cars")
	for i in 40:
		_drive(.25)
	_show()

# ---------------------------------------------------------------------------
# 간판
# ---------------------------------------------------------------------------
## 글자판을 한 장에 모아 그리고, 자리마다 그 일부를 붙인다.
func _signs(plaza: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		_board(tool,Vector3(25.-(k+.5)*SHOP_W,3.44,30.08),Vector3.LEFT,Vector2(SHOP_W-.80,.66),Rect2(0,k*124,1024,124))
	for i in 6:
		var x := -18.88 if i<3 else -10.12
		var z: float = [3.1,6.57,10.04][i%3]
		var part := Rect2(4+i%3*340,1000+floorf(i/3.)*118,336,114)
		for s: float in ([1.] if i<3 else [-1.,1.]):
			_board(tool,Vector3(x+s*1.638,2.70,z),Vector3(0,0,-s),Vector2(1.36,.43),part)
	_board(tool,Vector3(-15.2,2.57,26.04),Vector3.LEFT,Vector2(.86,.86),Rect2(4,1244,200,200))
	_board(tool,Vector3(-15.2,1.77,26.05),Vector3.LEFT,Vector2(.70,.48),Rect2(212,1244,290,200))
	# 잔디 스탠드 앞의 팻말
	_board(tool,Vector3(13.685,.70,-9.72),Vector3(0,0,1),Vector2(.94,.38),Rect2(2,1974,520,210))
	# 구청 현관 차양의 이름과 로비 안내 데스크 (tools/plaza_lobby.py)
	_board(tool,Vector3(0,2.204,-20.378),Vector3.RIGHT,Vector2(1.257,.176),Rect2(2,1862,700,98))
	_board(tool,Vector3(0,.80,-24.048),Vector3.RIGHT,Vector2(.60,.26),Rect2(712,1862,230,98))
	var skyline: Node = plaza.get_node_or_null("HanulSkyline")
	var side: Array = skyline.get_meta("signs",[]) if skyline else []
	for k in side.size():
		var at: Array = side[k]
		var n: int = k*5%12
		_board(tool,at[0]+(at[1] as Vector3).cross(Vector3.UP)*.02,at[1],Vector2(at[2],.50),Rect2(2+n%2*512,1460+floorf(n/2.)*66,508,58))
	var node := MeshInstance3D.new()
	node.name = "Signs"
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/print_sheet.gdshader")
	Prints.wear(mat,self,"street",SHEET)
	node.material_override = mat
	add_child(node)

## 가운데, 보는 사람의 오른쪽 방향, 크기, 그림에서 쓸 네모
func _board(tool: SurfaceTool, at: Vector3, right: Vector3, size: Vector2, part: Rect2) -> void:
	var u := right*size.x*.5
	var v := Vector3.UP*size.y*.5
	var a := (part.position+Vector2.ONE)/Vector2(SHEET)      # 옆 그림이 가장자리에 비치지 않게 한 점 안쪽
	var b := (part.end-Vector2.ONE)/Vector2(SHEET)
	for row: Array in [[-u+v,Vector2(a.x,a.y)],[u+v,Vector2(b.x,a.y)],[u-v,Vector2(b.x,b.y)],[-u+v,Vector2(a.x,a.y)],[u-v,Vector2(b.x,b.y)],[-u-v,Vector2(a.x,b.y)]]:
		tool.set_uv(row[1])
		tool.add_vertex(at+row[0])

func _bus_words() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_board(tool,Vector3(0,2.09,2.775),Vector3.RIGHT,Vector2(1.22,.20),Rect2(510,1244,510,84))
	for s: float in [-1.,1.]:
		_board(tool,Vector3(s*1.004,.86,-.0),Vector3(0,0,-s),Vector2(1.9,.36),Rect2(510,1336,510,97))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = (get_node("Signs") as MeshInstance3D).material_override
	_bus.add_child(node)

# ---------------------------------------------------------------------------
# 자동차
# ---------------------------------------------------------------------------
## 모퉁이가 둥근 네모 길을 25cm마다 점으로 찍는다.
func _road(row: Array) -> Array:
	var x: float = row[0]
	var south: float = row[1]
	var north: float = row[2]
	var r: float = row[3]
	var turn: float = row[4]
	# 남쪽 길의 들머리에서 시작해 도는 방향으로 네 모퉁이
	var corners := [Vector2(-turn*x,south),Vector2(turn*x,south),Vector2(turn*x,north),Vector2(-turn*x,north)]
	var raw := PackedVector2Array()
	for k in 4:
		var p: Vector2 = corners[k]
		var into := (p-corners[k-1] as Vector2).normalized()
		var out := ((corners[(k+1)%4] as Vector2)-p).normalized()
		for j in 13:
			var t := j/12.*PI*.5
			raw.append(p-into*r+into*r*sin(t)+out*r*(1.-cos(t)))
	raw.append(raw[0])
	var points := PackedVector2Array()
	var left := 0.
	for i in raw.size()-1:
		var a := raw[i]
		var b := raw[i+1]
		var long := a.distance_to(b)
		while left<long:
			points.append(a.lerp(b,left/long))
			left += .25
		left -= long
	var ways := PackedVector2Array()
	for i in points.size():
		ways.append((points[(i+2)%points.size()]-points[i-2 if i>=2 else i-2+points.size()]).normalized())
	return [points,ways,points.size()*.25]

func _drive(delta: float) -> void:
	for i in _cars.size():
		var car := _cars[i]
		var road: Array = _roads[car.lane]
		var long: float = road[2]
		var ways: PackedVector2Array = road[1]
		# 앞차와의 사이
		var ahead: Dictionary = {}
		var gap := INF
		for other in _cars:
			if other.lane==car.lane and other!=car:
				var d := fposmod(other.s-car.s,long)
				if d<gap:
					gap = d
					ahead = other
		var want: float = car.wish
		var here := int(car.s*4.)%ways.size()
		var soon := ways[(here+22)%ways.size()]
		if soon.dot(ways[here])<.97:
			want = 3.1
		if not ahead.is_empty():
			want = minf(want,maxf(0.,(gap-(LONG[car.kind]+LONG[ahead.kind])*.5-1.8)*1.3))
		if car.kind=="bus":
			if car.wait>0.:
				car.wait -= delta
				want = 0.
			elif car.left:
				var points: PackedVector2Array = road[0]
				var p := points[here]
				var rest := STOP_X-p.x
				if p.y>20. and rest>0. and rest<14.:
					want = minf(want,sqrt(2.*1.5*rest)+.12)
					if rest<.25:
						car.wait = 4.2
						car.left = false
			elif here>ways.size()/2:
				car.left = true
		car.v = move_toward(car.v,want,delta*(1.7 if want>car.v else 5.))
		car.s = fposmod(car.s+car.v*delta,long)

func _show() -> void:
	for car in _cars:
		var road: Array = _roads[car.lane]
		var points: PackedVector2Array = road[0]
		var ways: PackedVector2Array = road[1]
		var f: float = car.s*4.
		var k := int(f)%points.size()
		var next := (k+1)%points.size()
		var at := points[k].lerp(points[next],f-floorf(f))
		var way := ways[k].lerp(ways[next],f-floorf(f))
		var pose := Transform3D(Basis(Vector3.UP,atan2(way.x,way.y)),Vector3(at.x,.175,at.y))
		if car.kind=="bus":
			_bus.transform = pose
		else:
			for part: Array in _batches:
				(part[0] as MultiMesh).set_instance_transform(car.slot,pose*(part[1] as Transform3D))

func _process(delta: float) -> void:
	if GameState.paused or _batches.is_empty():
		return
	_drive(minf(delta,.1))
	_show()
