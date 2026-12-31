"""자동 살포기 넷: 빵가루 스프링클러, 식빵 투석기, 무인 배급기, 회전 포탑.
광장 소품과 같은 결(각진 면, 단색, 그림 없음)이다. 생김새는 기획에서 온 모델(docs/models/props/prop_auto_*)을 따랐다.
  python3 tools/build_gear.py [이름 …]   →  assets/models/gear/prop_auto_<이름>.glb
이름 붙은 부품으로 나뉘어 있어 하나씩 고치거나 갈아 끼울 수 있다 (부품 이름표: assets/models/park/README.md).
앞은 -Z, 원점은 바닥 한가운데, 왼쪽(Left)은 −X다. 키는 docs/data/auto_dispensers.csv의 world_height_m이다.
게임이 움직이는 부품(scripts/gear_models.gd): 도는 부분 Move(축이 원점), 미끄러지는 Drawer와 MuzzleLeft · MuzzleRight. 여기에 딸린 부품은 함께 움직인다.
게임이 기대는 자리(scripts/plaza_feeders.gd): 스프링클러의 네 분사구, 투석기의 바가지 CUP, 배급기의 서랍 CHUTE와 간판 SIGN, 포탑의 포구 MUZZLE.
손 도구 7종은 받은 모델 그대로이고 tools/pack_gear.py가 싼다."""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

from facet import at, beam, block, face, flat, lift, loft, make, ngon, panel, part, pipe, pocket, rect, rim, rod, seen, slab, stroke, turned, wall

OUT = Path(__file__).resolve().parents[1]/'assets/models/gear'
INK, STEEL, SILVER = '3b454e', '66757f', 'b4bfc5'
YELLOW, AMBER = 'f4bd33', 'dd9f22'
ORANGE, CREAM = 'ee7434', 'fbeccb'
LID = 'efddb4'
CRUST, CRUMB = 'cb8232', 'f6dfae'
WOOD = ('9c5a28', 'a96630', '8d4f22', 'b5733a')
GRAIN = 'd3a064'                     # 통나무를 자른 면
ROPE = ('e4cb97', 'd0b27a')
HOLE = '262d36'
SIDES = ((-1, 'Left', '왼쪽 '), (1, 'Right', '오른쪽 '))


def loaf(x, y, z, long, fat, yaw=0., tilt=0., c=CRUST, cuts=3):
    """칼집을 낸 길쭉한 빵"""
    ends = ((-.50, .30), (-.36, .80), (-.10, 1.), (.14, .98), (.38, .76), (.50, .28))

    def skin(u, side):
        """길이의 u 자리에서 등(0)과 옆구리(±1)의 점. 겉면에서 살짝 떠 있다"""
        for (u0, r0), (u1, r1) in zip(ends, ends[1:]):
            if u0 <= u <= u1:
                r = fat*(r0+(r1-r0)*(u-u0)/(u1-u0))+fat*.02
        up, out = ((.924, .383), (.60, .706))[abs(side)-1]
        return (long*u, r*up*.94+fat*.04, r*out*(1 if side > 0 else -1))
    with at(x, y, z, ry=yaw, rz=tilt):
        loft([[(long*u, fat*r*.94*sin(tau*(k+.5)/8)+fat*.04, fat*r*cos(tau*(k+.5)/8)) for k in range(8)] for u, r in ends], c)
        for i in range(cuts):
            u = -.22+.44*i/max(1, cuts-1)
            for p, q in ((-2, -1), (-1, 1), (1, 2)):
                lean = lambda side: .045*side
                face([skin(u-.035+lean(p), p), skin(u-.035+lean(q), q), skin(u+.035+lean(q), q), skin(u+.035+lean(p), p)], CRUMB)


def bread(name, x, y, z, long, fat, yaw=0., tilt=0., c=CRUST, cuts=3):
    """따로 떼어 낼 수 있는 빵 하나"""
    with at(x, y, z, ry=yaw, rz=tilt), part(name, '빵', (0, 0, 0)):
        loaf(0, 0, 0, long, fat, 0, 0, c, cuts)


