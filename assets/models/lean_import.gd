@tool
extends EditorScenePostImport
## 모델 속 그림을 가볍게 들인다. 동물의 GLB에는 2048 그림(색, 법선, 질감)이 서너 장씩 들어 있고,
## 그대로 들이면 한 장이 그래픽 메모리를 16MB씩 쓴다. 줄이고 압축하면 모델 하나가 1~3MB이고 모습은 같다.
## 원본 GLB는 고치지 않는다. 가볍게 들일 모델의 .import에서 import_script/path가 이 파일을 가리킨다.
## 밉맵은 만들지 않는다. 그림 조각 사이에 여백이 없어서, 산타 모자의 솔기에 이웃한 흰색이 점점이 샌다.
const COLOR := 1024       # 색 그림의 한 변. 동물이 화면을 꽉 채워도 원본과 구별되지 않는다
const DETAIL := 512       # 법선과 질감 그림의 한 변. 빼 버리면 산타 모자의 주름과 새의 눈 음영이 사라진다

var _made := {}           # 원본 그림 → 가벼운 그림. 재질과 그림은 여러 면이 함께 쓴다

func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
			if mat==null:
				continue
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var art := mat.get_texture(slot)
				if art==null or art in _made.values():
					continue
				if not _made.has(art):
					_made[art] = _lean(art.get_image(),slot)
				mat.set_texture(slot,_made[art])
	return scene

func _lean(image: Image, slot: int) -> Texture2D:
	var color := slot==BaseMaterial3D.TEXTURE_ALBEDO
	var small := float(COLOR if color else DETAIL)/maxi(image.get_width(),image.get_height())
	if small<1.:
		image.resize(roundi(image.get_width()*small),roundi(image.get_height()*small),Image.INTERPOLATE_LANCZOS)
	# 색은 BC7로 압축한다. 더 작은 BC1은 고양이와 쥐의 털에 얼룩이 보인다
	if color:
		image.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_SRGB)
	else:
		image.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_NORMAL if slot==BaseMaterial3D.TEXTURE_NORMAL else Image.COMPRESS_SOURCE_GENERIC)
	return ImageTexture.create_from_image(image)
