@tool
extends "res://assets/models/lean_import.gd"
## 손 도구와 자동 살포기의 그림. 걸어 다니며 멀리서도 보는 물건이라 밉맵까지 만들어 압축한다 (한 장 1.4MB).

func _lean(image: Image, _slot: int) -> Texture2D:
	image.generate_mipmaps()
	image.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_SRGB)
	return ImageTexture.create_from_image(image)