def toast(z, size, deep, crust='c98540', soft='f7dfa9'):
    """앞을 보는 식빵 한 쪽 (가운데가 원점)"""
    line = [(-.40, -.50), (.40, -.50), (.44, -.44), (.41, .06), (.50, .20), (.47, .38), (.33, .49), (-.33, .49), (-.47, .38), (-.50, .20), (-.41, .06), (-.44, -.44)]
    out = [(x*size, y*size) for x, y in line]
    slab(out, z, z+deep, crust, 'z')
    flat(lift([(x*.80, y*.80) for x, y in out], z+deep+.002, 'z'), soft)


# --------------------------------------------------------------------------- 스프링클러
def sprinkler():
    """노란 네 발 위에서 네 갈래 팔과 빵가루 병이 돈다."""
    for k in range(4):
        with at(ry=45+90*k), part(f'Leg{k+1}', '다리', (0, 0, 0)):
            beam((0, .030, -.045), (0, .030, -.315), .046, .038, YELLOW, .008)
            beam((0, .034, -.300), (0, .168, -.055), .040, .036, AMBER, .007)
            block(0, .021, -.318, .066, .042, .058, YELLOW, .010)
    with part('Socket', '가운데 기둥', (0, 0, 0)):
        turned([(.056, 0, INK), (.056, .046, INK), (.043, .060, STEEL), (.043, .150, INK)], 8)
        turned([(.074, .150, YELLOW), (.088, .160, YELLOW), (.088, .192, YELLOW), (.070, .200, YELLOW)], 8)
    with part('Move', '도는 부분', (0, .2, 0)):
        with part('Head', '머리'):
            turned([(.038, .195, STEEL), (.038, .238, STEEL)], 8)
            with at(ry=45):
                block(0, .283, 0, .122, .092, .122, INK, .014)
            turned([(.052, .326, STEEL), (.052, .344, STEEL)], 8)
        for k in range(4):
            with at(0, .280, 0, ry=45+90*k), part(f'Nozzle{k+1}', '분사구', (0, 0, 0)), at(rx=4):
                rod((0, 0, -.050), (0, 0, -.165), .022, STEEL, 6)
                rod((0, 0, -.150), (0, 0, -.208), .040, ORANGE, 8)
                loft([lift(ngon(r, 8, .5), z, 'z') for r, z in ((.027, -.205), (.031, -.310), (.040, -.322), (.040, -.340))], INK, caps=(True, False))
                loft([lift(ngon(r, 8, .5), z, 'z') for r, z in ((.040, -.340), (.026, -.340), (.022, -.310))], [SILVER, HOLE], caps=(False, True), cap=(HOLE, HOLE), inward=True)
        with part('Jar', '빵가루 병', (0, .342, 0)):                  # 아래는 울퉁불퉁 쌓인 빵가루, 위는 빈 유리
            heap = [(p, .436+.020*(k % 2)+.006*(k % 3), q) for k, (p, q) in enumerate(ngon(.0945, 8, .5))]
            loft([lift(ngon(.050, 8, .5), .342), lift(ngon(.086, 8, .5), .378), lift(ngon(.094, 8, .5), .392), heap,
                  lift(ngon(.094, 8, .5), .478), lift(ngon(.066, 8, .5), .502)], ['c98f45', 'd9a255', 'e6b468', 'dfe9ea', 'f0f5f4'])
        with part('JarLid', '병뚜껑', (0, .5, 0)):
            turned([(.066, .500, LID), (.074, .506, LID), (.074, .536, LID), (.060, .550, LID)], 8)


# --------------------------------------------------------------------------- 투석기
def wood(a, b, w, h, k=0, edge=.010):
    beam(a, b, w, h, WOOD[k % 4], edge, cap=(GRAIN, GRAIN))


