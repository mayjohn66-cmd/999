extends RefCounted
## 걸어 다닐 수 있는 바닥. 사람 · 동전 · 먹이 · 동물 · 새가 같은 지도를 쓴다.
## 지도는 tools/build_walkmap.py가 광장 GLB에서 굽고, 소품은 여기서 더한다.

const Data := preload("res://scripts/plaza_ground_data.gd")
const Layout := preload("res://scripts/plaza_layout.gd")
const CELL := Data.CELL
const COARSE := .5
## 발로 막히는 소품의 반지름(m). 나머지 소품은 화단 안이라 지도에서 이미 막혀 있다.
const SOLID := {"tree_round": .34, "lamppost": .26, "bush_cluster": .5, "fountain": 1.55, "mailbox": .30, "bus_sign": .2, "nopigeon_sign": .2}
## 네모난 소품이 막는 자리 (소품의 앞이 +z일 때의 네모들). 방향은 배치의 각도를 따른다. 정류장은 의자와 세 벽만 막아 안으로 들어설 수 있다.
const BOXES := {"bench": [Rect2(-1.02, -.42, 2.04, .84)], "car_compact": [Rect2(-.78, -1.62, 1.56, 3.24)], "vending": [Rect2(-.62, -.44, 1.24, .88)],
	"trash_bin": [Rect2(-.50, -.30, 1.0, .60)], "bus_stop": [Rect2(-1.54, -.87, 3.0, .80), Rect2(-1.54, -.87, .30, 1.40), Rect2(1.16, -.87, .30, 1.40)]}

static var _cells := PackedByteArray()
static var _grid: AStarGrid2D

static func _load() -> void:
	if not _cells.is_empty():
		return
	_cells = Marshalls.base64_to_raw(Data.DATA).decompress(Data.BYTES, FileAccess.COMPRESSION_DEFLATE)
	var placed := Layout.placements()
	for id: String in SOLID:
		for item: Array in placed.get(id, []):
			var r: float = SOLID[id]
			block_box(item[0], Vector2(r, r), 0.0, r)
	for id: String in BOXES:
		for item: Array in placed.get(id, []):
			var yaw := deg_to_rad(float(item[1]))
			for part: Rect2 in BOXES[id]:
				var mid := part.get_center()
				block_box(item[0] + Vector3(mid.x, 0, mid.y).rotated(Vector3.UP, yaw), part.size * .5, yaw)

## 소품이 선 자리를 막는다. round가 있으면 그 반지름의 동그라미로 막는다.
static func block_box(at: Vector3, half: Vector2, yaw := 0.0, round := 0.0) -> void:
	_load()
	var reach := half.length()
	for i in range(floori((at.x - reach - Data.ORIGIN.x) / CELL), ceili((at.x + reach - Data.ORIGIN.x) / CELL)):
		for j in range(floori((at.z - reach - Data.ORIGIN.y) / CELL), ceili((at.z + reach - Data.ORIGIN.y) / CELL)):
			if i < 0 or j < 0 or i >= Data.SIZE.x or j >= Data.SIZE.y:
				continue
			var d := Vector2(Data.ORIGIN.x + (i + .5) * CELL - at.x, Data.ORIGIN.y + (j + .5) * CELL - at.z)
			var local := d.rotated(yaw)
			if d.length() < round + .09 if round > 0.0 else absf(local.x) < half.x and absf(local.y) < half.y:
				_cells[i * Data.SIZE.y + j] = 0
	if _grid:
		var near := Vector2.ONE * (reach + COARSE)
		var from := Vector2i(((Vector2(at.x, at.z) - near - Data.ORIGIN) / COARSE).floor())
		_mark(Rect2i(from, Vector2i((near * 2.0 / COARSE).ceil()) + Vector2i.ONE).intersection(_grid.region))

## 처음 지도로 되돌린다 (입간판이나 비둘기상이 막던 자리를 다시 연다).
static func reset() -> void:
	_cells = PackedByteArray()
	_grid = null

static func _at(x: float, z: float) -> int:
	if _cells.is_empty():
		_load()
	var i := floori((x - Data.ORIGIN.x) / CELL)
	var j := floori((z - Data.ORIGIN.y) / CELL)
	if i < 0 or j < 0 or i >= Data.SIZE.x or j >= Data.SIZE.y:
		return 0
	return _cells[i * Data.SIZE.y + j]

static func open(x: float, z: float) -> bool:
	return _at(x, z) > 0

## 둘레 r까지 모두 비어 있는지 (동전과 먹이가 화단이나 벽에 끼지 않게)
static func clear(x: float, z: float, r: float) -> bool:
	return open(x, z) and open(x + r, z) and open(x - r, z) and open(x, z + r) and open(x, z - r) \
		and open(x + r * .7, z + r * .7) and open(x - r * .7, z + r * .7) and open(x + r * .7, z - r * .7) and open(x - r * .7, z - r * .7)

static func height(x: float, z: float) -> float:
	var h := _at(x, z)
	return Layout.FLOOR if h == 0 else (h - 1) * .01

