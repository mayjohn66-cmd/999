"""도감 동물 8종을 점토로 빚어 assets/models/collectors/*.glb로 내보낸다 (v5.5 · ADR-043).
통통한 몸, 짧은 다리, 멍한 왕눈이. 눈알은 게임(clay_actor.gd)이 EyeL·EyeR 뼈에 붙인다.
사용: python3 tools/build_collectors.py [이름 …]"""
import sys
from pathlib import Path

import numpy as np

from clay_kit import Model, ball, blend, brick, ring, rope, sm

OUT = Path(__file__).resolve().parents[1]/'assets/models/collectors'


def frame(body, head, eye, look, wing, leg, tail, more=None):
    """두 발로 서는 동물의 뼈. eye와 look은 오른쪽 눈의 자리와 바깥으로 돌린 각도."""
    bones = {'Root': (None, (0, 0, 0)), 'Body': ('Root', body), 'Head': ('Body', head)}
    for side, s in (('L', -1), ('R', 1)):
        bones['Eye'+side] = ('Head', (eye[0]*s, eye[1], eye[2]), (look[0], -look[1]*s, 0))
        bones['Wing'+side] = ('Body', (wing[0]*s, wing[1], wing[2]))
        bones['Leg'+side] = ('Root', (leg[0]*s, leg[1], leg[2]))
    bones['Tail'] = ('Body', tail)
    bones.update(more or {})
    return bones


def bird_feet(m, x, z, color, r=.02, toe=.11, top=.2, cell=.0125, web=False):
    """가는 다리와 세 갈래 발가락"""
    feet = m.part(cell=cell, soft=.006)
    feet.pair(lambda s: rope([(x*s, top, z), (x*s, .035, z-.005)], [r, r*.9]), color, 'Leg*', 0)
    for a in (-.62, 0, .62):
        feet.pair(lambda s, a=a: rope([(x*s, .026, z-.01), (x*s+np.sin(a)*toe, .017, z-.01-np.cos(a)*toe)], [r*1.05, r*.8]), color, 'Leg*', .02)
    feet.pair(lambda s: rope([(x*s, .026, z), (x*s, .016, z+toe*.55)], [r, r*.7]), color, 'Leg*', .02)
    if web:
        feet.pair(lambda s: ball((x*s, .012, z-toe*.55), (toe*.62, .012, toe*.60)), color, 'Leg*', .012)
    return feet


# ---------------------------------------------------------------------------
def hen():
    m = Model('Hen', frame((0, .30, .02), (0, .60, -.16), (.093, .905, -.372), (0, 34), (.25, .50, -.08), (.11, .24, .03), (0, .52, .28)))

    def feather(p, c, n):
        # 목 깃은 톱니처럼 어깨로 흘러내린다
        a = np.arctan2(p[:, 0], -(p[:, 2]+.10))
        hem = .575+.030*np.abs(np.sin(a*5))+.10*sm(.0, .3, p[:, 2]+.1)
        c = blend(c, '#e9a23b', sm(hem-.014, hem+.014, p[:, 1])*(p[:, 2] < .2))
        c = blend(c, '#f3bb57', sm(.80, .98, p[:, 1]))
        return blend(c, '#a4461f', sm(.42, .22, p[:, 1])*.55)
    body = m.part(cell=.027, paint=feather)
    body.add(ball((0, .42, .04), (.27, .26, .34)), '#c0592a', 'Body')
    body.add(ball((0, .47, -.15), (.215, .235, .20)), '#c0592a', 'Body', .10)
    body.add(rope([(0, .56, -.16), (0, .84, -.26)], [.185, .13]), '#c0592a', 'Head', .10)
    body.add(ball((0, .89, -.28), (.150, .145, .150)), '#c0592a', 'Head', .06)
    body.pair(lambda s: ball((.115*s, .25, .03), (.095, .12, .105)), '#a94d23', 'Leg*', .06)
    wings = m.part(cell=.02)
    for i, (y, z, r) in enumerate([(.47, .02, .13), (.43, .13, .12), (.40, .23, .095)]):
        wings.pair(lambda s: ball((.262*s, y, z), (.052, r, r*1.12), (0, 7*s, 0)), ['#a5471f', '#8c391a', '#74301a'][i], 'Wing*', .018)
    tail = m.part(cell=.018)
    for i, (x, y, z, r) in enumerate([(0, .86, .42, .062), (.075, .82, .46, .058), (.14, .74, .49, .052)]):
        make = lambda s: rope([(x*.3*s, .50, .26), (x*.8*s, (.5+y)/2+.05, .33+.02*i), (x*s, y, z), (x*1.05*s, y-.03, z+.085)], [.075, .07, r, .03])
        if i == 0:
            tail.add(make(1), '#274a41', 'Tail', .03)
        else:
            tail.pair(make, ['', '#1d3a35', '#2f5247'][i], 'Tail', .03)
    red = m.part(cell=.0125, soft=.006)
    for y, z, r in [(1.035, -.355, .042), (1.068, -.285, .053), (1.052, -.205, .046)]:
        red.add(ball((0, y, z), (.027, r*1.35, r)), '#e0302c', 'Head', .022)
    red.pair(lambda s: ball((.032*s, .765, -.408), (.026, .058, .030)), '#e0302c', 'Head', .016)
    beak = m.part(cell=.0095, soft=.006)
    beak.add(rope([(0, .872, -.40), (0, .845, -.505)], [.046, .012]), '#f4b233', 'Head')
    beak.add(rope([(0, .838, -.40), (0, .822, -.472)], [.032, .010]), '#dc9420', 'Head', .004)
    bird_feet(m, .115, .01, '#f0ae35')
    return m


