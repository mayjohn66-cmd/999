extends Control
## 투사체의 실제 투영 위치를 따라가는 조준 표시. 중계창에서는 영상 크기에 맞춰 줄인다.

const DARK := Color("0a2045")
const FROST := Color("c1fbff")
const MINT := Color("3ce4ff")
const HOT := Color("ffd04d")
var _center := Vector2.ZERO
var _pop := 0.
var _charge := 0.

func aim(uv: Vector2, pop: float, power: float, fired: bool) -> void:
	visible = pop>.001 and not fired
	if visible:
		_center = uv
		_pop = pop
		_charge = power
		queue_redraw()

func _stroke(path: PackedVector2Array, tint: Color, width: float) -> void:
	draw_polyline(path,DARK,width+3.3,true)
	draw_polyline(path,tint,width,true)

func _draw() -> void:
	var lock := smoothstep(.66,.99,_charge)
	var s := size.y/720.
	var k := s*lerpf(.54,1.,_pop)
	var mid := _center*size
	var tint := FROST.lerp(HOT,lock)
	draw_set_transform(mid,0.,Vector2.ONE*k)
	var w := lerpf(121.,82.,_charge)
	var h := lerpf(128.,147.,_charge)
	for side in [-1.,1.]:
		for top in [-1.,1.]:
			var q := Vector2(side,top)
			_stroke(PackedVector2Array([q*Vector2(w-26.,h),q*Vector2(w-9.,h),
				q*Vector2(w,h-9.),q*Vector2(w,h-29.)]),tint,4.)
		# 양쪽 눈금이 차오르면 화살촉이 안으로 물린다.
		for j in 3:
			var y := (1-j)*16.
			var lit := smoothstep(j*.29,.18+j*.29,_charge)
			var p := Vector2((w+20.)*side,y)
			_stroke(PackedVector2Array([p,p+Vector2(side*(9.+9.*lit),0)]),MINT.lerp(HOT,lit),5.)
		var tip := Vector2(side*(w-15.-13.*lock),0)
		_stroke(PackedVector2Array([tip+Vector2(side*12.,-10.),tip,tip+Vector2(side*12.,10.)]),tint,4.)
