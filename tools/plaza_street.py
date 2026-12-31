"""광장 둘레의 거리 (v5.5 지도 다듬기). build_plaza.py가 불러서 gupo_plaza.glb에 함께 굽는다.

  Shops   큰길 건너 남쪽 상점 여덟 곳과 정류장 (간판 글자는 scripts/plaza_street.gd가 붙인다)
  Market  서쪽 장터 가판의 물건과 차양 술
  Blooms  화단 가장자리의 꽃
  Edge    광장 끝 산울타리, 주차장 차단기, 횡단 앞 점자블록
  Stand   북동쪽의 3단 잔디 스탠드. 가운데 계단으로 올라가 광장을 내려다본다

사람이 걷는 바닥 지도(build_walkmap.py)는 이 가운데 Stand만 읽는다. 나머지는 걸어서 닿는 곳에 놓지 않는다.
"""
from math import cos, sin, pi, tau
from random import Random

import glb_kit as glb
from facet import baked, baked_box, part

INK = '344654'
CREAM = 'fff3dc'
FRONT = 30.3                      # 상점 앞면
SHOP_W = 6.25


class Pen:
    def __init__(self, group, seed):
        self.group = group
        self.rand = Random(seed)

    def face(self, points, color):
        glb.face(self.group, points, glb.rgb(color) if isinstance(color, str) else color, False)

    def box(self, x, y, z, w, h, d, c):
        glb.box(self.group, (x, y, z), (w, h, d), c, False)

    def front(self, x0, x1, y0, y1, z, c):
        self.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], c)

    def plane(self, x, y, z, w, d, c):
        self.face([(x-w/2, y, z-d/2), (x+w/2, y, z-d/2), (x+w/2, y, z+d/2), (x-w/2, y, z+d/2)], c)

    def post(self, x, z, y0, y1, r0, r1, c, n=8):
        def ring(y, r):
            return [(x+r*cos(k*tau/n), y, z+r*sin(k*tau/n)) for k in range(n)]
        top, base = ring(y1, r1), ring(y0, r0)
        self.face(top, glb.scale(glb.rgb(c), 1.08))
        for k in range(n):
            self.face([base[k-1], base[k], top[k], top[k-1]], glb.scale(glb.rgb(c), .88+.14*sin(k*tau/n+2.)))

    def blob(self, x, y, z, w, h, d, c, n=7, rings=4, turn=0.):
        col = glb.rgb(c)

        def pt(j, k):
            a = j*pi/rings-pi/2
            b = (k+.38*(j % 2))*tau/n
            u, v = w*cos(a)*cos(b), d*cos(a)*sin(b)
            return (x+u*cos(turn)-v*sin(turn), y+h*sin(a), z+u*sin(turn)+v*cos(turn))
        for j in range(rings):
            for k in range(n):
                shade = .93+.17*sin(pi*(j+.5)/rings-pi/2)-.05*cos(tau*k/n)
                quad = [pt(j, k), pt(j, k+1), pt(j+1, k+1), pt(j+1, k)]
                for tri in [quad[:3], quad[2:]+quad[:1]]:
                    if len(set(tri)) == 3:
                        self.face(tri, glb.scale(col, shade*self.rand.uniform(.975, 1.03)))


