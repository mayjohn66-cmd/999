"""광장 비둘기상: 5,000마리에 돌로 서고 5,000만 마리에 황금으로 바뀐다. 10억 마리 뒤에는 구청 옥상에 크게 올라간다.
왕관과 메달은 따로 칠할 수 있게 두 번째 재질(Fine)에 담는다.  python3 tools/build_statue.py"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from clay_kit import Model, ball, blend, brick, ring, rope, sm    # noqa: E402

OUT = Path(__file__).parent.parent/'assets/models/park/billigeon_statue.glb'


def statue():
    m = Model('Statue', {'Root': (None, (0, 0, 0))})
    grey = '#ffffff'

    def carve(p, c, n):
        # 목의 깃털 띠는 색을 조금 눌러 새긴 듯 보이게 한다
        x, y, z = p.T
        return blend(c, '#9a9a9a', (1-sm(.0, .030, np.abs(y-.640-.05*np.cos(np.arctan2(x, -z)*9))))*.55*sm(.02, .09, np.hypot(x, z)))
    body = m.part(cell=.0165, paint=carve)
    body.add(ball((0, .345, .055), (.262, .245, .325), (20, 0, 0)), grey, 'Root')
    body.add(ball((0, .430, -.105), (.232, .215, .200)), grey, 'Root', .10)
    body.add(rope([(0, .52, -.105), (0, .72, -.125)], [.190, .158]), grey, 'Root', .09)
    body.add(ball((0, .800, -.140), (.188, .172, .182)), grey, 'Root', .06)
    body.pair(lambda s: ball((.112*s, .175, .02), (.090, .092, .100)), grey, 'Root', .05)
    for x in (-.075, 0, .075):
        body.add(rope([(x*.7, .285, .30), (x, .235, .545)], [.058, .034]), grey, 'Root', .02)
    beak = m.part(cell=.0095, soft=.006)
    beak.add(rope([(0, .765, -.300), (0, .750, -.395), (0, .712, -.425)], [.044, .031, .011]), '#c9c9c9', 'Root', 0)
    beak.pair(lambda s: ball((.021*s, .800, -.322), (.027, .021, .032)), grey, 'Root', .012)
    # 날개: 깃을 세 겹으로 포갠다
    wing = m.part(cell=.0135, soft=.006)
    for i, (y, z, a, b) in enumerate([(.440, -.01, .150, .205), (.370, .095, .125, .210), (.315, .210, .090, .195)]):
        wing.pair(lambda s: ball(((.246+.012*i)*s, y, z), (.044, a, b), (24, 7*s, 0)), ['#f4f4f4', '#e4e4e4', '#d4d4d4'][i], 'Root', .008)
    for k in range(3):
        wing.pair(lambda s: rope([((.274-.012*k)*s, .310-.045*k, .17+.02*k), ((.160-.02*k)*s, .270-.040*k, .45+.015*k)], [.032, .016]), '#d8d8d8', 'Root', .008)
    # 멍한 왕눈이: 볼록한 눈알에 파낸 눈동자
    eye = m.part(cell=.0080, soft=.003)
    eye.pair(lambda s: ball((.098*s, .838, -.262), (.071, .076, .058), (0, -20*s, 0)), '#ffffff', 'Root', 0)
    eye.pair(lambda s: ball((.094*s, .842, -.312), (.031, .034, .016), (0, -14*s, 0)), '#383838', 'Root', .001)
    eye.pair(lambda s: ball((.084*s, .858, -.325), (.0105, .0115, .008)), '#ffffff', 'Root', 0)
    # 발
    feet = m.part(cell=.0120, soft=.006)
    feet.pair(lambda s: rope([(.100*s, .13, .0), (.100*s, .035, -.01)], [.038, .032]), '#d6d6d6', 'Root', 0)
    for a in (-.55, 0, .55):
        feet.pair(lambda s, a=a: rope([(.100*s, .030, -.01), (.100*s+np.sin(a)*.13, .022, -.01-np.cos(a)*.15)], [.030, .021]), '#d6d6d6', 'Root', .015)
    feet.pair(lambda s: rope([(.100*s, .030, 0), (.100*s, .022, .095)], [.029, .018]), '#d6d6d6', 'Root', .015)
    # 왕관과 목에 건 메달
    crown = m.part(cell=.0095, soft=.004, line=False, ao=.6)
    crown.add(ring((0, .955, -.130), .112, .018, (-6, 0, 0)), '#ffd24a', 'Root', 0)
    for i in range(6):
        a = i/6*2*np.pi+np.pi/6
        x, z = .114*np.cos(a), -.130+.114*np.sin(a)
        crown.add(rope([(x, .960, z), (x*1.14, 1.062, -.130+.130*np.sin(a))], [.029, .008]), '#ffd24a', 'Root', .010)
        crown.add(ball((x*1.17, 1.076, -.130+.133*np.sin(a)), .019), '#ff6a5a' if i % 2 else '#7fd4ff', 'Root', 0)
    crown.add(ball((0, .500, -.302), (.070, .070, .018), (-14, 0, 0)), '#ffd24a', 'Root', 0)
    crown.add(ring((0, .500, -.312), .059, .009, (76, 0, 0)), '#e39a1c', 'Root', 0)
    for pts in ([(-.026, .525), (.025, .525), (.022, .500)], [(-.034, .490), (.034, .490)], [(0, .490), (0, .466)]):
        crown.add(rope([(-x, y, -.322-(y-.50)*.24) for x, y in pts], [.0070]*len(pts)), '#a5620c', 'Root', 0)     # "구"
    return m


if __name__ == '__main__':
    points, tris = statue().export(OUT)
    print(f'statue: 점 {points}, 삼각형 {tris}')
