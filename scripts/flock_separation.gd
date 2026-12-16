class_name FlockSeparation
extends RefCounted
## 광장 바닥 군집 겹침 방지 (ADR-021) — 물리 충돌체 없이 2D 공간 격자 + 부드러운 밀어내기.
##
## 쓰는 법 (swarm_sim 바닥 레이어):
##   var sep := FlockSeparation.new(Rect2(-14, -16, 28, 24))   # 광장 XZ 범위
##   먹이로 모일 때 목표:  target = 빵위치 + FlockSeparation.spiral_slot(모인순번)
##   매 프레임(이동 뒤):   sep.solve(_pos, active_count, Engine.get_process_frames())
##   → _pos[i].x / .z 를 직접 살짝 밀어 줌 (y는 건드리지 않음)
##
## 겹침은 두 겹으로 막는다:
##   1) 자리 배정: 모이는 목표를 해바라기 나선으로 나눠 줘서 "도착 자리"부터 안 겹침 (비용 0)
##   2) 밀어내기: 오는 길에 스치는 것만 0.5m 격자 이웃(3×3칸)끼리 반씩 떼어 냄
## 비용 조절: budget = 한 프레임에 밀어내기 검사할 새 수(돌아가며 처리), grid_every = 격자 재구성 주기.
## 측정: godot --headless --path . -s res://tools/flock_sep_bench.gd

const CELL: float = 0.5        # 격자 한 칸 (MIN_DIST + 프레임당 이동 여유 이상)
const MIN_DIST: float = 0.38   # 비둘기 몸통 간 최소 간격 (m)
const PUSH: float = 0.5        # 겹친 만큼 이번에 밀어낼 비율 (0~1, 클수록 단단함)

var bounds: Rect2
var budget: int = 400          # 프레임당 검사할 새 수 (0 이하 = 전부)
var grid_every: int = 2        # 격자 재구성 주기(프레임). 새는 프레임당 수 cm만 움직여 한 프레임 묵어도 안전
var _cols: int
var _rows: int
var _cursor: int = 0
var _grid_frame: int = -999
var _grid_n: int = -1
var _cell_of: PackedInt32Array = PackedInt32Array()
var _cell_start: PackedInt32Array = PackedInt32Array()
var _sorted: PackedInt32Array = PackedInt32Array()

func _init(area: Rect2) -> void:
	bounds = area
	_cols = maxi(1, int(ceil(area.size.x / CELL)))
	_rows = maxi(1, int(ceil(area.size.y / CELL)))
	_cell_start.resize(_cols * _rows + 1)

## pos: 새 위치 배열(제자리 수정). count: 앞에서부터 활성 개수. frame: 프레임 번호.
## 반환: 이번에 밀어낸 쌍 수(디버그용)
func solve(pos: PackedVector3Array, count: int, frame: int = 0) -> int:
	var n: int = mini(count, pos.size())
	if n < 2:
		return 0
	if n != _grid_n or frame - _grid_frame >= grid_every or frame < _grid_frame:
		rebuild_grid(pos, n)
		_grid_frame = frame
	var todo: int = n if budget <= 0 else mini(budget, n)
	var min_d2: float = MIN_DIST * MIN_DIST
	var half_push: float = PUSH * 0.5
	var cols: int = _cols
	var rows: int = _rows
	var pushes: int = 0
	for s in range(todo):
		var i: int = (_cursor + s) % n
		var p: Vector3 = pos[i]
		var px: float = p.x
		var pz: float = p.z
		var c: int = _cell_of[i]
		var cx: int = c % cols
		var cz: int = c / cols
		var x0: int = maxi(cx - 1, 0)
		var x1: int = mini(cx + 1, cols - 1)
		var mx: float = 0.0
		var mz: float = 0.0
		for zz in range(maxi(cz - 1, 0), mini(cz + 1, rows - 1) + 1):
			var row: int = zz * cols
			# 한 줄의 세 칸은 정렬 배열에서 이어져 있으므로 한 구간으로 훑는다
			for k in range(_cell_start[row + x0], _cell_start[row + x1 + 1]):
				var j: int = _sorted[k]
				if j == i:
					continue
				var q: Vector3 = pos[j]
				var ox: float = px - q.x
				var oz: float = pz - q.z
				var d2: float = ox * ox + oz * oz
				if d2 >= min_d2:
					continue
				if d2 < 0.000001:
					# 완전히 같은 자리: 번호로 정한 방향으로 떼어냄 (결정적)
					var a: float = float((i * 73 + j * 31) % 360) * 0.0174533
					ox = cos(a) * 0.01
					oz = sin(a) * 0.01
					d2 = 0.0001
				var d: float = sqrt(d2)
				var f: float = (MIN_DIST - d) * half_push / d
				mx += ox * f
				mz += oz * f
				pushes += 1
		if pushes > 0 and (mx != 0.0 or mz != 0.0):
			pos[i] = Vector3(px + mx, p.y, pz + mz)
	_cursor = (_cursor + todo) % n
	return pushes

