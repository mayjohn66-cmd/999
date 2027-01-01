"""중앙 광장 본관 현관 안쪽 로비. 유리문 너머로 보이고, 엔딩에서 문이 열리면 그대로 드러난다.
build_plaza.py가 불러서 gupo_plaza.glb에 Lobby 묶음으로 함께 굽는다. 사람은 들어가지 않는다.
글자는 scripts/plaza_street.gd, 유리와 여닫이문은 scripts/plaza_looks.gd가 붙인다."""
from math import cos, sin, pi, tau

import glb_kit as glb
from plaza_street import Pen, INK

X, FRONT, BACK = 2.28, -21.98, -25.40
FLOOR, TOP = .47, 2.16
OAK, OAK_DARK, WALL, MINT = 'c79a68', 'a87848', 'f2e4c6', '55b3a8'


def disc(pen, x, y, z, r, c, n=20, a0=0., a1=tau):
    full = a1-a0 > 6.2
    pts = [(x+r*cos(a0+(a1-a0)*k/n), y+r*sin(a0+(a1-a0)*k/n), z) for k in range(n if full else n+1)]
    pen.face(pts, c)


def room(pen):
    long = (FRONT-BACK)/5
    for i in range(6):
        for j in range(5):
            x, z = -X+(i+.5)*X/3, FRONT-(j+.5)*long
            pen.plane(x, FLOOR, z, X/3, long, 'ecdfc4' if (i+j) % 2 else 'e2d2b2')
    pen.plane(0, FLOOR, FRONT+.31, 3.24, .62, 'd9caac')
    # 문으로 들어온 햇빛
    pen.face([(-1.05, FLOOR+.006, FRONT), (1.05, FLOOR+.006, FRONT), (.55, FLOOR+.006, FRONT-1.25), (-1.55, FLOOR+.006, FRONT-1.25)], 'fff5da')
    pen.plane(0, FLOOR+.010, -23.02, .92, 1.94, '3f8d86')
    pen.plane(0, FLOOR+.014, -23.02, .72, 1.78, '5fafa5')
    pen.front(-X, X, FLOOR, 1.10, BACK, OAK)
    pen.front(-X, X, 1.10, TOP, BACK, WALL)
    for i in range(1, 14):
        pen.box(-X+i*X/7, .78, BACK+.006, .018, .60, .012, 'b68857')
    pen.box(0, 1.11, BACK+.02, 2*X, .05, .05, OAK_DARK)
    pen.box(0, FLOOR+.04, BACK+.02, 2*X, .08, .05, OAK_DARK)
    for s in (-1, 1):
        x = s*X
        for y0, y1, c in ((FLOOR, 1.10, OAK), (1.10, TOP, WALL)):
            pen.face([(x, y0, FRONT), (x, y0, BACK), (x, y1, BACK), (x, y1, FRONT)], glb.scale(glb.rgb(c), .93 if s < 0 else .87))
        pen.box(x-s*.02, 1.11, (FRONT+BACK)/2, .05, .05, FRONT-BACK, OAK_DARK)
    pen.plane(0, TOP, (FRONT+BACK)/2, 2*X, FRONT-BACK, 'f4ead2')
    for z in (-22.7, -23.8, -24.9):
        for x in (-1.1, 1.1):
            pen.plane(x, TOP-.012, z, 1.24, .30, 'fffef4')


def crest(pen):
    """벽의 본관 휘장: 해와 두 날개"""
    x, y, z = 0, 1.50, BACK
    pen.box(x, 1.56, z+.02, 1.72, .84, .04, 'b9824e')
    pen.box(x, 1.56, z+.03, 1.60, .72, .04, 'c7925c')
    disc(pen, x, y+.05, z+.056, .315, '1f8583', 24)
    disc(pen, x, y+.05, z+.060, .270, 'fdf6e3', 24)
    disc(pen, x, y+.075, z+.064, .125, 'f2a02b', 14, 0, pi)
    for k in range(7):
        a = pi*(k+.5)/7
        c, s = cos(a), sin(a)
        pen.face([(x+.145*c-.018*s, y+.075+.145*s+.018*c, z+.064), (x+.145*c+.018*s, y+.075+.145*s-.018*c, z+.064), (x+.205*c, y+.075+.205*s, z+.064)], 'f2a02b')
    for s in (-1, 1):
        for k, (a, r) in enumerate(((.10, .235), (-.28, .225), (-.68, .20))):
            tip = (x+s*r*cos(a), y+.06+r*sin(a))
            pen.face([(x+s*.012, y-.150, z+.066+k*.002), (tip[0]-s*.012, tip[1]-.050, z+.066+k*.002), (tip[0], tip[1], z+.066+k*.002), (x+s*.07, y+.035-k*.05, z+.066+k*.002)],
                     ('2a9c93', '38aea3', '4cc0b3')[k])


def desk(pen):
    z = -24.30
    pen.box(0, .76, z, 2.20, .58, .44, 'c58a55')
    pen.box(0, .55, z+.012, 2.22, .16, .44, 'a56f3f')
    for x in (-.82, .82):
        pen.box(x, .80, z+.225, .44, .32, .012, 'd39c66')
    pen.box(0, .80, z+.232, .66, .30, .03, '2f7fb8')
    pen.box(0, 1.075, z+.02, 2.36, .055, .60, 'f6e7c8')
    # 화면, 화분, 부르는 종, 서류
    pen.box(-.66, 1.27, z-.05, .40, .27, .035, INK)
    pen.box(-.66, 1.27, z-.068, .36, .23, .01, '8fd0e6')
    pen.box(-.66, 1.12, z-.05, .06, .06, .05, INK)
    pen.box(-.66, 1.108, z-.05, .20, .014, .13, INK)
    pen.post(.84, z+.05, 1.10, 1.21, .055, .075, 'c4744d')
    for dx, y, r, c in ((0, 1.30, .10, '5f9f45'), (.07, 1.37, .07, '7cbc58'), (-.07, 1.36, .07, '6cae4e')):
        pen.blob(.84+dx, y, z+.05, r, r, r, c, 6, 3)
    pen.post(.40, z+.14, 1.10, 1.115, .055, .055, OAK_DARK, 10)
    pen.blob(.40, 1.125, z+.14, .045, .042, .045, 'f0b93c', 8, 4)
    for k in range(3):
        pen.box(-.18+.012*k, 1.108+.007*k, z+.12-.008*k, .22, .007, .15, ('ffffff', 'fbeccb', 'ffffff')[k])


