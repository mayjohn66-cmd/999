extends RefCounted
## 동물 28종과 이웃 셋의 몸을 고른다 (v5.6).
## assets/models/companions/<이름>.glb 를 넣으면 그 동물은 그 모델이 된다. 코드는 고칠 것이 없다.
## 이름은 chick.glb처럼 id로 적어도, 병아리.glb처럼 한글로 적어도 된다.
## 아직 파일이 없는 동물은 지금 있는 모델을 임시로 입는다.
## 키는 기획 표(animal_companions.csv의 world_height_m)에서 온다. 모델마다 다른 방향과, 키를 살짝 늘이고 줄이는 배율은
## assets/data/companion_models.csv에 있고, 모델 확인 창(check_models.bat → tools/companion_check.gd)에서 보면서 고친다.

const Model = preload("res://scripts/model_actor.gd")
const Fur = preload("res://scripts/critter_actor.gd")
const Clay = preload("res://scripts/clay_actor.gd")
const FOLDER := "res://assets/models/companions/"
const SHEET := "res://assets/data/companion_models.csv"
const KINDS := ["glb","gltf","fbx","tscn"]
## 임시 몸: [종류, 모델, 물들일 색, 줄일 뼈]
const STAND_INS := {
	"sparrow": ["bird","sparrow"], "crow": ["bird","crow"], "seagull": ["bird","seagull"], "magpie": ["bird","crow"],
	"chick": ["clay","bushtit","#ffcf33",{"Tail":.12}], "chicken": ["clay","hen"], "bushtit": ["clay","bushtit"],
	"white_duck": ["clay","duck","#f6f3ea"], "mallard_duck": ["clay","duck"],
	"horned_owl": ["clay","owl"], "earless_owl": ["clay","owl","#a99c8c"], "parrot": ["clay","bushtit","#2fa84f"], "penguin": ["clay","penguin"],
	"rat": ["fur","rat_base"], "hamster": ["fur","rat_hamster"], "chipmunk": ["fur","rat_chipmunk"],
	"korean_squirrel": ["fur","rat_squirrel"], "hedgehog": ["fur","rat_hedgehog"], "elephant_shrew": ["fur","rat_shrew"],
	"cat": ["fur","cat_cheese"], "dog": ["fur","cat_dog"], "rabbit": ["fur","cat_rabbit"], "raccoon": ["fur","cat_raccoon"],
	"raccoon_dog": ["fur","cat_raccoondog"], "otter": ["fur","cat_otter"], "fox": ["fur","cat_fox"], "red_panda": ["fur","cat_redpanda"],
	"capybara": ["clay","capybara"],
	"rat_chef": ["fur","rat_chef"], "cat_base": ["fur","cat_base"], "cat_calico": ["fur","cat_calico"],
}
const KIN := {"rat_chef": ["rat",1.1], "cat_base": ["cat",.95], "cat_calico": ["cat",1.05]}     # 표에 없는 이웃: [닮은 동료, 그 키의 몇 배]
static var _sheet := {}
static var strangers: Array[String] = []     # 이름을 알아볼 수 없는 파일. 모델 확인 창이 알려 준다
static var _files := {}           # 이름 → 넣어 둔 모델의 길. 없으면 ""
static var _scanned := false
static var _reading := ""         # 뒤에서 파일을 읽고 있는 동물

## 넣어 둔 모델의 길. 없으면 ""
static func file(id: String) -> String:
	if not _scanned:
		_scan()
	return _files.get(id,"")

static func _scan() -> void:
	_scanned = true
	var names := {}
	for id: String in STAND_INS:
		names[_plain(id)] = id
	for row in IncData._read_csv(SHEET):
		names[_plain(row.name_ko)] = row.id
	for entry in ResourceLoader.list_directory(FOLDER):
		if not entry.get_extension().to_lower() in KINDS:
			continue
		var id: String = names.get(_plain(entry.get_basename()),"")
		if id=="":
			strangers.append(entry)
		elif not _files.has(id):
			_files[id] = FOLDER+entry