def bushtit():
    m = Model('Bushtit', frame((0, .30, 0), (0, .42, -.02), (.140, .465, -.322), (-4, 24), (.33, .44, .0), (.10, .10, -.02), (0, .40, .30)))

    def fluff(p, c, n):
        c = blend(c, '#e9cdb8', sm(.05, .85, n[:, 1])*sm(-.25, .25, p[:, 2])*.9)
        for s in (-1, 1):
            c = blend(c, '#f6b3ab', (1-sm(.035, .085, np.linalg.norm((p-[.225*s, .365, -.285])*[1, 1.15, 1], axis=1)))*.85)
        return c
    body = m.part(cell=.027, paint=fluff)
    body.add(ball((0, .35, 0), (.365, .325, .365)), '#fffaf2', 'Body')
    body.add(ball((0, .48, -.05), (.27, .215, .26)), '#fffaf2', 'Head', .12)
    body.cut(brick((0, -.47, 0), (1, .5, 1), .02), None, .10)
    wings = m.part(cell=.0165)
    for i, (y, z, r) in enumerate([(.40, .02, .105), (.36, .115, .085), (.335, .19, .06)]):
        wings.pair(lambda s: ball((.345*s, y, z), (.045, r, r*1.2), (0, 14*s, 0)), ['#c38f6d', '#a97555', '#8c5c42'][i], 'Wing*', .014)
    tail = m.part(cell=.014)
    tail.add(rope([(0, .36, .30), (0, .44, .50), (0, .49, .68)], [.050, .042, .030]), '#6d4a39', 'Tail')
    tail.pair(lambda s: rope([(.012*s, .345, .30), (.050*s, .415, .49), (.062*s, .455, .64)], [.040, .034, .024]), '#8c5c42', 'Tail', .01)
    beak = m.part(cell=.0075, soft=.005)
    beak.add(rope([(0, .428, -.350), (0, .414, -.412)], [.034, .010]), '#4b3c39', 'Head')
    beak.add(rope([(0, .402, -.350), (0, .396, -.388)], [.023, .008]), '#6a5450', 'Head', .003)
    bird_feet(m, .10, -.05, '#b07b62', r=.014, toe=.07, top=.10, cell=.0092)
    return m


