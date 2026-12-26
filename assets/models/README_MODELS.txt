모델 폴더 안내
=============

companions/      직접 만든 동물 모델이 사는 곳. 이름과 넣는 방법은 그 안의 README.txt에 있다.
                 packed.json은 tools/pack_companions.py가 어떤 원본을 넣었는지 적어 둔 표다.

게임이 쓰는 모델과, 고쳤을 때 할 일
pigeon2_rig.glb  광장 비둘기. 고치면 python3 tools/build_flock_lod.py 로 먼 비둘기를 다시 굽는다.
sparrow2_rig, crow2_rig, seagull2_rig, rat_rig, cat_rig, collectors/
                 아직 companions/에 파일이 없는 동물이 입는 임시 모델
flock/           tools/build_flock_lod.py 가 구운 먼 비둘기. 손으로 고치지 않는다.
baits/ first_person/ npcs/ park/ props/
                 먹이, 손과 휴대폰, 사람, 광장, 소품

동물 모델을 바꾼 뒤 tools/bake_creature_photos.gd 를 돌리면 도감 사진을 미리 구워 둘 수 있다.
돌리지 않아도 게임이 새 모델을 알아보고 그 자리에서 찍는다.
