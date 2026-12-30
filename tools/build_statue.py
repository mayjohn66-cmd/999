"""광장 비둘기상: 5,000마리에 돌로 서고 5,000만 마리에 황금으로 바뀐다. 10억 마리 뒤에는 구청 옥상에 크게 올라간다.
광장의 나무나 벤치처럼 큼직한 면으로 깎았다. 앞은 -Z, 원점은 두 발 사이다.
돌일 때 감추는 왕관과 메달은 따로 "Fine" 부품이다. 몸의 색은 밝기만 담고, 돌빛과 금빛은 scripts/statue.gdshader가 입힌다.
  python3 tools/build_statue.py   →  assets/models/park/billigeon_statue.glb"""
from math import cos, pi, sin, tau
from pathlib import Path

import glb_kit as glb
from facet import at, face, flat, lift, loft, ngon, part, rect, rim, rod, slab, turned, unlit

OUT = Path(__file__).resolve().parents[1]/'assets/models/park/billigeon_statue.glb'
STONE, NECK, WING, PLUME, BEAK, FOOT = 'e2e2e2', 'b4b4b4', ('ececec', 'cdcdcd', 'aeaeae'), 'bcbcbc', 'a6a6a6', 'c2c2c2'
WHITE, PUPIL = 'ffffff', '3a3a3a'
GOLD, DEEP, RUBY, SKY = 'ffc93c', 'd98a16', 'ff5a4c', '63c8ff'


def skin(rows, sides, color):
    """세모난 면으로 두른 겉면. rows는 아래에서 위로 (높이, 가로 반지름, 세로 반지름, 가운데의 앞뒤 자리). 층마다 반 칸씩 어긋나 있다."""
    rings = [[(w*sin(tau*(k+.5*(i % 2))/sides), y, z+d*cos(tau*(k+.5*(i % 2))/sides)) for k in range(sides)] for i, (y, w, d, z) in enumerate(rows)]
    for i, (lo, hi) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            n = (k+1) % sides
            if i % 2 == 0:
                face([lo[k], lo[n], hi[k]], color(i))
                face([lo[n], hi[n], hi[k]], color(i+1))
            else:
                face([lo[k], lo[n], hi[n]], color(i))
                face([lo[k], hi[n], hi[k]], color(i+1))
    face(rings[0][::-1], color(0))
    face(rings[-1], color(len(rows)-1))


def bird():
    skin([(.100, .110, .120, .000), (.150, .205, .222, -.022), (.245, .258, .312, -.046), (.355, .272, .334, -.034), (.465, .258, .292, .010),
          (.565, .220, .228, .062), (.645, .180, .176, .098), (.715, .170, .163, .122), (.795, .192, .184, .140), (.880, .178, .170, .140),
          (.945, .118, .114, .140), (.974, .050, .050, .140)], 10, lambda i: NECK if i in (5, 6) else STONE)
    for s in (-1, 1):
        # 날개: 깃을 세 겹으로 포갠다. 뒤로 갈수록 몸에 붙는다
        with at(.222*s, .455, .095, ry=17*s, rz=7*s):
            for i, line in enumerate(([(-.06, .035), (-.30, -.06), (-.56, -.205), (-.44, -.205), (-.47, -.262), (-.33, -.235), (-.33, -.290), (-.19, -.245), (-.06, -.20)],
                                      [(.03, .060), (-.18, .00), (-.40, -.125), (-.30, -.135), (-.31, -.195), (-.19, -.180), (-.17, -.232), (-.05, -.205), (.05, -.140)],
                                      [(.10, .040), (.03, .078), (-.10, .055), (-.24, -.040), (-.165, -.060), (-.155, -.120), (-.060, -.110), (-.020, -.160), (.085, -.110), (.130, -.030)])):
                c = WING[2-i]
                deep = .022+.020*i
                mid = (sum(p[0] for p in line)/len(line), sum(p[1] for p in line)/len(line))
                inner = [(mid[0]+(u-mid[0])*.86, mid[1]+(v-mid[1])*.86) for u, v in line]
                hug = lambda points, x: [((x-1.5*max(0., u+.11)**2-1.8*max(0., v+.01)**2)*s, v, u) for u, v in points]      # 어깨는 가슴을 감싼다
                loft([hug(line, -.080), hug(line, deep), hug(inner, deep+.020)], c, caps=(False, True))
        # 다리와 발가락
        with at(.105*s, 0, .012):
            turned([(.040, .062, FOOT), (.050, .118, STONE), (.096, .190, STONE), (.080, .250, STONE)], 7, caps=(True, False))
            rod((0, .100, 0), (0, .020, .008), .030, FOOT, 6)
            for a, long in ((-32, .150), (0, .172), (32, .150), (180, .095)):
                with at(0, 0, .006, ry=a*1.):
                    loft([lift(rect(w, h, 0, 0, h/2), z, 'z') for w, h, z in ((.050, .050, -.012), (.046, .044, long*.55), (.016, .020, long))], FOOT)
        # 멍한 왕눈이
        with at(.094*s, .836, .262, ry=22*s, rx=-4):
            loft([lift(ngon(r, 10, .5), z, 'z') for r, z in ((.077, -.05), (.077, .030), (.064, .046))], WHITE, caps=(False, True))
            flat(lift(ngon(.036, 8, .5, -.014*s, .002), .0475, 'z'), PUPIL)
            flat(lift(ngon(.012, 4, .5, -.014*s-.012, .018), .0485, 'z'), WHITE)
    # 부리: 끝이 살짝 굽은 위아래 두 쪽
    loft([lift([(-w, a), (w, a), (w*.8, b), (0, c), (-w*.8, b)], z, 'z') for w, a, b, c, z in
          ((.050, .742, .776, .806, .285), (.042, .738, .770, .792, .345), (.028, .722, .748, .762, .402), (.007, .698, .708, .714, .434))], BEAK)
    loft([lift([(-w, a), (w, a), (w, b), (-w, b)], z, 'z') for w, a, b, z in ((.036, .712, .744, .280), (.026, .712, .740, .360), (.010, .712, .722, .392))], NECK)
    for s in (-1, 1):                                                  # 부리 위의 하얀 살
        with at(.021*s, .796, .322, rx=-24, rz=-12*s):
            loft([lift(rect(.036, .050, .010), 0), lift(rect(.024, .036, .008), .020)], WHITE, caps=(False, True))
    # 꽁지깃
    for x, turn, long, c in ((-.050, 9, .330, WING[2]), (.050, -9, .330, WING[2]), (0, 0, .362, PLUME)):
        with at(x, .292, -.225, ry=turn, rx=-14.5):
            up = .016 if x == 0 else 0
            loft([lift(rect(w, h, 0, 0, up), -z, 'z') for w, h, z in ((.115, .070, 0), (.128, .040, long*.80), (.084, .030, long))], c)


