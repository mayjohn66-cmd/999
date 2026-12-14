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
            shade = .83+.25*sin(pi*(j+.5)/rings-pi/2)-.09*cos(tau*k/n)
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
    for dy in [.12,.47]:
        box(x,y+dy,z,w,.042,.05,ink)
    box(x,y-.08,z,w+.15,.22,.36,wall)
    box(x,y-.23,z,w+.15,.09,.38,mint)
    box(x,y-.31,z,w+.16,.055,.39,ink)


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
        box(x,16.24,-31,6.1,.67,.17,'35506c')
        for k in range(11):
            panel(x-3+k*.6,16.24,-30.89,.038,.64,'9dc2dc')
        panel(x,16.24,-30.88,6,.025,'a2bdcd')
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
        for i in range(9):
            blob(x-4+i,7.68,-23.4,.67,.48,.49,'789355',7,4)
    box(0,2.38,-24.98,22.5,4.6,6,wall)
    grid(0,1.42,-21.93,22.48,1.87,38,2)
    grid(0,3.25,-21.92,22.47,1.36,36,2)
    for x in [-10.65,-7.08,-3.54,3.54,7.08,10.65]:
        box(x,1.38,-21.86,.26,2.05,.25,wall)
    roof(0,4.58,-21.78,22.7)
    box(0,3.34,-21.78,3.24,1.98,.54,'efe5cd')
    grid(0,1.34,-21.47,3.24,1.71,6,2)
    box(0,2.23,-21.08,4.15,.24,1.39,ink)
    box(0,2.37,-21.06,4.25,.16,1.43,wall)
    for x in [-1.74,1.74]:
        box(x,1.3,-20.58,.20,1.84,.21,wall)
    for i in range(4):
        box(0,.19+i*.067,-19.52-i*.36,7.6-i*.19,.10,1.5,'cec4af')
    for r,c,z in [(.86,ink,-21.45),(.79,'fff1cf',-21.42),(.54,gold,-21.39)]:
        face([(r*cos(k*tau/32),3.43+r*sin(k*tau/32),z) for k in range(32)],c)
    for side in [-1,1]:
        for j,c in enumerate([ink,mint]):
            face([(side*x,3.43+y,-21.36+j*.02) for x,y in [(0,-.78+j*.08),(.55,-.4),(.91,.39-j*.07),(.43,.24-j*.08),(0,-.15-j*.08)]],c)


def park():
    for side in [-1,1]:
        for j in range(3):
            z=-2-j*4.15
            x=side*(7.65+j*.68)
            box(x,.34,z,2.65,.37,3.94,'d3c9b3')
            box(x,.53,z,2.49,.05,3.77,'a2bb62')
            box(x,.28,z+1.99,2.61,.04,.05,'807469')
            box(x,1.55,z,.23,2.1,.23,'72523b')
            for a,b,r in [(-.51,2.32,.76),(.56,2.42,.74),(0,2.92,.9),(0,2.48,.94)]:
                blob(x+a,b,z,r,.96*r,r,rng.choice(['92b748','82ad51','97b64c']))
            bx=x-side*1.91
            for k in range(4):
                box(bx+side*.26,.77+.116*k,z,.075,.095,1.85,'9d6544')
                box(bx+side*(k-1.5)*.145,.64,z,.13,.076,1.9,'b57b49')
            for dz in [-.78,.78]:
                for dx in [-.21,.21]:
                    box(bx+dx,.405,z+dz,.079,.49,.08,ink)
                box(bx+side*.26,.89,z+dz,.086,.65,.092,ink)
                box(bx,.77,z+dz,.59,.08,.08,ink)
            box(bx-.16,.158,z+.12,.97,.009,2.04,'bda992')
        for i in range(3):
            x=side*(6.1+i*1.95)
            z=-.6-i*7.3
            box(x,1.73,z,.075,3.13,.075,ink)
            box(x,.44,z,.18,.65,.18,ink)
            box(x,3.23,z,.24,.47,.24,'fff3ca')
            for y in [3,3.48]:
                box(x,y,z,.36,.088,.36,ink)
            blob(x,3.58,z,.19,.15,.19,ink,8,4)
        for i in range(2):
            x=side*(5.3+i*5.6)
            box(x,.4,-18.8,5.2,.5,1.3,'c9bfa9')
            for j in range(9):
                blob(x-2.2+.54*j,.76,-18.8,.52,rng.uniform(.38,.69),.49,'98b657',8,4)
    for i in range(5):
        z=-2-3.7*i
        box(-10.3,.64,z,2.1,.87,1.42,['dce5e7','41546a','bbcbd9'][i%3])
        box(-10.3,1.28,z,1.43,.56,1.25,'5f7690')
        box(-10.3,1.58,z,1.53,.07,1.3,'e1e7eb')
    for i in range(5):
        r=9-i*.9
        y=.21+i*.24
        for k in range(38):
            def arc(rad,height,n):
                a=-1.46+n*2.92/38
                return (14.2-rad*cos(a),height,2.15+rad*sin(a))
            for r0,y0,r1,y1,c in [(r,y-.24,r,y,'a99981'),(r,y,r-.21,y,'efe3c9'),(r-.21,y,r-.91,y,'a4c665')]:
                face([arc(r0,y0,k),arc(r1,y1,k),arc(r1,y1,k+1),arc(r0,y0,k+1)],c)


def paving():
    box(0,0,-7,70,.30,44,'f2e2c7')
    for i in range(-19,20):
        x=i*1.12
        box(x,.151,-5,.016,.001,33,'c7b49e')
        if i%5==0:
            box(x,.153,-5,.36,.002,33,'d79d7f')
    for i in range(-29,15):
        z=i*.73
        if i%6==0:
            box(0,.155,z,40,.002,.28,'e7b398')
        box(0,.157,z,40,.001,.016,'c6b59d')


def skyline():
    for i in range(-16,17):
        x=i*4.7
        h=rng.uniform(9,18)
        z=rng.uniform(-68,-54)
        c=rng.choice(['b1cbd4','e6ddce','cbced0','ecdac8','ccdfdc'])
        box(x,h/2,z,4.45,h,4,c)
        box(x,h+.27,z,2.5,.5,2,c)
        for j in range(1,int(h)):
            if i%2:
                panel(x,j,z+2.03,4.39,.38,'90a7b5')
            else:
                for dx in [-1.4,-.49,.49,1.4]:
                    panel(x+dx,j,z+2.03,.57,.49,'92abb5')
    for i in range(-5,6):
        blob(i*19,0,-88,21,rng.uniform(16,22),9,'a3cbd9',10,6)
    for x,y in [(-47,19),(-23,25),(27,24),(55,17),(9,12)]:
        for dx,dy,r in [(-4,0,3),(0,1,4),(4,.5,2.5),(6,0,2)]:
            blob(x+dx,y+dy,-69,r,.57*r,2,'ffffff',10,6)


if __name__ == '__main__':
    for name,build in [('Office',office),('Garden',park),('Paving',paving),('Hanul',skyline)]:
        group=name
        build()
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/park/gupo_plaza.glb')
