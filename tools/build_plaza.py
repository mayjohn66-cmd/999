"""Bake the Gupo plaza mesh in Godot world coordinates. Run with Python 3."""
from math import cos, sin, tau, pi, sqrt
from pathlib import Path
from random import Random
import build_room_302 as glb

rng = Random(47)
ink = '344654'
wall = 'eadfcb'
mint = '5eaaa4'
gold = 'ffb459'


def face(points, color):
    glb.face(group, points, glb.rgb(color) if isinstance(color, str) else color, False)


def box(x,y,z,w,h,d,c):
    glb.box(group,(x,y,z),(w,h,d),c,False)


def panel(x,y,z,w,h,c):
    face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],c)


def blob(x,y,z,w,h,d,c,n=10,rings=6):
    col = glb.rgb(c)
    def pt(j,k):
        a = j*pi/rings-pi/2
        b = (k+.38*(j%2))*tau/n
        return (x+w*cos(a)*cos(b),y+h*sin(a),z+d*cos(a)*sin(b))
    for j in range(rings):
        for k in range(n):
            shade = (.954 if c=='f5fcff' else .83)+(.055 if c=='f5fcff' else .25)*sin(pi*(j+.5)/rings-pi/2)-(.008 if c=='f5fcff' else .09)*cos(tau*k/n)
            quad = [pt(j,k),pt(j,k+1),pt(j+1,k+1),pt(j+1,k)]
            for tri in [quad[:3],quad[2:]+quad[:1]]:
                face(tri,glb.scale(col,shade*rng.uniform(.97,1.045)))


def grid(x,y,z,w,h,n,m,glass='65849a',line=ink):
    panel(x,y,z,w,h,glass)
    for j in range(m):
        panel(x,y-h/2+(j+.86)*h/m,z+.008,w,h/m*.27,'557083')
    for i in range(n+1):
        panel(x-w/2+w*i/n,y,z+.019,.041,h,line)
    for j in range(m+1):
        panel(x,y-h/2+h*j/m,z+.02,w,.056,line)


def roof(x,y,z,w):
    for i in range(int(w)+1):
        box(x-w/2+i*w/int(w),y+.26,z,.038,.49,.04,ink)
    for dy in [.12,.479]:
        box(x,y+dy,z,w,.042,.05,ink)
    box(x,y-.08,z,w+.15,.22,.36,wall)
    box(x,y-.23,z,w+.15,.09,.38,mint)
    box(x,y-.31,z,w+.16,.055,.39,ink)


def guard(x,y,z,w,side):
    n = int(w/1.22)+1
    for i in range(n+1):
        t=(i/n-.5)*w
        box(x if side else x+t,y-.27,z+t if side else z,.046,.54,.046,ink)
    for dy in [.026,.36]:
        box(x,y-dy,z,.066 if side else w,.052,w if side else .066,ink)


