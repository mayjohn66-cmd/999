extends RefCounted
## 비둘기 10억 마리를 많아야 150마리로 보여 주는 셈 (ADR-046).
## 색이 하나 오를 때마다 열 배를 대표한다. 군단이 커질수록 높은 색이 부드럽게 많아지고,
## 보이는 비둘기의 대표 마릿수를 다 더하면 실제 마릿수와 거의 같다.

const MOST := 150
const TIERS := 8
const TOP_SHARE := .8            # 가장 높은 색이 화면을 다 덮지는 않는다
## 자리가 남으면 아래 색으로 채운다: 두 단계 아래, 세 단계 아래, …
const FILL := [.60,.25,.10,.03,.015,.005]
## [모은 수, 지붕의 몫, 하늘의 몫]. 처음에는 모두 바닥에 있다.
const LAYERS := [[500,0.,0.],[5_000,.10,0.],[50_000,.16,.06],[500_000,.20,.12],[50_000_000,.22,.16],[1_000_000_000,.22,.18]]

## 색마다 몇 마리를 보여 줄지
static func mix(total: int, most := MOST) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(TIERS)
	var top := IncData.top_tier(total)
	if top==0:
		out[0] = mini(total,most)
		return out
	# units = 가장 높은 색으로만 세면 몇 마리인가. 막 나왔을 때 5, 다음 색이 나올 때 50
	var units := float(total)/float(IncData.tiers()[top].worth)
	var first := clampi(roundi(maxf(1.+.4*(units-5.),(10.*units-TOP_SHARE*most)/9.)),1,int(TOP_SHARE*most))
	var second := clampf(10.*(units-first),TOP_SHARE*.15*most,float(most-first))
	out[top] = first
	if top==1:
		out[0] = roundi(second)
		return out
	var share := PackedFloat32Array()
	var sum := 0.
	for k in top-1:
		share.append(FILL[k])
		sum += FILL[k]
	var worth := 0.                 # 채우는 새 한 마리의 값 (둘째 색을 1로)
	for k in share.size():
		share[k] /= sum
		worth += share[k]*pow(.1,k+1)
	var rest := roundi(clampf((most-first-second)/(1.-worth),0.,float(most-first)))
	out[top-1] = most-first-rest
	var due := 0.
	for k in share.size():
		due += rest*share[k]
		var n := roundi(due)
		out[top-2-k] = n
		due -= n
	return out

static func count(list: PackedInt32Array) -> int:
	var n := 0
	for v in list:
		n += v
	return n

## 보이는 비둘기를 [바닥, 지붕, 하늘]로 나눈다. 새로 나온 높은 색은 사람 가까이, 바닥에 먼저 온다.
static func layers(total: int, most := MOST) -> Array[PackedInt32Array]:
	var ground := mix(total,most)
	var out: Array[PackedInt32Array] = [ground]
	var shares := _shares(total)
	for share: float in [shares.x,shares.y]:
		var part := PackedInt32Array()
		part.resize(TIERS)
		var due := 0.
		for t in range(TIERS-1,-1,-1):
			due += out[0][t]*share
			var n := mini(int(due),ground[t])
			part[t] = n
			due -= n
		out.append(part)
	for t in TIERS:
		ground[t] -= out[1][t]+out[2][t]
	out[0] = ground
	return out

static func _shares(total: int) -> Vector2:
	var a: Array = LAYERS[0]
	if total<=int(a[0]):
		return Vector2.ZERO
	for b: Array in LAYERS:
		if total<int(b[0]):
			var u := log(float(total)/a[0])/log(float(b[0])/a[0])
			return Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),u)
		a = b
	return Vector2(a[1],a[2])

## 새로 온 birds마리를 대표해서 날아올 비둘기의 색 (높은 색부터 많아야 most마리)
static func arrivals(birds: int, top: int, most: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var left := birds
	var tiers := IncData.tiers()
	for t in range(top,-1,-1):
		while left>=int(tiers[t].worth) and out.size()<most:
			out.append(t)
			left -= int(tiers[t].worth)
	while out.size()<mini(most,3) and not out.is_empty() and out[0]>0:
		out.append(maxi(0,out[out.size()-1]-1))     # 천 마리가 왔는데 하나만 오면 심심하다
	return out

## 다음에 채울 색: 바라는 비율에서 가장 모자란 것. 순서대로 부르면 색이 고루 섞인다.
static func neediest(want: PackedInt32Array, have: PackedInt32Array) -> int:
	var all := maxi(1,count(want))
	var now := count(have)
	var best := -1
	var most := -INF
	for t in TIERS:
		if have[t]>=want[t]:
			continue
		var lack := float(want[t])/all*(now+1)-have[t]
		if lack>most:
			most = lack
			best = t
	return best