def side_things(pen):
    # 왼쪽: 번호표 기계와 게시판
    x, z = -1.72, -22.86
    pen.box(x, FLOOR+.03, z, .42, .06, .38, INK)
    pen.box(x, .90, z, .32, .80, .26, 'f4efe2')
    pen.box(x, 1.16, z+.128, .24, .19, .02, '2f7fb8')
    pen.box(x, 1.17, z+.136, .16, .10, .02, 'bfe6f2')
    pen.box(x, .98, z+.13, .16, .05, .02, INK)
    pen.box(x+.01, .92, z+.146, .11, .10, .008, 'ffffff')
    pen.box(x, .80, z+.13, .10, .06, .03, 'e34b3c')
    wall = -X+.02
    pen.box(wall, 1.56, -23.95, .04, .66, 1.24, OAK_DARK)
    pen.box(wall+.012, 1.56, -23.95, .04, .56, 1.14, 'dcb27a')
    for k, (dy, dz, h, w, c) in enumerate(((.10, -.38, .24, .20, 'fffaf0'), (-.10, -.34, .15, .26, 'ffe08a'), (.06, -.06, .32, .24, 'cfe8f4'), (.12, .22, .20, .18, 'f7b8a6'), (-.13, .20, .16, .24, 'fffaf0'), (.05, .42, .30, .16, 'cde9b8'))):
        pen.box(wall+.036, 1.56+dy, -23.95+dz, .006, h, w, c)
    # 오른쪽: 대기 의자 세 개
    for k in range(3):
        z = -22.62-.56*k
        pen.box(1.90, .74, z, .40, .055, .44, MINT)
        pen.box(2.115, .99, z, .05, .42, .44, '4aa297')
        for dz in (-.15, .15):
            pen.box(1.80, .60, z+dz, .03, .25, .03, INK)
            pen.box(2.05, .60, z+dz, .03, .25, .03, INK)
    # 구석의 큰 화분
    for s in (-1, 1):
        x, z = s*1.90, -25.02
        pen.post(x, z, FLOOR, FLOOR+.34, .15, .20, 'f2ead8', 8)
        pen.post(x, z, FLOOR+.30, FLOOR+.35, .17, .17, '6b4a30', 8)
        for k in range(7):
            a = k*tau/7*2.+s
            r = .10+.035*(k % 3)
            y = 1.02+.115*k
            pen.blob(x+r*cos(a), y, z+r*sin(a)*.8, .13, .17, .09, ('4e8f3d', '5fa148', '74b557')[k % 3], 6, 3, a)
        pen.box(x, 1.12, z, .03, .74, .03, '7b5737')
    # 벽시계, 그리고 '먹이 주지 마세요' 그림
    x, y, z = -1.42, 1.66, BACK
    disc(pen, x, y, z+.012, .175, INK, 18)
    disc(pen, x, y, z+.016, .150, 'fffdf4', 18)
    pen.face([(x-.010, y-.02, z+.020), (x+.010, y-.02, z+.020), (x+.010, y+.115, z+.020), (x-.010, y+.115, z+.020)], INK)
    pen.face([(x-.02, y-.010, z+.021), (x+.085, y-.010, z+.021), (x+.085, y+.010, z+.021), (x-.02, y+.010, z+.021)], INK)
    x, y = 1.36, 1.56
    pen.box(x, y, z+.012, .52, .62, .02, 'fffaf0')
    pen.box(x, y-.255, z+.020, .40, .045, .02, 'e34b3c')
    disc(pen, x, y+.05, z+.030, .200, 'e34b3c', 20)
    disc(pen, x, y+.05, z+.033, .160, 'ffffff', 20)
    disc(pen, x-.012, y+.018, z+.036, .078, '8aa0b4', 12)
    disc(pen, x+.044, y+.092, z+.037, .044, '7389a0', 10)
    pen.face([(x+.080, y+.100, z+.038), (x+.080, y+.078, z+.038), (x+.118, y+.082, z+.038)], 'f0a43a')
    pen.face([(x-.070, y+.030, z+.036), (x-.130, y-.030, z+.036), (x-.060, y-.020, z+.036)], '6f859c')
    pen.face([(x-.140, y+.160, z+.040), (x-.112, y+.188, z+.040), (x+.140, y-.060, z+.040), (x+.112, y-.088, z+.040)], 'e34b3c')


def portal(pen):
    """현관 틀. 유리와 여닫이문은 게임이 끼운다."""
    z = -21.47
    pen.box(0, 2.125, z, 3.24, .09, .09, INK)
    pen.box(0, .470, z, 3.24, .05, .12, INK)
    for x in (-1.60, -1.105, 1.105, 1.60):
        pen.box(x, 1.29, z, .055, 1.64, .09, INK)
    for x in (-1.35, 1.35):
        pen.box(x, 1.20, z, .46, .04, .06, INK)


def build():
    pen = Pen('Lobby', 11)
    room(pen)
    crest(pen)
    desk(pen)
    side_things(pen)
    portal(pen)
