extends RefCounted
## Rows run along the cloth. A single strip joins each row to the next.
const FABRIC = preload("res://scripts/sleep_fabric.gdshader")
const N := 32

static func prepare(node: MeshInstance3D, bedding := false) -> void:
	node.mesh = ImmediateMesh.new()
	var material := ShaderMaterial.new()
	material.shader = FABRIC
	material.set_shader_parameter("bedding",bedding)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _sew(mesh: ImmediateMesh, rows: Array, colors: Array, uv: Array) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last: int = rows[0].size()-1
	for j in rows.size()-1:
		# Degenerate links keep all folds in one draw call.
		if j > 0:
			mesh.surface_add_vertex(rows[j][last])
			mesh.surface_add_vertex(rows[j][0])
		for n in last+1:
			for k in range(j,j+2):
				mesh.surface_set_uv(uv[k][n])
				mesh.surface_set_color(colors[k][n])
				mesh.surface_add_vertex(rows[k][n])
	mesh.surface_end()

# Toe, ball, instep, rounded heel and elastic ribbing, in slipper space.
const SOCK := [
	[.327,.095,.006,.008,0.],[.312,.096,.076,.031,0.],
	[.276,.098,.106,.043,0.],[.248,.099,.111,.046,0.],
	[.238,.099,.113,.048,0.],[.18,.099,.112,.048,0.],
	[.077,.105,.109,.055,0.],[-.017,.117,.103,.068,.14],
	[-.094,.135,.098,.096,.44],[-.154,.156,.101,.127,.84],
	[-.173,.204,.098,.109,1.32],[-.176,.246,.096,.096,1.55],
	[-.176,.29,.099,.099,1.57],[-.176,.33,.103,.103,1.57]
]

static func sock(mesh: ImmediateMesh, side: int) -> void:
	var rows:=[]; var colors:=[]; var uv:=[]
	for j in SOCK.size():
		var r: Array=SOCK[j]
		var points:=PackedVector3Array()
		var tones:=PackedColorArray()
		var coords:=PackedVector2Array()
		for n in N+1:
			var a:=TAU*n/N
			var ridge:=.002*cos(14*a) if j>=10 else 0.
			var h:float=(r[3]+ridge)*sin(a)
			var x:float=r[0]+sin(r[4])*h-side*.024*cos(a)*maxf(0,1.-j*.18)
			var y:float=maxf(.049,r[1]+cos(r[4])*h)
			points.append(Vector3(x,y,(r[2]+ridge)*cos(a)))
			tones.append(Color("#eee9db")*(.82 if j==3 or j==11 else .94))
			coords.append(Vector2(a*.1,j*.04))
		rows.append(points); colors.append(tones); uv.append(coords)
	_sew(mesh,rows,colors,uv)

# Fraction along calf (0..1) or thigh (1..2), radius, crease depth, shade.
const CUT := [
	[0.,.098,0.,.63],[.012,.112,0.,.89],[.084,.116,0.,.92],[.09,.111,0.,.68],
	[.109,.137,.005,.83],[.15,.144,.008,1.06],[.184,.137,.009,.82],
	[.22,.145,.012,1.02],[.37,.15,.005,1.],[.6,.157,.004,.96],
	[.716,.154,.012,.9],[.772,.166,.014,1.04],[.83,.159,.009,.85],
	[.92,.171,.005,1.],[1.,.178,.003,1.06],[1.09,.181,.004,1.03],
	[1.17,.177,.009,.93],[1.215,.185,.012,1.04],[1.27,.178,.01,.88],
	[1.34,.186,.008,1.],[1.55,.194,.006,.96],[1.79,.208,.006,.86],[2.,.216,.003,.72]
]

