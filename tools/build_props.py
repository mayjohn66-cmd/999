"""광장에 선 소품 일곱: 자판기, 분리수거함, 우체통, "비둘기 먹이 금지" 표지판, 분수대, 버스정류장과 그 표지판.
벤치, 가로등과 같은 결(각진 면, 단색, 그림 없음)이다. 생김새는 기획에서 온 모델(docs/models/props)을 따랐다.
  python3 tools/build_props.py [이름 …]   →  assets/models/park/park_<이름>.glb
물건마다 이름 붙은 부품으로 나뉘어 있어 하나씩 고치거나 갈아 끼울 수 있다 (부품 이름표: assets/models/park/README.md).
앞은 +Z, 원점은 바닥 한가운데, 왼쪽(Left)은 −X다. 키는 scripts/plaza_layout.gd의 ITEMS와 같아야 한다 (tests/v5_assets.gd가 본다).
게임이 기대는 자리: 자판기의 동전 반환구(plaza_spots.gd의 HOLE), 표지판의 꼭대기(plaza_layout.gd의 RULE_TOP),
분수대의 물낯 높이와 접시의 테(plaza_fountain.gd의 SPILLS), 정류장 의자."""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random
import sys

from facet import (at, beam, block, clear, disc, face, flat, lift, loft, make, ngon, panel, part, pocket, rect, rim, ring, rod, seen, shape, slab,
                   stroke, turned, wall)

OUT = Path(__file__).resolve().parents[1]/'assets/models/park'
INK, STEEL, SILVER = '36424c', '66757f', 'b9c4ca'
CREAM, WHITE = 'fbf3e0', 'fbfaf4'
RED, DEEP = 'dd4a3a', 'b63a30'
DARK = '272e38'                      # 구멍 속. 광장에서 가장 어두운 색
OAK = ('b9783c', 'c38545', 'cc9150', 'c08040')