def fine():
    # 왕관
    with at(0, .930, .130, rx=5):
        n, low, high = 12, .124, .142
        base = lambda r, y: [(r*sin(tau*k/n), y, r*cos(tau*k/n)) for k in range(n)]
        tips = lambda r, a, b: [(r*(1. if k % 2 else 1.05)*sin(tau*k/n), a if k % 2 else b, r*(1. if k % 2 else 1.05)*cos(tau*k/n)) for k in range(n)]
        loft([base(low+.012, -.012), base(low+.012, .022)], DEEP, caps=(True, False))
        loft([base(low, .020), tips(high, .062, .126)], GOLD, caps=(False, False))
        loft([base(low-.014, .020), tips(high-.012, .062, .126)], DEEP, caps=(False, False), inward=True)
        for k in range(6):
            a = tau*k/6
            with at(.152*sin(a), .136, .152*cos(a)):
                for (p, q) in ((.0, 1), (.0, -1)):
                    loft([[(.021*cos(tau*i/4), 0, .021*sin(tau*i/4)) for i in range(4)], [(.002*cos(tau*i/4), .024*q, .002*sin(tau*i/4)) for i in range(4)]],
                         RUBY if k % 2 else SKY, caps=(False, True))
    # 목에 건 메달: 목 뒤로 넘긴 빨간 끈과 식빵을 새긴 금판
    for s in (-1, 1):
        hem, nape, back = ((.006, .545, .318), (.062, .560, .306)), ((.090, .676, .258), (.136, .668, .232)), ((.104, .702, .212), (.152, .692, .184))
        for (a, b), (d, c) in ((hem, nape), (nape, back)):
            face([(x*s, y, z) for x, y, z in (a, b, c, d)][::s], RUBY)
    with at(0, .492, .300, rx=-10):
        slab(ngon(.080, 10, .5), -.010, .020, DEEP, 'z')
        loft([lift(ngon(r, 10, .5), z, 'z') for r, z in ((.074, .018), (.064, .030))], GOLD, caps=(False, True))
        bread = [(-.40, -.50), (.40, -.50), (.42, .06), (.50, .20), (.47, .38), (.33, .49), (-.33, .49), (-.47, .38), (-.50, .20), (-.42, .06)]
        slab([(x*.070, y*.070) for x, y in bread], .028, .037, DEEP, 'z')
        flat(lift([(x*.050, y*.050) for x, y in bread], .0375, 'z'), 'fff0bd')


if __name__ == '__main__':
    glb.parts.clear()
    with unlit(), at(ry=180):                                          # 앞을 +Z로 빚어 돌려 놓는다
        bird()
        with part('Fine'):
            fine()
    glb.export(OUT, normals=True)
    points = [p for verts, _ in glb.parts.values() for p, _ in verts]
    low, high = (tuple(round(f(v), 3) for v in zip(*points)) for f in (min, max))
    print(f'statue: 면 { {name: len(ids)//3 for name, (_, ids) in glb.parts.items()} }, 상자 {low} ~ {high}')
