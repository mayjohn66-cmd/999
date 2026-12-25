extends RefCounted

# All facades share the plaza's vertex-colour material and evening tint.
# Hollow shells with shaded returns, projecting trim and closed roofs.
var _surface := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _haze := 0.0
var _side := 1
var _lateral := false
var signs: Array = []             # 옆길 가게의 간판 자리: [가운데, 오른쪽 방향, 너비]
var _south := false                # 큰길 건너편: 앞면이 북쪽(광장)을 본다

func _face(x: float, y: float, z: float, w: float, h: float, color: Color, depth := 0.0) -> void:
	var a := Vector3(x*_side,y,z)
	var b := a+Vector3(w*_side,0,-depth)
	if _lateral:
		# Turn the street corner. Local +Z now faces back into the park.
		a = Vector3(-z*_side,y,x)
		b = Vector3((depth-z)*_side,y,x+w)
	if _south:
		a = Vector3(-x,y,-z)
		b = Vector3(-x-w,y,depth-z)
	var up := Vector3.UP*h
	_surface.set_color(color.lerp(Color("cbe6ed"),_haze).srgb_to_linear())
	for v in [a,b,b+up,a,b+up,a+up]:
		_surface.add_vertex(v)

func _block(x: float, y: float, z: float, w: float, h: float, d: float, color: Color) -> void:
	_face(x,y,z,w,h,color)
	_face(x,y,z,0,h,color.darkened(.28),d)
	_face(x+w,y,z,0,h,color.darkened(.19),d)
	_face(x,y,z-d,w,h,color.darkened(.23))
	var a := Vector3(x*_side,y,z)
	var u := Vector3.RIGHT*w*_side
	var v := Vector3.FORWARD*d
	if _lateral:
		a = Vector3(-z*_side,y,x)
		u = Vector3.BACK*w
		v = Vector3.RIGHT*d*_side
	if _south:
		a = Vector3(-x,y,-z)
		u = Vector3.LEFT*w
		v = Vector3.BACK*d
	for normal in 2:
		var p := a+Vector3.UP*(h*normal)
		var tone := color.lightened(.16) if normal else color.darkened(.34)
		_surface.set_color(tone.lerp(Color("cbe6ed"),_haze).srgb_to_linear())
		for t in [p,p+u,p+u+v,p,p+u+v,p+v]:
			_surface.add_vertex(t)

