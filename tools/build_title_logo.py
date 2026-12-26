#!/usr/bin/env python3
"""타이틀 로고를 게임용으로 다듬는다.  python3 tools/build_title_logo.py

docs/ui_assets/ui_title_logo.png (기획이 준 그림) → assets/ui/ui_title_logo.png
 - 배경을 지울 때 먹 그늘에 남은 바늘구멍과 흰 점을 메운다. 글자 O의 틈처럼 큰 구멍은 그대로 둔다.
 - 계단처럼 각진 가장자리를 매끈하게 하고, 4K 화면에서도 흐리지 않게 1.5배로 키운다.
원본은 고치지 않는다. 새 로고가 오면 docs의 원본을 덮어쓰고 다시 돌린다.
"""
import pathlib

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "docs/ui_assets/ui_title_logo.png"
TARGET = ROOT / "assets/ui/ui_title_logo.png"
GROW = 1.5          # 화면 폭의 41%로 그리므로 4K(3840)에서 1560화소쯤이다
HOLE = 120          # 이보다 작은 구멍(화소 수)은 지우다 만 자국이다
SPECK = 40          # 먹 그늘에 외따로 남은, 이보다 작은 흰 점도 자국이다
SOFT = 1.15         # 가장자리를 고르는 폭 (원본 화소)


def split(mask, small):
    """떨어진 조각을 small보다 작은 것과 큰 것으로 나눈다."""
    label, count = nd.label(mask)
    size = np.concatenate([[0], nd.sum(mask, label, range(1, count + 1))])[label]
    return mask & (size < small), mask & (size >= small)


def main() -> None:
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
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(TARGET, optimize=True)
    print("%s %dx%d, 메운 자국 %d화소" % (TARGET.relative_to(ROOT), *size, int(mend.sum())))


if __name__ == "__main__":
    main()