# --------------------------------------------------------------------------- 자판기
def vending():
    side, front = .60, .355
    full = [(-side+.03, -.40), (side-.03, -.40), (side, -.37), (side, front-.03), (side-.03, front),
            (-side+.03, front), (-side, front-.03), (-side, -.37)]
    small = [(x*.955, z*.94) for x, z in full]
    show, mouth, coins = (-.46, .46, 1.07, 1.70), (-.45, .20, .33, .55), (.355, .505, .385, .515)
    z = front
    p = z+.004
    with part('Feet', '발'):
        for x in (-.49, .49):
            for v in (-.29, .25):
                block(x, .045, v, .15, .09, .14, INK)
    with part('Case', '몸통'):
        loft([lift(full, .085), lift(full, 1.80), lift(small, 1.853)], RED, skip=(4,))
        face([(-side+.03, 1.80, front), (side-.03, 1.80, front), (side*.955-.03*.955, 1.853, front*.94), (-side*.955+.03*.955, 1.853, front*.94)], RED)
        # 앞면: 음료 진열장, 꺼내는 곳, 동전 반환구가 뚫려 있다
        wall(-side+.03, side-.03, .085, 1.80, z, [show, mouth, coins], RED)
    with part('Trim', '크림색 띠'):                                  # 크림색 윗면이 비스듬히 빨강과 만난다
        for quad in ([(-.555, 1.70), (.555, 1.70), (.555, 1.785), (-.555, 1.785)], [(-.555, 1.07), (-.46, 1.07), (-.46, 1.70), (-.555, 1.70)],
                     [(.46, 1.07), (.555, 1.07), (.555, 1.70), (.46, 1.70)], [(-.555, .64), (.10, .90), (.10, 1.07), (-.555, 1.07)],
                     [(.10, .90), (.555, 1.03), (.555, 1.07), (.10, 1.07)]):
            face(lift(quad, p, 'z'), CREAM)
        for s in (-1, 1):                                             # 옆구리의 줄
            with at(ry=90*s):
                w = .37 if s > 0 else -.355                          # 뒤쪽 끝
                f = -w*.955
                shape([(f, .30), (f, .52), (w, 1.62), (w, 1.40)] if s < 0 else [(f, .52), (f, .30), (w, 1.40), (w, 1.62)], side+.002, CREAM, .93)
    with part('Grille', '아래 줄무늬'):
        for i in range(3):
            panel(0, .150+.040*i, z+.002, .92, .016, DEEP)
    # 진열장
    a, b, lo, hi = show
    with part('Showcase', '진열장 속'):
        pocket([(a, lo), (b, lo), (b, hi), (a, hi)], z, .235, '86b3c6', '8fc3d8')
        panel(0, hi-.030, z-.16, .84, .022, 'fffdf0')                # 켜진 등
    with part('ShowFrame', '진열장 테'):
        rim(rect(.99, .70, .02, 0, 1.385), rect(.91, .62, .012, 0, 1.385), z+.022, 'f2f5f5')
        loft([lift(rect(.99, .70, .02, 0, 1.385), v, 'z') for v in (p, z+.022)], 'dfe5e7', caps=(False, False))
        loft([lift(rect(.91, .62, .012, 0, 1.385), v, 'z') for v in (z-.02, z+.022)], 'cfd8db', caps=(False, False), inward=True)
    drinks = [('d23f2e', 'fbf3e0'), ('eda52a', 'd23f2e'), ('2f6bb4', 'e4effa'), ('46953d', 'f4d35c'), ('e8752a', 'fff0d6'), ('2a8ba3', 'f4f7f7'),
              ('74472c', 'ecd09c'), ('efc736', '46953d'), ('c9527f', 'ffeef4')]
    for row in range(3):
        y = 1.105+.198*row
        with part(f'Shelf{row+1}', f'{"아래 가운데 위".split()[row]} 선반'):
            block(0, y-.012, z-.105, .91, .024, .20, 'e6ecee')
            block(0, y-.018, z-.012, .91, .046, .022, 'fdfbf3')
            for i in range(7):
                x = -.375+.125*i
                panel(x, y-.018, z+.001, .055, .020, ('3b4650', 'e2533f', '3b4650')[(i+row) % 3])
                body, band = drinks[(i*2+row*4+(row == 1)) % len(drinks)]
                tall = .125 if (i+row) % 3 else .142
                with at(x, y, z-.085), part(f'Can{row*7+i+1:02}', '음료 캔', (0, 0, 0)):
                    loft([lift(ngon(r, 8, .5), h) for r, h in ((.036, 0), (.041, .012), (.041, .048), (.041, tall-.045), (.041, tall-.016), (.033, tall))],
                         ['c9d2d6', body, band, body, 'dbe2e5'])
    with part('Poster', '광고판'):
        block(-.27, .855, p, .43, .245, .014, 'fffaf0')
        with at(-.27, .855, z+.012):
            panel(0, 0, 0, .395, .21, 'ffd257')
            shape([(-.1975, -.105), (.1975, -.105), (.1975, -.02), (-.1975, -.075)], .001, 'f49a3c')
            disc(.105, .035, .001, .058, 'fff3c4', 10)
            with at(-.075, 0, 0, rz=-14):
                panel(0, 0, .002, .072, .142, 'e2533f', 1., .012)
                panel(0, .004, .003, .072, .042, 'fffaf0')
                panel(0, .066, .003, .056, .012, 'dbe2e5')
            for x, y, r in ((.03, -.045, .013), (.062, -.012, .009), (.02, .03, .008)):
                disc(x, y, .002, r, 'fffaf0', 6)
    with part('Panel', '조작판'):                                    # 표시창, 지폐 넣는 곳, 단추, 돈 넣는 구멍
        block(.285, .800, z+.006, .40, .285, .024, INK)
        with at(.285, .800, z+.0185):
            panel(-.075, .095, 0, .20, .052, '1d242c')
            for i, x in enumerate((-.145, -.112, -.079)):
                panel(x, .095, .001, .020, .030, 'ffb03c' if i else '7be08a')
            for i in range(6):
                panel(-.145+.052*(i % 3), .020-.052*(i//3), 0, .036, .036, ('fdf6e4', 'fdf6e4', 'fdf6e4', 'f2b63c', 'fdf6e4', 'e2533f')[i], 1., .006)
            panel(-.092, -.098, 0, .145, .036, 'dfe5e7')
            panel(-.092, -.098, .001, .120, .010, '1d242c')
            disc(.105, .055, 0, .045, 'dfe5e7', 10)
            panel(.105, .055, .001, .010, .056, '1d242c')
    with part('Lever', '반환 레버', (.390, .7795, z+.012)):
        block(.390, .742, z+.024, .030, .075, .024, SILVER, .006)
    a, b, lo, hi = mouth
    x = (a+b)/2
    with part('Outlet', '꺼내는 곳'):
        pocket([(a, lo), (b, lo), (b, hi), (a, hi)], z, .16, DARK)
        for w, h, y in ((b-a+.05, .024, hi+.012), (b-a+.05, .030, lo-.015)):
            block(x, y, z+.012, w, h, .026, SILVER)
        for v in (a-.0125, b+.0125):
            block(v, (lo+hi)/2, z+.010, .025, hi-lo, .022, SILVER)
    with part('Flap', '꺼내는 곳 덮개', (x, hi-.006, z-.012)):       # 위쪽 가장자리가 경첩이고, 안쪽으로 기울어 있다
        face([(a+.012, lo+.035, z-.075), (b-.012, lo+.035, z-.075), (b-.012, hi-.006, z-.012), (a+.012, hi-.006, z-.012)], '56636e')
        face([(a+.05, lo+.10, z-.054), (b-.05, lo+.10, z-.054), (b-.05, lo+.118, z-.049), (a+.05, lo+.118, z-.049)], '7c8a95')
    a, b, lo, hi = coins
    x = (a+b)/2
    with part('CoinReturn', '동전 반환구'):                          # 손을 넣는 자리
        pocket([(a, lo), (b, lo), (b, hi), (a, hi)], z, .09, DARK, '1f252d')
        block(x, hi+.011, z+.013, b-a+.044, .022, .028, SILVER)
        for s in (-1, 1):
            block(x+s*((b-a)/2+.011), (lo+hi)/2, z+.013, .022, hi-lo, .028, SILVER)
        loft([lift(rect(b-a+.044, .030, 0, x, z+.015), lo-.032), lift(rect(b-a+.044, .045, 0, x, z+.0225), lo)], SILVER)
    with part('Coin', '동전'):
        disc(x-.030, lo+.013, z-.02, .018, 'f2c14a', 8)


# --------------------------------------------------------------------------- 분리수거함
def recycle(x, y, z, r, c):
    """세 화살표가 도는 표시"""
    with at(x, y, z):
        for k in range(3):
            with at(rz=60-120*k):
                shape([(-r*.60, r*.34), (r*.12, r*.34), (r*.12, r*.66), (-r*.42, r*.66)], 0, c)
                shape([(r*.08, r*.16), (r*.62, r*.50), (r*.08, r*.84)], .0006, c, 1.16)


def trash_bin():
    grey, pale = 'bfc8cb', 'd5dbdb'
    with part('Feet', '발'):
        for x in (-.455, 0, .455):
            for z in (-.205, .205):
                block(x, .045, z, .05, .09, .05, STEEL)
    for s, lid, edge, name, ko in ((-1, '4fa840', '37803a', 'Green', '초록'), (1, '3d5169', '2c3b4e', 'Navy', '남색')):
        x = s*.2415
        with part('Bin'+name, ko+' 통'):
            block(x, .350, 0, .473, .575, .462, grey, .012)
            with at(ry=90*s):                                        # 옆과 뒤의 눌린 판
                panel(0, .352, .4785, .350, .455, 'b3bdc0')
            with at(ry=180):
                panel(-x, .352, .2325, .385, .455, 'b3bdc0')
        with part('Door'+name, ko+' 통의 앞문', (x+s*.200, .352, .232)):       # 바깥쪽에 경첩이 있다
            block(x, .352, .232, .395, .490, .016, pale, .005)
            for y in (.19, .51):
                block(x+s*.200, y, .238, .018, .060, .020, STEEL)
            block(x-s*.165, .352, .243, .020, .105, .018, SILVER, .004)
            z = .2415
            if s < 0:
                recycle(x+.012, .345, z, .140, '3a8c3c')
            else:
                ring(x-.012, .352, z, .066, .098, '3d5169', 18)
        # 뚜껑: 앞이 뚫린 덮개
        out = [(-.222, .690), (.222, .690), (.207, .868), (.132, .948), (-.132, .948), (-.207, .868)]
        gap = [(-.168, .724), (.168, .724), (.158, .852), (.108, .905), (-.108, .905), (-.158, .852)]
        out, gap = ([(x+a, b) for a, b in line] for line in (out, gap))
        back = [(x+(a-x)*.93, .690+(b-.690)*.90) for a, b in out]
        front = [(a, b) for a, b in out]
        lean = lambda line, z: [(a, b, z-(b-.690)*.13) for a, b in line]
        with part('Lid'+name, ko+' 뚜껑', (x, .690, -.225)):         # 뒤쪽 아래 모서리가 경첩이다
            loft([lift(back, -.225, 'z'), lift(out, -.175, 'z'), lean(front, .222)], lid, caps=(True, False))
            a, b = lean(front, .222), lean(gap, .222)
            for i in range(6):
                j = (i+1) % 6
                face([a[i], a[j], b[j], b[i]], lid, 1.06)
            deep = [(p, q, w-.15) for p, q, w in b]
            loft([deep, b], edge, caps=(False, False), inward=True)
            face(deep, DARK)
    with part('Rim', '위쪽 테'):
        block(0, .663, 0, .972, .054, .522, 'dfe4e3', .012)
        panel(0, .663, .2615, .010, .050, 'a9b3b6')


# --------------------------------------------------------------------------- 우체통
def mailbox():
    red, light, deep = 'c9271c', 'd63a2b', '9c1f17'
    with part('Base', '바닥판'):
        block(0, .022, 0, .42, .044, .40, INK, .010)
        for x in (-.165, .165):
            for z in (-.155, .155):
                rod((x, .04, z), (x, .060, z), .020, SILVER, 6)
    with part('Leg', '다리'):
        block(0, .25, 0, .19, .42, .20, STEEL, .018)
        block(0, .455, 0, .34, .045, .32, INK, .010)
    # 몸통: 앞에 넣는 구멍 둘
    w, d, lo, hi = .332, .250, .475, 1.135
    e = .022
    side = [(-w+e, -d), (w-e, -d), (w, -d+e), (w, d-e), (w-e, d), (-w+e, d), (-w, d-e), (-w, -d+e)]
    low = [(x*.965, z*.955) for x, z in side]
    with part('Case', '몸통'):
        loft([lift(low, lo), lift(side, lo+.022), lift(side, hi)], red)
        for s in (-1, 1):                                             # 옆면의 눌린 판
            with at(ry=90*s):
                panel(0, .790, w+.0015, .380, .540, deep, 1.10 if s < 0 else .95)
        with at(ry=180):                                              # 뒷면의 문
            panel(0, .790, d+.0015, .540, .540, deep, .98)
    for name, ko, a, b in (('SlotLeft', '왼쪽 넣는 구멍', -.272, -.022), ('SlotRight', '오른쪽 넣는 구멍', .022, .272)):
        with part(name, ko):                                          # 챙 달린 구멍
            block((a+b)/2, 1.026, d+.004, b-a+.036, .108, .012, light, .004)
            panel((a+b)/2, 1.018, d+.0112, b-a-.004, .066, DARK)
            loft([[(a-.010, 1.050, d+.008), (b+.010, 1.050, d+.008), (b+.010, 1.078, d+.008), (a-.010, 1.078, d+.008)],
                  [(a-.004, 1.036, d+.036), (b+.004, 1.036, d+.036), (b+.004, 1.043, d+.036), (a-.004, 1.043, d+.036)]], 'e04a38')
    # 지붕: 둥글게 꺾인 뚜껑
    arch = [(.287, 1.112), (.287, 1.158), (.248, 1.238), (.160, 1.313), (.054, 1.349), (-.054, 1.349), (-.160, 1.313), (-.248, 1.238), (-.287, 1.158), (-.287, 1.112)]
    with part('Roof', '지붕'):
        slab(arch, -.358, .358, light, 'x')
        for s in (-1, 1):
            with at(ry=90*s):
                shape([(x*.80*-s, 1.150+(y-1.150)*.80) for x, y in arch[1:-1]][::-s], .3595, deep, .97)
    # 문과 편지 그림
    z = d+.0140
    with part('Door', '앞문', (-.274, .735, d+.004)):                # 자물쇠 맞은편인 왼쪽이 경첩이다
        block(0, .735, d+.004, .548, .420, .018, light, .008)
        panel(0, .735, z, .512, .384, red, 1.02)
        with part('Letter', '편지 그림'):
            y = .752
            panel(0, y, z+.002, .262, .176, WHITE)
            for a, b in (((-.131, y+.088), (0, y-.012)), ((.131, y+.088), (0, y-.012))):
                stroke(a, b, z+.004, .013, red)
            for s in (-1, 1):
                stroke((s*.131, y-.088), (s*.046, y-.004), z+.003, .009, 'ecc9bd')
            panel(0, .588, z+.002, .200, .046, CREAM)
            for x, u in ((-.055, .060), (.030, .085)):
                panel(x, .588, z+.003, u, .012, '8d5a50')
        with part('Lock', '자물쇠'):
            rod((.225, .628, d), (.225, .628, d+.022), .016, SILVER, 8)
            panel(.225, .628, z+.0105, .005, .016, DARK)


# --------------------------------------------------------------------------- "비둘기 먹이 금지" 표지판
def nopigeon_sign():
    with part('Foot', '받침돌'):
        foot = [lift(rect(w, w, w*.14), y) for w, y in ((.286, 0), (.270, .052), (.176, .142))]
        loft(foot, ['b7aea0', 'cbc3b5'], cap=('b7aea0', 'd8d1c4'))
    with part('Pole', '기둥', (0, 0, 0)):
        turned([(.034, .13, STEEL), (.034, 1.425, '7b8a94'), (.044, 1.428, SILVER), (.044, 1.446, SILVER), (.036, 1.452, 'cfd8dc')], 8)
    y = 1.105
    with part('Clamps', '기둥에 묶은 띠'):
        for h in (-.16, .16):
            block(0, y+h, -.004, .120, .034, .088, SILVER)
    with part('Board', '표지판'):
        slab(rect(.610, .610, .062, 0, y), .028, .058, '566570', 'z')
        slab(rect(.570, .570, .054, 0, y), .056, .066, SILVER, 'z')
        slab(rect(.540, .540, .048, 0, y), .060, .070, WHITE, 'z')
        with part('Pigeon', '비둘기 그림'), at(0, y, .072):          # 오른쪽을 본다
            dark, mid = '3a4757', '8996a4'
            with at(-.004, -.012, 0):
                shape([(-.205, -.062), (-.176, -.088), (-.075, -.052), (-.060, .004), (-.100, .010)], 0, dark)                     # 꽁지
                shape([(-.120, -.020), (-.070, -.074), (.010, -.090), (.066, -.066), (.098, -.010), (.092, .046), (.050, .064), (-.020, .052), (-.085, .022)], .0004, dark)
                shape([(.020, .040), (.098, -.004), (.100, .070), (.108, .118), (.060, .124), (.044, .086)], .0008, dark)            # 목
                shape(ngon(.040, 10, 0., .084, .124), .0012, dark)
                shape([(.116, .134), (.116, .112), (.154, .112)], .0012, 'e8a03c')                                                   # 부리
                shape(ngon(.0095, 6, 0., .094, .132), .0018, WHITE)
                shape([(-.120, -.018), (-.088, -.048), (.000, -.046), (.046, -.012), (.044, .026), (.004, .034), (-.060, .018)], .0016, mid)   # 날개
                stroke((-.070, -.044), (-.040, .022), .0020, .012, dark)
                stroke((-.030, -.046), (.000, .030), .0020, .012, dark)
                for x in (-.022, .024):
                    stroke((x, -.082), (x+.004, -.126), .0004, .011, 'd97f6b')
                    stroke((x-.016, -.128), (x+.030, -.128), .0004, .010, 'd97f6b')
        with part('Ban', '금지 표시'), at(0, y, .072):
            red = 'dc3b30'
            ring(0, 0, .0030, .196, .240, red, 28)
            r = .200*cos(pi/4)
            stroke((-r, r), (r, -r), .0028, .044, red)


# --------------------------------------------------------------------------- 분수대
STONE = ('d9cfbc', 'e2d9c8', 'd3c8b4', 'ddd3c1')
TILE, FLOOR = 'c3cfc9', 'b5cdcb'     # 물에 잠긴 벽과 바닥


def course(rows, n, rng, split=2, off=0, **more):
    """돌을 쌓은 띠: 한 면을 여러 장의 돌로 나누고 장마다 밝기를 조금 달리한다. rows는 (반지름, 높이, 색)"""
    def outline(r):
        corner = ngon(r, n, .5)
        points = []
        for i in range(n):
            (x0, y0), (x1, y1) = corner[i], corner[(i+1) % n]
            points += [(x0+(x1-x0)*k/split, y0+(y1-y0)*k/split) for k in range(split)]
        return points[off:]+points[:off]
    shade = [min(1.02, round(rng.uniform(.955, 1.03)*50)/50) for _ in range(n*split)]
    loft([lift(outline(r), y) for r, y, *_ in rows], [row[2] for row in rows[1:]], k=lambda b, i: shade[(i+off) % len(shade)], caps=(False, False), **more)


def inside(rows, n, c):
    """바깥 겉면의 안쪽을 막는 면. 부품을 떼어 놓아도 속이 비어 보이지 않는다."""
    loft([lift(ngon(r, n, .5), y) for r, y in rows], c, caps=(False, False), inward=True)


def fountain():
    rng = Random(8)
    a, b, c, d = STONE
    n = 12
    with part('Curb', '밑돌'):
        course([(1.625, 0, d), (1.625, .095, d), (1.585, .135, b), (1.500, .135, b)], n, rng)
        inside([(1.500, .135), (1.500, 0)], n, d)
    with part('Wall', '벽'):
        course([(1.515, .130, a), (1.515, .290, a)], n, rng, 3)
        course([(1.515, .290, d), (1.515, .435, d)], n, rng, 3, 1)
        inside([(1.305, .130), (1.305, .435)], n, TILE)
        for y, up in ((.130, False), (.435, True)):
            rim(ngon(1.515, n, .5), ngon(1.305, n, .5), y, a if up else d, 1., 'y')
    with part('Coping', '갓돌'):
        course([(1.515, .432, c), (1.590, .455, c), (1.610, .480, b), (1.610, .545, b), (1.580, .575, b), (1.340, .575, b), (1.305, .550, b)], n, rng)
        inside([(1.305, .432), (1.305, .550)], n, TILE)
        rim(ngon(1.515, n, .5), ngon(1.305, n, .5), .432, c, 1., 'y')
    with part('Floor', '바닥'):
        face(lift(ngon(1.31, n, .5), .255)[::-1], FLOOR)
    # 가운데 기둥과 두 접시. 물낯은 .47, 1.445, 1.975
    with part('Pillar', '아래 기둥', (0, .25, 0)):
        turned([(.52, .25, a), (.52, .315, a), (.45, .350, b), (.36, .385, a), (.27, .470, b), (.235, .600, a), (.300, .690, b), (.330, .745, b), (.300, .830, a),
                (.215, .930, c), (.215, .975, a), (.290, 1.010, b), (.290, 1.050, b)], n)
    with part('BowlMid', '가운데 접시', (0, 1.05, 0)):
        turned([(.290, 1.050, b), (.330, 1.075, a), (.510, 1.165, a), (.630, 1.275, c), (.665, 1.345, a), (.702, 1.372, b), (.702, 1.450, b), (.655, 1.492, b),
                (.590, 1.492, b)], n, caps=(True, False))
        inside([(.560, 1.395), (.590, 1.492)], n, TILE)
        face(lift(ngon(.565, n, .5), 1.395)[::-1], FLOOR)
    with part('Stem', '윗기둥', (0, 1.39, 0)):
        turned([(.235, 1.39, a), (.235, 1.475, b), (.150, 1.540, a), (.125, 1.620, a), (.160, 1.700, b), (.160, 1.735, b)], n)
    with part('BowlTop', '위 접시', (0, 1.735, 0)):
        turned([(.160, 1.735, b), (.200, 1.760, a), (.300, 1.840, c), (.335, 1.890, a), (.372, 1.908, b), (.372, 1.978, b), (.345, 2.008, b), (.298, 2.008, b)], n,
               caps=(True, False))
        inside([(.280, 1.940), (.298, 2.008)], n, TILE)
        face(lift(ngon(.285, n, .5), 1.940)[::-1], FLOOR)
    with part('Finial', '꼭지', (0, 1.93, 0)):
        turned([(.105, 1.93, a), (.105, 1.990, b), (.055, 2.030, a), (.092, 2.085, b), (.092, 2.120, b), (.045, 2.170, a), (.022, 2.200, b)], 8)
    # 물낯: UV는 벽이 1인 둥근 자리이고, 몇 번째 물낯인지는 UV.x에 4를 곱해 더해 둔다 (scripts/fountain_pool.gdshader)
    rays = 48
    for number, (high, reach, ko) in enumerate(((.47, 1.305, '아래'), (1.445, .5755, '가운데'), (1.975, .2885, '위'))):
        with part(f'Pool{number+1}', ko+' 물낯', (0, high, 0)):
            edge = [(tau*k/rays, _wall(reach, n, tau*k/rays)) for k in range(rays)]
            for (t0, r0), (t1, r1) in zip(edge, edge[1:]+edge[:1]):
                clear([(0, high, 0), (cos(t1)*(r1+.02), high, sin(t1)*(r1+.02)), (cos(t0)*(r0+.02), high, sin(t0)*(r0+.02))], 'water',
                      [(4*number, 0), (cos(t1)*(r1+.02)/r1+4*number, sin(t1)*(r1+.02)/r1), (cos(t0)*(r0+.02)/r0+4*number, sin(t0)*(r0+.02)/r0)])


def _wall(r, n, t):
    """각진 벽까지의 거리: 꼭짓점이 (k+.5)/n 바퀴에 있는 정n각형"""
    off = (t/tau*n+.5) % 1.-.5                                        # 면의 한가운데(k/n 바퀴)에서 벗어난 만큼
    return r*cos(pi/n)/cos(tau*off/n)


# --------------------------------------------------------------------------- 버스정류장
def pane(line, dots, axis):
    """유리 한 장과, 부딪히지 말라고 앞뒤에 붙인 흰 점줄. line은 (가로, 높이), axis는 유리가 보는 쪽"""
    clear([(u, v, 0) for u, v in line], 'glass')
    for u in dots:
        for s in (-1, 1):
            back = s < 0 if axis == 'z' else s > 0
            panel(u, 1.42, .004*s, .034, .034, WHITE, .9 if back else 1.)


def bus_stop():
    mint, deep = '5eaaa4', '46908b'
    xs, back, front = (-1.35, 1.35), -.74, .42
    roof = rect(3.194, 1.750, .05)                                    # 길 건너 정류장과 같은 민트색
    with part('Roof', '지붕'):
        loft([lift([(x*.985, z*.97) for x, z in roof], 2.440), lift(roof, 2.470), lift(roof, 2.560), lift([(x*.970, z*.945) for x, z in roof], 2.600)],
             [deep, mint, mint], cap=('eaf3ee', '72bdb6'), caps=(False, True))
        flat(lift([(x*.985, z*.97) for x, z in roof], 2.440), 'e3ece6')     # 천장
        for x in (-.80, 0, .80):
            block(x, 2.600, 0, .06, .024, 1.62, '86cbc4')
    for i, x in enumerate((-.80, .80)):
        with part(f'Light{i+1}', '천장의 등'):
            block(x, 2.430, -.10, .84, .026, .16, 'dfe7e4')
            with at(x, 2.4165, -.10, rx=90):
                panel(0, 0, 0, .78, .11, 'fffbe2', 1.02)
    for i, (x, z) in enumerate((x, z) for x in xs for z in (back, front)):
        with part(f'Post{i+1}', '기둥', (x, 0, z)):
            block(x, 1.23, z, .112, 2.44, .112, INK, .014)
            block(x, .020, z, .200, .040, .200, STEEL, .010)
    for name, ko, x in (('RailsLeft', '왼쪽 가로대', xs[0]), ('RailsRight', '오른쪽 가로대', xs[1])):
        with part(name, ko):
            for y in (2.105, .285):
                beam((x, y, back), (x, y, front), .050, .062, INK)
    with part('RailsBack', '뒤쪽 가로대와 창살'):
        for y in (2.105, .285):
            beam((xs[0], y, back), (xs[1], y, back), .050, .062, INK)
        for x in (-.45, .45):
            beam((x, .285, back), (x, 2.105, back), .044, .050, INK)
    dots = [x for x in (.084*i for i in range(-15, 16)) if min(abs(x-.45), abs(x+.45)) >= .05 and x >= -.46]
    for i, (a, b) in enumerate(((-1.31, -.47), (-.43, .43), (.47, 1.31))):
        with part(f'GlassBack{i+1}', '뒤쪽 유리'), at(0, 0, back):
            pane([(a, .31), (b, .31), (b, 2.08), (a, 2.08)], [x for x in dots if a < x < b], 'z')
    for name, ko, x in (('GlassLeft', '왼쪽 유리', xs[0]), ('GlassRight', '오른쪽 유리', xs[1])):
        with part(name, ko), at(x, 0, 0, ry=90):                      # 이 안의 가로는 −z다
            pane([(-back-.04, .31), (-front+.04, .31), (-front+.04, 2.08), (-back-.04, 2.08)], [-(back+.12+.084*i) for i in range(12)], 'x')
    with part('RouteMap', '노선도 판'):
        block(-.89, 1.33, back+.016, .640, .900, .030, INK, .008)
        with at(-.89, 1.33, back+.032):
            panel(0, 0, 0, .590, .850, 'fffaf0')
            panel(0, .372, .001, .590, .106, '2f86c9')
            disc(-.232, .372, .002, .030, 'fffaf0', 10)
            panel(-.030, .372, .002, .290, .030, 'fffaf0', 1., .010)
            for k, (color, path) in enumerate((('e2533f', [(-.24, .20), (-.05, .20), (.08, .08), (.24, .08)]), ('3f9a5a', [(-.24, .02), (-.10, .02), (.06, .20), (.24, .20)]),
                                               ('f2b63c', [(-.24, -.10), (.02, -.10), (.12, -.02), (.24, -.02)]))):
                for p, q in zip(path, path[1:]):
                    stroke(p, q, .001+.0006*k, .020, color)
                for p in path:
                    disc(p[0], p[1], .0032, .018, 'fffaf0', 8)
                    disc(p[0], p[1], .0038, .011, INK, 8)
            for i in range(4):
                panel(-.150, -.215-.052*i, .001, .160, .022, ('e2533f', '3f9a5a', 'f2b63c', '2f86c9')[i], 1., .006)
                panel(.085, -.215-.052*i, .001, (.24, .20, .26, .17)[i], .014, 'a9b1b6')
        with at(-.89, 1.33, back+.0005, ry=180):
            panel(0, 0, 0, .590, .850, '7fc0ba')
            panel(0, 0, .001, .300, .200, 'fffaf0', 1., .03)
    with part('Seat', '나무 의자'):
        for i, z in enumerate((-.530, -.427, -.324, -.221)):
            block(.03, .468, z, 1.70, .040, .078, OAK[i], .010)
    for i, x in enumerate((-.62, .68)):
        with part(f'SeatLeg{i+1}', '의자 다리'):
            beam((x, .435, -.565), (x, .435, -.185), .060, .034, INK)
            for z in (-.50, -.25):
                beam((x, 0, z), (x, .425, z), .056, .060, INK)
            beam((x, .120, -.50), (x, .120, -.25), .034, .034, INK)
    with part('Arrivals', '도착 안내판', (.84, 2.44, .52)):          # 처마 밑에 매달려 있다
        for x in (.62, 1.06):
            beam((x, 2.44, .52), (x, 2.40, .52), .024, .024, STEEL)
        block(.84, 2.300, .52, .74, .200, .070, INK, .008)
        for s in (0, 180):
            with at(.84, 2.300, .52, ry=s):
                panel(0, 0, .0365, .690, .152, '1c232b')
                for i, y in enumerate((.036, -.036)):
                    panel(-.270, y, .0375, .090, .038, ('7be08a', 'ffb03c')[i], 1., .006)
                    panel((-.060, -.080)[i], y, .0375, (.24, .20)[i], .018, 'ffd98a')
                    panel(.250, y, .0375, .110, .026, ('ff8f5a', 'ffd98a')[i])


def bus_sign():
    """정류장 옆의 표지판. 앞뒤가 같다."""
    blue, deep, steel = '2f86c9', '1f5f96', '66757f'
    z = .064
    both = lambda: (at(), at(0, 0, .09, ry=180))                      # 앞면, 뒷면
    with part('Foot', '받침돌'):
        turned([(.24, 0, 'b3aca0'), (.24, .05, 'b3aca0'), (.20, .09, 'cbc4b7')], 12, cap=('b3aca0', 'd6d0c4'))
    with part('Pole', '기둥', (0, 0, 0)):
        turned([(.036, .08, steel), (.034, 2.36, steel), (.05, 2.37, '8b99a2'), (.012, 2.42, '9caab2')], 8)
    with part('BusPlate', '버스 그림판'):
        block(0, 2.02, .045, .60, .60, .035, deep, .012)
        for face_of in both():
            with face_of:
                panel(0, 2.02, z, .545, .545, 'fbf8ef', 1., .05)
                panel(0, 2.02, z+.001, .505, .505, blue, 1.02, .04)
                panel(0, 2.035, z+.002, .30, .33, 'fdfaf2', 1., .045)       # 버스 앞모습
                panel(0, 2.075, z+.003, .245, .13, deep, 1., .02)
                panel(0, 2.168, z+.003, .16, .024, deep, 1.)
                for x in (-.10, .10):
                    disc(x, 1.945, z+.003, .024, 'f3b73e')
                    panel(x, 1.855, z+.002, .055, .06, 'fdfaf2', 1., .012)
                    panel(x*1.68, 2.06, z+.002, .025, .10, 'fdfaf2', 1., .010)
    with part('NamePlate', '정류장 이름판'):                         # 이름과 노선표는 글자 대신 줄로
        block(0, 1.60, .045, .60, .17, .030, 'f6f1e4', .008)
        for face_of in both():
            with face_of:
                for i, w in enumerate((.10, .16, .08, .12)):
                    panel(-.19+(0, .15, .29, .40)[i], 1.60, z-.003, w*.8, .045, '3a4656', 1., .012)
    with part('Timetable', '노선표'):
        block(0, 1.17, .045, .40, .56, .030, steel, .010)
        for face_of in both():
            with face_of:
                panel(0, 1.17, z-.003, .35, .50, 'fbf6e6', 1., .015)
                panel(0, 1.375, z-.002, .30, .055, blue, 1., .012)
                for i in range(6):
                    y = 1.30-.058*i
                    panel(-.115, y, z-.002, .055, .030, ('e2533f', '3f9a5a', '2f86c9')[i % 3], 1., .008)
                    panel(.035, y, z-.002, (.19, .15, .20, .13, .18, .16)[i], .014, '8d97a1')


ALL = {vending: '자판기', trash_bin: '분리수거함', mailbox: '우체통', nopigeon_sign: '비둘기 먹이 금지 표지판', fountain: '분수대', bus_stop: '버스정류장',
       bus_sign: '버스정류장 표지판'}
MODEL = {'vending': 'prop_vending', 'trash_bin': 'prop_trashcan', 'mailbox': 'prop_postbox', 'nopigeon_sign': 'prop_nopigeon_sign',
         'fountain': 'prop_fountain', 'bus_stop': 'prop_busstop'}      # 생김새를 따른 원본. 버스 표지판은 원본 없이 지었다

if __name__ == '__main__':
    for build, ko in ALL.items():
        name = build.__name__
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        make(build, OUT/f'park_{name}.glb', ko)
        if name in MODEL:
            seen(MODEL[name])
