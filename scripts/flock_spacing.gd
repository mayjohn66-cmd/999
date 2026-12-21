extends RefCounted

# Coordinates are confined to the paved area, with a full guard cell
# around it. Linked buckets also handle several birds entering one cell.
const CELL := .5
const GAP := .38
const WIDTH := 40
const ROWS := 64
const NEAR := [-41,-40,-39,-1,0,1,39,40,41]
# Larger foreground birds can overlap across two .5 m cells.
const WIDE := [-82,-81,-80,-79,-78,-42,-41,-40,-39,-38,-2,-1,0,1,2,
	38,39,40,41,42,78,79,80,81,82]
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

func solve(points: PackedVector3Array, count: int, minimum: float) -> void:
	var start := Time.get_ticks_usec()
	if count<_count:
		clear()
	_count = count
	# Incremental membership. Interleave even/odd sets and split large sets
	# into stripes. Each visit also moves neighbours in the other stripe.
	var stride := clampi(ceili(count/164.)*2,2,16)
	var offsets := WIDE if minimum>CELL else NEAR
	for i in range(_tick%stride,count,stride):
		var p := points[i]
		var key := -1
		if p.y<.21 and absf(p.x)<7.5 and p.z>-21. and p.z<6.:
			key = int((p.x+10.)/CELL)+WIDTH*int((p.z+23.)/CELL)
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
		for offset: int in offsets:
			var j := _head[key+offset]
			while j>=0:
				if j!=i:
					var d := p-points[j]
					d.y = 0.0
					var dsq := d.length_squared()
					if dsq<minimum*minimum:
						if dsq<.000001:
							d = Vector3(.01,0,0)
							dsq = .0001
						var push := d*(.51*(minimum/sqrt(dsq)-1.))
						p += push
						points[j] -= push
				j = _next[j]
		points[i] = p
	_tick += 1
	last_usec = Time.get_ticks_usec()-start
