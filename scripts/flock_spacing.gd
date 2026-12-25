extends RefCounted

# 새끼리 겹치지 않게 살짝 밀어낸다. 광장 전체를 .5m 칸으로 나눈 격자에
# 이어 붙인 목록으로 새를 담는다. 새마다 몸 반지름이 다르다(참새 < 까마귀 < 갈매기).
const CELL := .5
const X0 := -26.
const Z0 := -25.
const WIDTH := 108
const ROWS := 88
const NEAR := [-109,-108,-107,-1,0,1,107,108,109]
# 큰 새는 .5m 칸 두 개까지 걸친다.
const WIDE := [-218,-217,-216,-215,-214,-110,-109,-108,-107,-106,-2,-1,0,1,2,
	106,107,108,109,110,214,215,216,217,218]
var _head := PackedInt32Array()
var _next := PackedInt32Array()
var _prev := PackedInt32Array()
var _count := 0
var _index := PackedInt32Array()
var _tick := 0
var last_usec := 0

func _init(capacity: int) -> void:
	_head.resize(WIDTH*ROWS)
	_index.resize(capacity)
	_next.resize(capacity)
	_prev.resize(capacity)
	clear()

func clear() -> void:
	_head.fill(-1)
	_index.fill(-1)
	_tick = 0

# 쥐나 고양이가 있는 자리에서 둘레의 새를 조금씩 비켜 세운다.
func part(points: PackedVector3Array, free: PackedByteArray, at: Vector3, room: float) -> void:
	var span := ceili(room/CELL)
	var cx := int((at.x-X0)/CELL)+2
	var cz := int((at.z-Z0)/CELL)+2
	for gx in range(maxi(0,cx-span),mini(WIDTH,cx+span+1)):
		for gz in range(maxi(0,cz-span),mini(ROWS,cz+span+1)):
			var j := _head[gx+WIDTH*gz]
			while j>=0:
				if free[j]==0:
					var p := points[j]
					var dx := p.x-at.x
					var dz := p.z-at.z
					var l := sqrt(dx*dx+dz*dz)
					if l<room and l>.001:
						var push := (room-l)*.16/l
						points[j] = Vector3(p.x+dx*push,p.y,p.z+dz*push)
				j = _next[j]

# free[i] = 1이면 나는 중이라 밀지 않는다.
func solve(points: PackedVector3Array, radii: PackedFloat32Array, free: PackedByteArray, count: int, scale: float) -> void:
	var start := Time.get_ticks_usec()
	if count<_count:
		clear()
	_count = count
	# Incremental membership. Interleave even/odd sets and split large sets
	# into stripes. Each visit also moves neighbours in the other stripe.
	var stride := clampi(ceili(count/164.)*2,2,16)
	for i in range(_tick%stride,count,stride):
		var p := points[i]
		var key := -1
		if free[i]==0:
			var cx := int((p.x-X0)/CELL)+2
			var cz := int((p.z-Z0)/CELL)+2
			if cx>=2 and cz>=2 and cx<WIDTH-2 and cz<ROWS-2:
				key = cx+WIDTH*cz
		var old := _index[i]
		if old!=key:
			if old>=0:
				var prev := _prev[i]
				var next := _next[i]
				if prev<0:
					_head[old] = next
				else:
					_next[prev] = next
				if next>=0:
					_prev[next] = prev
			_index[i] = key
			if key>=0:
				var first := _head[key]
				_next[i] = first
				_prev[i] = -1
				if first>=0:
					_prev[first] = i
				_head[key] = i
		if key<0:
			continue
		var r := radii[i]*scale
		var offsets := WIDE if r>.24 else NEAR
		for offset: int in offsets:
			var j := _head[key+offset]
			while j>=0:
				if j!=i:
					var q := points[j]
					var dx := p.x-q.x
					var dz := p.z-q.z
					var minimum := r+radii[j]*scale
					var dsq := dx*dx+dz*dz
					if dsq<minimum*minimum:
						if dsq<.000001:
							dx = .01
							dz = 0.
							dsq = .0001
						var f := .51*(minimum/sqrt(dsq)-1.)
						p.x += dx*f
						p.z += dz*f
						points[j] = Vector3(q.x-dx*f,q.y,q.z-dz*f)
				j = _next[j]
		points[i] = p
	_tick += 1
	last_usec = Time.get_ticks_usec()-start