# ---------------------------------------------------------------------------
# 상점가
# ---------------------------------------------------------------------------
def awning(pen, x0, x1, base, tint):
    """비스듬한 줄무늬 차양과 앞에 늘어진 둥근 술"""
    n = max(6, round((x1-x0)/.56)//2*2+1)
    step = (x1-x0)/n
    back, lip = FRONT-.02, FRONT-1.12
    for i in range(n):
        a, b = x0+i*step, x0+(i+1)*step
        c = tint if i % 2 == 0 else CREAM
        pen.face([(a, base+.50, back), (b, base+.50, back), (b, base, lip), (a, base, lip)], glb.scale(glb.rgb(c), 1.03))
        drop = [(a, base, lip), (b, base, lip), (b, base-.17, lip)]
        for k in range(1, 4):
            t = k*pi/4
            drop.append(((a+b)/2+step/2*cos(t), base-.17-.13*sin(t), lip))
        drop.append((a, base-.17, lip))
        pen.face(drop, glb.scale(glb.rgb(c), .92))
    for x in (x0, x1):
        pen.face([(x, base+.50, back), (x, base, lip), (x, base, back)], glb.scale(glb.rgb(tint), .74))
    pen.face([(x0, base-.02, back), (x1, base-.02, back), (x1, base-.02, lip), (x0, base-.02, lip)], '4d5560')


def window(pen, cx, y0, y1, w, trim, curtain, pots=None):
    z = FRONT
    pen.box(cx, (y0+y1)/2, z-.02, w+.20, y1-y0+.20, .16, trim)
    pen.front(cx-w/2, cx+w/2, y0, y1, z-.115, '5f8ba3')
    pen.front(cx-w/2, cx+w/2, y1-(y1-y0)*.22, y1, z-.118, '48708a')
    if curtain:
        for s in (-1, 1):
            a, b = cx+s*w/2, cx+s*w*.20
            pen.face([(a, y0, z-.121), (a, y1, z-.121), (b, y1, z-.121), (cx+s*w*.34, y0, z-.121)], curtain)
    else:
        a, h = cx-w*.30, y1-y0
        pen.face([(a, y0+.06*h, z-.121), (a+w*.16, y0+.06*h, z-.121), (a+w*.52, y0+.80*h, z-.121), (a+w*.36, y0+.80*h, z-.121)], '86b0c4')
    pen.box(cx, (y0+y1)/2, z-.125, .055, y1-y0, .03, trim)
    pen.box(cx, y0-.13, z-.12, w+.34, .09, .30, trim)
    if pots:
        pen.box(cx, y0+.01, z-.24, w*.92, .17, .20, 'b5673f')
        for i in range(5):
            pen.blob(cx-w*.36+i*w*.18, y0+.17, z-.25, .13, .12, .12, '6f9f42', 6, 3)
            pen.blob(cx-w*.36+i*w*.18+.03, y0+.27, z-.30, .055, .05, .055, pots, 5, 3)


def shelf_books(pen, x0, x1, y):
    x = x0
    while x < x1-.06:
        w = pen.rand.uniform(.055, .10)
        h = pen.rand.uniform(.30, .43)
        pen.front(x, x+w-.012, y, y+h, FRONT-.072, pen.rand.choice(['d9574a', 'f0b43c', '4c8fb8', '68a35a', 'f3ead2', '8a6bb0', 'e8895a']))
        x += w


def shelf_dots(pen, x0, x1, y, r, colors, squash=1.):
    n = max(2, int((x1-x0)/(2.3*r)))
    for i in range(n):
        x = x0+(i+.5)*(x1-x0)/n
        pts = [(x+r*cos(k*tau/8), y+r*squash+r*squash*sin(k*tau/8), FRONT-.072) for k in range(8)]
        pen.face(pts, colors[i % len(colors)])


def shop(pen, k, h, wall, trim, tint, door, frame, goods, curtains):
    x1 = 25-k*SHOP_W
    x0 = x1-SHOP_W
    cx = (x0+x1)/2
    z = FRONT
    pen.box(cx, h/2-.4, z+3.5, SHOP_W-.05, h+.8, 7., wall)
    for x in (x0+.16, x1-.16):
        pen.box(x, h/2, z-.03, .278, h, .20, trim)               # 벽 옆면보다 4mm 밖으로
    pen.box(cx, h-.08, z+3.36, SHOP_W+.08, .30, 7.22, trim)
    pen.box(cx, h-.29, z-.10, SHOP_W+.02, .10, .22, tint)
    # 유리 진열장: 안쪽 벽, 선반과 물건, 문
    left, right = x0+.34, x1-.34
    pen.front(left, right, .15, 2.62, z-.02, 'f1d8a8')
    pen.front(left, right, .15, .95, z-.025, 'd5b27c')
    pen.front(left, right, 2.18, 2.62, z-.03, 'fbeac4')
    dx0 = right-1.32 if door > 0 else left+.12
    wx0, wx1 = (left+.10, dx0-.12) if door > 0 else (dx0+1.32, right-.10)
    for y in (.98, 1.62):
        pen.box((wx0+wx1)/2, y-.03, z-.055, wx1-wx0, .055, .05, 'a9794a')
    for y in (.98, 1.62):
        if goods == 'book':
            shelf_books(pen, wx0+.04, wx1-.02, y)
        elif goods == 'flower':
            shelf_dots(pen, wx0+.05, wx1-.05, y, .15, ['ff8f9c', 'fff3dc', 'ffd257', 'c39bf0'])
        elif goods == 'cup':
            shelf_dots(pen, wx0+.05, wx1-.05, y, .12, ['ffffff', 'e4c9a2', '8b5a3a'])
        elif goods == 'bread':
            shelf_dots(pen, wx0+.05, wx1-.05, y, .165, ['c98742', 'e2a95a', 'b8702f'], .72)
        elif goods == 'bowl':
            shelf_dots(pen, wx0+.05, wx1-.05, y, .15, ['f7f3e8', 'd9574a', 'f7f3e8', '4c8fb8'], .55)
        elif goods == 'box':
            shelf_books(pen, wx0+.04, wx1-.02, y)
        elif goods == 'toy':
            shelf_dots(pen, wx0+.05, wx1-.05, y, .13, ['f0b43c', 'd9574a', '4c8fb8', '68a35a', 'ff8f9c'])
        elif goods == 'paper' and y < 1.2:
            for i in range(6):
                a = wx0+.08+i*(wx1-wx0-.1)/6
                for row in range(3):
                    pen.front(a, a+.36, .72+row*.60, 1.20+row*.60, z-.073, ['fffdf4', 'fff3c9', 'e9f4fb'][(i+row) % 3])
                    pen.front(a+.05, a+.31, 1.06+row*.60, 1.12+row*.60, z-.076, 'd9574a')
    # 창틀과 문
    for x in (wx0, (wx0+wx1)/2, wx1):
        pen.box(x, 1.38, z-.10, .075, 2.0, .07, frame)
    for y in (.42, 2.36):
        pen.box((wx0+wx1)/2, y, z-.10, wx1-wx0+.07, .09, .08, frame)
    pen.box((wx0+wx1)/2, .27, z-.12, wx1-wx0+.10, .26, .20, glb_hex(wall, .82))
    span = wx1-wx0
    for at, wide in ((.10, .13), (.27, .05)):
        a = wx0+at*span
        pen.face([(a, .55, z-.092), (a+wide*span, .55, z-.092), (a+wide*span+.62, 2.22, z-.092), (a+.62, 2.22, z-.092)], 'fff8e6')
    dcx = dx0+.60
    pen.box(dcx, 1.27, z-.08, 1.24, 2.26, .10, frame)
    pen.front(dcx-.50, dcx+.50, .34, 2.28, z-.135, '9cc4d2')
    pen.face([(dcx-.34, .46, z-.138), (dcx-.12, .46, z-.138), (dcx+.40, 2.16, z-.138), (dcx+.18, 2.16, z-.138)], 'd6ecf2')
    pen.box(dcx-.36*door, 1.22, z-.17, .06, .52, .05, 'f2c14b')
    pen.box(dcx, .10, z-.42, 1.30, .14, .78, 'b9ab97')
    awning(pen, x0+.20, x1-.20, 2.50, tint)
    # 간판 틀과 그 위의 작은 등 셋
    pen.box(cx, 3.44, z-.09, SHOP_W-.62, .84, .20, INK)
    pen.box(cx, 3.44, z-.12, SHOP_W-.74, .72, .18, frame)
    for i in (-1, 0, 1):
        pen.box(cx+i*1.75, 3.98, z-.24, .045, .05, .42, INK)
        pen.post(cx+i*1.75, z-.45, 3.82, 3.99, .15, .06, INK, 6)
        pen.post(cx+i*1.75, z-.45, 3.79, 3.83, .11, .12, 'fff0b8', 6)
    # 위층
    floors = max(1, round((h-4.15)/2.0))
    pitch = (h-.45-4.15)/floors
    for f in range(floors):
        y0 = 4.15+f*pitch+.38
        for i in (-1, 0, 1):
            pots = pen.rand.choice([None, None, 'ff8f9c', 'ffd257']) if f == 0 else None
            window(pen, cx+i*1.78, y0, y0+min(1.22, pitch-.62), 1.12, trim, curtains if (i+f+k) % 3 else None, pots)
        if f:
            pen.box(cx, 4.15+f*pitch, z-.04, SHOP_W-.5, .07, .12, trim)
    # 옥상: 물탱크, 실외기, 안테나, 빨래
    top = h+.07
    style = k % 4
    if style in (0, 2):
        tx = cx+(1.5 if style else -1.4)
        for a, b in ((-.42, .9), (.42, .9), (-.42, 1.7), (.42, 1.7)):
            pen.box(tx+a, top+.24, z+b, .09, .48, .09, INK)
        pen.post(tx, z+1.3, top+.46, top+1.42, .70, .70, 'f4c64e' if style else '6db3d9', 10)
        pen.post(tx, z+1.3, top+1.42, top+1.60, .72, .30, 'ffe08a' if style else 'a5d6ee', 10)
    if style in (1, 3):
        for i in range(2):
            ax = cx-1.6+i*1.15
            pen.box(ax, top+.38, z+.8, .92, .74, .5, 'e9ecec')
            pen.post(ax-.08, z+.54, top+.36, top+.40, .01, .01, INK, 5)
            pts = [(ax-.08+.27*cos(q*tau/9), top+.40+.27*sin(q*tau/9), z+.545) for q in range(9)]
            pen.face(pts, '6e7f8a')
    if style == 3:
        for a in (.4, 2.6):
            pen.box(cx+a, top+.62, z+.9, .06, 1.24, .06, INK)
        pen.box(cx+1.5, top+1.18, z+.9, 2.2, .03, .03, INK)
        for i, c in enumerate(['fffdf4', 'ff8f9c', '6db3d9', 'ffd257']):
            pen.front(cx+.56+i*.50, cx+.98+i*.50, top+.50+.10*(i % 2), top+1.17, z+.9, c)
    if style == 0:
        pen.box(cx+1.7, top+.9, z+1., .05, 1.8, .05, INK)
        for i in range(3):
            pen.box(cx+1.7, top+1.25+i*.22, z+1., .9-.2*i, .035, .035, INK)
    return cx


def glb_hex(code, k):
    return ''.join('%02x' % int(v) for v in glb.scale(glb.rgb(code), k))


def potted(pen, x, y, z, r, leaf, bloom=None):
    pen.post(x, z, y, y+r*1.5, r*.72, r, 'c26f45', 8)
    pen.post(x, z, y+r*1.35, y+r*1.62, r*1.08, r*1.08, 'd98a5c', 8)
    pen.blob(x, y+r*2.35, z, r*1.12, r*1.05, r*1.12, leaf, 7, 4)
    if bloom:
        for i in range(6):
            a = i*tau/6+.4
            pen.blob(x+r*.72*cos(a), y+r*(2.75+.35*(i % 2)), z+r*.72*sin(a), r*.30, r*.27, r*.30, bloom, 5, 3)


def shops():
    pen = Pen('Shops', 88)
    rows = [
        # 높이, 벽, 테두리, 차양, 문 쪽, 창틀, 물건, 커튼
        (8.3, 'd9b18f', 'f3e3cb', '3f7fa6', 1, '5b4334', 'book', 'fff3dc'),      # 서점
        (6.3, 'f4e6cf', 'ffffff', 'ef7d8e', -1, 'ffffff', 'flower', 'ffd3d8'),    # 꽃집
        (8.6, '8fb7bd', 'e9f1ee', '7a4b32', 1, '4a3428', 'cup', 'f7ead2'),       # 커피
        (6.5, 'f2d3a4', 'fff3dc', 'e08a35', -1, '7b4a26', 'bread', 'fff3dc'),     # 빵집
        (9.0, 'c98a72', 'f3dfcb', 'c9402f', 1, '6e3a26', 'bowl', 'f6e2c0'),      # 국수
        (6.4, 'e4ece6', 'ffffff', '3f9d6c', -1, 'ffffff', 'box', 'd6efe0'),       # 약국
        (8.0, 'a9c4dc', 'eef4f8', 'f0b032', 1, '39597a', 'toy', 'fff3c9'),       # 문방구
        (6.7, 'd8cdb8', 'f7efe0', '6a5aa8', -1, '4c4468', 'paper', 'e6e0f4'),     # 부동산
    ]
    at = [shop(pen, k, *row) for k, row in enumerate(rows)]
    z = 28.75
    y = .15
    # 서점: 길에 내놓은 책 매대
    x = at[0]+.9
    pen.box(x, y+.42, z, 1.9, .10, .72, 'b98a58')
    for a in (-.82, .82):
        pen.box(x+a, y+.20, z, .10, .40, .60, '8a6440')
    for i in range(9):
        c = pen.rand.choice(['d9574a', 'f0b43c', '4c8fb8', '68a35a', 'f3ead2', '8a6bb0'])
        pen.box(x-.76+i*.19, y+.60, z+pen.rand.uniform(-.08, .08), .15, .26, .42, c)
    # 꽃집: 꽃 양동이가 두 줄
    for i in range(9):
        c = ['ff8f9c', 'ffd257', 'c39bf0', 'fffbea', 'ff7a5c'][i % 5]
        row = i % 2
        potted(pen, at[1]-2.0+i*.50, y+.0+.30*row, z+.10+.48*row, .20, '6f9f42', c)
    pen.box(at[1], y+.14, z+.62, 4.4, .28, .46, 'b98a58')
    # 커피: 파라솔 탁자 둘
    for a, c in ((-1.45, 'f7f0df'), (1.35, 'b86a44')):
        x = at[2]+a
        pen.post(x, z-.45, y, y+.06, .34, .34, INK, 10)
        pen.post(x, z-.45, y, y+2.3, .035, .035, 'f3ead2', 6)
        pen.post(x, z-.45, y+.70, y+.76, .46, .46, 'e2b67c', 12)
        for k in range(8):
            t0, t1 = k*tau/8, (k+1)*tau/8
            pen.face([(x, y+2.46, z-.45), (x+1.12*cos(t0), y+1.98, z-.45+1.12*sin(t0)), (x+1.12*cos(t1), y+1.98, z-.45+1.12*sin(t1))],
                     glb.scale(glb.rgb(c if k % 2 else CREAM), .94+.08*sin(t0)))
        for s in (-1, 1):
            pen.post(x+s*.72, z-.45, y, y+.44, .05, .05, INK, 5)
            pen.post(x+s*.72, z-.45, y+.42, y+.49, .22, .22, '6db3a4', 9)
    # 빵집: 바구니에 담은 빵과 칠판
    x = at[3]-1.1
    pen.box(x, y+.44, z, 1.9, .09, .74, 'c99a62')
    for a in (-.84, .84):
        pen.box(x+a, y+.21, z, .09, .42, .64, '8a6440')
    for i in range(3):
        bx = x-.62+i*.62
        pen.post(bx, z, y+.48, y+.64, .22, .28, 'b07b45', 9)
        for j in range(5):
            a = j*tau/5+i
            pen.blob(bx+.12*cos(a), y+.70+.03*(j % 2), z+.12*sin(a), .13, .075, .085, ['d9953f', 'c67f35', 'e8b468'][i], 7, 4, a)
    for s in (-1, 1):
        zz = z-.35
        pen.face([(at[3]+1.35-.36, y, zz+s*.22), (at[3]+1.35+.36, y, zz+s*.22), (at[3]+1.35+.30, y+1.0, zz), (at[3]+1.35-.30, y+1.0, zz)], '7b4a26' if s > 0 else '3c4a44')
    pen.face([(at[3]+1.10, y+.30, z-.52), (at[3]+1.60, y+.30, z-.52), (at[3]+1.57, y+.36, z-.51), (at[3]+1.13, y+.36, z-.51)], CREAM)
    pen.face([(at[3]+1.14, y+.48, z-.485), (at[3]+1.56, y+.48, z-.485), (at[3]+1.53, y+.72, z-.43), (at[3]+1.17, y+.72, z-.43)], 'e2a95a')
    # 국수: 큰 솥과 빨간 의자
    x = at[4]-1.3
    pen.box(x, y+.34, z+.10, .95, .68, .80, '8d8f92')
    pen.post(x, z+.10, y+.66, y+.92, .40, .44, 'c7ccd0', 12)
    pen.post(x, z+.10, y+.90, y+.94, .38, .38, 'fff3dc', 12)
    for i in range(3):
        pen.post(at[4]+.2+i*.62, z-.05-.25*(i % 2), y, y+.44, .19, .15, 'd8453a', 8)
        pen.post(at[4]+.2+i*.62, z-.05-.25*(i % 2), y+.44, y+.50, .21, .21, 'ef6152', 10)
    # 약국: 화분과 앉을 자리, 초록 십자 간판
    potted(pen, at[5]-2.2, y, z+.3, .30, '4f9a58')
    potted(pen, at[5]+2.3, y, z+.3, .30, '4f9a58')
    pen.box(at[5]+.2, y+.40, z+.1, 1.8, .09, .44, 'e2b67c')
    for a in (-.75, .75):
        pen.box(at[5]+.2+a, y+.19, z+.1, .10, .38, .38, INK)
    cz = z+.72
    pen.box(at[5]-2.62, 4.7, cz, .14, 1.1, .36, '3f9d6c')
    pen.box(at[5]-2.62, 4.7, cz, .16, .36, 1.1, '3f9d6c')
    # 문방구: 알록달록 뽑기 기계 네 대
    for i, c in enumerate(['e8503f', 'f4c64e', '4c9fd0', '68b35a']):
        x = at[6]-1.75+i*.62
        pen.box(x, y+.36, z+.25, .50, .72, .44, c)
        pen.box(x, y+.98, z+.25, .48, .52, .42, 'dff0f6')
        for j in range(7):
            pen.blob(x-.15+.10*(j % 4), y+.80+.13*(j//4), z+.10, .065, .065, .05, ['ff8f9c', 'ffd257', '6db3d9', '8ed07a'][(i+j) % 4], 6, 3)
        pen.box(x, y+1.28, z+.25, .52, .10, .46, c)
        pen.box(x+.05, y+.42, z+.02, .16, .16, .05, CREAM)
    # 부동산: 화분 둘
    for a in (-2.1, 2.2):
        potted(pen, at[7]+a, y, z+.25, .34, '5f8f45', 'fffbea')
    # 보도: 줄눈, 가로수 자리, 상점 앞 턱
    for i in range(-20, 21):
        pen.plane(i*1.25, .156, 27.5, .03, 4.4, 'c4b8a3')
    for zz in (26.4, 27.5, 28.6):
        pen.plane(0, .156, zz, 51, .03, 'c4b8a3')
    pen.box(0, .13, 25.22, 51.2, .20, .20, 'efe6d4')
    for x in (18.75, 6.25, -6.25, -18.75):
        pen.plane(x, .161, 26.05, 1.35, 1.10, '9fb961')
        for s in (-1, 1):
            pen.box(x, .18, 26.05+s*.58, 1.47, .10, .08, 'efe6d4')
            pen.box(x+s*.70, .18, 26.05, .08, .10, 1.1, 'efe6d4')
    stop(pen, -12.6, 26.55)


def stop(pen, x, z):
    """버스 정류장. 글자판은 게임에서 붙인다."""
    y = .15
    for a in (-1.7, 1.7):
        for b in (-.05, .95):
            pen.box(x+a, y+1.18, z+b, .09, 2.36, .09, INK)
    pen.box(x, y+2.42, z+.40, 3.9, .13, 1.55, '5eaaa4')
    pen.box(x, y+2.31, z+.40, 3.8, .10, 1.45, 'eaf3ee')
    pen.front(x-1.62, x+1.62, y+.55, y+2.05, z+.96, 'b9dbe4')
    for at, wide in ((-.9, .42), (-.2, .16), (.75, .30)):
        pen.face([(x+at-.35, y+.55, z+.955), (x+at-.35+wide, y+.55, z+.955), (x+at+.35+wide, y+2.05, z+.955), (x+at+.35, y+2.05, z+.955)], 'd9eef3')
    pen.box(x, y+.46, z+.62, 2.9, .08, .42, 'd59a5b')
    for a in (-1.2, 0, 1.2):
        pen.box(x+a, y+.22, z+.62, .08, .44, .34, INK)
    # 길가에 선 표지 기둥
    pen.post(x-2.6, z-.45, y, y+2.75, .05, .05, INK, 7)
    pen.box(x-2.6, y+2.42, z-.45, .92, .92, .09, '2f7fb8')
    pen.box(x-2.6, y+1.62, z-.45, .74, .52, .07, 'fffdf4')


# ---------------------------------------------------------------------------
# 장터
# ---------------------------------------------------------------------------
def crate(pen, x, z, w, d, wood='c08a50'):
    y = 1.005
    pen.box(x, y+.02, z, w, .04, d, 'a06d3c')
    for s in (-1, 1):
        pen.box(x+s*w/2, y+.09, z, .035, .18, d+.035, wood)
        pen.box(x, y+.09, z+s*d/2, w, .18, .035, wood)


def heap(pen, x, z, w, d, r, colors, squash=.92, layers=2):
    y = 1.045+r*squash
    for layer in range(layers):
        nx = max(1, int((w-.04)/(2.*r))-layer)
        nz = max(1, int((d-.04)/(2.*r))-layer)
        for i in range(nx):
            for j in range(nz):
                px = x+(i-(nx-1)/2)*2.02*r+pen.rand.uniform(-.1, .1)*r
                pz = z+(j-(nz-1)/2)*2.02*r+pen.rand.uniform(-.1, .1)*r
                pen.blob(px, y+layer*r*1.42*squash, pz, r, r*squash, r, pen.rand.choice(colors), 7, 4, pen.rand.uniform(0, tau))


def fish(pen, x, y, z, long, back, belly):
    pen.blob(x, y, z, long*.5, .055, .085, back, 7, 4)
    pen.blob(x+.01, y+.012, z+.035, long*.44, .045, .055, belly, 7, 4)
    pen.face([(x-long*.44, y+.02, z), (x-long*.68, y+.03, z-.10), (x-long*.60, y+.03, z), (x-long*.68, y+.03, z+.10)], back)
    pen.blob(x+long*.36, y+.052, z+.03, .017, .014, .017, '22283a', 5, 3)


def market():
    pen = Pen('Market', 61)
    for x in (-18.88, -10.12):
        for z in (3.1, 6.57, 10.04):
            tint = '548f8b' if x < -15 else 'ce8353'
            # 차양 끝 둥근 술 여덟 개씩 네 면
            for side in range(4):
                along_x = side % 2 == 0
                s = 1 if side < 2 else -1
                half = 1.58 if along_x else 1.62
                off = (1.625 if along_x else 1.585)*s
                for i in range(8):
                    a = -half+i*half/4
                    b = a+half/4
                    pale = tuple(v*.42+w*.58 for v, w in zip(glb.rgb(tint), glb.rgb('fff0cf')))
                    c = glb.scale(pale if i % 2 else glb.rgb(tint), 1. if along_x else .93)
                    line = [(a, 2.37), (b, 2.37), (b, 2.28), ((a*.15+b*.85), 2.215), ((a+b)/2, 2.185), ((a*.85+b*.15), 2.215), (a, 2.28)]
                    pen.face([(x+u, v, z+off) if along_x else (x+off, v, z+u) for u, v in line], c)
            # 이름판 받침: 통로 쪽, 동쪽 줄은 광장 쪽에도 (글자는 plaza_street.gd)
            for s in ((1,) if x < -15 else (-1, 1)):
                pen.box(x+s*1.60, 2.70, z, .06, .50, 1.44, INK)
            # 줄에 매단 전구
            pen.box(x, 2.30, z, .02, .22, .02, INK)
            pen.blob(x, 2.14, z, .075, .09, .075, 'ffe79a', 7, 4)
            kind = {(-18.88, 3.1): 'fish', (-18.88, 6.57): 'veg', (-18.88, 10.04): 'flower',
                    (-10.12, 3.1): 'fruit', (-10.12, 6.57): 'cake', (-10.12, 10.04): 'seed'}[(x, z)]
            for k in range(3):
                bz = z-.87+k*.87
                w, d = 1.14, .74
                if kind == 'fish':
                    crate(pen, x, bz, w, d, 'e8f1f4')
                    pen.plane(x, 1.12, bz, w-.03, d-.03, 'eef8fc')
                    for i in range(9):
                        pen.blob(x-.45+.11*i, 1.12, bz+pen.rand.uniform(-.30, .30), .06, .03, .06, 'ffffff', 5, 3)
                    for j in range(3):
                        back, belly = [('4f7596', 'dfe9ee'), ('de6a58', 'f7c5b2'), ('8fa7b3', 'f1f4f3')][k]
                        fish(pen, x+.05*(j % 2), 1.175, bz-.22+j*.22, .74, back, belly)
                elif kind == 'veg':
                    crate(pen, x, bz, w, d)
                    if k == 0:
                        heap(pen, x, bz, w, d, .185, ['b4d46a', 'c6df86', 'a5c95a'])
                    elif k == 1:
                        heap(pen, x, bz, w, d, .115, ['e8553d', 'd8432f', 'ef6a4c'])
                    else:
                        for i in range(6):
                            cz = bz-.29+.116*i
                            pen.blob(x+.08, 1.10+.03*(i % 2), cz, .34, .055, .055, 'f08a3c', 6, 4)
                            pen.blob(x-.34, 1.13+.03*(i % 2), cz, .15, .06, .05, '5f9a45', 6, 3)
                elif kind == 'flower':
                    colors = [['ff8f9c', 'ffb3bb'], ['ffd257', 'ffb44a'], ['c39bf0', 'fffbea']][k]
                    for i in range(3):
                        for j in range(2):
                            px, pz = x-.38+i*.38, bz-.17+j*.36
                            pen.post(px, pz, 1.005, 1.24, .115, .145, '8fb0bd', 8)
                            pen.blob(px, 1.33, pz, .17, .13, .17, '6a9a44', 6, 3)
                            for q in range(5):
                                a = q*tau/5+i
                                pen.blob(px+.10*cos(a), 1.45+.03*(q % 2), pz+.10*sin(a), .062, .055, .062, colors[(q+j) % 2], 6, 3)
                elif kind == 'fruit':
                    crate(pen, x, bz, w, d)
                    if k == 0:
                        heap(pen, x, bz, w, d, .115, ['d8412f', 'e2553d', 'c93a2c'])
                    elif k == 1:
                        heap(pen, x, bz, w, d, .105, ['f7a02f', 'ffb347', 'f08f24'])
                    else:
                        for i in range(3):
                            for j in range(2):
                                pen.blob(x-.36+i*.36, 1.20, bz-.18+j*.36, .185, .175, .185, ['4f8f3f', '3f7d38'][(i+j) % 2], 8, 5)
                elif kind == 'cake':
                    pen.box(x, 1.03, bz, w, .05, d, 'f4e6c8')
                    for i in range(4):
                        for j in range(3):
                            c = [['ffb9c4', 'fff6ea'], ['b7d48a', 'fff6ea'], ['ffe08a', 'e9b98a']][k][(i+j) % 2]
                            pen.blob(x-.42+i*.28, 1.10, bz-.24+j*.24, .115, .065, .10, c, 7, 4)
                else:
                    c, grain = [('c9a46a', 'f4cf5a'), ('b98f58', '5a4a3c'), ('d3b27c', 'e9dcb4')][k]
                    for i in (-1, 1):
                        pen.post(x+i*.27, bz, 1.005, 1.33, .235, .215, c, 9)
                        pen.post(x+i*.27, bz, 1.32, 1.38, .25, .235, glb_hex(c, 1.12), 9)
                        pen.blob(x+i*.27, 1.375, bz, .205, .075, .205, grain, 8, 4)


# ---------------------------------------------------------------------------
# 화단 꽃
# ---------------------------------------------------------------------------
def tulip(pen, x, y, z, color, tall):
    r = pen.rand
    lean = (r.uniform(-.035, .035), r.uniform(-.035, .035))
    pen.box(x, y+tall*.5, z, .018, tall, .018, '5c9440')
    for s in (-1, 1):
        a = r.uniform(0, pi)
        u, v = .085*cos(a)*s, .085*sin(a)*s
        pen.face([(x, y, z), (x+u-.25*v, y+tall*.34, z+v+.25*u), (x+u*1.7, y+tall*.62, z+v*1.7), (x+u+.25*v, y+tall*.30, z+v-.25*u)], glb.scale(glb.rgb('74ab4a'), r.uniform(.9, 1.08)))
    cx, cz, top = x+lean[0], z+lean[1], y+tall
    col = glb.rgb(color)
    low = [(cx+.030*cos(k*tau/6), top-.01, cz+.030*sin(k*tau/6)) for k in range(6)]
    mid = [(cx+.066*cos(k*tau/6), top+.052, cz+.066*sin(k*tau/6)) for k in range(6)]
    tip = [(cx+(.058 if k % 2 else .034)*cos(k*tau/6), top+(.135 if k % 2 else .105), cz+(.058 if k % 2 else .034)*sin(k*tau/6)) for k in range(6)]
    for k in range(6):
        pen.face([low[k-1], low[k], mid[k], mid[k-1]], glb.scale(col, .84+.05*(k % 2)))
        pen.face([mid[k-1], mid[k], tip[k], tip[k-1]], glb.scale(col, 1.0+.07*(k % 2)))
    pen.face(tip, glb.scale(col, .74))


def daisy(pen, x, y, z, color, size):
    a0 = pen.rand.uniform(0, tau)
    for k in range(6):
        t = a0+k*tau/6
        u, v = size*cos(t), size*sin(t)
        pen.face([(x, y, z), (x+.62*u-.30*v, y+.02, z+.62*v+.30*u), (x+u, y+.012, z+v), (x+.62*u+.30*v, y+.02, z+.62*v-.30*u)], glb.scale(glb.rgb(color), 1.02 if k % 2 else .93))
    pen.face([(x+.030*cos(k*tau/6), y+.028, z+.030*sin(k*tau/6)) for k in range(6)], 'ffbe45')


def tuft(pen, x, y, z, r, h, color):
    col = glb.rgb(color)
    turn = pen.rand.random()
    low = [(x+r*.8*cos(turn+k*tau/6), y, z+r*.8*sin(turn+k*tau/6)) for k in range(6)]
    mid = [(x+r*cos(turn+k*tau/6), y+h*.5, z+r*sin(turn+k*tau/6)) for k in range(6)]
    for k in range(6):
        pen.face([low[k-1], low[k], mid[k], mid[k-1]], glb.scale(col, .76+.08*sin(k)))
        pen.face([mid[k-1], mid[k], (x, y+h, z)], glb.scale(col, pen.rand.uniform(.94, 1.12)))


def ribbon(pen, a, b, y, colors, step=.21, spread=.13):
    """a에서 b까지 꽃을 한 줄로: 낮은 잎 사이로 튤립이 서고 사이사이 데이지가 깔린다."""
    long = ((b[0]-a[0])**2+(b[1]-a[1])**2)**.5
    n = max(2, int(long/step))
    for i in range(n+1):
        t = i/n
        x, z = a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t
        jx, jz = pen.rand.uniform(-spread, spread), pen.rand.uniform(-spread, spread)
        color = colors[(i//5) % len(colors)]
        if i % 2 == 0:
            tuft(pen, x+jx*.6, y, z+jz*.6, pen.rand.uniform(.12, .17), pen.rand.uniform(.12, .19), pen.rand.choice(['6fa345', '7fb14d', '5c9440']))
        if i % 5 == 4:
            daisy(pen, x+jx, y+.17, z+jz, 'fffbea', .085)
        else:
            tulip(pen, x+jx, y, z+jz, color, pen.rand.uniform(.20, .31))


def blooms():
    pen = Pen('Blooms', 27)
    coral, yellow, white, violet, pink = 'ff7864', 'ffce4a', 'fff8e8', 'b48df0', 'ff9db0'
    sets = [[coral, yellow], [pink, white], [violet, yellow], [coral, white]]
    for side in (-1, 1):
        for j in range(4):
            if side == 1 and j == 0:
                continue
            x, z = side*(8.005+j*1.42), -3.08-j*4.32
            inner = x-side*(1.265-.27)
            ribbon(pen, (inner, z-1.86), (inner, z+1.86), .498, sets[(j+(side > 0)) % 4])
            # 계단처럼 드러난 앞쪽 가장자리
            ribbon(pen, (x-side*.75, z+1.80), (x+side*.95, z+1.80), .498, sets[(j+2) % 4])
        ribbon(pen, (side*7.05, -18.30), (side*12.65, -18.30), .70, [yellow, white, coral])
        # 남쪽 큰 화단: 광장을 보는 쪽
        ribbon(pen, (side*5.35, 13.27), (side*21.9, 13.27), .365, [coral, yellow, violet, white, pink], .24)
    ribbon(pen, (-1.62, 12.56), (1.62, 12.56), .385, [yellow, coral], .17, .05)
    # 나무를 스탠드로 옮긴 동쪽 화단과 스탠드 뒤쪽
    ribbon(pen, (9.35, -9.15), (9.35, -7.95), .498, [white, pink], .20)
    ribbon(pen, (9.35, -6.75), (9.35, -5.75), .498, [yellow, violet], .20)
    ribbon(pen, (20.33, -10.85), (20.33, -9.2), 1.068, [coral, yellow, white], .21)
    ribbon(pen, (20.33, -7.6), (20.33, -5.95), 1.068, [violet, white, yellow], .21)


# ---------------------------------------------------------------------------
# 광장 끝
# ---------------------------------------------------------------------------
def hedge(pen, x, z0, z1, lift=0.):
    n = max(1, round((z1-z0)/.62))
    shape = [(-.25, .16), (-.29, .46), (-.19, .74), (.02, .82), (.20, .73), (.29, .45), (.25, .16)]

    def ring(i):
        z = z0+(z1-z0)*i/n
        k = .55 if i in (0, n) else 1.
        return [(x+u*(.86+.14*k)+pen.rand.uniform(-.025, .025), lift+.16+(v-.16)*(.80+.20*k)+pen.rand.uniform(-.03, .03)*(v > .2), z+pen.rand.uniform(-.05, .05)*(0 < i < n)) for u, v in shape]
    before = ring(0)
    pen.face(before, '4f8a3c')
    for i in range(1, n+1):
        now = ring(i)
        for k in range(len(shape)-1):
            tone = [.78, .93, 1.10, 1.14, .97, .80][k]*pen.rand.uniform(.95, 1.06)
            quad = [before[k], before[k+1], now[k+1], now[k]]
            col = glb.rgb('6fa844')
            pen.face([quad[0], quad[1], quad[2]], glb.scale(col, tone))
            pen.face([quad[0], quad[2], quad[3]], glb.scale(col, tone*pen.rand.uniform(.95, 1.04)))
        if i % 2:
            daisy(pen, x+pen.rand.uniform(-.12, .12), lift+.845, (z0+(z1-z0)*(i-.5)/n), 'fffbea', .075)
        before = now
    pen.face(before, '4f8a3c')


TIERS = [(14.0, 15.5, .46), (15.5, 17.0, .76), (17.0, 21.1, 1.06)]      # 앞 모서리 x, 뒤 x, 윗면 높이
STAND_Z = (-11.2, -5.6)
STAIR_Z = (-9.10, -7.70)


def stand():
    """광장을 보고 앉는 잔디 세 단. 앞은 돌 모서리, 가운데는 한 칸 15cm 계단."""
    pen = Pen('Stand', 19)
    for i, (x0, x1, y) in enumerate(TIERS):
        for z0, z1 in ((STAND_Z[0], STAIR_Z[0]), (STAIR_Z[1], STAND_Z[1])):
            cz, d = (z0+z1)/2, z1-z0
            pen.box((x0+x1)/2, (y+.12)/2, cz, x1-x0, y-.12, d, 'c3b8a6')
            pen.box(x0-.012, y-.034, cz, .05, .068, d+.03, 'f0e7d6')
            pen.plane(x0+.16, y+.003, cz, .32, d, 'efe5d2')
            for k in range(1, int(d/.9)+1):
                z = z0+k*d/(int(d/.9)+1)
                pen.box(x0-.002, y-.18, z, .012, .20, .014, 'a2968a')
                pen.plane(x0+.16, y+.005, z, .32, .014, 'cfc4b2')
            pen.plane((x0+x1)/2, y+.004, z0+.05 if z0 < -10 else z1-.05, x1-x0, .10, 'efe5d2')
            # 깎은 결이 번갈아 보이는 잔디
            a, b = z0+(.10 if z0 < -10 else 0), z1-(.10 if z0 > -10 else 0)
            n = round((b-a)/.52)
            for k in range(n):
                pen.plane((x0+.32+x1)/2, y+.006, a+(k+.5)*(b-a)/n, x1-x0-.32, (b-a)/n, '9dbb5e' if (k+i) % 2 else 'aac86b')
    cz, d = sum(STAIR_Z)/2, STAIR_Z[1]-STAIR_Z[0]
    treads = [(13.5, 14.0, .31), (14.0, 14.75, .46), (14.75, 15.5, .61), (15.5, 16.25, .76), (16.25, 17.0, .91)]
    for x0, x1, y in treads:
        pen.box((x0+x1)/2, (y+.12)/2, cz, x1-x0, y-.12, d, 'cdc2b0')
        pen.plane((x0+x1)/2, y+.004, cz, x1-x0, d, 'e3d8c5')
        pen.plane(x0+.045, y+.008, cz, .09, d, 'f8f1e4')
    # 계단 끝의 판석 길, 그 끝에 벤치
    x0, x1, y = TIERS[2]
    pen.box((x0+x1)/2, (y+.12)/2, cz, x1-x0, y-.12, d, 'c3b8a6')
    pen.plane((x0+x1)/2, y+.004, cz, x1-x0, d, '9dbb5e')
    pen.plane((x0+19.7)/2, y+.008, cz, 19.7-x0, d-.08, 'e6dcc9')
    pen.box(x0-.012, y-.034, cz, .05, .068, d, 'f8f1e4')
    for k in range(1, 4):
        pen.plane(x0+k*.68, y+.011, cz, .02, d-.08, 'cbbfac')
    pen.plane((x0+19.7)/2, y+.011, cz, 19.7-x0, .02, 'cbbfac')
    # 뒤쪽 산울타리의 속. 사람이 지나가지 못하게 받친다
    pen.box(20.76, 1.24, sum(STAND_Z)/2, .30, .42, STAND_Z[1]-STAND_Z[0]-.7, '4f8a3c')
    # 소풍 자리
    for a in range(5):
        for b in range(4):
            pen.plane(16.10+b*.22, .772, -6.96+a*.22, .22, .22, 'e2574a' if (a+b) % 2 else 'fff3e2')
    pen.box(16.64, .87, -6.22, .30, .21, .40, 'c08a50')
    pen.box(16.64, .985, -6.22, .32, .035, .42, 'a87040')
    for s in (-1, 1):
        pen.box(16.64, 1.04, -6.22+s*.14, .03, .12, .03, 'a87040')
    pen.box(16.64, 1.105, -6.22, .03, .03, .31, 'a87040')
    pen.post(16.24, -6.78, .775, .79, .10, .11, 'f7f2e6', 10)
    for dx, dz, c in ((-.03, .02, 'fffaf0'), (.045, -.03, 'f3d9a0'), (.03, .05, 'fffaf0')):
        pen.blob(16.24+dx, .82, -6.78+dz, .042, .04, .042, c, 6, 3)
    # 발치의 나무 팻말 (글자는 scripts/plaza_street.gd)
    for dz in (-.36, .36):
        pen.box(13.74, .48, -9.72+dz, .06, .68, .06, '8d5c33')
    pen.box(13.72, .70, -9.72, .06, .46, 1.02, 'b77b45')


def edge():
    pen = Pen('Edge', 33)
    hedge(pen, 20.76, STAND_Z[0]+.25, STAND_Z[1]-.25, .90)
    # 동서 끝을 낮은 산울타리로 두른다. 서쪽은 주차장 드나드는 길만 비운다.
    for z0, z1 in ((-20.8, -17.1), (-11.2, 12.7)):
        hedge(pen, -22.43, z0, z1)
    hedge(pen, 22.43, -20.8, 12.7)
    # 주차장 차단기
    x = -22.45
    pen.box(x, .70, -11.95, .36, 1.08, .36, 'f4c64e')
    pen.box(x, 1.26, -11.95, .40, .07, .40, INK)
    pen.box(x+.185, .92, -11.95, .02, .26, .22, INK)
    pen.blob(x, 1.37, -11.95, .08, .09, .08, 'e8503f', 7, 4)
    for i in range(8):
        pen.box(x-.02, 1.03, -12.42-i*.53, .07, .115, .53, 'e8503f' if i % 2 else 'fffdf4')
    pen.box(x, .56, -16.72, .14, .82, .14, INK)
    pen.box(x, .97, -16.72, .16, .06, .24, INK)
    # 큰길을 건너기 전의 점자블록
    for i in range(20):
        pen.plane(-4.56+i*.48, .1815, 14.96, .455, .455, glb.scale(glb.rgb('f2c84b'), pen.rand.uniform(.96, 1.03)))
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                pen.plane(-4.56+i*.48+a*.13, .186, 14.96+b*.13, .065, .065, 'ffe28a')


def bus():
    """마을버스. 앞이 +Z, 문은 왼쪽(-X). plaza_bus.glb로 따로, 이름 붙은 부품으로 나누어 굽는다 (부품 이름표: assets/models/park/README.md)."""
    green, dark, cream, glass = '86c452', '4f8f3a', 'fff6dc', '4f7d96'
    outline = []
    for cx, cy, a0 in ((.77, 2.13, 0), (-.77, 2.13, 1), (-.80, .50, 2), (.80, .50, 3)):
        for k in range(4):
            a = (a0+k/3)*pi/2
            r = .22 if cy > 1 else .17
            outline.append((cx+r*cos(a), cy+r*sin(a)))
    outline.insert(8, (-.985, 1.16))
    outline.insert(8, (-.985, 1.24))
    outline.append((.985, 1.16))
    outline.append((.985, 1.24))

    def ring(z, k):
        return [(x*k, 1.24+(y-1.24)*(.5+.5*k), z) for x, y in outline]
    zs = [(-2.72, .90), (-2.60, .985), (-2.30, 1.), (2.30, 1.), (2.60, .985), (2.74, .90)]
    rings = [ring(*row) for row in zs]
    n = len(outline)
    with part('Shell', '차체'):
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                q = [a[k-1], a[k], b[k], b[k-1]]
                y = sum(p[1] for p in q)/4
                x = sum(p[0] for p in q)/4
                c = cream if y > 1.245 else dark if y > 1.155 else green
                lit = 1.08 if y > 2.2 else .70 if y < .45 else .97 if x > 0 else .90
                baked(q, c, lit)
        for cap, tone in ((rings[0], .86), (rings[-1], 1.)):           # 앞뒤 면: 1.24m에서 위아래로 나눈다 (겹치면 자글거린다)
            baked([p for p in cap if p[1] >= 1.23], cream, tone)
            baked([p for p in cap if p[1] <= 1.25], green, tone)
    # 옆 창문 다섯 칸, 왼쪽 앞은 문
    for s, side, ko in ((-1, 'Left', '왼쪽'), (1, 'Right', '오른쪽')):
        x = s*.997
        for i in range(5):
            z0 = -2.24+i*.90
            door = s < 0 and i == 4
            y0, y1 = (.42, 2.02) if door else (1.34, 2.02)
            with part('Door' if door else f'Window{side}{i+1}', '문' if door else ko+' 창문'):
                baked([(x, y0, z0), (x, y0, z0+.80), (x, y1, z0+.80), (x, y1, z0)], 'cfe6ee' if door else glass)
                baked([(x*1.003, y1-.13, z0), (x*1.003, y1-.13, z0+.80), (x*1.003, y1, z0+.80), (x*1.003, y1, z0)], '3b5f76')
                baked([(x*1.004, y0+.05, z0+.14), (x*1.004, y0+.05, z0+.28), (x*1.004, y1-.16, z0+.56), (x*1.004, y1-.16, z0+.42)], '9cc7d8')
                if door:
                    baked_box(x, 1.22, z0+.40, .03, 1.62, .05, INK)
        for z, where in ((-1.62, 'Rear'), (1.62, 'Front')):
            name = f'{ko} {"앞" if z > 0 else "뒤"}바퀴'
            with part(f'Arch{where}{side}', name+' 덮개'):
                baked([(x*1.002, .40+.44*sin(k*tau/14), z+.44*cos(k*tau/14)) for k in range(14)], '3f5f34')
            with part(f'Wheel{where}{side}', name, (x*.915, .37, z)):
                for r, c, out in ((.37, '2d3440', 1.03), (.20, 'd5dadd', 1.045), (.07, '8b949b', 1.06)):
                    baked([(x*out, .37+r*sin(k*tau/14), z+r*cos(k*tau/14)) for k in range(14)], c)
                tyre = [(.37+.37*sin(k*tau/14), z+.37*cos(k*tau/14)) for k in range(14)]
                for k in range(14):
                    baked([(x*.80, *tyre[k-1]), (x*.80, *tyre[k]), (x*1.03, *tyre[k]), (x*1.03, *tyre[k-1])], '232833')
    # 앞뒤 얼굴
    z = 2.752
    with part('Windshield', '앞 유리'):
        baked([(-.80, 1.26, z), (.80, 1.26, z), (.74, 1.94, z), (-.74, 1.94, z)], glass)
        baked([(-.52, 1.30, z+.004), (-.24, 1.30, z+.004), (.10, 1.90, z+.004), (-.18, 1.90, z+.004)], '9cc7d8')
    with part('RouteSign', '앞의 행선판'):
        baked_box(0, 2.09, z, 1.30, .24, .03, '263246')
    for s, side, ko in ((-1, 'Left', '왼쪽'), (1, 'Right', '오른쪽')):
        with part('Headlight'+side, ko+' 앞등'):
            baked([(s*.62+.15*cos(k*tau/12), .84+.15*sin(k*tau/12), z+.01) for k in range(12)], 'fff3c0')
            baked([(s*.62+.10*cos(k*tau/12), .84+.10*sin(k*tau/12), z+.014) for k in range(12)], 'ffffff')
        with part('Mirror'+side, ko+' 거울'):
            baked_box(s*1.10, 1.72, 2.50, .10, .30, .12, INK)
            baked_box(s*1.03, 1.86, 2.50, .14, .04, .05, INK)
        with part('Taillight'+side, ko+' 뒷등'):
            baked_box(s*.70, .80, -2.735, .16, .26, .03, 'e34b3c')
    with part('Grille', '앞 그릴'):
        baked_box(0, .84, z, .74, .10, .02, dark)
    with part('BumperFront', '앞 범퍼'):
        baked_box(0, .48, 2.72, 1.72, .16, .12, 'dfe3e0')
    with part('BumperRear', '뒤 범퍼'):
        baked_box(0, .48, -2.70, 1.72, .16, .12, 'dfe3e0')
    with part('Plate', '앞 번호판'):
        baked_box(0, .60, z+.03, .52, .15, .02, CREAM)
    with part('RearWindow', '뒤 유리'):
        baked([(-.72, 1.34, -2.735), (.72, 1.34, -2.735), (.68, 1.96, -2.735), (-.68, 1.96, -2.735)], glass)
    with part('Cooler', '지붕의 에어컨'):
        baked_box(0, 2.38, -.4, .9, .12, 1.5, 'e9ecec')


def build():
    shops()
    market()
    blooms()
    stand()
    edge()