def office():
    box(0,7.82,-32,22,15.4,6,'dbd6cb')
    grid(0,10.15,-28.94,21.95,10.55,34,10)
    for i in range(35):
        if 18<i<24:
            continue
        x = -10.95+i*21.9/34
        box(x,10.17,-28.85,.23,10.58,.29,'dfd9cc')
        panel(x+.116,10.18,-28.69,.038,10.56,ink)
    grid(2.58,9.13,-28.64,3.68,8.45,6,9,'719aaf')
    box(2.58,13.4,-28.57,3.85,.18,.22,ink)
    for x in [.7,4.45]:
        box(x,9.15,-28.56,.12,8.6,.18,ink)
    for y,h,c in [(15.45,.11,ink),(15.66,.32,wall),(15.83,.08,gold),(15.91,.08,mint)]:
        box(0,y,-32,22.45,h,6.74,c)
    for x in (-5,2):
        # Slanted collectors on the roof. Top edge is also a perch.
        box(x,17.19,-31,6.1,.06,.075,ink)
        def cell(a,b):
            return (x+a,17.20-b*.89,-31+b*1.4)
        for col in range(10):
            for row in range(3):
                a,b=-3+.6*col,row/3
                face([cell(a,b),cell(a+.59,b),cell(a+.59,b+.31),cell(a,b+.31)],'42627f')
        for dx in [-2.66,0,2.66]:
            box(x+dx,16.55,-31,.045,1.23,.05,ink)

    # Four ledges in front of the vertical tower fins.
    for y in [8.53,12.73]:
        for side in [-1,1]:
            box(6.25*side,y-.038,-28.50,8.06,.076,.48,'8ea2aa')
    for z in [-28.72,-35.28]:
        guard(0,16.47,z,22.25,False)
    for side in [-1,1]:
        guard(side*11.12,16.47,-32,6.56,True)
    box(7.8,16.18,-32,2.65,.56,1.1,'c7cdc7')
    # Stepped wings, loggia, glazing, raised garden and front canopy.
    for side in [-1,1]:
        x=side*14.1
        box(x,3.67,-25.85,10,7.25,6,wall)
        grid(x,6.47,-22.8,9.9,1.3,12,1)
        grid(x,2.55,-22.79,9.92,4.3,14,3)
        for i in range(6):
            box(x-4.95+i*1.98,2.58,-22.74,.26,4.6,.22,'e1daca')
        roof(x,7.51,-22.75,10.2)
        box(x,7.37,-25.85,10,.18,5.96,'98af72')
        guard(x,8.01,-28.71,9.95,False)
        guard(side*19.04,8.01,-25.73,5.96,True)
        for i in range(1,10):
            box(x-5+i,5.25,-22.83,.014,1.07,.05,'bcb5ae')
        for i in range(2):
            box(x,4.89+.50*i,-22.81,9.92,.015,.05,'bcb5ae')
        guard(side*6.25,5.08,-24.10,6.40,False)
    box(0,2.38,-24.98,22.5,4.6,6,wall)
    grid(0,1.42,-21.93,22.48,1.87,38,2)
    grid(0,3.25,-21.92,22.47,1.36,36,2)
    for x in [-10.65,-7.08,-3.54,3.54,7.08,10.65]:
        box(x,1.38,-21.86,.26,2.05,.25,wall)
    roof(0,4.58,-21.78,22.7)
    box(0,4.58,-24.74,22.3,.03,5.58,'b9b5ae')
    for x in [-8.6,-5.2,-1.7,1.7,5.2,8.6]:
        box(x,5.17,-27.97,.16,1.14,.2,'d3c6b7')
    box(0,5.67,-28.17,19,.14,.62,'637986')
    box(0,3.34,-21.78,3.24,1.98,.54,'efe5cd')
    grid(0,1.34,-21.47,3.24,1.71,6,2)
    box(0,2.23,-21.08,4.15,.24,1.39,ink)
    box(0,2.38,-21.06,4.25,.16,1.43,wall)
    for x in [-1.74,1.74]:
        box(x,1.3,-20.58,.20,1.84,.21,wall)
    for i in range(4):
        box(0,.19+i*.067,-19.52-i*.36,7.6-i*.19,.10,1.5,'cec4af')


def plane(x,y,z,w,d,c):
    face([(x-w/2,y,z-d/2),(x+w/2,y,z-d/2),(x+w/2,y,z+d/2),(x-w/2,y,z+d/2)],c)


def bed(x,z,w,d,y):
    box(x,(.16+y)/2,z,w,y-.16,d,'c7bdad')
    plane(x,y+.002,z,w,d,'ebdec5')
    plane(x,y+.005,z,w-.23,d-.24,'9fb961')
    box(x,y-.055,z+d/2+.002,w,.022,.01,'a09286')
    for i in range(1,int(w)+1):
        box(x-w/2+w*i/(int(w)+1),(.16+y)/2,z+d/2+.003,.012,y-.16,.01,'a7998e')


def park():
    # Displaced rows leave clear paths between the planting and the benches.
    for side in [-1,1]:
        for j in range(4):
            if side==1 and j==0:
                bed(14.005,1.02,2.53,4.22,.493)
            else:
                bed(side*(8.005+j*1.42),-3.08-j*4.32,2.53,4.22,.493)
        bed(side*9.86,-18.72,6.05,1.31,.695)
    # Parking bays and cab stops behind the left row of trees.
    plane(-18,.164,-8.4,8.5,18,'858885')
    for j in range(3):
        x,z=-12.5-j*1.45,-2.35-j*4.4
        plane(x,.165,z,6.3,4.4,'858885')
        for dz in [-2.14,2.14]:
            plane(x,.166,z+dz,6.3,.08,'eee7d9')
        box(x+2.05,.232,z,.22,.14,1.7,'c3bbab')
        for dz in [-.4,.4]:
            box(x+2.05,.235,z+dz,.225,.145,.26,'f4cf6a')
    # Crescent lawn seating with a stone lip and breaks for the stairs.
    for i in range(5):
        r=10-i*.89
        y=.37+i*.23
        for k in range(40):
            def arc(rad,height,n):
                a=-1.33+n*2.49/40
                return (15.45-rad*cos(a),height,4.13+rad*sin(a))
            turf = 'd7cfb8' if k in (14,15,25,26) else ('abbe69' if i%2 else 'b4c977')
            for r0,y0,r1,y1,c in [(r,y-.25,r,y-.04,'aa9d8f'),(r,y-.04,r+.018,y,'e1d3c0'),
                                 (r+.018,y,r-.17,y,'efe0c9'),(r-.17,y,r-.91,y,turf)]:
                face([arc(r0,y0,k),arc(r1,y1,k),arc(r1,y1,k+1),arc(r0,y0,k+1)],c)


