#!/usr/bin/env python3
"""타이틀 로고와 시작 화면을 만든다.  python3 tools/build_title_logo.py

docs/ui_assets/ui_title_logo.png (기획이 준 그림)
 → assets/ui/ui_title_logo.png   타이틀 로고
    - 배경을 지울 때 먹 그늘에 남은 바늘구멍과 흰 점을 메운다. 글자 O의 틈처럼 큰 구멍은 그대로 둔다.
    - 계단처럼 각진 가장자리를 매끈하게 하고, 4K 화면에서도 흐리지 않게 1.5배로 키운다.
docs/ui_assets/ui_boot_splash.png
 → assets/ui/ui_boot_splash.png  게임을 켜고 타이틀이 뜰 때까지 보이는 화면
    - 그림 속 로고를 위에서 다듬은 로고로 바꿔 끼운다. 타이틀에서 보는 로고와 같아야 하기 때문이다.
    - 가장자리는 종이 한 가지 색이다. project.godot의 boot_splash/bg_color와 같아야 창 모양이 달라도 이음매가 없다.
원본은 고치지 않는다. 새 그림이 오면 docs의 원본을 덮어쓰고 다시 돌린다.
"""
import pathlib

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "docs/ui_assets/ui_title_logo.png"
LOGO = ROOT / "assets/ui/ui_title_logo.png"
SPLASH_SOURCE = ROOT / "docs/ui_assets/ui_boot_splash.png"
SPLASH = ROOT / "assets/ui/ui_boot_splash.png"
GROW = 1.5          # 화면 폭의 41%로 그리므로 4K(3840)에서 1560화소쯤이다
HOLE = 120          # 이보다 작은 구멍(화소 수)은 지우다 만 자국이다
SPECK = 40          # 먹 그늘에 외따로 남은, 이보다 작은 흰 점도 자국이다
SOFT = 1.15         # 가장자리를 고르는 폭 (원본 화소)
SPOT = (560, 128, 800, 261)     # 기획 그림 속 로고의 자리: 왼쪽, 위, 폭, 높이
GRID = 48           # 종이 점무늬의 간격


def split(mask, small):
    """떨어진 조각을 small보다 작은 것과 큰 것으로 나눈다."""
    label, count = nd.label(mask)
    size = np.concatenate([[0], nd.sum(mask, label, range(1, count + 1))])[label]
    return mask & (size < small), mask & (size >= small)


def tidy_logo() -> Image.Image:
    art = np.asarray(Image.open(SOURCE).convert("RGBA")).astype(np.float32) / 255.0
    color, alpha = art[..., :3].copy(), art[..., 3].copy()
    solid, light = alpha > 0.5, color.max(2)
    ink = np.median(color[solid & (light < 0.2)], axis=0)

    holes, _ = split(~solid, HOLE)
    specks, letters = split(solid & (light > 0.16), SPECK)
    mend = nd.binary_dilation(holes, iterations=2) | (nd.binary_dilation(specks) & ~nd.binary_dilation(letters))
    color[mend], alpha[mend] = ink, 1.0

    # 투명한 곳에도 먹색을 깔아, 크기를 바꿀 때 밝은 테가 생기지 않게 한다
    color[alpha < 0.98] = ink
    size = (round(alpha.shape[1] * GROW), round(alpha.shape[0] * GROW))
    big = [np.asarray(Image.fromarray(color[..., c]).resize(size, Image.LANCZOS)) for c in range(3)]
    edge = np.asarray(Image.fromarray(nd.gaussian_filter(alpha, SOFT)).resize(size, Image.BICUBIC))
    edge = (edge - 0.5) * SOFT * GROW * 2.5 + 0.5      # 한 화소 남짓한 고운 가장자리

    out = np.clip(np.dstack([*big, edge]), 0.0, 1.0)
    print("메운 자국 %d화소" % mend.sum())
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


def splash(logo) -> Image.Image:
    """기획 그림에서 로고 자리를 종이 무늬로 덮고, 다듬은 로고를 똑같은 자리에 놓는다."""
    page = np.asarray(Image.open(SPLASH_SOURCE).convert("RGB")).copy()
    x, y, wide, tall = SPOT
    raw = np.asarray(Image.open(SOURCE).convert("RGBA").resize((wide, tall), Image.LANCZOS)).astype(int)
    inside = raw[..., 3] > 250
    off = np.abs(page[y:y + tall, x:x + wide].astype(int) - raw[..., :3])[inside].mean()
    if off > 3:
        print("그림 속 로고의 자리가 SPOT과 다르다 (차이 %.1f). 받은 그림을 그대로 쓴다." % off)
        return Image.fromarray(page)
    clean = GRID * 3 // 2           # 로고 왼쪽의 빈 종이 한 칸이 시작하는 곳
    around = np.arange(x - 4, x + wide + 4)
    page[y - 4:y + tall + 4, around] = page[y - 4:y + tall + 4, clean + (around - clean) % GRID]
    out, small = Image.fromarray(page), logo.resize((wide, tall), Image.LANCZOS)
    out.paste(small, (x, y), small)
    return out


if __name__ == "__main__":
    tidy = tidy_logo()
    for path, picture in ((LOGO, tidy), (SPLASH, splash(tidy))):
        picture.save(path, optimize=True)
        print("%s %dx%d %dKB" % (path.relative_to(ROOT), *picture.size, path.stat().st_size // 1024))