def catapult():
    """숟가락 팔이 밧줄 다발을 축으로 넘어간다. 팔은 뒤(+Z)로 누워 있다가 앞(-Z)으로 튕긴다."""
    for s, side, ko in SIDES:
        x = .262*s
        with part('Rail'+side, ko+'긴 받침'):
            wood((x, .058, -.490), (x, .192, .548), .078, .112, 0 if s < 0 else 1)
        with part('Post'+side, ko+'기둥'):
            wood((x, .100, -.118), (x*.985, .665, -.158), .070, .088, 3 if s < 0 else 2)
        with part('Braces'+side, ko+'버팀목'):
            wood((x*1.02, .092, -.400), (x*1.02, .545, -.205), .046, .056, 2)
            wood((x*1.02, .195, .235), (x*1.02, .545, -.115), .046, .056, 1)
        with at(.385*s, .145, .335, ry=90*s), part('Wheel'+side, ko+'바퀴', (0, 0, 0)):      # 널빤지를 댄 둥근 판
            slab(ngon(.145, 12, .5), -.034, .024, WOOD[2], 'z')
            slab(ngon(.118, 12, .5), .020, .034, WOOD[3], 'z')
            for u in (-.040, .040):
                stroke((u, -.106), (u, .106), .0350, .007, '6f3f1b')
            slab(ngon(.040, 8, .5), .030, .040, WOOD[2], 'z')
            rod((0, 0, -.025), (0, 0, .043), .020, STEEL, 6)
    with part('Stop', '팔이 부딪히는 가로대'):
        wood((-.30, .600, -.153), (.30, .600, -.153), .070, .064, 1)
        for s in (-1, 1):
            rod((.290*s, .596, -.153), (.318*s, .596, -.153), .026, STEEL, 6)
    for i, (y, z, w, h, k) in enumerate(((.072, -.415, .070, .070, 3), (.172, .420, .070, .070, 0), (.128, .070, .062, .058, 2))):
        with part(f'Beam{i+1}', '아래 가로대'):
            wood((-.24, y, z), (.24, y, z), w, h, k)
    with part('Axle', '축과 쇠고리'):
        rod((-.285, .235, -.15), (.285, .235, -.15), .016, STEEL, 6)
        for s in (-1, 1):
            rod((.290*s, .235, -.15), (.330*s, .235, -.15), .036, STEEL, 6)
    with part('Rope', '밧줄 다발'):
        for i in range(10):
            x = -.205+.0455*i
            if abs(x) > .045:
                rod((x-.021, .235, -.15), (x+.021, .235, -.15), .052 if i % 2 else .047, ROPE[i % 2], 8)
    # 팔은 축을 지나 뒤 위로 뻗는다
    rise, run = .561, .828
    with part('Move', '넘어가는 부분', (0, .235, -.15)):
        low, neck = (0, .235-.13*rise, -.15-.13*run), (0, .640, .335)
        with part('Arm', '팔'):
            wood(low, neck, .072, .062, 3, .012)
        with part('ArmRope', '팔을 묶은 밧줄'):
            for i in range(4):
                t = -.060+.030*i
                c = (0, neck[1]+t*rise, neck[2]+t*run)
                d = .013
                beam((c[0], c[1]-d*rise, c[2]-d*run), (c[0], c[1]+d*rise, c[2]+d*run), .094, .084, ROPE[i % 2], .016)
        with at(0, .7665, .500, rx=-34.1), part('Cup', '바가지', (0, 0, 0)):          # 위(+Y)가 열려 있다
            turned([(.070, -.082, WOOD[2]), (.112, -.056, WOOD[0]), (.140, -.006, WOOD[1]), (.140, .006, WOOD[3]), (.112, .006, GRAIN)], 10, 0., caps=(True, False))
            loft([lift(ngon(r, 10, 0.), y) for r, y in ((.062, -.052), (.112, .006))], WOOD[2], caps=(False, False), inward=True)
            face(lift(ngon(.063, 10, 0.), -.052)[::-1], '7d4a20')
            loft([[(-.036, -.060, -.19), (.036, -.060, -.19), (.036, .002, -.19), (-.036, .002, -.19)],
                  [(-.058, -.062, -.095), (.058, -.062, -.095), (.058, .004, -.095), (-.058, .004, -.095)]], WOOD[1])