def paving():
    # Use level quads instead of layered boxes. In particular the top face
    # of a box is lit at 114% which used to blow out the foreground tiles.
    plane(0,.14,-9,92,55,'b6a998')
    for i in range(-24,25):
        x=i*.82
        for j in range(-33,20):
            z=j*.66
            band = (i+2)%5==0 or j%6==0
            col = 'e1aa8f' if band else 'ecdbc3'
            plane(x,.16,z,.809,.649,glb.scale(glb.rgb(col),rng.uniform(.965,1.018)))
            if not band and j%2==0:
                plane(x,.161,z,.005,.649,'d4c4b5')


def tower(x,z,h,c,w=4.48):
    box(x,h/2,z,w,h,4,c)
    box(x,h+.24,z-.4,w*.54,.48,1.8,c)
    box(x,h-.11,z,w+.08,.22,4.06,'a1aeb7')
    for j in range(1,int(h)):
        if x%2<1:
            panel(x,j,z+2.03,w-.18,.38,'90a7b5')
        else:
            for dx in [-1.4,-.49,.49,1.4]:
                panel(x+dx,j,z+2.03,.57,.49,'92abb5')


def skyline():
    colours = ['9bbbc7','e7d9c7','cbced0','ecdac8','ccdfdc']
    for i in range(-16,17):
        tower(i*4.7,rng.uniform(-74,-63),rng.uniform(7.6,18),rng.choice(colours))
    for sign,levels in [(-1,[16,15,13]),(1,[15,14,17])]:
        for i,h in enumerate(levels):
            tower(sign*(27+6*i),[-55,-52,-53][i],h,colours[(sign*i+1)%5])
    for i in range(-5,6):
        blob(i*19,0,-91,21,rng.uniform(19,24),9,'a3bfca',10,6)
    # West: the elevated line and a two-car mint train.
    for x in [-48,-40,-32,-24,-16]:
        box(x,5.05,-38,.63,10.1,.92,'a3b8c2')
        box(x,9.76,-38,1.84,.68,1.3,'acbbc2')
    box(-33,10.17,-38,38,.43,1.36,'93aab5')
    box(-33,10.4,-38,38,.13,1.37,'ebebdf')
    for x in [-27,-21.1]:
        box(x,11.12,-38,5.8,1.32,1.2,'e9f1eb')
        box(x,10.71,-38.01,5.85,.25,1.24,'6bacac')
        for k in range(7):
            panel(x-2.25+.74*k,11.31,-37.37,.58,.54,'61899b')
    # East: a pair of white ribs and thin vertical suspension rods.
    box(33,8.3,-38,38,.4,1.53,'95aab1')
    for z in [-38.6,-37.4]:
        def rib(n,dy):
            t=n/32
            return 16.5+20*t,8.4+4.13*sin(t*pi)+dy,z
        for i in range(32):
            face([rib(i,0),rib(i+1,0),rib(i+1,.32),rib(i,.32)],'fff8e6')
            if i%2:
                x,h,_=rib(i,0)
                box(x,(8.42+h)/2,z,.067,h-8.4,.066,'e9e9e1')
    for x,y in [(-47,21),(-23,25),(27,24),(55,17),(9,12)]:
        for dx,dy,r in [(-4,0,3),(0,1,4),(4,.5,2.5),(6,0,2)]:
            blob(x+dx,y+dy,-69,r,.53*r,2,'f5fcff',12,6)


# These local +Z-facing, metre-scale meshes are fallbacks. Each is
# independently replaceable by assets/models/park/park_<name>.glb.
def post(x,z,y0,y1,r0,r1,c,n=10):
    def ring(y,r):
        return [(x+r*cos(k*tau/n),y,z+r*sin(k*tau/n)) for k in range(n)]
    top=ring(y1,r1)
    base=ring(y0,r0)
    face(top,c)
    for k in range(n):
        face([base[k-1],base[k],top[k],top[k-1]],glb.scale(glb.rgb(c),.89+.14*sin(k*tau/n)))


