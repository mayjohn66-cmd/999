"""동물 동료가 뒤지는 새 소품 셋: 분수대(수달), 우체통과 버스 표지판(여우).
광장 건물과 같은 정점 색 저폴리라서 같은 재질을 쓴다. 분수의 물은 게임이 그린다(scripts/plaza_fountain.gd).
  python3 tools/build_search_props.py"""
from math import cos, sin, pi, sqrt, tau
from pathlib import Path

import glb_kit as glb

LIGHT = (-.42, .80, .43)
name = 'Body'


def tone(points):
    """면이 빛을 받는 만큼 밝게 (햇빛은 앞 왼쪽 위에서 온다)"""
    n = [0., 0., 0.]
    for k in range(len(points)):
        a, b = points[k], points[(k+1) % len(points)]
        n[0] += (a[1]-b[1])*(a[2]+b[2])
        n[1] += (a[2]-b[2])*(a[0]+b[0])
        n[2] += (a[0]-b[0])*(a[1]+b[1])
    long = sqrt(sum(v*v for v in n)) or 1.
    return .80+.30*max(-.35, sum(v*l for v, l in zip(n, LIGHT))/long)


def face(points, c, k=1.):
    glb.face(name, points, glb.scale(glb.rgb(c), k*tone(points)))


def flat(points, c, k=1.):
    glb.face(name, points, glb.scale(glb.rgb(c), k))


def lathe(rows, n=16, phase=0.):
    """(반지름, 높이, 색) 점을 이어 돌린 면. 바깥이 앞면이 되게 아래에서 위로 적는다."""
    for (r0, y0, _), (r1, y1, c) in zip(rows, rows[1:]):
        for k in range(n):
            a, b = (tau*(k+phase)/n, tau*(k+1+phase)/n)
            quad = [(r0*cos(b), y0, r0*sin(b)), (r0*cos(a), y0, r0*sin(a)), (r1*cos(a), y1, r1*sin(a)), (r1*cos(b), y1, r1*sin(b))]
            face([p for i, p in enumerate(quad) if i == 0 or p != quad[i-1]], c)


def block(x, y, z, w, h, d, c, edge=.0):
    """모서리를 살짝 깎은 상자"""
    e = edge or .0001
    a, b, k = w/2, h/2, d/2
    ring = lambda q, ex: [(x-a+ex, y+q, z+k), (x+a-ex, y+q, z+k), (x+a, y+q, z+k-ex), (x+a, y+q, z-k+ex),
                          (x+a-ex, y+q, z-k), (x-a+ex, y+q, z-k), (x-a, y+q, z-k+ex), (x-a, y+q, z+k-ex)]
    low, high = ring(-b, e), ring(b-e, e)
    top = [(x+(p[0]-x)*(1-e/a), y+b, z+(p[2]-z)*(1-e/k)) for p in high]
    for lo, hi in ((low, high), (high, top)):
        for i in range(8):
            j = (i+1) % 8
            face([lo[i], lo[j], hi[j], hi[i]], c)
    face(top, c)


def disc(x, y, z, r, c, n=14, k=1.):
    """앞(+Z)을 보는 동그라미"""
    flat([(x+r*cos(tau*i/n), y+r*sin(tau*i/n), z) for i in range(n)], c, k)


def panel(x, y, z, w, h, c, k=1., r=0.):
    """앞을 보는 (모서리가 둥근) 판"""
    if r <= 0:
        flat([(x-w/2, y-h/2, z), (x+w/2, y-h/2, z), (x+w/2, y+h/2, z), (x-w/2, y+h/2, z)], c, k)
        return
    pts = []
    for sx, sy, a0 in ((1, -1, -pi/2), (1, 1, 0), (-1, 1, pi/2), (-1, -1, pi)):
        for i in range(4):
            a = a0+pi/2*i/3
            pts.append((x+sx*(w/2-r)+r*cos(a), y+sy*(h/2-r)+r*sin(a), z))
    flat(pts, c, k)


def fountain():
    s = ('b9b0a1', 'cbc3b4', 'ddd6c8', 'e8e2d5')
    lathe([(1.26, 0, s[0]), (1.26, .05, s[0]), (1.16, .07, s[1]), (1.10, .32, s[1]), (1.20, .37, s[2]), (1.22, .43, s[2]), (1.18, .47, s[3]),
           (.98, .47, s[3]), (.96, .44, s[1]), (.96, .20, 'a9c9c8'), (0, .20, '9fd0d2')], 20)
    lathe([(.30, .20, s[0]), (.30, .30, s[1]), (.20, .34, s[2]), (.13, .42, s[1]), (.11, .66, s[2]), (.15, .74, s[2]), (.12, .79, s[1]), (.20, .84, s[2]),
           (.46, .95, s[1]), (.52, 1.00, s[2]), (.52, 1.04, s[3]), (.45, 1.04, s[3]), (.43, .98, 'a9c9c8'), (0, .96, '9fd0d2')], 16)
    lathe([(.09, .96, s[1]), (.06, 1.03, s[1]), (.05, 1.18, s[2]), (.10, 1.22, s[2]), (.06, 1.25, s[1]), (.10, 1.30, 'e6c36a'), (.11, 1.35, 'f0d080'), (.08, 1.41, 'f6dc98'), (0, 1.43, 'f9e4ac')], 12)
    # 물밑에 가라앉은 행운의 동전
    for i, (a, r) in enumerate(((.3, .55), (1.1, .78), (1.7, .46), (2.3, .70), (3.0, .84), (3.5, .52), (4.2, .74), (4.9, .60), (5.5, .82), (6.0, .44))):
        x, z = r*cos(a), r*sin(a)
        glb.face(name, [(x+.045*cos(-tau*k/8), .206+.002*(i % 3), z+.045*sin(-tau*k/8)) for k in range(8)], glb.scale(glb.rgb(('f2c14a', 'e0a83a', 'd9dde0')[i % 3]), 1.02))