def duck():
    m = Model('Duck', frame((0, .24, .06), (0, .50, -.22), (.105, .805, -.405), (0, 32), (.235, .42, -.06), (.115, .16, .05), (0, .42, .42)))

    def coat(p, c, n):
        c = blend(c, '#7a432c', sm(-.03, -.12, p[:, 2]+.15*(p[:, 1]-.3)))
        c = blend(c, '#fbf8ef', sm(.500, .512, p[:, 1])*(p[:, 2] < 0))
        c = blend(c, '#1f8a55', sm(.548, .560, p[:, 1])*(p[:, 2] < 0))
        c = blend(c, '#3aa86c', sm(.80, .93, p[:, 1])*(p[:, 2] < 0)*.7)
        c = blend(c, '#fbf8ef', sm(.36, .42, p[:, 2])*(p[:, 1] > .2))
        return blend(c, '#f1ede2', sm(.20, .10, p[:, 1]))
    body = m.part(cell=.022, paint=coat)
    body.add(ball((0, .315, .08), (.255, .215, .40), (4, 0, 0)), '#cfd0ca', 'Body')
    body.add(ball((0, .35, -.17), (.21, .20, .19)), '#cfd0ca', 'Body', .10)
    body.add(rope([(0, .42, -.20), (0, .68, -.275)], [.150, .125]), '#cfd0ca', 'Head', .08)
    body.add(ball((0, .765, -.305), (.158, .152, .172)), '#cfd0ca', 'Head', .06)
    body.add(rope([(0, .36, .42), (0, .43, .55)], [.105, .035]), '#cfd0ca', 'Tail', .08)
    wings = m.part(cell=.018)
    for i, (y, z, r, c) in enumerate([(.37, .0, .115, '#a89a8a'), (.365, .12, .11, '#4668cf'), (.37, .235, .095, '#8f8071')]):
        wings.pair(lambda s: ball((.248*s, y, z), (.045, r, r*1.25), (0, 5*s, 0)), c, 'Wing*', .012)
    curl = m.part(cell=.0095)
    curl.pair(lambda s: rope([(.025*s, .44, .43), (.03*s, .53, .50), (.032*s, .575, .475), (.03*s, .56, .435)], [.026, .024, .020, .013]), '#23292c', 'Tail', .004)
    bill = m.part(cell=.0105, soft=.006)
    bill.add(ball((0, .738, -.500), (.078, .030, .118), (8, 0, 0)), '#f6c431', 'Head')
    bill.add(ball((0, .762, -.445), (.060, .042, .060)), '#f6c431', 'Head', .03)
    bill.add(ball((0, .712, -.485), (.066, .018, .098), (4, 0, 0)), '#dd9f22', 'Head', .004)
    bill.pair(lambda s: ball((.026*s, .775, -.492), (.009, .008, .013)), '#7a5a16', 'Head', 0)
    bird_feet(m, .115, .02, '#f48a22', r=.022, toe=.12, top=.17, web=True)
    return m


def owl():
    m = Model('Owl', frame((0, .22, 0), (0, .60, 0), (.118, .705, -.205), (0, 17), (.27, .58, .02), (.10, .10, -.05), (0, .16, .20)))

    def coat(p, c, n):
        # 가슴의 세로 빗금과 얼굴 둘레
        streak = np.maximum(0, np.sin(p[:, 0]*62+3*np.sin(p[:, 1]*23)))**3*np.maximum(0, np.sin(p[:, 1]*48+p[:, 0]*20))**.6
        c = blend(c, '#e3cba6', sm(-.10, -.17, p[:, 2])*sm(.60, .52, p[:, 1]))
        c = blend(c, '#6a4d37', streak*sm(-.05, -.12, p[:, 2])*sm(.60, .55, p[:, 1])*.9)
        c = blend(c, '#6a4d37', sm(.5, .95, np.sin(p[:, 0]*38)*np.sin(p[:, 1]*41+p[:, 2]*33))*sm(-.02, .06, p[:, 2])*.55)
        for s in (-1, 1):
            r = np.linalg.norm((p-[.118*s, .70, -.18])*[1, 1, .6], axis=1)
            c = blend(c, '#f0dcb8', (1-sm(.150, .163, r))*(p[:, 2] < -.02))
            c = blend(c, '#5b4030', sm(.140, .152, r)*(1-sm(.163, .178, r))*(p[:, 2] < -.02))
        return c
    body = m.part(cell=.0195, paint=coat)
    body.add(ball((0, .37, .01), (.285, .345, .255)), '#9b7857', 'Body')
    body.add(ball((0, .68, 0), (.285, .215, .235)), '#9b7857', 'Head', .10)
    body.pair(lambda s: rope([(.165*s, .80, -.05), (.235*s, .975, -.045)], [.085, .022]), '#8a6748', 'Head', .05)
    wings = m.part(cell=.02)
    for i, (y, z, r) in enumerate([(.46, .02, .17), (.32, .07, .145), (.19, .12, .10)]):
        wings.pair(lambda s: ball((.283*s, y, z), (.050, r, r*.82), (0, 10*s, 4*s)), ['#7f5d41', '#6c4d36', '#59402e'][i], 'Wing*', .015)
    wings.add(ball((0, .13, .235), (.10, .14, .05), (28, 0, 0)), '#6c4d36', 'Tail', .01)
    beak = m.part(cell=.0085)
    beak.add(rope([(0, .672, -.232), (0, .640, -.268), (0, .603, -.262)], [.030, .024, .008]), '#4d4238', 'Head')
    feet = m.part(cell=.0115)
    for a in (-.045, 0, .045):
        feet.pair(lambda s: rope([(.10*s+a, .055, -.10), (.10*s+a*1.2, .030, -.215)], [.032, .022]), '#cfa978', 'Leg*', .008)
    return m