def bench():
    for i in range(4):
        box(0,.708+.112*i,-.25,1.99,.099,.082,'9c623f')
        box(0,.752+.112*i,-.202,1.99,.012,.02,'ce8954')
        box(0,.518,.246-.14*i,1.99,.073,.127,'b97845')
    box(0,1.13,-.25,2,.06,.097,'804b34')
    for x in [-.83,.83]:
        for z in [-.218,.246]:
            box(x,.243,z,.073,.485,.075,ink)
            box(x,.026,z,.12,.052,.11,ink)
        box(x,.46,0,.082,.068,.64,ink)
        box(x,.81,-.297,.083,.62,.066,ink)
        box(x,.755,.035,.082,.075,.53,ink)
        box(x,.645,.256,.081,.23,.072,ink)
        for j in range(4):
            panel(x,.708+.112*j,-.203,.023,.022,ink)


def tree_round():
    post(0,0,0,.25,.21,.145,'72523b')
    post(0,0,.23,2.4,.145,.102,'735740')
    for sign in [-1,1]:
        for i in range(5):
            blob(sign*(.04+i*.106),1.51+i*.152,0,.116,.168,.101,'75543e',6,4)
    for x,y,z,r,h,c in [(0,2.41,0,.97,.87,'547a4a'),(-.6,2.32,.08,.68,.62,'648a47'),
                        (.61,2.38,0,.68,.7,'78a052'),(-.16,2.52,.58,.75,.71,'74994a'),
                        (-.2,2.57,-.55,.77,.7,'81a84d'),(.02,2.96,.03,.94,.76,'93b55b')]:
        blob(x,y,z,r,h,r,c,9,5)


def lamppost():
    for a,b,r,t in [(0,.09,.18,.18),(.09,.55,.133,.108),(.55,.67,.11,.053),
                    (.67,2.92,.058,.046),(2.92,3.03,.068,.183),(3.42,3.53,.245,.07)]:
        post(0,0,a,b,r,t,ink)
    post(0,0,3.03,3.42,.143,.209,'fff1c7',6)
    for k in range(6):
        a=k*tau/6
        face([(r*cos(a)+dx,y,r*sin(a)) for r,y,dx in
              [(.15,3.,-.02),(.21,3.43,-.02),(.21,3.43,.02),(.15,3.,.02)]],ink)
    for y in [.15,.53,2.82]:
        post(0,0,y,y+.04,.152 if y<1 else .087,.146 if y<1 else .084,'596878')
    box(0,3.564,0,1.12,.072,.09,ink)
    for x in [-.5,.5]:
        post(x,0,3.49,3.58,.063,.06,ink)


def bush_cluster():
    for x,y,z,r,c in [(-.39,.27,.09,.39,'699446'),(.43,.29,-.04,.38,'7eaa53'),
                      (0,.424,0,.54,'81aa51'),(.15,.21,.26,.36,'5f883e')]:
        blob(x,y,z,r,y,r,c,8,5)
    for i in range(7):
        x=rng.uniform(-.59,.59)
        blob(x,.45+rng.uniform(-.12,.12),.438,.044,.048,.037,
             rng.choice(['f9e190','fff7df','ff9868']),6,3)


def emblem_crest():
    for r,c,z in [(.86,ink,-.026),(.80,'fff1cf',0),(.54,gold,.014)]:
        face([(r*cos(k*tau/40),.86+r*sin(k*tau/40),z) for k in range(40)],c)
    for side in [-1,1]:
        for j,c in enumerate([ink,mint]):
            face([(side*x,.86+y,.032+j*.018) for x,y in
                  [(0,-.78+j*.08),(.55,-.4),(.91,.39-j*.07),(.43,.24-j*.08),(0,-.15-j*.08)]],c)
        for k in range(3):
            x=.25*k
            y=-.43+x*.75
            face([(side*x,.86+y,.059),(side*(x+.23),.86+y+.183,.059),
                  (side*(x+.23),.88+y+.183,.059),(side*x,.88+y,.059)],'e5efcc')


