extends MeshInstance3D
## 분수대에서 움직이는 물: 위 접시에서 가운데 접시로, 다시 수반으로 넘쳐 떨어지는 물과 꼭대기에서 퍼지는 여덟 물줄기.
## 물낯 셋은 모델에 들어 있다 (tools/build_props.py의 Pool). 아래 숫자는 그 모델에서 잰 (가운데에서의 거리, 높이)다.
## 물밑에는 행운의 동전이 가라앉아 있다. 물줄기는 모두 불투명한 만화 물이라 한 번에 그린다.

const Fall = preload("res://scripts/fountain_fall.gdshader")
const TOP := Vector2(.03,2.17)       # 물줄기가 나오는 곳
const LAND := Vector2(1.06,.47)      # 물줄기가 떨어지는 곳
const RISE := 1.75                   # 물줄기가 솟는 기울기
const JETS := 8
## 접시의 테에서 넘쳐 아래 물낯까지 떨어지는 물의 옆모습
const SPILLS := [
	[Vector2(.325,2.03),Vector2(.385,1.995),Vector2(.412,1.86),Vector2(.428,1.66),Vector2(.436,1.44)],
	[Vector2(.63,1.515),Vector2(.720,1.475),Vector2(.762,1.22),Vector2(.790,.86),Vector2(.805,.47)],
]
const LANES := [.5,1.]               # 둘레가 짧은 위쪽은 물줄기도 적다
const FLOOR := .262                  # 수반 바닥에 놓인 동전의 높이
const COINS := [["f2c14a",.3,.62],["e0a83a",1.1,.98],["d9dde0",1.7,.74],["f2c14a",2.3,1.10],["f2c14a",3.0,.84],["e0a83a",3.5,1.14],
	["d9dde0",4.2,.70],["f2c14a",4.9,1.02],["e0a83a",5.5,.90],["f2c14a",6.0,1.16]]

func _init(paint: ShaderMaterial) -> void:
	mesh = ArrayMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fall := SurfaceTool.new()
	fall.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 치마처럼 떨어지는 물. UV.x는 둘레, UV.y는 떨어진 만큼
	for n in SPILLS.size():
		var rows: Array = SPILLS[n]
		for k in 32:
			for i in rows.size()-1:
				var p := []
				for corner: Array in [[k,i],[k+1,i],[k+1,i+1],[k,i+1]]:
					var a: float = TAU*corner[0]/32.
					p.append([Vector3(cos(a)*rows[corner[1]].x,rows[corner[1]].y,sin(a)*rows[corner[1]].x),Vector2(corner[0]/32.*LANES[n],corner[1]/4.)])
				_quad(fall,p,0.)
	# 꼭대기의 물줄기: 포물선을 따라 십자로 엇갈린 리본
	var span := LAND.x-TOP.x
	var bend := (TOP.y+RISE*span-LAND.y)/(span*span)
	for j in JETS:
		var a := TAU*(j+.5)/JETS
		var out := Vector3(cos(a),0,sin(a))
		for side: Vector3 in [out.cross(Vector3.UP),Vector3.UP*.8+out*.6]:
			var last := []
			for i in 15:
				var u := i/14.
				var far := span*u
				var at := out*(TOP.x+far)+Vector3.UP*(TOP.y+RISE*far-bend*far*far)
				var wide := side*lerpf(.018,.040,u)
				var row := [[at-wide,Vector2(0,u)],[at+wide,Vector2(1,u)]]
				if i>0:
					_quad(fall,[last[0],last[1],row[1],row[0]],1.)
				last = row
	fall.commit(mesh)
	var water := ShaderMaterial.new()
	water.shader = Fall
	mesh.surface_set_material(0,water)
	var coins := SurfaceTool.new()
	coins.begin(Mesh.PRIMITIVE_TRIANGLES)
	for coin: Array in COINS:
		var at := Vector3(cos(coin[1])*coin[2],FLOOR,sin(coin[1])*coin[2])
		coins.set_color(Color(coin[0]).srgb_to_linear())
		for k in 8:
			for v: Vector3 in [Vector3.ZERO,Vector3(cos(TAU*(k+1)/8.),0,sin(TAU*(k+1)/8.)),Vector3(cos(TAU*k/8.),0,sin(TAU*k/8.))]:
				coins.add_vertex(at+v*.045)
	coins.commit(mesh)
	mesh.surface_set_material(1,paint)

func materials() -> Array[ShaderMaterial]:
	return [mesh.surface_get_material(0)]

func _quad(st: SurfaceTool, p: Array, kind: float) -> void:
	for i: int in [0,1,2,0,2,3]:
		st.set_color(Color(kind,0,0))
		st.set_uv(p[i][1])
		st.add_vertex(p[i][0])
