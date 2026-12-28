extends MeshInstance3D
## 분수대의 물 (모양은 tools/build_search_props.py의 분수대에 맞춘다): 아래 수반과 위 접시의 물낯, 접시에서 넘쳐 떨어지는 물, 꼭대기에서 퍼지는 여덟 물줄기.
## 물낯만 비쳐 보이고(밑에 동전이 보인다) 나머지는 불투명한 만화 물줄기라 두 번에 다 그린다.

const Pool = preload("res://scripts/fountain_pool.gdshader")
const Fall = preload("res://scripts/fountain_fall.gdshader")
const TOP := Vector2(.03,1.42)      # 물줄기가 나오는 곳 (가운데에서의 거리, 높이)
const JETS := 8

func _init() -> void:
	mesh = ArrayMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool := SurfaceTool.new()
	pool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(pool,.97,.375,28,0.)
	_disc(pool,.44,1.015,18,1.)
	pool.commit(mesh)
	var fall := SurfaceTool.new()
	fall.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 접시에서 넘쳐 치마처럼 떨어지는 물. UV.x는 둘레, UV.y는 떨어진 만큼
	var rows := [Vector2(.50,1.045),Vector2(.555,1.00),Vector2(.585,.86),Vector2(.605,.62),Vector2(.62,.37)]
	for k in 32:
		for i in rows.size()-1:
			var p := []
			for corner: Array in [[k,i],[k+1,i],[k+1,i+1],[k,i+1]]:
				var a: float = TAU*corner[0]/32.
				p.append([Vector3(cos(a)*rows[corner[1]].x,rows[corner[1]].y,sin(a)*rows[corner[1]].x),Vector2(corner[0]/32.,corner[1]/4.)])
			_quad(fall,p,0.)
	# 꼭대기의 물줄기: 포물선을 따라 십자로 엇갈린 리본
	for j in JETS:
		var a := TAU*(j+.5)/JETS
		var out := Vector3(cos(a),0,sin(a))
		for side: Vector3 in [out.cross(Vector3.UP),Vector3.UP*.8+out*.6]:
			var last := []
			for i in 13:
				var u := i/12.
				var at := out*lerpf(TOP.x,.74,u)+Vector3.UP*(TOP.y+1.05*u-2.10*u*u)
				var wide := side*lerpf(.016,.034,u)
				var row := [[at-wide,Vector2(0,u)],[at+wide,Vector2(1,u)]]
				if i>0:
					_quad(fall,[last[0],last[1],row[1],row[0]],1.)
				last = row
	fall.commit(mesh)
	for i in 2:
		var mat := ShaderMaterial.new()
		mat.shader = [Pool,Fall][i]
		mesh.surface_set_material(i,mat)

func materials() -> Array[ShaderMaterial]:
	return [mesh.surface_get_material(0),mesh.surface_get_material(1)]

func _disc(st: SurfaceTool, r: float, y: float, n: int, kind: float) -> void:
	for k in n:
		for v: Vector2 in [Vector2.ZERO,Vector2.from_angle(TAU*k/n),Vector2.from_angle(TAU*(k+1)/n)]:
			st.set_color(Color(kind,0,0))
			st.set_uv(v)
			st.add_vertex(Vector3(v.x*r,y,v.y*r))

func _quad(st: SurfaceTool, p: Array, kind: float) -> void:
	for i: int in [0,1,2,0,2,3]:
		st.set_color(Color(kind,0,0))
		st.set_uv(p[i][1])
		st.add_vertex(p[i][0])