func _building(x: float, z: float, w: float, h: float, style: int, wall: Color) -> void:
	var depth := w*.76
	var glass := Color("49738b") if style!=1 else Color("5796ae")
	var trim := wall.lightened(.21)
	var floors := maxi(2,roundi(h/2.1))
	var pitch := h/floors
	var bays := maxi(3,roundi(w/1.7))
	var bay := (w-.62)/bays
	_block(x,-1,z,w,h+1,depth,wall)
	_block(x-.16,h-.25,z+.26,w+.32,.32,depth+.48,trim)
	# Elevator housings, air conditioning units and occasional rooftop aerials.
	var roof := x+w*_rng.randf_range(.15,.45)
	_block(roof,h,z-.54,w*.32,pitch*.51,w*.24,wall.darkened(.1))
	_face(roof,h+pitch*.47,z-.49,w*.32,.14,trim)
	if style==1:
		_face(roof+.41,h+.8,z-.61,.105,2.35,glass)
		_face(roof+.76,h+.9,z-.61,.09,1.34,glass)
	else:
		_block(x+w*.72,h,z-.31,w*.18,.49,.51,trim)
	for level in range(1,floors):
		var y := level*pitch+.18
		var wh := pitch*(.76 if style==1 else .53)
		if style==1:
			_face(x+.14,y,z+.035,w-.28,wh,glass)
		for col in bays:
			var p := x+.31+col*bay
			var pane := glass.lerp(Color("d5f0fa"),_rng.randf_range(.04,.36))
			if style==1:
				_face(p,y,z+.064,bay-.095,wh,pane)
			else:
				_face(p,y,z+.055,bay*.73,wh,pane)
				if style==2:
					_block(p-.07,y-.09,z+.24,bay*.73+.14,.11,.25,trim)
					_block(p-.07,y,z+.105,.075,wh,.11,wall.darkened(.12))
					_face(p+.01,y+wh-.12,z+.07,bay*.73-.01,.12,glass.darkened(.32))
				if style==0 and col%3==0:
					_face(p+bay*.33,y,z+.08,.09,wh,trim)
		if style==0:
			_block(x+.15,y-.13,z+.23,w*.64,.25,.24,trim)
		for edge in [x-.035,x+w+.035]:
			for k in 3:
				_face(edge,y,z-depth*(.1+.31*k),0,wh,glass.darkened(.23),depth*.2)
	if style==1:
		for col in [0,bays-1]:
			_block(x+.21+bay*col,.1,z+.24,.16,h-.22,.25,trim)
	if style==2:
		# Dark storefronts recessed under a canvas valance.
		_face(x+.22,.2,z+.06,w-.44,pitch*.76,glass.darkened(.26))
		for col in bays:
			_block(x+.31+col*bay,.2,z+.3,.14,pitch*.8,.31,wall)
		var awning := Color("ab4e32") if _rng.randf()<.5 else Color("267575")
		var door := x+bay+.36
		_face(door,.14,z+.13,bay-.12,pitch*.62,Color("30485b"))
		_face(door+.08,.54,z+.16,bay-.28,pitch*.62-.48,Color("729baa"))
		_face(door+.19,.77,z+.18,.08,.34,trim)
		_face(x,.12,z+.22,w,.17,wall.darkened(.31))
		_face(x+.08,pitch*.7,z+.15,w-.16,.15,Color("465663"))
		_face(x+.16,pitch*.77+.39,z+.21,w-.32,.12,trim)
		_block(x+.12,pitch*.77,z+.79,w-.24,.42,.8,awning)
		_face(x+.12,pitch*.77,z+.81,w-.24,.08,Color("ffe1ac"))
		if _lateral and not _south:
			_block(x+w*.16,pitch*.77+.44,z+.24,w*.68,.58,.10,Color("344654"))
			signs.append([Vector3(-(z+.25)*_side,pitch*.77+.73,x+w*.5),Vector3(0,0,_side),w*.68-.08])
		if awning.r>.5:
			for stripe in 8:
				_face(x+.15+stripe*(w-.24)/8,pitch*.77+.07,z+.83,(w-.24)/16,.32,Color("ffdfac"))
		else:
			_face(x+.48,pitch*.77+.13,z+.83,w*.28,.15,Color("e6eabf"))
		for k in 2:
			var sill := x+w-.56-k*.39
			_face(sill,.29,z+.26,.31,.44,Color("ac805b"))
			_face(sill-.05,.73,z+.27,.41,.38+.19*k,Color("638564"))

func _strip(inner: float, outer: float, y: float, color: Color, start := -36.5, end := 35.0) -> void:
	_surface.set_color(color.srgb_to_linear())
	var a := Vector3(inner*_side,y,start)
	var b := Vector3(outer*_side,y,start)
	var length := Vector3.BACK*(end-start)
	for p in [a,b,b+length,a,b+length,a+length]:
		_surface.add_vertex(p)

