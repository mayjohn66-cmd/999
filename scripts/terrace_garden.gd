extends RefCounted

# Match the 40 stone segments baked by tools/build_plaza.py.
const CENTER := Vector3(15.45,0,4.13)
const STEP := 2.49/40
var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

func _at(r: float, y: float, k: float) -> Vector3:
	var angle := -1.33+k*STEP
	return CENTER+Vector3(-cos(angle)*r,y,sin(angle)*r)

func _tri(a: Vector3,b: Vector3,c: Vector3,tone: Color) -> void:
	st.set_color(tone.srgb_to_linear())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color) -> void:
	_tri(a,b,c,tone)
	_tri(a,c,d,tone)

func _band(r: float,y: float,s: float,h: float,k: int,tone: Color) -> void:
	_quad(_at(r,y,k),_at(s,h,k),_at(s,h,k+1),_at(r,y,k+1),tone)

func _seat(r: float,y: float,k: int) -> void:
	_band(r-.12,y,r-.12,y+.103,k,Color("805236"))
	for j in 3:
		var edge := r-.1-.183*j
		_band(edge,y+.10,edge,y+.151,k,Color("a3693c"))
		_band(edge,y+.151,edge-.178,y+.151,k,Color("d69c56").lightened(j*.044))
		_band(edge-.178,y+.151,edge-.178,y+.10,k,Color("935e39"))
	if k not in [8,12,18,22,28,32]: return
	for end in [k if k in [8,18,28] else k+1]:
		_quad(_at(r-.12,y,end),_at(r-.64,y,end),_at(r-.64,y+.15,end),_at(r-.12,y+.15,end),Color("995b32"))

# Low mounds with faceted leaves and five-petal flowers tilted towards the path.
func _flowers(p: Vector3,r: float,flower: Color) -> void:
	var green := Color("458448").lerp(Color("89b643"),rng.randf())
	for j in 7:
		var a := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/7)*r
		var b := a.rotated(Vector3.UP,TAU/7)
		var base := p+Vector3.UP*r*.42
		var tip := p+Vector3.UP*r*1.22
		_tri(base+a,base+b,tip,green.lightened(rng.randf_range(.02,.18)))
		_quad(p+a*.74,p+b*.74,base+b,base+a,green.darkened(.22))
		if j%3!=0: continue
		var mid := tip+a*.48-Vector3.UP*.29*r
		var axis := (a.normalized()+Vector3.UP).normalized()
		var ray := axis.cross(Vector3.UP).normalized()*r*.32
		for n in 5:
			var u := ray.rotated(axis,n*TAU/5)
			var v := axis.cross(u)*.45
			_quad(mid,mid+u*.63+v,mid+u+axis*.02,mid+u*.63-v,flower)
			_tri(mid+axis*.014,mid+u*.34,mid+u.rotated(axis,TAU/5)*.34,Color("ffbe38"))

func build(paint: ShaderMaterial) -> MeshInstance3D:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 815
	var palette := [Color("fff6db"),Color("ff9483"),Color("ffc84c"),Color("d0acfa")]
	# Close the raised lawn behind the last step and wrap its rear retaining wall.
	for i in 100:
		var k := float(i) if i<40 else 40+(i-40)*(TAU/STEP-40)/60
		var end := k+(1.0 if i<40 else (TAU/STEP-40)/60)
		var a := _at(5.53,1.29,k)
		var b := _at(5.53,1.29,end)
		_tri(CENTER+Vector3.UP*1.29,a,b,Color("a7c769"))
		_quad(a,b,b-Vector3.UP*1.15,a-Vector3.UP*1.15,Color("b6a791"))
		if i>=40:
			_quad(a,b,_at(5.36,1.31,end),_at(5.36,1.31,k),Color("f3e3c8"))
	for i in 5:
		var r := 10.-i*.89
		var y := .37+i*.23
		for end in [0,40]:
			_quad(_at(r,.15,end),_at(r,y,end),_at(r-.89,y,end),_at(r-.89,.15,end),Color("b7a993"))
		for k in 40:
			if k in [14,15,25,26]: continue
			if i in [1,3] and (k in range(8,13) or k in range(18,23) or k in range(28,33)):
				_seat(r,y,k)
			elif k<5+i or k>=36-i or (i==4 and k in range(17,24)) or (i==0 and k in range(19,22)):
				_band(r-.23,y,r-.23,y+.11,k,Color("958472"))
				_band(r-.23,y+.11,r-.31,y+.11,k,Color("fff0d2"))
				_band(r-.31,y+.08,r-.88,y+.08,k,Color("765734"))
				for j in 2:
					var pos := _at(r-.56+rng.randf_range(-.08,.08),y+.065,k+.34+j*.32)
					_flowers(pos,rng.randf_range(.205,.26),palette[(floori(k/3.)+i)%4])
	# A stepping-stone walk links the two stair heads under the canopy.
	var start := _at(5.22,1.29,15)
	var finish := _at(5.22,1.29,26)
	for j in 15:
		var mid := start.bezier_interpolate(Vector3(16,1.29,2.5),Vector3(16,1.29,6.1),finish,j/14.)
		for n in 8:
			var a := Vector3.RIGHT.rotated(Vector3.UP,(n+.5)*TAU/8)*.175
			var b := a.rotated(Vector3.UP,TAU/8)
			var lift := Vector3.UP*.035
			_quad(mid+a,mid+b,mid+b+lift,mid+a+lift,Color("a3967a"))
			_tri(mid+lift,mid+a+lift,mid+b+lift,Color("f3e5ce").darkened(.04*(j%3)))
	var node := MeshInstance3D.new()
	node.name = "TerraceGarden"
	node.mesh = st.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