def eagle():
    m = Model('Eagle', frame((0, .26, .02), (0, .70, -.04), (.075, .90, -.235), (0, 14), (.28, .64, .02), (.12, .20, 0), (0, .24, .24)))

    def coat(p, c, n):
        a = np.arctan2(p[:, 0], -p[:, 2])
        hem = .690+.026*np.abs(np.sin(a*5.5))
        c = blend(c, '#6b4530', sm(.35, .9, np.sin(p[:, 0]*36)*np.sin(p[:, 1]*34+1))*sm(-.02, -.10, p[:, 2])*.55)
        return blend(c, '#fffaf0', sm(hem-.012, hem+.012, p[:, 1]))
    body = m.part(cell=.026, paint=coat)
    body.add(ball((0, .43, .03), (.275, .30, .265)), '#553625', 'Body')
    body.pair(lambda s: ball((.17*s, .585, .01), (.155, .14, .165)), '#553625', 'Body', .09)
    body.add(rope([(0, .66, -.03), (0, .86, -.075)], [.200, .165]), '#553625', 'Head', .09)
    body.add(ball((0, .895, -.09), (.172, .158, .180)), '#553625', 'Head', .05)
    body.pair(lambda s: rope([(.03*s, .975, -.23), (.135*s, 1.0, -.165)], [.030, .032]), '#553625', 'Head', .03)
    body.pair(lambda s: ball((.125*s, .19, .0), (.105, .135, .115)), '#4a2e20', 'Leg*', .05)
    wings = m.part(cell=.021)
    for i, (y, z, r) in enumerate([(.55, .03, .175), (.40, .10, .155), (.26, .165, .115)]):
        wings.pair(lambda s: ball((.305*s, y, z), (.060, r, r*.88), (0, 8*s, 5*s)), ['#4a2e20', '#3e261b', '#322016'][i], 'Wing*', .015)
    for x in (-.075, 0, .075):
        wings.add(ball((x, .175, .315), (.055, .028, .15), (22, x*160, 0)), '#fffaf0', 'Tail', .008)
    beak = m.part(cell=.0105)
    beak.add(rope([(0, .872, -.235), (0, .880, -.350), (0, .835, -.405), (0, .775, -.402)], [.066, .054, .036, .010]), '#ffb91f', 'Head')
    beak.add(rope([(0, .820, -.235), (0, .812, -.330)], [.042, .018]), '#e09612', 'Head', .004)
    glass = m.part(cell=.0105, soft=.004)
    glass.pair(lambda s: brick((.082*s, .915, -.268), (.074, .050, .018), .016, (0, -13*s, 0)), '#15171d', 'Head', 0)
    glass.add(rope([(-.03, .932, -.285), (.03, .932, -.285)], [.010, .010]), '#d9a520', 'Head', 0)
    glass.pair(lambda s: rope([(.155*s, .925, -.245), (.180*s, .925, -.06)], [.011, .011]), '#d9a520', 'Head', 0)
    shine = m.part(cell=.0055)
    shine.pair(lambda s: rope([(.060*s-.018, .938, -.2885), (.060*s-.030, .910, -.2885)], [.0075, .0055]), '#dff1ff', 'Head', 0)
    tie = m.part(cell=.012, soft=.004)
    tie.add(ball((0, .635, -.235), (.045, .036, .030)), '#d8322f', 'Body')
    tie.add(rope([(0, .60, -.250), (0, .43, -.262), (0, .34, -.246)], [.026, .043, .012]), '#d8322f', 'Body', .004)
    feet = m.part(cell=.0115, soft=.005)
    for a in (-.6, 0, .6):
        feet.pair(lambda s, a=a: rope([(.125*s, .045, -.02), (.125*s+np.sin(a)*.10, .036, -.02-np.cos(a)*.10)], [.040, .030]), '#ffb91f', 'Leg*', .02)
        feet.pair(lambda s, a=a: rope([(.125*s+np.sin(a)*.115, .038, -.02-np.cos(a)*.115), (.125*s+np.sin(a)*.150, .014, -.02-np.cos(a)*.150)], [.018, .006]), '#2a211d', 'Leg*', .003)
    feet.pair(lambda s: rope([(.125*s, .045, -.02), (.125*s, .11, -.01)], [.040, .042]), '#ffb91f', 'Leg*', .02)
    return m


