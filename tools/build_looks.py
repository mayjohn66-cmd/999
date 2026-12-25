"""마릿수에 따라 광장에 생기는 것들의 부품: 입간판, 비둘기상 받침, 구청 이름 간판, 현수막 봉, 애드벌룬, 깃대.
광장 건물과 같은 정점 색 저폴리라서 같은 재질을 쓴다.  python3 tools/build_looks.py"""
from math import cos, sin, pi, tau
from pathlib import Path

import glb_kit as glb

INK = '303f49'
CREAM = 'f8efdc'
WOOD = 'b77b45'
STONE = 'cfc8ba'
STEEL = '7d8f99'
GOLD = 'e2b04c'

name = ''


def face(points, c, k=1.):
    glb.face(name, points, glb.scale(glb.rgb(c), k))


def box(x, y, z, w, h, d, c):
    glb.box(name, (x, y, z), (w, h, d), c)


def turned(rows, n=8, phase=.5, ox=0., oz=0.):
    """(높이, 반지름, 색) 고리를 쌓아 돌린 모양. 아래와 위를 막는다."""
    last = None
    for y, r, c in rows:
        ring = [(ox+r*cos(tau*(k+phase)/n), y, oz+r*sin(tau*(k+phase)/n)) for k in range(n)]
        if last is None:
            face(ring, c, .7)
        else:
            for k in range(n):
                a = tau*(k+phase+.5)/n
                face([last[k], last[(k+1) % n], ring[(k+1) % n], ring[k]], c, .90+.13*sin(a)-.05*cos(a))
        last = ring
    face(last, rows[-1][2], 1.10)


def sign_board():
    """입간판 한 짝. 위쪽 경첩이 원점이고 아래로 늘어진다. 앞이 +Z."""
    for x in (-.50, .50):
        box(x, -.72, 0, .075, 1.44, .055, WOOD)
    for y, h in ((-.045, .09), (-1.24, .075)):
        box(0, y, 0, .96, h, .055, WOOD)
    box(0, -.645, -.004, .94, 1.13, .026, 'f3e6c8')


def hinge():
    box(0, .006, 0, 1.10, .035, .12, '8d5c33')
    for x in (-.34, .34):
        box(x, .022, 0, .10, .02, .14, INK)
    box(-.47, -.80, 0, .018, .018, .52, STEEL)
    box(.47, -.80, 0, .018, .018, .52, STEEL)


def plinth():
    turned([(0, .98, 'bdb5a6'), (.13, .98, 'c9c1b2'), (.13, .84, 'd8d1c3'), (.23, .84, 'd8d1c3'), (.27, .66, STONE),
            (.36, .62, STONE), (.86, .57, 'd9d2c5'), (.90, .70, 'e6dfd2'), (1.00, .72, 'eae4d8'), (1.03, .67, 'f0ebe0')], 8)
    box(0, .60, .560, .66, .34, .035, '8a6a2c')
    box(0, .60, .575, .60, .28, .030, 'e8c46a')


def name_sign():
    """구청 이름 간판의 틀과 네 칸. 원점은 현관 위 옥상 바닥, 칸의 한가운데는 y 2.18."""
    for x in (-2.45, -.0, 2.45):
        box(x, 1.02, -.10, .09, 2.04, .09, INK)
        face([(x-.03, .02, -.95), (x+.03, .02, -.95), (x+.03, 2.0, -.16), (x-.03, 2.0, -.16)], INK)
    for y in (1.62, 2.72):
        box(0, y, -.10, 6.10, .08, .07, INK)
    for i in range(4):
        x = -2.37+1.58*i
        box(x, 2.18, -.012, 1.50, 1.50, .10, '2f6f80')
        box(x, 2.18, .012, 1.40, 1.40, .10, CREAM)


def rod():
    """현수막 봉 (길이 1)"""
    n = 8
    ring = [[(x, .5*.08*cos(tau*k/n), .5*.08*sin(tau*k/n)) for k in range(n)] for x in (-.5, .5)]
    for k in range(n):
        face([ring[0][k-1], ring[1][k-1], ring[1][k], ring[0][k]], 'a8b4ba', .80+.28*cos(tau*(k-.5)/n))
    for r in ring:
        face(r, 'c9d2d6')
    for x in (-.5, .5):
        box(x, 0, 0, .016, .13, .13, GOLD)