static func joggers(mesh: ImmediateMesh, ankle: Vector3, knee: Vector3, hip: Vector3, side: int) -> void:
	var rows:=[]; var colors:=[]; var uv:=[]
	var calf:=ankle.direction_to(knee)
	var thigh:=knee.direction_to(hip)
	for j in CUT.size():
		var cut: Array=CUT[j]
		var u:float=cut[0]
		var axis:=calf.lerp(thigh,smoothstep(.71,1.28,u)).normalized()
		var across:=Vector3(-1,0,1).slide(axis).normalized()
		var up:=across.cross(axis).normalized()
		var center:=ankle.lerp(knee,u) if u<=1. else knee.lerp(hip,u-1.)
		var points:=PackedVector3Array()
		var tones:=PackedColorArray()
		var coords:=PackedVector2Array()
		for n in N+1:
			var a:=TAU*n/N
			var fold:=sin(3*a+side*u*5.)+.63*cos(5*a-j*.71)+.28*cos(7*a+u*15.)
			var rad:float=cut[1]+cut[2]*fold
			if j<4: rad+=.002*cos(a*16)
			var seam:=cos(a+.79*side)*side>.975 and j>=4
			var bias:=.035*sin(2*a+u*4.+side)*smoothstep(.07,.2,u)
			if seam: rad+=.003
			points.append(center+axis*bias+rad*(cos(a)*across+sin(a)*up*.94))
			var dye:=Color("#39425a") if j>3 else Color("#293348")
			if seam: dye=Color("#75839b") if absf(sin(a+.79*side))>.1 else Color("#253048")
			tones.append(dye*float(cut[3])*(.93+.061*fold))
			coords.append(Vector2(a*.17,u*.84))
		rows.append(points); colors.append(tones); uv.append(coords)
	_sew(mesh,rows,colors,uv)

# Distance below crest, depth away from chest, ambient shade. The facing
# rolls over two rows of piping and continues down the far side of the bed.
const HEM := [
	[.59,-.22,.75],[.41,-.18,.87],[.32,-.15,.93],[.24,-.12,.98],
	[.19,-.094,.99],[.164,-.067,.86],[.151,-.055,.68],[.146,-.079,.91],
	[.136,-.084,1.04],[.126,-.082,.93],[.119,-.08,1.],[.08,-.066,1.],
	[.051,-.06,.99],[.042,-.059,.95],[.037,-.063,1.03],[.03,-.058,1.],
	[.014,-.047,1.04],[.001,-.021,1.04],[0.,.015,1.],[.012,.054,.98],
	[.033,.094,.97],[.055,.22,1.],[.08,.39,1.],[.12,.68,.98],[.19,1.1,.95],[.35,2.5,.95]
]

static func edge(x: float,p: float,grip: float) -> Vector3:
	var d:=absf(x)-.29
	var tension:=exp(-d*d*72.)*grip
	var high:=1.18+.128*p+.11*sin(PI*p)-.22*x*x+.017*sin(12*x+.6)
	return Vector3(-3.02-x,high+.081*tension,-1.29-.78*p+.22*x*x-.057*tension)

static func duvet(mesh: ImmediateMesh,p: float,grip: float) -> void:
	var rows:=[]; var colors:=[]; var uv:=[]
	for j in HEM.size():
		var h:float=HEM[j][0]
		var depth:float=HEM[j][1]
		var points:=PackedVector3Array()
		var tones:=PackedColorArray()
		var coords:=PackedVector2Array()
		for n in 81:
			var x:=(n-40)*.028
			var d:=absf(x)-.29
			var pinch:=exp(-d*d*105.)*grip
			var f:=sin(43.*d-12.*h+4.*x)+.43*sin(77.*d+20.*h)
			var folds:=.015*sin(15*x+7*h+p)+.009*cos(24*x-6*h)+.028*pinch*f
			var v:=edge(x,p,grip)
			var fan:=sin((absf(x)-.29)*42./(1.+3.*h)+h*9.)
			var tuck:=fan*exp(-absf(d)*4.)*grip*smoothstep(.05,.27,h)
			v.z+=.078*tuck
			v.y-=h*(1.+.17*sin(13*x+h*3.)-.34*pinch)+.3*pow(absf(x),4)
			v.z-=.19*smoothstep(.15,.44,h)
			v.z+=depth*(1.-.45*pinch)+folds
			v.x+=h*.09*sin(14*x+p+2.*x)
			var dye:=Color("#a7c9b3")
			if j>=7 and j<=19: dye=Color("#c0d9c6")
			if j==8 or j==14: dye=Color("#e8f1db")
			if j==9 or j==13: dye=Color("#9cbfa9")
			var ao:=.96-.13*tuck-.22*pinch+.095*pinch*f+.036*sin(14*x+h*5.)
			points.append(v)
			tones.append(dye*float(HEM[j][2])*ao)
			coords.append(Vector2(x,h))
		rows.append(points); colors.append(tones); uv.append(coords)
	_sew(mesh,rows,colors,uv)