# --------------------------------------------------------------------------- 무인 배급기
def kiosk():
    """차양을 친 노란 빵 진열장. 아래 서랍이 열리며 빵이 쏟아진다."""
    w, back, front, low, high = .430, -.350, .385, .090, 1.250
    window, drawer = (-.300, .300, .770, 1.110), (-.300, .300, .170, .430)
    turned_round = lambda: at(ry=180)                                 # 앞을 +Z로 빚어 돌려 놓는다
    with part('Plinth', '받침'), turned_round():
        block(0, .045, 0, 1.020, .090, .840, STEEL, .016)
    with part('Cabinet', '몸통'), turned_round():
        wall(-w, w, low, high, front, [window, drawer], CREAM)
        with at(ry=180):
            wall(-w, w, low, high, -back, [], CREAM)
        for s in (-1, 1):
            with at(ry=90*s):
                a, b = (-front, -back) if s > 0 else (back, front)
                wall(a, b, low, high, w, [], CREAM)
    with part('Frame', '노란 틀'), turned_round():
        for s in (-1, 1):
            for z in (back+.02, front-.02):
                block(s*(w-.018), (low+high)/2, z, .080, high-low, .080, YELLOW, .012)
        for y in (low+.030, high-.045):
            block(0, y, front+.006, 2*w-.06, .060, .020, YELLOW)
            block(0, y, back-.006, 2*w-.06, .060, .020, YELLOW)
    for s, side, ko in SIDES:                                         # 돌려 놓기 전에는 −s 쪽이다
        a, b = (-front, -back) if s < 0 else (back, front)
        with part('SideArt'+side, ko+'옆면의 식빵 그림'), turned_round(), at(ry=-90*s), at((a+b)/2, .690, w):
            toast(-.004, .330, .012)
    with part('BackDoor', '뒷문', (-.260, .640, -back+.006)):         # 점검문. 손잡이 맞은편이 경첩이다
        block(0, .640, -back+.006, .520, .800, .020, SILVER, .006)
        for i in range(4):
            panel(0, .900-.045*i, -back+.0165, .300, .020, STEEL)
        block(.190, .600, -back+.022, .030, .110, .020, STEEL, .006)
    a, b, lo, hi = window
    with part('Window', '진열창'), turned_round():
        pocket([(a, lo), (b, lo), (b, hi), (a, hi)], front, .19, 'b9854c', 'a8733c')
        rim(rect(b-a+.060, hi-lo+.060, 0, 0, (lo+hi)/2), rect(b-a, hi-lo, 0, 0, (lo+hi)/2), front+.022, SILVER)
        loft([lift(rect(b-a+.060, hi-lo+.060, 0, 0, (lo+hi)/2), v, 'z') for v in (front, front+.022)], SILVER, caps=(False, False))
        loft([lift(rect(b-a, hi-lo, 0, 0, (lo+hi)/2), v, 'z') for v in (front, front+.022)], STEEL, caps=(False, False), inward=True)
        block(0, (lo+hi)/2-.004, front-.095, b-a, .016, .180, SILVER)
    with turned_round():
        for row in range(2):                                          # 진열창의 빵 두 줄
            for i in range(4):
                bread(f'WindowBread{row*4+i+1}', -.217+.145*i, lo+.050+.170*row, front-.085, .170, .052, 62, 0, (CRUST, 'c98235')[(i+row) % 2], 2)
    for i, (y, c) in enumerate(((.655, ORANGE), (.560, YELLOW))):
        with part(f'Button{i+1}', '단추'), turned_round():
            block(-.245, y, front+.010, .096, .082, .022, SILVER, .006)
            block(-.245, y, front+.020, .060, .050, .024, c, .008)
    with part('Sign', '식빵 간판'), turned_round(), at(0, .575, front):
        toast(.002, .262, .034)
    with part('CoinSlot', '돈 넣는 곳'), turned_round():
        block(.238, .610, front+.010, .116, .180, .022, SILVER, .006)
        panel(.238, .610, front+.0225, .084, .142, INK)
        block(.238, .600, front+.026, .060, .030, .020, SILVER, .004)
        panel(.238, .655, front+.0240, .050, .012, 'ffd76a')
    # 서랍: 앞으로 기운 쟁반에 빵이 담겨 있다
    a, b, lo, hi = drawer
    with part('DrawerBay', '서랍 자리'), turned_round():
        pocket([(a, lo), (b, lo), (b, hi), (a, hi)], front, .20, INK, HOLE)
        rim(rect(b-a+.056, hi-lo+.056, 0, 0, (lo+hi)/2), rect(b-a, hi-lo, 0, 0, (lo+hi)/2), front+.018, SILVER)
        loft([lift(rect(b-a+.056, hi-lo+.056, 0, 0, (lo+hi)/2), v, 'z') for v in (front, front+.018)], SILVER, caps=(False, False))
    z0, z1, z2 = front-.110, front+.115, front+.255
    foot, lip = lo+.012, lo+.170
    with part('Drawer', '서랍', (0, foot, -front)), turned_round():
        u = .282
        for s in (-1, 1):
            x = u*s
            slab([(z0, foot+.002), (z1-.006, foot+.002), (z2-.006, lip), (z0, lip)], min(x-.002*s, x-.016*s), max(x-.002*s, x-.016*s), SILVER, 'x')
        face([(-u, foot, z0), (u, foot, z0), (u, foot, z1), (-u, foot, z1)][::-1], STEEL)
        face([(-u, foot+.012, z0), (-u, foot+.012, z1), (u, foot+.012, z1), (u, foot+.012, z0)], STEEL)
        n = 5
        for i in range(n):
            p, q = -u+2*u*i/n, -u+2*u*(i+1)/n
            c = ORANGE if i % 2 == 0 else CREAM
            face([(p, foot, z1), (q, foot, z1), (q, lip, z2), (p, lip, z2)], c)
            face([(q, foot, z1-.018), (p, foot, z1-.018), (p, lip, z2-.018), (q, lip, z2-.018)], c)
        block(0, lip+.004, z2-.010, 2*u+.012, .020, .036, SILVER)
        bread('DrawerBread1', -.135, lo+.105, front+.060, .235, .066, 14, 10)
        bread('DrawerBread2', .115, lo+.112, front+.075, .235, .068, -22, -8, 'c98235')
        bread('DrawerBread3', .000, lo+.090, front-.020, .230, .062, 4)
    with part('Awning', '차양'), turned_round():
        # 주황과 크림 줄무늬, 물결 모양 끝단
        ridge, eave = 1.450, 1.318
        n, half = 6, .510
        deep, slope, nose = -.400, .180, .500
        for i in range(n):
            p, q = -half+2*half*i/n, -half+2*half*(i+1)/n
            c = CREAM if i % 2 else ORANGE
            face([(p, ridge, slope), (q, ridge, slope), (q, ridge, deep), (p, ridge, deep)], c)
            face([(p, eave, nose), (q, eave, nose), (q, ridge, slope), (p, ridge, slope)], c)
            m, r = (p+q)/2, (q-p)/2
            skirt = [(p, eave), (p, eave-.066)]+[(m-r*cos(pi*t/4), eave-.066-.040*sin(pi*t/4)) for t in (1, 2, 3)]+[(q, eave-.066), (q, eave)]
            face(lift(skirt, nose, 'z'), c)
            with at(ry=180):
                face(lift([(-x, y+.050) for x, y in skirt][::-1], -deep, 'z'), c)
                face([(-q, eave+.050, -deep), (-p, eave+.050, -deep), (-p, ridge, -deep), (-q, ridge, -deep)], c)
        for s in (-1, 1):
            x = half*s
            edge = [(deep, ridge), (slope, ridge), (nose, eave)]
            for i in range(5):
                p, q = deep+(nose-deep)*i/5, deep+(nose-deep)*(i+1)/5
                c = ORANGE if i % 2 == 0 else CREAM
                top = lambda z: ridge if z <= slope else ridge+(eave-ridge)*(z-slope)/(nose-slope)
                m, r = (p+q)/2, (q-p)/2
                line = [(p, top(p)), (p, eave-.066)]+[(m-r*cos(pi*t/4), eave-.066-.040*sin(pi*t/4)) for t in (1, 2, 3)]+[(q, eave-.066), (q, top(q))]
                if p < slope < q:
                    line.append((slope, ridge))
                pts = [(x, y, z) for z, y in line]
                face(pts[::-1] if s > 0 else pts, c)
        u = half-.004
        face([(-u, eave-.030, deep+.004), (u, eave-.030, deep+.004), (u, eave-.030, nose-.004), (-u, eave-.030, nose-.004)], 'b98a55')