def balloon(colours):
    """세로 줄무늬 애드벌룬. 반지름 1, 아래 주둥이와 고리."""
    n, m = 24, 14
    def at(i, k):
        v = pi*i/m
        r = sin(v)*(1.+.05*cos(v))
        y = -cos(v)*1.04
        if i <= 2:
            y -= (.10, .07, .02)[i]
            r = (.10, .24, r)[i] if i < 2 else r
        return (r*cos(tau*k/n), y, r*sin(tau*k/n))
    for i in range(m):
        for k in range(n):
            c = colours[(k//3) % len(colours)]
            quad = [at(i, k), at(i, k+1), at(i+1, k+1), at(i+1, k)]
            y = sum(p[1] for p in quad)/4
            side = sin(tau*(k+.5)/n)
            face(quad if i < m-1 else quad[:3], c, .86+.16*y+.09*side)
    face([(.10*cos(tau*k/12), -1.14, .10*sin(tau*k/12)) for k in range(12)], INK)
    box(0, -1.20, 0, .13, .14, .13, INK)
    for a in range(4):
        x, z = cos(tau*(a+.5)/4)*.24, sin(tau*(a+.5)/4)*.24
        face([(x-.012, -1.02, z), (x+.012, -1.02, z), (.012, -1.42, 0), (-.012, -1.42, 0)], INK)


def pole():
    turned([(0, .16, INK), (.10, .16, INK), (.14, .062, 'c9d2d6'), (4.6, .040, 'e3e9ec'), (4.62, .085, GOLD), (4.70, .105, GOLD), (4.79, .06, GOLD), (4.82, .01, GOLD)], 10)


def door_leaf():
    """현관 여닫이문 한 짝. 경첩이 원점이고 +X로 뻗는다. 앞뒤가 같아서 돌려 쓰면 반대쪽 문이 된다."""
    w, h = 1.06, 1.64
    for x in (.04, w-.04):
        box(x, h/2, 0, .08, h, .06, '3c5467')
    for y, t in ((.07, .14), (h-.05, .10), (.70, .05)):
        box(w/2, y, 0, w, t, .056, '3c5467')
    for s in (1, -1):
        def pane(points, c):
            quad = [(x, y, .012*s+(.004*s if c != '8fc0d6' else 0)) for x, y in points]
            face(quad if s > 0 else quad[::-1], c)
        pane([(.08, .14), (w-.08, .14), (w-.08, h-.10), (.08, h-.10)], '8fc0d6')
        for a, b in ((.16, .12), (.34, .05)):       # 유리에 비친 빛
            pane([(.08+a, .74), (.08+a+b, .74), (.08+a+b+.34, h-.12), (.08+a+.34, h-.12)], 'b9dfe9')
        box(w-.17, .84, .062*s, .036, .62, .036, 'f2e7cf')
        for y in (.60, 1.08):
            box(w-.17, y, .035*s, .03, .03, .05, 'c8b88f')


def hall():
    """문이 열리면 보이는 로비. 얇은 그림 한 장이다. 원점은 문턱 한가운데."""
    def flat(points, c, z):
        face([(x, y, z*.004) for x, y in points], c)
    flat([(-1.08, 0), (1.08, 0), (1.08, 1.66), (-1.08, 1.66)], 'e8d3a6', 0)
    flat([(-1.08, 0), (1.08, 0), (.74, .42), (-.74, .42)], 'a98a63', 1)
    flat([(-1.08, 0), (-.74, .42), (-.74, 1.34), (-1.08, 1.66)], 'cfb588', 1)
    flat([(1.08, 0), (1.08, 1.66), (.74, 1.34), (.74, .42)], 'cfb588', 1)
    flat([(-1.08, 1.66), (-.74, 1.34), (.74, 1.34), (1.08, 1.66)], 'c2a878', 1)
    flat([(-.46, 1.56), (-.34, 1.42), (.34, 1.42), (.46, 1.56)], 'fffbe6', 2)
    flat([(-.20, .42), (.20, .42), (.20, 1.12), (-.20, 1.12)], '7c5a3c', 2)
    flat([(-.17, .42), (-.01, .42), (-.01, 1.09), (-.17, 1.09)], 'a57a51', 3)
    flat([(.01, .42), (.17, .42), (.17, 1.09), (.01, 1.09)], 'a57a51', 3)
    flat([(.30, .24), (.86, .24), (.80, .62), (.34, .62)], '86583a', 4)
    flat([(.27, .60), (.89, .60), (.87, .67), (.31, .67)], 'd39a60', 5)
    flat([(-.82, .20), (-.58, .20), (-.55, .44), (-.85, .44)], 'c9694f', 4)
    for x, y, r, c in ((-.70, .62, .20, '4f9a4a'), (-.78, .74, .13, '68b257'), (-.61, .78, .12, '7cc464')):
        flat([(x+r*cos(tau*k/10), y+r*sin(tau*k/10)) for k in range(10)], c, 5)
    for x in (-1.05, 1.05):
        flat([(x-.03, 0), (x+.03, 0), (x+.03, 1.66), (x-.03, 1.66)], '31424f', 6)
    flat([(-1.08, 1.60), (1.08, 1.60), (1.08, 1.66), (-1.08, 1.66)], '31424f', 6)


def door_mat():
    box(0, .012, 0, 2.05, .024, .74, 'a8412f')
    box(0, .020, 0, 1.85, .024, .56, 'c65a43')


def topiary():
    """현관 양옆의 둥근 나무 화분"""
    turned([(0, .20, '9c5334'), (.06, .21, 'ab5e3b'), (.34, .27, 'b96843'), (.35, .31, 'c4744d'), (.42, .31, 'c4744d')], 10)
    turned([(.40, .27, '6b4a30'), (.43, .26, '7b5737')], 10)
    turned([(.40, .035, '8a5a35'), (.80, .035, '8a5a35')], 6)
    rows = []
    for i in range(7):
        a = pi*(i+.35)/7.7-pi/2
        rows.append((.98+.33*sin(a), .33*cos(a), ('3f7432', '488138', '528e3e', '5d9b45', '69a84d', '75b456', '80bf60')[i]))
    turned(rows, 12)


PIECES = {'DoorLeaf': door_leaf, 'Hall': hall, 'DoorMat': door_mat, 'Topiary': topiary, 'SignBoard': sign_board, 'Hinge': hinge, 'Plinth': plinth, 'NameSign': name_sign, 'Rod': rod,
          'BalloonA': lambda: balloon(['e8483c', 'fff6e4']), 'BalloonB': lambda: balloon(['2f86c9', 'ffd24a']), 'Pole': pole}

if __name__ == '__main__':
    for name, build in PIECES.items():
        build()
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/park/plaza_looks.glb')
    print({k: len(v[1])//3 for k, v in glb.parts.items()})