def mailbox():
    red, dark = 'df4335', 'a92c26'
    block(0, .04, 0, .38, .08, .32, '5b6067', .02)
    block(0, .22, 0, .20, .30, .18, '6d737b', .015)
    block(0, .40, 0, .47, .07, .37, dark, .02)
    block(0, .66, 0, .44, .48, .34, red, .025)
    n, r = 8, .17                                       # 둥근 지붕
    for k in range(n):
        a, b = pi*k/n, pi*(k+1)/n
        za, ya, zb, yb = r*cos(a), .895+.22*sin(a), r*cos(b), .895+.22*sin(b)
        face([(-.22, ya, za), (.22, ya, za), (.22, yb, zb), (-.22, yb, zb)], red)
        face([(.22, .895, 0), (.22, yb, zb), (.22, ya, za)], red)
        face([(-.22, .895, 0), (-.22, ya, za), (-.22, yb, zb)], red)
    block(0, .895, 0, .455, .025, .355, dark, .01)
    block(0, .835, .185, .30, .022, .05, dark, .006)     # 투입구와 챙
    panel(0, .802, .1712, .26, .036, '2b2024')
    panel(0, .575, .1712, .30, .27, dark, 1.05, .02)     # 수거 문
    panel(0, .575, .1722, .28, .25, red, 1.06, .016)
    panel(0, .590, .1732, .19, .125, 'fbf4e4', 1., .012)   # 편지 봉투
    for p, q in (((-.090, .646), (0, .580)), ((.090, .646), (0, .580))):
        sx = .006 if p[0] < 0 else -.006
        flat([(p[0], p[1], .1742), (q[0], q[1]-.008, .1742), (q[0], q[1]+.008, .1742), (p[0]+sx, p[1]+.010, .1742)][::1 if p[0] < 0 else -1], 'c9402f')
    block(.105, .472, .178, .03, .03, .02, 'e9d8a8', .005)


def bus_stop():
    blue, deep, steel = '2f86c9', '1f5f96', '66757f'
    lathe([(.24, 0, 'b3aca0'), (.24, .05, 'b3aca0'), (.20, .09, 'cbc4b7'), (0, .09, 'd6d0c4')], 12)
    lathe([(.036, .08, steel), (.034, 2.36, steel), (.05, 2.37, '8b99a2'), (0, 2.42, '9caab2')], 8)
    block(0, 2.02, .045, .60, .60, .035, deep, .012)
    block(0, 1.60, .045, .60, .17, .030, 'f6f1e4', .008)
    block(0, 1.17, .045, .40, .56, .030, steel, .010)
    for s in (1, -1):                                   # 앞뒤가 같은 표지판
        start = len(glb.parts[name][0])
        z = .064
        panel(0, 2.02, z, .545, .545, 'fbf8ef', 1., .05)
        panel(0, 2.02, z+.001, .505, .505, blue, 1.02, .04)
        panel(0, 2.035, z+.002, .30, .33, 'fdfaf2', 1., .045)       # 버스 앞모습
        panel(0, 2.075, z+.003, .245, .13, deep, 1., .02)
        panel(0, 2.168, z+.003, .16, .024, deep, 1.)
        for x in (-.10, .10):
            disc(x, 1.945, z+.003, .024, 'f3b73e')
            panel(x, 1.855, z+.002, .055, .06, 'fdfaf2', 1., .012)
            panel(x*1.68, 2.06, z+.002, .025, .10, 'fdfaf2', 1., .010)
        for i, w in enumerate((.10, .16, .08, .12)):               # 정류장 이름과 노선표는 글자 대신 줄로
            panel(-.19+(0, .15, .29, .40)[i], 1.60, z-.003, w*.8, .045, '3a4656', 1., .012)
        panel(0, 1.17, z-.003, .35, .50, 'fbf6e6', 1., .015)
        panel(0, 1.375, z-.002, .30, .055, blue, 1., .012)
        for i in range(6):
            y = 1.30-.058*i
            panel(-.115, y, z-.002, .055, .030, ('e2533f', '3f9a5a', '2f86c9')[i % 3], 1., .008)
            panel(.035, y, z-.002, (.19, .15, .20, .13, .18, .16)[i], .014, '8d97a1')
        if s < 0:                                         # 뒤쪽 면으로 돌려 놓는다
            verts = glb.parts[name][0]
            for i in range(start, len(verts)):
                (x, y, zz), c = verts[i]
                verts[i] = ((-x, y, .09-zz), c)


if __name__ == '__main__':
    out = Path(__file__).resolve().parents[1]/'assets/models/park'
    for key, build in (('fountain', fountain), ('mailbox', mailbox), ('bus_stop', bus_stop)):
        glb.parts.clear()
        build()
        glb.export(out/f'park_{key}.glb')
        print(key, len(glb.parts[name][1])//3)