# --------------------------------------------------------------------------- 회전 포탑
def turret():
    """줄무늬 받침 위에서 몸통이 돈다. 쏠 때 포구가 한 쪽씩 뒤로 밀린다."""
    with part('Base', '받침', (0, 0, 0)):
        turned([(.459, 0, INK), (.459, .046, INK), (.438, .066, STEEL), (.392, .070, INK)], 8, caps=(True, False))
        turned([(.392, .066, YELLOW), (.378, .196, YELLOW)], 8, caps=(False, True))
        for k in range(8):                                            # 경고 줄무늬
            a, b = tau*(k-.5)/8, tau*(k+.5)/8
            at_ = lambda u, v: tuple(((.3935+(.3795-.3935)*v)*(cos(a)+(cos(b)-cos(a))*u), .066+.130*v, (.3935+(.3795-.3935)*v)*(sin(a)+(sin(b)-sin(a))*u))[i] for i in range(3))
            for i in range(3):
                u = .035+.333*i
                flat([at_(u, 0), at_(u+.15, 0), at_(u+.30 if u+.30 < 1 else 1, 1), at_(u+.15, 1)][::-1], '2b323a')
    with part('Turntable', '받침 위의 판', (0, .194, 0)):
        turned([(.400, .194, INK), (.400, .216, STEEL), (.310, .226, INK), (.310, .250, STEEL)], 8)
    with part('Move', '도는 부분', (0, .24, 0)):
        with part('Neck', '목'):
            turned([(.262, .238, INK), (.262, .272, INK), (.240, .284, STEEL)], 8)
            loft([lift(rect(w, d, .02), y) for w, d, y in ((.200, .330, .280), (.170, .230, .400), (.170, .170, .560))], INK)
        with part('Yoke', '몸통을 떠받치는 받침'):
            block(0, .466, 0, .600, .058, .172, STEEL, .010)
            for s in (-1, 1):
                rod((.085*s, .372, 0), (.128*s, .372, 0), .098, STEEL, 8)
                rod((.120*s, .372, 0), (.196*s, .372, 0), .046, SILVER, 6)
                slab([(.300*s, .438), (.370*s, .500), (.370*s, .790), (.334*s, .790), (.334*s, .520), (.260*s, .474)], -.078, .078, STEEL, 'z')
                rod((.332*s, .745, 0), (.372*s, .745, 0), .092, STEEL, 8)
                rod((.366*s, .745, 0), (.402*s, .745, 0), .046, SILVER, 6)
        with part('Hull', '몸통'):
            block(0, .735, .020, .640, .350, .500, YELLOW, .034)
            block(0, .735, .020, .650, .060, .300, AMBER)
            for s in (-1, 1):
                for y in (.625, .845):
                    for z in (-.165, .205):
                        rod((.312*s, y, z), (.332*s, y, z), .020, STEEL, 6)
            block(0, .735, .290, .240, .170, .050, AMBER, .012)
        with part('Sight', '조준대'):
            block(0, .905, -.190, .120, .070, .090, STEEL, .012)
        # 두 포신: 앞쪽 포구는 쏠 때 .13 뒤로 밀린다
        for s, side, ko in SIDES:
            x = .150*s
            tube = lambda rows, c, caps, **more: loft([lift(ngon(r, 8, .5, x, .740), z, 'z') for r, z in rows], c, caps=caps, **more)
            with part('Barrel'+side, ko+'포신'):
                tube(((.150, -.222), (.150, -.262)), INK, (True, True))
                tube(((.126, -.260), (.126, -.392), (.112, -.402)), YELLOW, (False, True))
                tube(((.092, -.395), (.092, -.620)), STEEL, (False, True))
            with part('Muzzle'+side, ko+'포구'):
                tube(((.100, -.574), (.122, -.584), (.118, -.690), (.148, -.791)), [AMBER, YELLOW, YELLOW], (True, False))
                tube(((.148, -.791), (.108, -.791), (.086, -.640)), ['ffd45e', HOLE], (False, True), inward=True)
        for s, side, ko in SIDES:                                     # 뒤의 압축 공기통 둘과 관
            x = .268*s
            with part('Tank'+side, ko+'공기통'):
                with at(x, 0, .358):
                    turned([(.050, .560, AMBER), (.098, .600, AMBER), (.098, .640, YELLOW), (.103, .642, INK), (.103, .672, INK), (.098, .674, YELLOW), (.098, .808, YELLOW),
                            (.103, .810, INK), (.103, .840, INK), (.098, .842, YELLOW), (.098, .880, YELLOW), (.050, .920, AMBER)], 8)
                pipe([(x, .915, .358), (x, .965, .350), (x*.86, .985, .300), (x*.80, .950, .240)], .022, INK)
                pipe([(x, .565, .358), (x, .520, .345), (x*.70, .500, .280), (x*.45, .540, .180)], .022, INK)
        with part('Crate', '빵 상자'):
            loft([lift(rect(w, d, 0, 0, .010), y) for w, d, y in ((.430, .380, .905), (.560, .490, 1.050))], WOOD[1], caps=(True, False))
            loft([lift(rect(w, d, 0, 0, .010), y) for w, d, y in ((.600, .530, 1.045), (.612, .542, 1.100))], WOOD[3], caps=(True, False))
            rim(rect(.612, .542, 0, 0, .010), rect(.520, .450, 0, 0, .010), 1.100, GRAIN, axis='y')
            loft([lift(rect(w, d, 0, 0, .010), y) for w, d, y in ((.500, .430, 1.020), (.520, .450, 1.100))], WOOD[2], caps=(False, False), inward=True)
            face(lift(rect(.505, .435, 0, 0, .010), 1.030)[::-1], '74441f')
            for i, (x, y, z, yaw, tilt, c) in enumerate((       # 넘치게 담긴 빵
                    (-.150, 1.095, -.110, 28, 8, CRUST), (.135, 1.100, -.120, -24, -6, 'c98235'), (-.160, 1.100, .115, 75, 0, 'c98235'),
                    (.170, 1.095, .100, 100, 6, CRUST), (-.050, 1.150, -.050, -62, 10, 'dc9b48'), (.080, 1.150, .090, 36, -8, CRUST))):
                bread(f'Bread{i+1}', x, y, z, .250, .072, yaw, tilt, c)
        with part('Siren', '경광등', (0, 1.130, 0)):
            turned([(.075, 1.130, STEEL), (.075, 1.190, STEEL), (.062, 1.208, SILVER)], 8)
            turned([(.050, 1.206, 'e23a2c'), (.050, 1.256, 'e23a2c'), (.034, 1.288, 'f0554a'), (.012, 1.300, 'ff8a7e')], 8)


ALL = {sprinkler: '빵가루 스프링클러', catapult: '식빵 투석기', kiosk: '무인 배급기', turret: '회전 포탑'}

if __name__ == '__main__':
    for build, ko in ALL.items():
        name = build.__name__
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        make(build, OUT/f'prop_auto_{name}.glb', ko, lit=True)
        seen(f'prop_auto_{name}')
