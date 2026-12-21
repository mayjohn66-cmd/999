extends RefCounted

static var _mesh: ArrayMesh

static func make() -> Node3D:
	if not _mesh:
		_mesh = _build()
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	box.mesh = _mesh
	root.add_child(box)
	return root

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: String) -> void:
	st.set_color(Color(color).srgb_to_linear())
	st.set_normal((c-a).cross(b-a).normalized())
	for p in [a,b,c,a,c,d]:
		st.add_vertex(p)

static func _print(st: SurfaceTool, x: float, z: float, w: float, h: float, color: String, y := .504) -> void:
	_quad(st, Vector3(x,y,z), Vector3(x+w,y,z), Vector3(x+w,y,z+h), Vector3(x,y,z+h), color)

static func _ring(y: float, inset: float) -> PackedVector3Array:
	var x := .320-inset
	var z := .302-inset
	var r := .009-inset*.5
	return PackedVector3Array([Vector3(-x+r,y,-z),Vector3(x-r,y,-z),Vector3(x,y,-z+r),Vector3(x,y,z-r),
		Vector3(x-r,y,z),Vector3(-x+r,y,z),Vector3(-x,y,z-r),Vector3(-x,y,-z+r)])

static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(StandardMaterial3D.new())
	var rings := [_ring(0,.006),_ring(.006,0),_ring(.495,0),_ring(.501,.006)]
	for k in 3:
		var low: PackedVector3Array = rings[k]
		var high: PackedVector3Array = rings[k+1]
		for i in 8:
			var j := (i+1)%8
			_quad(st,low[i],low[j],high[j],high[i],["ad713e","dca361","edba79"][k])
	# Cap the chamfered ends.
	for k in [0,3]:
		var r: PackedVector3Array = rings[k]
		st.set_normal(Vector3.UP if k else Vector3.DOWN)
		st.set_color(Color("e6ae6c").srgb_to_linear())
		for i in range(1,7):
			for j in ([0,i,i+1] if k else [0,i+1,i]):
				st.add_vertex(r[j])
	# Sealing strip wraps over the bevel and down both end panels.
	_print(st,-.049,-.296,.098,.592,"f3d8ae",.502)
	_print(st,-.0015,-.296,.003,.592,"cda97f",.503)
	for side in [-1.,1.]:
		var a := Vector3(-.049*side,.502,.296*side)
		var b := Vector3(a.x,.495,.303*side)
		var c := Vector3(a.x,.388,.303*side)
		var w: Vector3 = Vector3.RIGHT*.098*side
		_quad(st,a,a+w,b+w,b,"f3d8ae")
		_quad(st,b,b+w,c+w,c,"ebcda1")
	_print(st,-.252,-.029,.15,.187,"fff8eb",.5025)
	_print(st,-.24,-.016,.126,.023,"685749")
	_print(st,-.232,-.010,.051,.01,"ffefcf",.505)
	for i in 3:
		_print(st,-.24,.022+i*.018,[.074,.056,.083][i],.006,"928473")
	_print(st,-.144,.022,.03,.042,"d79554")
	_print(st,-.24,.082,.126,.003,"9c9084")
	var cursor := -.24
	for width in [3,1,2,4,1,3,1,1,4,2,1,2,3,1,3]:
		_print(st,cursor,.098,width*.0023,.044,"544b44")
		cursor += width*.0023+.0035
	return st.commit()