static func _plain(words: String) -> String:
	return words.to_lower().replace(" ","").replace("_","").replace("-","")

## 바로 세울 수 있는지. 아직이면 뒤에서 읽기 시작한다. 큰 파일을 그 자리에서 읽으면 화면이 멈칫한다.
static func ready(id: String) -> bool:
	if _prepared(id):
		return true
	if _reading!="":
		_take()                       # 다른 동물이 부탁해 둔 것이라도 다 읽었으면 받아 두고 자리를 비운다
	if _reading=="" and not _prepared(id):
		_reading = id
		ResourceLoader.load_threaded_request(file(id))
	return _prepared(id)

static func _prepared(id: String) -> bool:
	var row := _row(id)
	return file(id)=="" or Model.prepared(file(id),row.tall,row.turn,row.tilt)

static func _take() -> void:
	var path := file(_reading)
	if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var row := _row(_reading)
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene:                         # scene을 쥐고 있는 동안 손질해야 파일을 다시 읽지 않는다
		Model.prepare(path,row.tall,row.turn,row.tilt)
	else:                             # 읽지 못한 파일은 없는 셈 친다
		push_warning("동물 모델을 읽지 못했습니다: "+path)
		_files[_reading] = ""
	_reading = ""

## 타이틀 화면이 떠 있는 동안 넣어 둔 모델을 하나씩 준비한다.
static func warm() -> void:
	for id: String in STAND_INS:
		if not ready(id):
			return

static func _row(id: String) -> Dictionary:
	if _sheet.is_empty():
		for row in IncData._read_csv(SHEET):
			_sheet[row.id] = {"turn":float(row.turn_deg),"tilt":float(row.tilt_deg)}
			resize(row.id,float(row.get("size_mult",1.)))
		for kin: String in KIN:
			_sheet[kin] = {"tall":float(IncData.get_companion(KIN[kin][0]).tall)*float(KIN[kin][1]),"size":1.,"turn":0.,"tilt":0.}
	return _sheet[id]

## 기획 표의 키에 배율을 곱해 광장에서의 키를 정한다.
static func resize(id: String, times: float) -> void:
	var row: Dictionary = _sheet[id]
	row.size = clampf(times,.5,2.)
	row.tall = float(IncData.get_companion(id).tall)*float(row.size)

## 광장에서의 키(m)
static func tall(id: String) -> float:
	return _row(id).tall

## 그림을 찍을 때 쓴 모델 파일. 파일이 바뀌면 사진도 새로 찍는다.
static func source(id: String) -> String:
	var own := file(id)
	if own!="":
		return own
	var look: Array = STAND_INS[id]
	match look[0]:
		"bird": return "res://assets/models/%s2_rig.glb"%look[1]
		"clay": return Clay.FOLDER%look[1]
	return "res://assets/models/%s_rig.glb"%String(look[1]).get_slice("_",0)

## 광장에 한 마리를 세운다.
static func add(parent: Node, id: String, at := Vector3.ZERO, facing := 0.0) -> Node3D:
	var row := _row(id)
	var own := file(id)
	var look: Array = ["file",own] if own!="" else STAND_INS[id]
	var actor: Node3D
	match look[0]:
		"file","bird": actor = Model.new()
		"fur": actor = Fur.new()
		"clay": actor = Clay.new()
	actor.who = id
	parent.add_child(actor)
	match look[0]:
		"file": actor.setup(own,at,facing,row.tall,row.turn,row.tilt)
		"bird": actor.setup("rig:"+look[1],at,facing,row.tall)
		"fur": actor.setup(look[1],at,facing,row.tall)
		"clay": actor.setup(look[1],at,facing,row.tall,look[2] if look.size()>2 else "",look[3] if look.size()>3 else {})
	return actor