## p에서 가장 가까운 빈자리. 높이까지 맞춰 돌려준다.
static func nearest(p: Vector3, r := .3) -> Vector3:
	if clear(p.x, p.z, r):
		return Vector3(p.x, height(p.x, p.z), p.z)
	for ring in range(1, 60):
		var steps := ring * 6
		for k in steps:
			var a := TAU * k / steps
			var x := p.x + cos(a) * ring * CELL
			var z := p.z + sin(a) * ring * CELL
			if clear(x, z, r):
				return Vector3(x, height(x, z), z)
	return Vector3(0, Layout.FLOOR, 5)

## 몸 둘레가 r인 것이 막힌 칸이나 높은 턱에 닿으면 밀어낸다. 벽을 따라 미끄러진다.
static func push_out(p: Vector3, r: float, step := .19) -> Vector3:
	var here := height(p.x, p.z)
	for round in 3:
		var moved := false
		var i0 := floori((p.x - r - Data.ORIGIN.x) / CELL)
		var i1 := floori((p.x + r - Data.ORIGIN.x) / CELL)
		var j0 := floori((p.z - r - Data.ORIGIN.y) / CELL)
		var j1 := floori((p.z + r - Data.ORIGIN.y) / CELL)
		for i in range(i0, i1 + 1):
			for j in range(j0, j1 + 1):
				var x0 := Data.ORIGIN.x + i * CELL
				var z0 := Data.ORIGIN.y + j * CELL
				var h := _at(x0 + CELL * .5, z0 + CELL * .5)
				if h > 0 and absf((h - 1) * .01 - here) < step:
					continue
				var near := Vector2(clampf(p.x, x0, x0 + CELL), clampf(p.z, z0, z0 + CELL))
				var d := Vector2(p.x, p.z) - near
				var dist := d.length()
				if dist >= r:
					continue
				if dist < .0001:
					d = Vector2(p.x - x0 - CELL * .5, p.z - z0 - CELL * .5)
					if d.is_zero_approx():
						d = Vector2(0, 1)
					d = d.normalized() * (r + CELL * .5)
				else:
					d *= (r - dist) / dist
				p.x += d.x
				p.z += d.y
				moved = true
		if not moved:
			break
	return p

## 두 자리 사이를 걸어서 곧장 갈 수 있는지
static func straight(a: Vector3, b: Vector3, r := .12) -> bool:
	var n := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / .22))
	for k in range(1, n + 1):
		var p := a.lerp(b, float(k) / n)
		if not clear(p.x, p.z, r):
			return false
	return true

## 막힌 곳을 돌아가는 길. 빈 배열이면 갈 수 없다.
static func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	_load()
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(0, 0, int(Data.SIZE.x * CELL / COARSE), int(Data.SIZE.y * CELL / COARSE))
		_grid.cell_size = Vector2.ONE * COARSE
		_grid.offset = Data.ORIGIN + Vector2.ONE * COARSE * .5
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.update()
		_mark(_grid.region)
	var out := PackedVector3Array()
	if straight(a, b):
		out.append(b)
		return out
	var from := _free_cell(a)
	var to := _free_cell(b)
	if from.x < 0 or to.x < 0:
		return out
	var raw := _grid.get_point_path(from, to)
	if raw.is_empty():
		return out
	# 곧장 갈 수 있는 점은 건너뛰어 지그재그로 걷지 않게 한다.
	var at := a
	var k := 0
	while k < raw.size():
		var far := k
		for m in range(mini(raw.size() - 1, k + 24), k, -3):
			if straight(at, Vector3(raw[m].x, 0, raw[m].y)):
				far = m
				break
		at = Vector3(raw[far].x, height(raw[far].x, raw[far].y), raw[far].y)
		out.append(at)
		k = far + 1
	if straight(at, b):
		out.append(b)
	return out

## 길찾기 표에 막힌 자리를 옮긴다. 소품이 새로 서면 그 둘레만 고친다 (통째로 다시 만들면 20ms쯤 화면이 멈칫한다).
static func _mark(cells: Rect2i) -> void:
	for i in range(cells.position.x, cells.end.x):
		for j in range(cells.position.y, cells.end.y):
			var c := _grid.get_point_position(Vector2i(i, j))
			if not clear(c.x, c.y, .17):
				_grid.set_point_solid(Vector2i(i, j))

static func _free_cell(p: Vector3) -> Vector2i:
	var c := Vector2i(floori((p.x - Data.ORIGIN.x) / COARSE), floori((p.z - Data.ORIGIN.y) / COARSE))
	for ring in range(0, 7):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for i in range(c.x - ring, c.x + ring + 1):
			for j in range(c.y - ring, c.y + ring + 1):
				if maxi(absi(i - c.x), absi(j - c.y)) != ring or not _grid.is_in_boundsv(Vector2i(i, j)) or _grid.is_point_solid(Vector2i(i, j)):
					continue
				var d := _grid.get_point_position(Vector2i(i, j)).distance_squared_to(Vector2(p.x, p.z))
				if d < best_d:
					best_d = d
					best = Vector2i(i, j)
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)
