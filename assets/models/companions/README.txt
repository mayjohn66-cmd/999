동물 모델을 넣는 폴더
====================

직접 만든 동물 모델(.glb)을 아래 이름으로 이 폴더에 넣으면 게임에 바로 나온다.
고칠 코드는 없다. 아직 넣지 않은 동물은 임시 모델이 대신 나온다.
참새, 까마귀, 갈매기는 게임에 원래 있던 모델을 쓴다. 바꾸고 싶을 때만 넣는다.

넣는 순서
1. 파일을 아래 이름으로 바꿔 이 폴더에 넣는다. chick.glb도 되고 병아리.glb도 된다.
2. check_models.bat을 두 번 누른다. 비둘기 옆에 세워 보는 창이 뜬다.
3. 얼굴이 화살표 쪽을 보게 돌리고 "저장하기"를 누른다. 키는 기획 표대로 맞춰져 있다. 어색하면 크게, 작게로 고친다.
4. play_latest.bat으로 게임을 켠다. 도감 사진도 새 모델로 바뀐다.

기획 폴더(docs/models/creatures)로 보낸 모델은 python3 tools/pack_companions.py 를 한 번 돌리면
가벼워진 파일이 이 폴더에 들어오고, 돌아간 얼굴도 앞을 보도록 표에 적힌다.

이름

[새 13종]
  sparrow.glb           참새
  crow.glb              까마귀
  seagull.glb           갈매기
  chick.glb             병아리
  chicken.glb           토종닭
  bushtit.glb           찹쌀떡 뱁새
  white_duck.glb        흰 오리
  mallard_duck.glb      청둥오리
  magpie.glb            한국 까치
  horned_owl.glb        부엉이
  earless_owl.glb       올빼미
  parrot.glb            앵무새
  penguin.glb           펭귄

[쥐와 다람쥐 6종]
  rat.glb               골목 시궁쥐
  hamster.glb           골든 햄스터
  chipmunk.glb          줄무늬 다람쥐
  korean_squirrel.glb   청솔모
  hedgehog.glb          고슴도치
  elephant_shrew.glb    코끼리 땃쥐

[포유류 9종]
  cat.glb               치즈 고양이
  dog.glb               동네 황구
  rabbit.glb            흰 토끼
  raccoon.glb           라쿤
  raccoon_dog.glb       한국 너구리
  otter.glb             수달
  fox.glb               여우
  red_panda.glb         래서판다
  capybara.glb          카피바라

만들 때 알아 두면 좋은 것
- 앞은 -Z, 위는 +Y (Blender에서는 얼굴이 +Y를 보게 두고 내보낸다). 비스듬해도 확인 창에서 돌릴 수 있다.
- 크기는 신경 쓰지 않아도 된다. 게임이 발바닥을 바닥에 붙이고 기획 표(docs/data/animal_companions.csv)의 키로 맞춘다.
- 면은 3만 개 아래가 좋다. 28마리가 한 광장에 함께 산다.
- 색은 파일에 든 그림이나 꼭짓점 색을 그대로 쓴다. 그림은 1024 x 1024면 충분하다.
- 외곽선, 발밑 그늘, 산타 모자는 게임이 붙인다. 모델에 넣지 않는다.
- 동작은 없어도 된다. 없으면 게임이 통통 튀며 걷고, 쪼고, 두리번거리게 한다.
- 동작을 넣는다면 이름에 idle, walk, run, eat, fly, throw 가운데 하나가 들어가면 그 일에 쓴다.
  다른 이름의 동작은 가끔 하는 재롱이 된다.
- glb 말고 gltf, fbx도 된다.
