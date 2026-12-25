"""Bake the Gupo plaza mesh in Godot world coordinates. Run with Python 3."""
from math import cos, sin, tau, pi, sqrt
from pathlib import Path
from random import Random
import glb_kit as glb
import plaza_lobby
import plaza_street

rng = Random(47)
gleam = Random(9)                 # 유리 반사광은 다른 난수를 써서 나머지 모양을 그대로 둔다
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
    # 하늘빛이 비스듬히 비친 띠. 몇 칸에만 넣어 유리처럼 보이게 한다.
    pw,ph = w/n,h/m
    for i in range(n):
        for j in range(m):
            if gleam.random()>.30:
                continue
            slant = min(.55*ph,.62*pw)
            for at,wide in [(.16,.24),(.52,.10)]:
                a = x-w/2+(i+at)*pw
                b = min(a+wide*pw,x-w/2+(i+1)*pw-slant-.02)
                y0,y1 = y-h/2+(j+.06)*ph,y-h/2+(j+.72)*ph
                if b>a:
                    face([(a,y0,z+.012),(b,y0,z+.012),(b+slant,y1,z+.012),(a+slant,y1,z+.012)],glb.scale(glb.rgb(glass),1.17))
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
    # 현관 안쪽(x ±2.3, z -25.4까지)은 로비 자리로 비우고 둘레를 다섯 조각으로 세운다.
    for side in [-1,1]:
        box(side*6.775,2.38,-24.98,8.95,4.6,6,wall)
        box(side*1.96,1.14,-22.04,.68,2.12,.12,wall)
        box(side*1.66,1.28,-21.73,.08,1.68,.50,wall)
        grid(side*6.45,1.42,-21.93,9.58,1.87,16,2)
    box(0,3.44,-24.98,4.6,2.48,6,wall)
    box(0,1.14,-26.70,4.6,2.12,2.56,wall)
    grid(0,3.25,-21.92,22.47,1.36,36,2)
    for x in [-10.65,-7.08,-3.54,3.54,7.08,10.65]:
        box(x,1.38,-21.86,.26,2.05,.25,wall)
    roof(0,4.58,-21.78,22.7)
    box(0,4.58,-24.74,22.3,.03,5.58,'b9b5ae')
    for x in [-8.6,-5.2,-1.7,1.7,5.2,8.6]:
        box(x,5.17,-27.97,.16,1.14,.2,'d3c6b7')
    box(0,5.67,-28.17,19,.14,.62,'637986')
    box(0,3.34,-21.78,3.24,1.98,.54,'efe5cd')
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
                continue
            else:
                bed(side*(8.005+j*1.42),-3.08-j*4.32,2.53,4.22,.493)
        bed(side*9.86,-18.72,6.05,1.31,.695)
    # Sawtooth edge follows the tree beds. A single drive connects to the west street.
    plane(-19,.19,-8.4,6.8,18,'777f81')
    plane(-24,.19,-14.1,3.2,4.8,'777f81')
    for i in range(6):
        z = -1.09-i*2.72
        x = -12.37-(i//2)*1.42
        plane((x+2.7-16.2)/2,.198,z,x+2.7+16.2,2.72,'777f81')
        for dz in [-1.325,1.325]:
            plane(x,.211,z+dz,5.38,.061,'eee8dd')
        box(x+1.94,.261,z,.19,.115,1.54,'e2daca')
        for dz in [-.42,.42]:
            box(x+1.94,.265,z+dz,.195,.12,.25,'efad4b')
    for i in range(6):
        plane(-23.45,.211,-15.96+i*.76,1.24,.35,'fff7de')
    for z in [-11.25,-16.95]:
        post(-22.9,z,.16,1.09,.095,.095,ink)
        post(-22.9,z,.81,.94,.099,.099,gold)
    bed(-21.16,-5.45,1.85,11.32,.39)

    # The square opens onto a zebra crossing. Through traffic stays outside the block.
    plane(0,.01,0,260,230,'c7c2b8')
    plane(0,.145,-10,45.4,52,'d3c6b6')
    plane(0,.175,20.6,51.2,9.2,'727e86')
    plane(0,.15,27.5,51.2,4.6,'d9d1bf')
    plane(0,.13,39.9,51.2,20.2,'b8b5ac')
    plane(0,.17,-39.5,165,6,'849199')
    # Continue the rear street. The shops across the boulevard are in shops().
    for i in range(-15,16):
        plane(i*4,.202,-39.5,2.22,.105,'ffefc2')
    for x in [-21.15,21.15]:
        bed(x,-24.4,1.75,13,.38)
    for x in [-14.1,14.1]:
        for i in range(4):
            box(x-3.45+i*2.3,7.53,-27,1.94,.15,1.04,'496980')
        for j in range(5):
            box(x/abs(x)*19.13,3.25,-23.6-j*1.12,.09,3.9,.89,'7396ad')
    for x in [-11.04,11.04]:
        for i in range(6):
            for j in range(4):
                box(x,8.2+i*1.14,-29.85-j*1.36,.09,.77,1.1,'7894a4')
    bed(0,12.84,3.74,.84,.38)
    for z in [20.48,20.72]:
        plane(0,.197,z,50.8,.08,'f6c45b')
    for j in range(-5,6):
        for z in [18.35,22.85]:
            plane(j*4,.197,z,2.1,.083,'f5efdf')
    for side in [-1,1]:
        for j in range(12):
            plane(side*23.76,.209,16.58+j*.73,2.45,.39,'f8f4e6')
        for z in [14.28,26.9]:
            for j in range(8):
                plane(side*(26.04+j*.76),.209,z,.38,2.2,'f8f4e6')
        for z in [16.15,25.07]:
            plane(side*11,.199,z,22,.085,'f8f4e6')
        for j in range(6):
            post(side*(2.2+j*1.69),15.36,.15,.85,.082,.082,ink)
            post(side*(2.2+j*1.69),15.36,.66,.75,.085,.085,gold)
        bed(side*13.6,13.92,17.1,1.79,.36)
        # A paved apron ties the front promenade to the central axis.
        plane(side*2.45,.178,14.4,4.9,3.18,'e5d7c4')
    for z in [-11,-4,3,10]:
        for side in [-1,1]:
            plane(side*4.4,.179,z,.19,6.98,'ac9481')

    # Secondary garden along the east wing, with a walk between the raised beds.
    # The southern pair gave way to the lawn stand (plaza_street.stand).
    for x,width in [(15.65,2.8),(19.99,2.25)]:
        bed(x,-15.48,width,5.56,.39)
    for j in range(9,20):
        plane(17.94,.19,-5.52-j*.665,1.66,.628,'c7b7a1')

    # Market court on the west. Keep the aisles open at both ends.
    plane(-14.34,.19,6.62,15.42,11.72,'c2bba7')
    for x in [-18.88,-10.12]:
        for z in [3.1,6.57,10.04]:
            plane(x+.11,.211,z+.14,3.21,3.18,'aaa494')
            for sx in [-1,1]:
                for sz in [-1,1]:
                    box(x+sx*1.32,1.32,z+sz*1.39,.065,2.27,.065,ink)
                a,b = x+sx*1.58,x-sx*1.58
                face([(a,2.51,z+1.62),(a,2.51,z-1.62),(x,3.17,z-.97),(x,3.17,z+.97)],'fffae9' if sx==1 else 'e2e3d9')
                face([(a,2.51,z+sx*1.62),(b,2.51,z+sx*1.62),(x,3.17,z+sx*.97)],'f2ecdb')
            box(x,2.434,z,3.16,.15,3.24,'548f8b' if x<-15 else 'ce8353')
            box(x,.57,z,1.23,.735,2.58,'996140')
            box(x,.96,z,1.38,.09,2.68,'e0b67c')
    for x in [-21.28,-7.52]:
        bed(x,6.59,1.18,10.94,.39)




def courtyard():
    """Level boardwalk garden. Keep the main east-west walk clear at z=3.5."""
    rand = Random(704)
    soil = .245
    bed(13.6,4,15,16,.24)
    plane(13.6,.248,4,14.74,15.74,'96bd56')

    def deck(x,z,w,d,along_x=False):
        box(x,.264,z,w,.086,d,'764b38')
        count = round((w if along_x else d)/.17)
        step = (w if along_x else d)/count
        for i in range(count):
            t = (i+.5-count/2)*step
            col = rand.choice(['bb8257','c48c60','bf875b','ca9365'])
            if along_x:
                plane(x+t,.31,z,step-.009,d,col)
            else:
                plane(x,.31,z+t,w,step-.009,col)

    deck(13.6,3.5,15,1.8,True)
    shelter = 18.05
    deck(shelter,1.35,1.6,2.5)
    deck(shelter,-1.95,5.2,4.1)
    deck(14,8.2,1.8,7.6)
    deck(18,9.65,6.2,4.7)
    deck(7.05,-.7,1.9,6.6)
    deck(20.15,5.85,1.9,2.9)
    # Shaded timber pergola, slatted screens and a cedar back panel.
    for x in [shelter-2.35,shelter+2.35]:
        for z in [-3.76,-.72]:
            box(x,1.58,z,.18,2.55,.18,'684130')
            box(x,.45,z,.25,.28,.25,ink)
        box(x,2.85,-2.24,.22,.24,3.7,ink)
        for i in range(14):
            box(x,1.56,-3.62+i*.15,.075,2.48,.072,'995934')
    for z in [-3.76,-.72]:
        box(shelter,2.88,z,5.25,.22,.19,ink)
    for i in range(22):
        box(shelter-2.54+i*.241,3,-2.24,.167,.11,3.65,'926343')
    box(shelter,1.55,-3.78,4.58,2.48,.085,'563c30')
    for k in range(24):
        shade = ['aa7047','b47b52','b88054','ac754d','b87d51'][k%5]
        box(shelter+(k-11.5)*.19,1.55,-3.701,.179,2.4,.084,shade)
    for y in [.395,2.688]:
        box(shelter,y,-3.65,4.59,.155,.112,'754932')
    plane(shelter,.314,-2.35,4.73,2.8,'986744')
    # Small garden lights on both sides of the walks.
    for x,z in [(6.55,4.78),(12.64,4.78),(12.64,10.92),(15.4,6.8),(8.5,2.14),(15.43,2.14),(19.32,2.14)]:
        box(x,.61,z,.135,.74,.135,ink)
        box(x,.965,z,.148,.17,.148,'fff2bf')
        box(x,1.07,z,.186,.052,.186,'43515b')

    def path(points):
        for i,(x,z) in enumerate(points):
            angle = rand.uniform(-.2,.2)
            def stone(y,w,d):
                return [(x+a*w*cos(angle)-b*d*sin(angle),y,z+a*w*sin(angle)+b*d*cos(angle))
                        for a,b in [(-1,-.7),(-.74,-1),(.77,-1),(1,-.68),(1,.63),(.7,1),(-.8,1),(-1,.77)]]
            top = stone(.294,.254,.222)
            low = stone(.247,.265,.237)
            face(top,rand.choice(['dedac9','dad5bf','e9e0c7']))
            for j in range(8):
                face([top[j-1],top[j],low[j],low[j-1]],'998f7b')

    path([(7.3+.18*cos(i*.57),4.84+i*.625) for i in range(8)]
         +[(7.65,9.82),(8.09,10.29),(8.69,10.55)]
         +[(9.36+i*.69,10.55-.12*i+.08*sin(i)) for i in range(6)])
    path([(14.99-i*.68,-2.99+.11*sin(i)) for i in range(8)]
         +[(9.57,-2.7),(9.05,-2.24)]
         +[(8.85-.14*sin(i),-1.64+.63*i) for i in range(7)])

    def mound(x,y,z,r,h,c):
        # Two staggered rings keep foliage faceted even in unlit mode.
        col = glb.rgb(c)
        offset = rand.random()
        def ring(s,t):
            return [(x+r*s*cos(offset+j*tau/6),y+t*h,z+r*s*sin(offset+j*tau/6)) for j in range(6)]
        low,mid = ring(.79,0),ring(1,.47)
        for j in range(6):
            face([low[j-1],low[j],mid[j],mid[j-1]],glb.scale(col,.7+.09*sin(j)))
            face([mid[j-1],mid[j],(x,y+h,z)],glb.scale(col,rand.uniform(.91,1.15)))

    for x,z in [(shelter-2.16,-.27),(shelter+2.16,-.27),(15.4,7.91),(20.53,11.43),(19.69,3.98),(12.42,4.04)]:
        post(x,z,.31,.82,.225,.325,'b86342')
        post(x,z,.77,.86,.35,.35,'d68451')
        mound(x,.85,z,.37,.52,'428447')
        for k in range(6):
            mound(x+.22*cos(k*1.047),1.04+rand.uniform(-.08,.08),z+.22*sin(k*1.047),.177,.25,'78ab3d')

    # Mass flowers in winding bands, alternating with low evergreen ground cover.
    def drift(x,z,w,d,n,color,bend=.16):
        for i in range(n):
            t = i/(n-1)
            cx = x+w*t+sin(t*tau)*bend*(abs(d)>abs(w))
            cz = z+d*t+sin(t*tau)*bend*(abs(d)<=abs(w))
            r = rand.uniform(.225,.348)
            h = rand.uniform(.28,.56)
            mound(cx,soil,cz,r,h,rand.choice(['589536','699f43','3e8045','7daa37']))
            if color:
                for j in range(3):
                    a = tau*j/3+t
                    px,pz = cx+.12*cos(a),cz+.12*sin(a)
                    py = soil+h*.88
                    for k in range(5):
                        theta = tau*k/5
                        u,v = .105*cos(theta),.105*sin(theta)
                        face([(px,py,pz),(px+.58*u-.33*v,py+.048,pz+.58*v+.33*u),
                              (px+u,py+.055,pz+v),(px+.58*u+.33*v,py+.048,pz+.58*v-.33*u)],color)
                    face([(px-.033,py+.026,pz-.028),(px+.039,py+.026,pz-.026),
                          (px+.025,py+.026,pz+.032),(px-.03,py+.026,pz+.031)],'ffb53f')

    pink,cream,violet,gold = 'ff8992','fffbea','ba94ee','ffda57'
    drift(6.59,5.31,0,4.69,14,cream,.06)
    drift(6.74,10.39,5.48,.96,16,pink)
    drift(8.22,5.04,4.02,.17,13,violet)
    drift(8.24,5.58,.05,3.62,12,gold)
    drift(8.84,9.5,3.52,-.58,12,cream)
    drift(9.1,6.18,2.83,1.35,12,pink,.47)
    drift(9,7.13,2.29,1.29,10,None,.38)
    drift(20.61,.33,-.08,1.99,7,pink)
    drift(19.97,.54,-.45,1.01,5,gold)
    drift(16.86,1.98,-6.7,.03,20,gold)
    drift(16.67,.61,-5.89,.61,18,cream,.34)
    drift(14.88,-1.89,-4.63,1.46,16,violet,.41)
    drift(14.88,-.92,-2.65,.91,10,None)
    drift(15.44,4.87,3.18,.15,10,pink)
    drift(15.55,5.63,3.05,.91,11,violet)
    drift(8.34,-2.92,-.06,4.76,14,cream,.03)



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


def skyline():
    for i in range(-5,6):
        blob(i*19,0,-91,21,rng.uniform(19,24),9,'a3bfca',10,6)
    for x,y in [(-47,21),(-23,25),(27,24),(55,17),(9,12)]:
        for dx,dy,r in [(-4,0,3),(0,1,4),(4,.5,2.5),(6,0,2)]:
            blob(x+dx,y+dy,-69,r,.53*r,2,'f5fcff',12,6)
    # 돌아보는 쪽 하늘에도 구름을 띄운다. 납작한 면이 사람을 보도록 돌려 놓는다.
    for angle,y,size in [(-150,33,1.2),(-172,38,1.),(163,31,1.35),(140,37,.9),(118,30,1.),(96,35,1.15),(74,29,.9),(-118,36,1.1),(-95,30,1.25),(-72,35,.9)]:
        a = angle*pi/180
        cx,cz = 96*sin(a),-96*cos(a)
        for dx,dy,r in [(-4.4,-.2,2.8),(-1.4,1.1,3.6),(2.2,.9,3.1),(5.2,-.1,2.3)]:
            blob(cx+dx*size*cos(a),y+dy*size,cz+dx*size*sin(a),r*size*(abs(cos(a))+.35*abs(sin(a))),.56*r*size,r*size*(abs(sin(a))+.35*abs(cos(a))),'f5fcff',11,6)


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
    # Closed, octagonal lantern with a flat cap for the plaza birds.
    steel, trim, brass = '354856', '526978', 'c29860'
    for y0,y1,r0,r1,c in [
            (0,.08,.195,.195,steel),(.08,.14,.195,.147,trim),
            (.14,.51,.14,.107,steel),(.51,.57,.12,.12,trim),
            (.57,.69,.108,.067,steel),(.69,2.68,.065,.049,steel),
            (2.60,2.66,.078,.078,trim),(2.66,2.69,.071,.071,brass),
            (2.69,2.82,.072,.20,steel),(2.82,2.86,.219,.219,trim),
            (2.86,2.88,.198,.198,brass),(2.88,3.32,.177,.235,'ffedbf'),
            (3.32,3.36,.277,.277,steel),(3.36,3.39,.304,.304,trim),
            (3.39,3.55,.304,.112,steel),(3.55,3.60,.119,.119,brass)]:
        post(0,0,y0,y1,r0,r1,c,8)
    for k in range(8):
        a=k*tau/8
        for offset in [0,pi/2]:
            dx,dz=.016*cos(a+offset),.016*sin(a+offset)
            face([(r*cos(a)+s*dx,y,r*sin(a)+s*dz)
                  for r,y,s in [(.186,2.875,-1),(.246,3.33,-1),
                                (.246,3.33,1),(.186,2.875,1)]],steel)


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


if __name__ == '__main__':
    directory = Path(__file__).resolve().parents[1]/'assets/models/park'
    for name,build in [('Office',office),('Garden',park),('Courtyard',courtyard),('Paving',paving),('Hanul',skyline)]:
        group=name
        build()
    plaza_street.build()
    plaza_lobby.build()
    glb.export(directory/'gupo_plaza.glb')
    glb.parts.clear()
    plaza_street.bus()
    glb.export(directory/'plaza_bus.glb')
    glb.parts.clear()
    for build in [bench,tree_round,lamppost,bush_cluster,emblem_crest,car_compact,trash_bin,statue_pigeon]:
        group=build.__name__
        build()
    glb.export(directory/'gupo_props.glb')