def car_compact():
    box(0,.567,0,1.62,.58,3.59,'dbe2e7')
    box(0,.379,.01,1.64,.14,3.64,'657786')
    box(0,.805,.09,1.53,.19,3.34,'e1e5e9')
    box(0,1.362,-.18,1.373,.096,1.96,'d1dee6')
    for s in [-1,1]:
        def window(t,h):
            return (s*(.774-h*.09),.84+h*.48,-.18+t*(1.32-h*.35))
        for a,b in [(-1,-.05),(.02,1)]:
            face([window(a,0),window(b,0),window(b,1),window(a,1)],'526c80')
        face([(dx*(.774-dy*.09),.84+dy*.48,-.18+s*(1.32-dy*.35))
              for dx,dy in [(-1,0),(-1,1),(1,1),(1,0)]],'7596ab')
        panel(.55*s,.68,1.803,.38,.165,'fff2c7')
        box(s*.84,.95,.94,.15,.104,.202,'c3d2dc')
        for z in [-1.08,1.08]:
            blob(s*.764,.294,z,.15,.294,.301,'283441',10,6)
            blob(s*.893,.294,z,.046,.167,.174,'b4b8c1',10,6)
    panel(0,.58,1.81,.65,.183,ink)


def trash_bin():
    box(0,.47,0,.54,.94,.49,'567d86')
    box(0,.055,0,.58,.11,.54,ink)
    box(0,.97,0,.624,.12,.564,ink)
    panel(0,.803,.25,.38,.13,'263a48')
    panel(0,.532,.25,.27,.14,'c7efda')
    for i in range(4):
        panel(-.145+i*.097,.53,.257,.048,.089,'589876')


def statue_pigeon():
    # The monument includes its plinth. Its front is toward the bench.
    post(0,0,0,.13,1.06,1.02,'554f4a',12)
    post(0,0,.13,.65,.872,.805,'b19a75',12)
    post(0,0,.65,.76,.9,.9,'ffc762',12)
    for s in [-1,1]:
        post(s*.2,0,.76,1.14,.076,.067,'eca348')
        blob(s*.21,.836,.08,.13,.07,.21,'e49732')
        blob(s*.44,1.42,-.138,.21,.427,.524,'d78c24')
    blob(0,1.42,-.06,.59,.602,.685,'ffc537')
    blob(0,2.026,.18,.465,.524,.47,'ffd45b')
    for s in [-1,1]:
        blob(s*.235,2.157,.578,.064,.067,.061,'744921',7,4)
    blob(0,1.97,.64,.149,.122,.215,'e89928',8,4)


def storefront(bakery):
    # Local +Z is the street side. Runtime placement is shared with perch rows.
    w,h,d = (7.4,5.4,6.2) if bakery else (8.2,5.2,6.4)
    brick = 'e7bc8b' if bakery else 'b5d8cc'
    trim = '9f5139' if bakery else '256c6c'
    accent = 'df744b' if bakery else '4aafa0'
    pane = '75919c'
    z = d*.5
    box(0,h/2,0,w,h,d,brick)
    box(0,h+.27,0,w+.46,.62,d+.5,trim)
    box(0,h+.59,0,w+.54,.07,d+.58,accent)
    box(0,h-.08,0,w+.26,.14,d+.26,'ffe5b9')
    box(0,.36,0,w+.07,.48,d+.07,trim)
    box(0,2.97,0,w+.12,.12,d+.12,'f9e9c8')
    # Flush glazed entrance and a warm window display on either side.
    grid(0,1.47,z+.062,1.48,2.49,2,1,pane)
    for sign in [-1,1]:
        x=sign*(w*.25+.32)
        grid(x,1.56,z+.062,w*.5-1.32,1.78,3,1,pane)
        for level in (1.05,1.53):
            box(x,level,z+.14,w*.5-1.29,.073,.24,trim)
            for k in range(-2,3):
                if bakery:
                    blob(x+k*.425,level+.144,z+.201,.177,.107,.108,'e29448',7,4)
                    blob(x+k*.425,level+.223,z+.243,.067,.038,.046,'ffd387',6,3)
                else:
                    post(x+k*.4,z+.2,level+.038,level+.31,.123,.153,'d76244',8)
                    post(x+k*.4,z+.2,level+.21,level+.271,.152,.157,'fff5d6',8)
        box(.091*sign,1.38,z+.13,.043,.48,.069,'ead293')
        box(sign*(w/2-.197),2.91,z+.06,.185,4.6,.18,'fcdeb0')
        for j in range(3):
            box(sign*(w/2+.02),4.16,1.8*(j-1),.08,1.32,1.38,ink)
            box(sign*(w/2+.072),4.16,1.8*(j-1),.04,1.15,1.20,pane)
    for x in (-2.2,0,2.2):
        grid(x,4.13,z+.043,1.7,1.39,2,1,pane)
        box(x,3.39,z+.12,1.94,.09,.24,'fff0db')
        panel(x,4.68,z+.081,1.72,.15,'d4e3dc')
    for i in range(15):
        x=(i-7)*.46
        c=accent if i%2==0 else 'fff0cf'
        face([(x+dx,y,t) for dx,y,t in [(-.23,3.2,z),(.23,3.2,z),(.23,2.84,z+1.22),(-.23,2.84,z+1.22)]],c)
        panel(x,2.732,z+1.22,.46,.216,c)
    box(0,2.85,z+1.23,6.98,.046,.084,trim)
    if not bakery:
        post(0,0,5.81,7.31,.78,1.08,'d65839',16)
        post(0,0,6.21,6.52,.875,.934,'fff1c7',16)
        post(0,0,7.31,7.405,1.13,1.13,'f8debd',16)