def capybara():
    bones = {'Root': (None, (0, 0, 0)), 'Body': ('Root', (0, .36, .12)), 'Head': ('Body', (0, .52, -.26)), 'Yuzu': ('Head', (0, .765, -.44))}
    for side, s in (('L', -1), ('R', 1)):
        bones['Eye'+side] = ('Head', (.152*s, .680, -.500), (6, -44*s, 0))
        bones['Ear'+side] = ('Head', (.125*s, .745, -.33))
        bones['LegF'+side] = ('Root', (.155*s, .24, -.18))
        bones['LegR'+side] = ('Root', (.165*s, .24, .36))
    m = Model('Capybara', bones)

    def coat(p, c, n):
        c = blend(c, '#8c5e3c', sm(.50, .70, p[:, 1])*sm(-.30, -.15, p[:, 2])*.55)
        c = blend(c, '#7b5135', sm(-.585, -.665, p[:, 2])*.85)
        return blend(c, '#6d472e', sm(.16, .05, p[:, 1]))
    body = m.part(cell=.032, paint=coat)
    body.add(ball((0, .415, .24), (.285, .275, .285)), '#b98458', 'Body')
    body.add(ball((0, .395, -.06), (.265, .255, .27)), '#b98458', 'Body', .22)
    body.add(rope([(0, .46, -.18), (0, .585, -.38)], [.205, .165]), '#b98458', 'Head', .12)
    body.add(brick((0, .595, -.475), (.165, .145, .200), .125, (-5, 0, 0)), '#b98458', 'Head', .10)
    body.add(brick((0, .560, -.625), (.128, .108, .085), .080), '#b98458', 'Head', .07)
    for side, x, z in (('LegF*', .155, -.18), ('LegR*', .165, .36)):
        body.pair(lambda s: rope([(x*s, .24, z), (x*s, .075, z-.01)], [.092, .072]), '#a37149', side, .06)
        body.pair(lambda s: ball((x*s, .045, z-.035), (.075, .045, .095)), '#6d472e', side, .03)
    bits = m.part(cell=.0125, soft=.006)
    bits.pair(lambda s: ball((.128*s, .770, -.325), (.046, .052, .028), (0, -28*s, 0)), '#8c5e3c', 'Ear*', 0)
    bits.pair(lambda s: ball((.050*s, .600, -.705), (.022, .030, .016), (0, 0, -18*s)), '#3a2721', 'Head', 0)
    line = m.part(cell=.0062, soft=.004, line=False)
    line.add(rope(body.skin([(0, .556, -.712), (0, .535, -.71), (0, .512, -.708)]), [.0065]*3), '#3a2721', 'Head', 0)
    line.pair(lambda s: rope(body.skin([(0, .512, -.708), (.028*s, .496, -.70), (.056*s, .492, -.69), (.084*s, .502, -.675)]), [.0066, .0068, .0066, .0050]), '#3a2721', 'Head', 0)
    yuzu = m.part(cell=.0135, soft=.005, paint=lambda p, c, n: blend(c, '#ffd24a', sm(.2, .9, n[:, 1])*(np.linalg.norm(p-[0, .848, -.44], axis=1) < .115)*.6))
    yuzu.add(ball((0, .848, -.44), (.100, .088, .100)), '#ffb31f', 'Yuzu')
    yuzu.add(ball((0, .938, -.44), (.020, .012, .020)), '#5d8a2e', 'Yuzu', .004)
    yuzu.add(ball((.050, .955, -.445), (.055, .009, .028), (0, 0, 20)), '#6fae3a', 'Yuzu', .004)
    return m