## 격자 다시 채우기 (계수 정렬, O(n))
func rebuild_grid(pos: PackedVector3Array, count: int) -> void:
	var n: int = mini(count, pos.size())
	_grid_n = n
	if _cell_of.size() < n:
		_cell_of.resize(n)
		_sorted.resize(n)
	_cell_start.fill(0)
	var bx: float = bounds.position.x
	var bz: float = bounds.position.y
	var inv: float = 1.0 / CELL
	for i in range(n):
		var p: Vector3 = pos[i]
		var cx: int = clampi(int((p.x - bx) * inv), 0, _cols - 1)
		var cz: int = clampi(int((p.z - bz) * inv), 0, _rows - 1)
		var c: int = cz * _cols + cx
		_cell_of[i] = c
		_cell_start[c + 1] += 1
	for c in range(1, _cell_start.size()):
		_cell_start[c] += _cell_start[c - 1]
	var fill: PackedInt32Array = _cell_start.duplicate()
	for i in range(n):
		var c2: int = _cell_of[i]
		_sorted[fill[c2]] = i
		fill[c2] += 1

## 측정·테스트용: 가장 가까운 두 마리 거리 (격자 사용)
func min_pair_distance(pos: PackedVector3Array, count: int) -> float:
	var n: int = mini(count, pos.size())
	rebuild_grid(pos, n)
	_grid_frame = -999
	var best: float = INF
	for i in range(n):
		var c3: int = _cell_of[i]
		var cx: int = c3 % _cols
		var cz: int = c3 / _cols
		for zz in range(maxi(cz - 1, 0), mini(cz + 1, _rows - 1) + 1):
			var row: int = zz * _cols
			for k in range(_cell_start[row + maxi(cx - 1, 0)], _cell_start[row + mini(cx + 1, _cols - 1) + 1]):
				var j: int = _sorted[k]
				if j <= i:
					continue
				var ox: float = pos[i].x - pos[j].x
				var oz: float = pos[i].z - pos[j].z
				best = minf(best, sqrt(ox * ox + oz * oz))
	return best

## 모이는 자리 배정 (해바라기 나선): i번째로 모인 새가 먹이 지점 둘레 어디에 설지.
## 이웃 간격이 약 spacing으로 고르게 퍼진다 → 목표 자리부터 겹치지 않음.
## 1,200마리 ≈ 반경 8.1m, 300마리 ≈ 4.2m (spacing 0.4 기준, 나선 자체 최소 간격 0.388m)
static func spiral_slot(i: int, spacing: float = 0.4, inner: float = 0.3) -> Vector3:
	const GOLDEN: float = 2.39996323   # 황금각(rad)
	var r: float = inner + spacing * 0.5642 * sqrt(float(i) + 0.5)   # 0.5642 = 1/√π → 새 1마리당 면적 spacing²
	var a: float = float(i) * GOLDEN
	return Vector3(cos(a) * r, 0.0, sin(a) * r)