def busking():
    deck,wall,light='514657','3d3a52','e99383'
    box(0,.54,0,7.8,1.08,5.4,deck)
    box(0,1.10,0,7.85,.1,5.44,'c59376')
    box(0,3.22,-2.40,7.65,4.29,.43,wall)
    for i in range(3):
        box(0,.28+i*.296,3.46-i*.30,3.64,.31,.52,'b39b86')
    for i in range(-8,9):
        level=.5+abs(sin((i-1)*1.61))*1.62
        panel(i*.282,2.9,-2.16,.16,level,'e09979' if i%3 else '92c5b9')
    for s in [-1,1]:
        for z in [-2.25,2.3]:
            box(s*3.66,3.22,z,.23,4.28,.23,ink)
        box(s*2.84,2.08,1.33,1.1,1.86,.96,'282839')
        for y in [1.64,2.51]:
            for r,c in [(.399,'636475'),(.32,'181e2c'),(.15,'464862')]:
                blob(s*2.84,y,1.82+(0.41-r)*.27,r,r,.042,c,9,5)
    box(0,5.44,0,7.81,.54,5.44,deck)
    box(0,5.74,0,7.94,.09,5.56,light)
    box(0,5.19,0,7.94,.073,5.56,light)
    for j in range(-3,4):
        post(j,2.25,4.892,5.17,.15,.118,ink)
        post(j,2.25,4.84,4.9,.149,.15,'fff0ac')
    post(0,.94,1.15,2.81,.033,.024,ink)
    post(0,.94,1.15,1.22,.24,.23,ink)
    blob(0,2.83,.94,.093,.091,.143,ink,8,4)


def station():
    box(0,3.66,0,8,.72,5.4,'368c72')
    box(0,4,0,8.08,.074,5.42,'94cabb')
    box(0,3.27,0,8.08,.14,5.42,'faf4d0')
    grid(0,1.79,-2.32,7.18,3.0,6,2,'557189')
    for s in [-1,1]:
        for z in [-2.24,0,2.24]:
            box(s*3.49,1.78,z,.28,3.22,.31,ink)
        box(s*3.52,1.78,0,.111,2.81,4.33,'87aabe')
        for y in [.31,1.45,3.17]:
            box(s*3.5,y,0,.28,.141,4.72,ink)
        for x in [.19,2.81]:
            box(s*x,.61,.33,.17,.99,4.64,'81949f')
            box(s*x,1.134,.33,.196,.094,4.64,ink)
    for i in range(10):
        box(0,.17,-2+i*.47,6.4,.08,.446,'5a6874' if i<9 else 'e7ac4e')


if __name__ == '__main__':
    directory = Path(__file__).resolve().parents[1]/'assets/models/park'
    for name,build in [('Office',office),('Garden',park),('Paving',paving),('Hanul',skyline)]:
        group=name
        build()
    state = rng.getstate()
    for name, build in [('Bakery',lambda: storefront(True)),('Stage',busking),
                        ('Ramen',lambda: storefront(False)),('Station',station)]:
        group = name
        build()
    rng.setstate(state)
    glb.export(directory/'gupo_plaza.glb')
    glb.parts.clear()
    for build in [bench,tree_round,lamppost,bush_cluster,emblem_crest,car_compact,trash_bin,statue_pigeon]:
        group=build.__name__
        build()
    glb.export(directory/'gupo_props.glb')