def penguin():
    m = Model('Penguin', frame((0, .24, 0), (0, .62, 0), (.094, .815, -.180), (0, 20), (.27, .60, 0), (.12, .08, -.04), (0, .12, .22)))

    def coat(p, c, n):
        belly = np.sqrt((p[:, 0]/.215)**2+((p[:, 1]-.36)/.34)**2)
        c = blend(c, '#ffc53a', (1-sm(.0, .13, np.abs(p[:, 1]-.60)))*sm(-.02, -.10, p[:, 2])*.95)
        c = blend(c, '#fffdf6', (1-sm(.96, 1.04, belly))*(p[:, 2] < 0))
        for s in (-1, 1):
            r = np.sqrt(((p[:, 0]-.088*s)/.110)**2+((p[:, 1]-.790)/.118)**2)
            c = blend(c, '#fffdf6', (1-sm(.95, 1.05, r))*(p[:, 2] < -.03))
            c = blend(c, '#ffb7ab', (1-sm(.03, .06, np.linalg.norm(p-[.150*s, .728, -.150], axis=1)))*.8)
        return c
    body = m.part(cell=.0205, paint=coat)
    body.add(ball((0, .385, .01), (.290, .355, .270)), '#2c3750', 'Body')
    body.add(ball((0, .765, 0), (.225, .205, .210)), '#2c3750', 'Head', .10)
    body.add(rope([(0, .15, .20), (0, .10, .31)], [.07, .02]), '#2c3750', 'Tail', .06)
    fins = m.part(cell=.018, paint=lambda p, c, n: blend(c, '#eef2f8', sm(.2, -.4, n[:, 0]*np.sign(p[:, 0]))*.9))
    fins.pair(lambda s: rope([(.268*s, .585, .0), (.335*s, .42, .01), (.355*s, .27, .015)], [.060, .070, .034]), '#2c3750', 'Wing*')
    beak = m.part(cell=.0095, soft=.006)
    beak.add(rope([(0, .772, -.205), (0, .752, -.300)], [.044, .014]), '#ff9a2b', 'Head')
    beak.add(rope([(0, .738, -.200), (0, .728, -.270)], [.032, .012]), '#e2771b', 'Head', .004)
    feet = m.part(cell=.0135, soft=.006)
    for a in (-.52, 0, .52):
        feet.pair(lambda s, a=a: rope([(.125*s, .040, -.06), (.125*s+np.sin(a)*.12, .028, -.06-np.cos(a)*.15)], [.046, .034]), '#ff9a2b', 'Leg*', .035)
    tag = m.part(cell=.0105, soft=.005)
    tag.add(ring((-.318, .47, .005), .078, .017, (0, 0, -22)), '#33b1e8', 'WingL', 0)
    tag.add(brick((-.388, .50, .005), (.012, .036, .044), .010, (0, 0, -22)), '#fff3c4', 'WingL', 0)
    return m


HANGUL_BOK = [[(-.030, .055), (-.030, .012)], [(.030, .055), (.030, .012)], [(-.030, .034), (.030, .034)], [(-.030, .012), (.030, .012)],
              [(0, .012), (0, -.012)], [(-.046, -.012), (.046, -.012)], [(-.030, -.034), (.030, -.034)], [(.030, -.034), (.030, -.064)]]


