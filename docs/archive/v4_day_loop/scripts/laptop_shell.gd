extends RefCounted
# Draw in panel-local XY, outward along +Z. Batch the fixed parts separately
# from the rotating lid and the standby glass.
var st := SurfaceTool.new()

func _begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish(parent: Node3D, label: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _face(points: Array, tone: String) -> void:
	st.set_color(Color(tone))
	for i in range(2,points.size()):
		for j in [0,i-1,i]:
			st.add_vertex(points[j])

func _ring(x: float,y: float,z: float,w: float,h: float,c: float) -> Array:
	var a := w*.5
	var b := h*.5
	var result := []
	for p in [Vector2(-a+c,-b),Vector2(a-c,-b),Vector2(a,-b+c),Vector2(a,b-c),
			Vector2(a-c,b),Vector2(-a+c,b),Vector2(-a,b-c),Vector2(-a,-b+c)]:
		result.append(Vector3(x+p.x,y+p.y,z))
	return result

func _join(a: Array,b: Array,colors: Array) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		_face([a[i],a[j],b[j],b[i]],colors[i%colors.size()])

func _key(x: float,y: float,w: float,h: float,pad := false) -> void:
	var z := .061 if pad else .063
	var rim := _ring(x,y,z-.0018,w,h,.0024)
	_join(_ring(x,y,.046,w+.001,h+.001,.0024),rim,
		["827e79","878481","938e87","918e89"] if pad else ["303135","333439","292d33","35373b"])
	var top := _ring(x,y,z,w-.003,h-.003,.0018)
	_join(rim,top,["dbd8d3"] if pad else ["68696b","595b5e","50545a","65676a"])
	_face(top,"bbb9b8" if pad else "494c50")

func _keyboard() -> void:
	# Widths in units. Keep all rows flush and split the up/down arrows.
	var rows := [
		[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1],
		[1,1,1,1,1,1,1,1,1,1,1,1,1,2],
		[1.5,1,1,1,1,1,1,1,1,1,1,1,1,1.5],
		[1.75,1,1,1,1,1,1,1,1,1,1,1,2.25],
		[2.25,1,1,1,1,1,1,1,1,1,1,2.75],
		[1,1,1,1.25,5.5,1.25,1,1,1,1]]
	var unit := .048
	for r in rows.size():
		var x := -.36
		var y := .197-r*.048
		for i in rows[r].size():
			var step: float = rows[r][i]*unit
			if r==5 and i==8:
				for dy in [-.0115,.0115]:
					_key(x+step*.5,y+dy,step-.005,.019)
			else:
				_key(x+step*.5,y,step-.005,.033 if r==0 else .042)
			x += step

func _hinge(x0: float,x1: float,r: float) -> void:
	var a := []
	var b := []
	for i in 10:
		var t := (i+.5)*TAU/10.
		var p := Vector3(x0,.264+r*cos(t),.084+r*sin(t))
		a.append(p)
		b.append(p+Vector3.RIGHT*(x1-x0))
	_join(a,b,["a5a5a5","c7c8ca","dedede","c7c7c6","9c9b9a","757573","656563","626060","71716f","848484"])
	_face(a,"646363")
	_face(b,"636260")

func base(parent: Node3D,w: float,d: float) -> void:
	_begin()
	var foot := _ring(0,0,.001,w-.018,d-.018,.023)
	var skirt := _ring(0,0,.011,w,d,.028)
	var edge := _ring(0,0,.049,w,d,.028)
	var deck := _ring(0,0,.058,w-.016,d-.016,.022)
	_face(foot,"716e6b")
	_join(foot,skirt,["77746f","807c77","736f69","817d78"])
	_join(skirt,edge,["93908a","95928e","86827d","93918d","91908d","a4a19c","aaa8a4","b0ada8"])
	_join(edge,deck,["d5d4ce","d3d1cd","c0bfbd","cbc9c6","ceccc9","d2cfcb","d7d6d3","dfdcd7"])
	# Separate openings leave a solid bridge between the keyboard and trackpad.
	var seam := -.087
	var upper := deck.duplicate()
	var lower := deck.duplicate()
	for i in [7,0,1,2]:
		upper[i] = Vector3(deck[i].x,seam,.058)
	for i in [3,4,5,6]:
		lower[i] = Vector3(deck[i].x,seam,.058)
	var keys := _ring(0,.077,.058,.762,.316,.012)
	var pad := _ring(0,-.179,.058,.243,.151,.009)
	var slopes := ["c2c4c4","adafb1","999fa3","81898e","848a8e","92969a","a5a9aa","b2b6b6"]
	_join(upper,keys,["b3b3b2"])
	_join(lower,pad,["b3b3b2"])
	var tray := _ring(0,.077,.046,.746,.300,.009)
	_join(keys,tray,slopes)
	_face(tray,"898d90")
	var track := _ring(0,-.179,.052,.233,.141,.006)
	_join(pad,track,slopes)
	_face(track,"b3b5b7")
	_keyboard()
	for side in [-1,1]:
		_key(side*.059,-.237,.115,.034,true)
	# Front lip and the two moving barrel joints.
	_face([Vector3(-.083,-d*.5-.0004,.048),Vector3(.083,-d*.5-.0004,.048),
		Vector3(.077,-d*.5-.0004,.03),Vector3(-.077,-d*.5-.0004,.03)],"777570")
	_hinge(-.216,.216,.032)
	_hinge(-.306,-.219,.032)
	_hinge(.219,.306,.032)
	_hinge(-.22,-.21,.026)
	_hinge(.21,.22,.026)
	_finish(parent,"AluminiumBase").rotation_degrees.x = -90

func cover(parent: Node3D,w: float,h: float,screen: Vector2,center: float) -> MeshInstance3D:
	_begin()
	var back := _ring(0,h*.5,-.018,w-.016,h-.016,.02)
	var shell := _ring(0,h*.5,-.01,w,h,.024)
	var front := _ring(0,h*.5,.014,w,h,.024)
	var bezel := _ring(0,h*.5,.022,w-.014,h-.014,.019)
	var lip := _ring(0,center,.022,screen.x+.014,screen.y+.014,.001)
	var glass := _ring(0,center,.015,screen.x,screen.y,.0001)
	_face(back,"b3b2b1")
	_join(back,shell,["91918f"])
	_join(shell,front,["83817d","92918e","918f8d","a8a59f","cac8c5","b7b6b4","a6a4a2","999792"])
	_join(front,bezel,["999691","afaba8","aaa9a8","d2d1cd","dedcd9","d6d5d1","c9c7c4","aba9a7"])
	_join(bezel,lip,["aba9a6","afadab","a6a5a3","bfbebc","b3b2af","bfbebc","b8b7b5","adaba8"])
	_join(lip,glass,["d2d2d2","b7b9bb","818890","747880","666970","777b82","858a90","bcbec0"])
	_finish(parent,"Bezel")
	_begin()
	var inner := _ring(0,center,.015,screen.x*.70,screen.y*.60,.002)
	var border := _ring(0,center,.015,screen.x,screen.y,.0001)
	_join(border,inner,["83bee9","96cdf5","8bc7ef","a2e0ff","b2e7ff","aee8ff","95d7ff","96caf2"])
	_face(inner,"a9eeff")
	return _finish(parent,"StandbyGlass")

