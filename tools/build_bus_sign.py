"""버스정류장 옆에 서는 버스 표지판. 광장 건물과 같은 정점 색 저폴리라서 같은 재질을 쓴다.
  python3 tools/build_bus_sign.py"""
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


def bus_sign():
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
    bus_sign()
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/park/park_bus_sign.glb')
