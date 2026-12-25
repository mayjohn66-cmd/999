"""구포구청장 (엔딩 전용): 도감 동물과 같은 점토로 빚은 작은 사람. 원화는 docs/references/event_npcs_lineup.jpg 4번.
빨간 올림머리, 금테 안경, 견장 달린 흰 재킷, "구청장" 어깨띠, 확성기.
    python3 tools/build_mayor.py        (numpy만 있으면 된다)"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from clay_kit import Model, ball, blend, brick, ring, rope, sm    # noqa: E402

OUT = Path(__file__).parent.parent/'assets/models/npcs/mayor_clay.glb'
SKIN, HAIR, SHINE, WHITE, NAVY, GOLD, RED = '#ffd8bf', '#a3213d', '#cf4a5c', '#f8f5ee', '#22305c', '#f2b632', '#cc2438'

# 어깨띠 글자: 칸(가로 0~1, 세로 0~1, 위가 1) 안의 획
LETTERS = {
    '구': [[(.16, .92), (.84, .92), (.80, .62)], [(.04, .42), (.96, .42)], [(.50, .42), (.50, .04)]],
    '청': [[(.28, 1.0), (.42, .96)], [(.08, .84), (.62, .84)], [(.36, .84), (.06, .52)], [(.36, .76), (.64, .54)],
          [(.62, .70), (.86, .70)], [(.88, 1.0), (.88, .46)]] + [[(.50+.22*np.cos(a), .20+.17*np.sin(a)) for a in np.linspace(0, 2*np.pi, 9)]],
    '장': [[(.08, .90), (.62, .90)], [(.36, .90), (.06, .52)], [(.36, .80), (.64, .54)],
          [(.78, 1.0), (.78, .46)], [(.78, .74), (.98, .74)]] + [[(.50+.22*np.cos(a), .20+.17*np.sin(a)) for a in np.linspace(0, 2*np.pi, 9)]],
}
# 어깨띠의 가운데 줄: 오른쪽 어깨(+X)에서 왼쪽 골반(-X)으로
SASH_TOP, SASH_LOW = np.array([.135, .845]), np.array([-.150, .530])


def mayor():
    m = Model('Mayor', {
        'Root': (None, (0, 0, 0)), 'Body': ('Root', (0, .52, 0)), 'Head': ('Body', (0, .87, .0)),
        'EyeL': ('Head', (-.094, 1.062, -.186)), 'EyeR': ('Head', (.094, 1.062, -.186)),
        'BrowL': ('Head', (-.098, 1.172, -.228)), 'BrowR': ('Head', (.098, 1.172, -.228)),
        'Mouth': ('Head', (0, .938, -.224)), 'Hair': ('Head', (0, 1.30, .09)),
        'ArmL': ('Body', (-.178, .790, 0)), 'ForeL': ('ArmL', (-.272, .650, -.005)), 'HandL': ('ForeL', (-.336, .515, -.020)),
        'ArmR': ('Body', (.178, .790, 0)), 'ForeR': ('ArmR', (.272, .650, -.005)), 'HandR': ('ForeR', (.336, .515, -.020)),
        'Mega': ('HandR', (.350, .470, -.022)),
        'LegL': ('Root', (-.072, .36, 0)), 'LegR': ('Root', (.072, .36, 0))})
    along = (SASH_LOW-SASH_TOP)/np.linalg.norm(SASH_LOW-SASH_TOP)
    side = np.array([-along[1], along[0]])

    # 몸: 재킷과 치마
    body = m.part(cell=.0135, soft=.010, spread=.05, ao=.6)
    body.add(ball((0, .735, .0), (.178, .125, .128)), WHITE, 'Body')
    body.add(rope([(0, .67, .0), (0, .585, .0)], [.138, .150]), WHITE, 'Body', .06)
    body.pair(lambda s: ball((.135*s, .785, .0), (.078, .066, .078)), WHITE, 'Body', .05)

    # 재킷에 얇게 덧댄 천: 몸 겉면에서 lift만큼 뜬 껍질을 where < 0인 곳만 남긴다
    def patch(where, lift, box):
        mid, half = (lift-.014)*.5, (lift+.014)*.5        # 안쪽은 몸속에 묻어 구멍이 나지 않게
        return lambda p: np.maximum(np.abs(body.dist(p)-mid)-half, where(p)), np.array(box[0], float), np.array(box[1], float)
    chest = ([-.26, .53, -.18], [.26, .90, .02])
    lapel = lambda p: np.abs(p[..., 0])-(.030+np.clip(p[..., 1]-.60, 0, .3)*.42)
    low = lambda p: np.maximum(.572-p[..., 1], p[..., 2]+.01)
    collar = m.part(cell=.0078, soft=.004, line=False, ao=.4)
    collar.add(patch(lambda p: np.maximum(lapel(p), low(p)), .006, chest), NAVY, 'Body', 0)
    collar.add(patch(lambda p: np.maximum(np.abs(lapel(p)+.004)-.005, low(p)), .009, chest), GOLD, 'Body', 0)
    off = lambda p: np.abs((p[..., :2]-SASH_TOP)@side)
    run = lambda p: np.maximum(-.075-(p[..., :2]-SASH_TOP)@along, (p[..., :2]-SASH_TOP)@along-.455)
    around = ([-.26, .48, -.20], [.28, .93, .20])
    sash = m.part(cell=.0085, soft=.004, line=False, ao=.4)
    sash.add(patch(lambda p: np.maximum(off(p)-.052, run(p)), .013, around), '#fffdf8', 'Body', 0)
    sash.add(patch(lambda p: np.maximum(np.abs(off(p)-.054)-.0058, run(p)), .0155, around), GOLD, 'Body', 0)
    hem = m.part(cell=.0095, soft=.004, line=False, ao=.4)
    hem.add(patch(lambda p: np.abs(p[..., 1]-.545)-.008, .007, ([-.22, .52, -.20], [.22, .57, .20])), GOLD, 'Body', 0)
    skirt = m.part(cell=.0125, spread=.05, paint=lambda p, c, n: blend(c, GOLD, 1-sm(.007, .011, np.abs(p[:, 1]-.318))))
    skirt.add(rope([(0, .535, .0), (0, .44, .0), (0, .335, -.005)], [.138, .146, .134]), NAVY, 'Body')
    skirt.pair(lambda s: ball((.05*s, .33, -.005), (.092, .075, .115)), NAVY, 'Body', .05)
    skirt.cut(brick((0, .20, 0), (.3, .092, .3), .004), '#141d3c', .012)      # 치맛단은 반듯하게
    legs = m.part(cell=.0145)
    legs.pair(lambda s: rope([(.072*s, .34, .0), (.074*s, .20, .004), (.074*s, .075, .006)], [.052, .047, .036]), '#4a3a48', 'Leg*', 0)
    shoes = m.part(cell=.0125, paint=lambda p, c, n: blend(c, GOLD, sm(.045, .055, p[:, 2])))
    shoes.pair(lambda s: ball((.076*s, .040, -.038), (.047, .036, .082)), NAVY, 'Leg*', 0)
    shoes.pair(lambda s: rope([(.076*s, .060, .050), (.076*s, .012, .058)], [.026, .015]), NAVY, 'Leg*', .02)

    # 팔: 흰 소매, 붉은 소맷부리, 손
    def sleeve(p, c, n):
        d = np.linalg.norm(np.abs(p)*[1, 1, 1]-np.array([.331, .525, .018]), axis=1)
        return blend(c, RED, 1-sm(.060, .066, d))
    arms = m.part(cell=.0110, spread=.030, paint=sleeve, ao=.7)
    arms.pair(lambda s: rope([(.178*s, .790, .0), (.230*s, .715, -.002)], [.066, .060]), WHITE, 'Arm*', .03)
    arms.pair(lambda s: rope([(.230*s, .715, -.002), (.272*s, .650, -.005), (.328*s, .532, -.018)], [.060, .056, .060]), WHITE, 'Fore*', .02)
    trim = m.part(cell=.0105, soft=.004)
    trim.pair(lambda s: ring((.314*s, .560, -.014), .058, .0085, (0, 0, 25*s)), GOLD, 'Fore*', 0)
    hands = m.part(cell=.0115)
    hands.pair(lambda s: ball((.350*s, .478, -.022), (.044, .052, .046), (0, 0, 24*s)), SKIN, 'Hand*', 0)
    hands.pair(lambda s: rope([(.328*s, .498, -.050), (.330*s, .466, -.074)], [.021, .017]), SKIN, 'Hand*', .02)

    # 견장: 금판과 술
    gold = m.part(cell=.0125, soft=.004)
    gold.pair(lambda s: brick((.183*s, .852, .0), (.074, .014, .058), .013, (0, 0, -20*s)), GOLD, 'Arm*', 0)
    for a in np.linspace(-80, 80, 7):
        t = np.radians(a)
        gold.pair(lambda s: rope([((.206+.044*np.cos(t))*s, .838-.012*np.cos(t), .056*np.sin(t)), ((.216+.050*np.cos(t))*s, .786-.012*np.cos(t), .060*np.sin(t))], [.0150, .0135]), '#e2a01e', 'Arm*', .004)
    dots = m.part(cell=.0070, soft=.004, line=False)
    for y in (.665, .615):
        dots.pair(lambda s: ball(body.skin([(.075*s, y, -.14)], .001)[0], (.013, .013, .010)), GOLD, 'Body', 0)

    # 목과 붉은 스카프
    neck = m.part(cell=.0125)
    neck.add(rope([(0, .82, .008), (0, .90, .006)], [.056, .054]), SKIN, 'Head', 0)
    tie = m.part(cell=.0115, soft=.005)
    tie.add(ring((0, .846, .004), .066, .020, (-6, 0, 0)), '#fffdf8', 'Body', 0)
    tie.add(ball((0, .826, -.092), (.030, .024, .022)), RED, 'Body', 0)
    tie.pair(lambda s: ball((.040*s, .790, -.122), (.030, .046, .016), (14, 0, 24*s)), RED, 'Body', .012)
    tie.add(ball((0, .772, -.130), (.024, .048, .014), (12, 0, 0)), '#b01c30', 'Body', .008)
    tie.add(ball((0, .828, -.114), (.013, .013, .010)), GOLD, 'Body', 0)

    # 얼굴
    def face(p, c, n):
        for s in (-1, 1):
            c = blend(c, '#ff9f8c', (1-sm(.020, .058, np.linalg.norm((p-[.150*s, .968, -.180])*[1, 1.35, 1], axis=1)))*.75)
        return c
    head = m.part(cell=.0135, paint=face, ao=.42)
    head.add(ball((0, 1.065, -.005), (.236, .222, .215)), SKIN, 'Head')
    head.add(ball((0, .945, -.035), (.150, .092, .148)), SKIN, 'Head', .10)
    head.pair(lambda s: ball((.238*s, 1.035, .018), (.028, .048, .034)), SKIN, 'Head', .02)
    head.add(ball((0, 1.000, -.222), (.017, .015, .015)), '#ffc5a8', 'Head', .02)

    # 머리카락: 뒤통수, 옆으로 넘긴 앞머리, 옆머리, 땋아 올린 머리
    def glow(p, c, n):
        x, y, z = p.T
        band = np.exp(-((y-1.245-.03*np.cos(x*9))/.022)**2)*sm(.02, -.06, z)
        return blend(blend(c, SHINE, band*.85), '#7d1730', sm(1.02, .90, y)*.5)
    hair = m.part(cell=.0150, soft=.010, paint=glow)
    hair.add(ball((0, 1.105, .030), (.262, .248, .240)), HAIR, 'Head')
    hair.add(ball((0, .985, .100), (.205, .115, .130)), HAIR, 'Head', .06)
    hair.cut(ball((0, 1.005, -.205), (.200, .185, .190)), None, .02)
    hair.cut(brick((0, .90, -.150), (.215, .16, .130), .05), None, .02)
    # 가르마는 왼쪽(-X) 위
    for pts, rr in [
        ([(-.075, 1.325, -.110), (.030, 1.300, -.196), (.140, 1.225, -.212), (.220, 1.105, -.150)], [.050, .054, .048, .024]),
        ([(-.060, 1.338, -.090), (.085, 1.318, -.150), (.205, 1.225, -.135), (.245, 1.090, -.085)], [.052, .056, .050, .030]),
        ([(-.080, 1.322, -.108), (-.160, 1.262, -.172), (-.216, 1.165, -.160), (-.232, 1.070, -.110)], [.048, .050, .042, .024]),
    ]:
        hair.add(rope(pts, rr), HAIR, 'Head', .022)
    # 뒤에서 위로 빗어 올린 결
    for a in np.linspace(-1.45, 1.45, 9):
        arc3 = [(np.sin(a)*.262*np.cos(t), 1.105+.250*np.sin(t), .030+np.cos(a)*.244*np.cos(t)) for t in np.linspace(-.55, 1.12, 8)]
        hair.cut(rope(arc3, [.0075]*len(arc3)), '#741530', .014)
    hair.pair(lambda s: rope([(.238*s, 1.110, -.075), (.246*s, 1.000, -.080), (.222*s, .895, -.092)], [.030, .024, .009]), HAIR, 'Head', .02)
    bun = m.part(cell=.0145, soft=.010, paint=lambda p, c, n: blend(blend(c, SHINE, sm(.35, .95, n[:, 1])*.6), '#7d1730', sm(.2, -.6, n[:, 1])*.5))
    bun.add(ball((0, 1.400, .085), (.085, .075, .085)), HAIR, 'Hair')
    for i in range(11):
        a = i/11*2*np.pi
        bun.add(ball((.108*np.cos(a), 1.372+.030*np.sin(a), .085+.108*np.sin(a)), (.050, .043, .034), (0, -np.degrees(a), 38)), HAIR, 'Hair', .012)
    pin = m.part(cell=.0100, soft=.004)
    pin.add(rope([(-.150, 1.432, .040), (.170, 1.392, .070)], [.0095, .0095]), GOLD, 'Hair', 0)
    pin.add(ball((-.160, 1.434, .039), .024), GOLD, 'Hair', 0)
    pin.pair(lambda s: ball((.243*s, .972, .012), (.013, .020, .013)), GOLD, 'Head', 0)

    # 속눈썹, 눈썹, 반테 안경
    lash = m.part(cell=.0060, soft=.003, line=False, ao=0)
    arc = lambda s, r, a0, a1, z, lift=0: [((.094+r*np.cos(np.radians(a)))*s, 1.062+lift+r*np.sin(np.radians(a)), z+.030*abs(np.cos(np.radians(a)))) for a in np.linspace(a0, a1, 13)]
    lash.pair(lambda s: rope(arc(s, .071, 14, 160, -.243), [.0045, .0060, .0072, .0082, .0088, .0091, .0092, .0090, .0086, .0080, .0072, .0062, .0050]), '#3a1622', 'Eye*', 0)
    lash.pair(lambda s: rope([(.160*s, 1.084, -.212), (.182*s, 1.104, -.196)], [.0085, .0040]), '#3a1622', 'Eye*', 0)
    brow = m.part(cell=.0066, soft=.003, line=False, ao=0)
    brow.pair(lambda s: rope([(.046*s, 1.160, -.243), (.098*s, 1.180, -.236), (.150*s, 1.176, -.212)], [.0088, .0098, .0048]), '#6d1229', 'Brow*', 0)
    rim = m.part(cell=.0056, soft=.003, line=False, ao=.3)
    rim.pair(lambda s: rope(arc(s, .083, -186, 6, -.258), [.0056]*13), GOLD, 'Head', 0)
    rim.add(rope([(-.012, 1.066, -.262), (0, 1.072, -.264), (.012, 1.066, -.262)], [.0056]*3), GOLD, 'Head', 0)
    rim.pair(lambda s: rope([(.176*s, 1.070, -.228), (.236*s, 1.066, -.060)], [.0056, .0056]), GOLD, 'Head', 0)

    # 입: Mouth 뼈를 위아래로 늘려 벌린다
    mouth = m.part(cell=.0060, soft=.004, line=False, ao=0)
    mouth.add(ball((0, .938, -.196), (.056, .046, .022)), '#7a1526', 'Mouth', 0)
    mouth.add(ball((0, .914, -.204), (.034, .020, .018)), '#f0717a', 'Mouth', 0)
    mouth.add(brick((0, .970, -.206), (.034, .008, .010), .005), '#ffffff', 'Mouth', 0)

    # 확성기: 손에 쥔 채 앞(-Z)을 본다
    def horn_paint(p, c, n):
        away = np.hypot(p[:, 0]-.350, p[:, 1]-.566)
        c = blend(c, RED, sm(-.030, -.024, p[:, 2]))
        c = blend(c, '#8f1a28', sm(-.05, -.25, n[:, 2])*sm(-.06, -.09, p[:, 2])*(1-sm(.080, .092, away)))
        return blend(c, GOLD, sm(.082, .090, away)*sm(-.225, -.232, p[:, 2]))
    horn = m.part(cell=.0125, soft=.004, paint=horn_paint)
    horn.add(rope([(.350, .562, .075), (.350, .562, -.010)], [.026, .030]), WHITE, 'Mega', 0)
    horn.add(rope([(.350, .562, -.010), (.350, .566, -.180), (.350, .568, -.250)], [.030, .072, .108]), WHITE, 'Mega', .01)
    horn.cut(ball((.350, .570, -.345), (.105, .105, .105)), '#8f1a28', .006)
    horn.cut(brick((.350, .570, -.420), (.20, .20, .145), .005), None, .002)
    horn.add(rope([(.350, .545, .010), (.350, .432, -.005)], [.020, .020]), NAVY, 'Mega', .01)

    # 어깨띠 글자
    word = m.part(cell=.0050, soft=.003, line=False, ao=0)
    size = .066
    for i, ch in enumerate('구청장'):
        mid = SASH_TOP+along*(.172+i*.077)
        for stroke in LETTERS[ch]:
            pts = []
            for u, v in stroke:
                # 글자는 똑바로 서고 띠를 따라 내려간다. 보는 사람에게 바로 읽히도록 가로를 뒤집는다
                q = mid+np.array([-(u-.5)*size, (v-.5)*size])
                pts.append((q[0], q[1], -.14))
            word.add(rope(body.skin(pts, .0145), [.0050]*len(pts)), '#b3182c', 'Body', 0)
    return m


if __name__ == '__main__':
    points, tris = mayor().export(OUT)
    print(f'mayor: 점 {points}, 삼각형 {tris}')