func _side_street(walls: Array) -> void:
	_lateral = true
	_haze = .52
	for j in 12:
		_building(-41+j*8.3,-54-_rng.randf_range(0,5),7.6,_rng.randf_range(12,25),j%2,walls[(j+2)%4])
	_haze = .29
	for j in 10:
		_building(-30+j*7.6,-40-_rng.randf_range(0,2),7.2,_rng.randf_range(9,16),j%2,walls[j%4])
	_haze = .13
	for j in 10:
		_building(-31.8+j*6.8,-33-_rng.randf_range(0,1.45),6.66,_rng.randf_range(4.5,8.6),2,walls[(j+_side+1)%4])
	# Pavement, planted verge, kerb and two traffic lanes.
	_haze = 0
	for span in [Vector2(-36.5,-16.5),Vector2(-11.7,16),Vector2(25.2,35)]:
		_strip(22.7,25.6,.29,Color("e4d9c2"),span.x,span.y)
		_strip(23.85,25.04,.31,Color("a4bf72"),span.x,span.y)
		_face(span.x,.1,-22.7,span.y-span.x,.19,Color("bbaa96"))
	if _side>0:
		_strip(22.7,25.6,.29,Color("e4d9c2"),-16.5,-11.7)
		_strip(23.85,25.04,.31,Color("a4bf72"),-16.5,-11.7)
	_strip(25.6,31.8,.17,Color("939ca2"))
	_strip(31.8,34,.21,Color("d1c2aa"))
	for j in 13:
		_strip(28.63,28.75,.18,Color("fff2c6"),-35.0+j*3.8,-33.1+j*3.8)
	for j in 7:
		_strip(25.95+j*.82,26.46+j*.82,.19,Color("ece8d9"),1.4,3.5)
	_lateral = false

## 남쪽 상점가(tools/plaza_street.py) 뒤로 보이는 건물 두 줄
func _behind_shops(walls: Array) -> void:
	_south = true
	_haze = .50
	for j in 12:
		_building(-47+j*7.9,-58-_rng.randf_range(0,5),7.3,[19,13,24,16,27,15,21,28,14,22,17,25][j],j%2,walls[(j+1)%4])
	_haze = .27
	for j in 10:
		_building(-36+j*7.3,-43.5-_rng.randf_range(0,2),6.9,[12,9.5,15,11,13.5,17,10,14,12.5,9][j],1 if j%3==1 else 0,walls[j%4])
	_south = false

func build(paint: ShaderMaterial) -> MeshInstance3D:
	_rng.seed = 302999
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# From the bench, the civic tower occupies the central sightline.
	for direction in [-1,1]:
		_side = direction
		_haze = .56
		var peaks := [12,19,14,24,16,21,12,26,15,18,12] if direction<0 else [15,11,21,16,25,13,17,23,12,16,21]
		for j in peaks.size():
			var wall := Color("5686a7") if j%3==0 else Color("a7b8c4")
			_building(23+j*7.6,-64+_rng.randf_range(-1,1),_rng.randf_range(5.2,7.2),peaks[j],j%2,wall)
		_haze = .32
		var heights := [11,17,9,14,19,11,14,9] if direction<0 else [14,9,17,12,10,18,9,13]
		var walls := [Color("ded6bc"),Color("83b5c6"),Color("c5977f"),Color("b9b8ad")]
		for j in heights.size():
			var style := 1 if (j+direction)%3==0 else 0
			_building(17+j*6.8,-53+_rng.randf_range(-1,1),6.35,heights[j],style,walls[1 if style==1 else [0,2,3][j%3]])
		_haze = .14
		for j in 9:
			_building(.3+j*6.5,-45+_rng.randf_range(-1.3,.7),6.32,_rng.randf_range(4.1,7.6),2,walls[(j+2)%4])
		# Curb and a shaded strip at the foot of the shopping street.
		_face(0,0,-43.7,39,.27,Color("958d81"))
		_face(0,.27,-43.7,39,.1,Color("f4e4cb"))
		_side_street(walls)
	_side = 1
	_behind_shops([Color("ded6bc"),Color("83b5c6"),Color("c5977f"),Color("b9b8ad")])
	var skyline := MeshInstance3D.new()
	skyline.name = "HanulSkyline"
	skyline.mesh = _surface.commit()
	skyline.material_override = paint
	skyline.set_meta("signs",signs)
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return skyline