def lucky():
    m = Model('Lucky', frame((0, .18, .04), (0, .54, 0), (.128, .765, -.232), (-2, 19), (.24, .46, -.02), (.15, .08, -.14), (.12, .14, .22)))

    def coat(p, c, n):
        for s in (-1, 1):
            c = blend(c, '#ff9d7a', (1-sm(.035, .075, np.linalg.norm(p-[.205*s, .672, -.185], axis=1)))*.75)
            c = blend(c, '#f27a5e', (1-sm(.040, .056, np.linalg.norm((p-[.208*s, .945, -.045])*[1, .8, .6], axis=1)))*sm(-.2, -.6, n[:, 2]))
        c = blend(c, '#fff0c2', (1-sm(.9, 1.1, np.sqrt((p[:, 0]/.16)**2+((p[:, 1]-.28)/.20)**2)))*(p[:, 2] < -.05)*.85)
        return blend(c, '#ffe07a', sm(.55, 1., n[:, 1])*.45)
    body = m.part(cell=.026, paint=coat)
    body.add(ball((0, .295, .04), (.285, .285, .270)), '#f7b81f', 'Body')
    body.add(ball((0, .725, -.01), (.305, .240, .255)), '#f7b81f', 'Head', .06)
    body.pair(lambda s: rope([(.180*s, .88, -.01), (.240*s, 1.035, -.015)], [.100, .024]), '#f7b81f', 'Head', .05)
    body.add(ball((0, .672, -.232), (.105, .062, .052)), '#fff0c2', 'Head', .035)
    body.pair(lambda s: ball((.155*s, .065, -.205), (.092, .064, .118)), '#f7b81f', 'Leg*', .05)
    body.add(rope([(.10, .09, .24), (.24, .10, .30), (.33, .17, .22)], [.062, .060, .050]), '#f7b81f', 'Tail', .05)
    arms = m.part(cell=.021, paint=lambda p, c, n: blend(c, '#fff0c2', sm(.735, .80, p[:, 1])*.9))
    arms.add(rope([(.215, .43, -.05), (.345, .60, -.085), (.350, .74, -.105)], [.082, .076, .072]), '#f7b81f', 'WingR')
    arms.add(ball((.350, .795, -.118), (.092, .080, .078)), '#f7b81f', 'WingR', .03)
    arms.add(rope([(-.215, .42, -.05), (-.250, .31, -.165), (-.120, .265, -.275)], [.080, .074, .066]), '#f7b81f', 'WingL', .0)
    nose = m.part(cell=.0085, soft=.004)
    nose.add(ball(body.skin([(0, .706, -.29)], .004)[0], (.026, .018, .016)), '#e8574a', 'Head', 0)
    face = m.part(cell=.0058, soft=.004, line=False)
    face.pair(lambda s: rope(body.skin([(0, .692, -.29), (.006*s, .676, -.29), (.022*s, .664, -.29), (.040*s, .665, -.285), (.052*s, .678, -.28)]),
                             [.0058, .0060, .0062, .0060, .0046]), '#5d3316', 'Head', 0)
    for y, dy in ((.700, .020), (.662, -.006)):
        face.pair(lambda s: rope(body.skin([(.205*s, y, -.20), (.250*s, y+dy*.5, -.16), (.292*s, y+dy, -.11)]), [.0062, .0060, .0040]), '#5d3316', 'Head', 0)
    red = m.part(cell=.0165, soft=.005)
    red.add(ring((0, .520, -.005), .212, .032, (-3, 0, 0), (1, .95)), '#d8262c', 'Body')
    bell = m.part(cell=.0115, soft=.004)
    bell.add(ball((0, .478, -.232), .056), '#ffd84a', 'Body')
    bell.cut(brick((0, .458, -.285), (.034, .006, .05), .004), '#7a4a10', .004)
    coin = m.part(cell=.0125, soft=.004)
    coin.add(ball((-.015, .235, -.335), (.105, .150, .024), (-9, 0, 5)), '#ffe88f', 'WingL')
    word = m.part(cell=.0048, soft=.003, line=False)
    for a, b in HANGUL_BOK:
        put = lambda q: (-.015-q[0]*1.15-(q[1]*.087), .240+q[1]*1.25, -.3595-q[1]*.158+abs(q[0])*.05)
        word.add(rope([put(a), put(b)], [.0066, .0066]), '#a85a12', 'WingL', 0)
    return m


MODELS = {'hen': hen, 'bushtit': bushtit, 'duck': duck, 'owl': owl, 'eagle': eagle, 'capybara': capybara, 'penguin': penguin, 'lucky': lucky}

if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or MODELS:
        points, tris = MODELS[name]().export(OUT/f'{name}.glb')
        print(f'{name}: 점 {points}, 삼각형 {tris}')
