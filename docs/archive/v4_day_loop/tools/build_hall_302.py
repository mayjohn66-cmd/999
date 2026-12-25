"""Bake the 3F landing in HomeStudioRoom coordinates. Run from project root."""
from math import cos, sin, exp, tau, ceil
from pathlib import Path
import build_room_302 as mesh

LEFT, RIGHT, FRONT, END, TOP = -2.54, 1.61, 3.95, 9.48, 3.04
EDGE, RAIL = 6.24, -.39


def lighting(p, color):
    x,y,z = p
    r2 = (x+.73)**2 + (z-5.05)**2
    dist = r2 + (y-2.93)**2
    power = .49 + .53*exp(-dist*.18) + .20*exp(-dist*4)
    if y >= TOP-.02:
        power *= .74+.18*exp(-r2*2.6)
    if y < -.1:
        power += .20*exp(-((z-8)**2 + (y+1.9)**2))
    corner = sorted([abs(x-LEFT),abs(x-RIGHT),abs(z-FRONT),abs(y-TOP),abs(y)])[1]
    power -= .14*exp(-corner*6)
    if abs(x-LEFT)<.01 and z>5.8 and y<1.26:
        # Project the railing diagonally across the side wall.
        u = z+.59*y
        shadow = abs(y-1.03+.43*(z-6.19))
        if 6.25 < u < 8.23 and y < 1.02-.43*(z-6.19):
            shadow = min(shadow,abs((u-6.25)%.30-.15))
        power -= .19*exp(-shadow**2*510)
    return tuple(max(0,min(255,v*power)) for v in color)


def block(name,x,y,z,w,h,d,c):
    mesh.box(name,(x,y,z),(w,h,d),c)


def disc(name,x,y,z,r,h,c,axis=1,lit=True):
    def ring(d,k):
        a,b = r*cos(k*tau/16),r*sin(k*tau/16)
        v = [a,b]
        v.insert(axis,d*h/2)
        return (x+v[0],y+v[1],z+v[2])
    for i in range(16):
        mesh.face(name,[ring(-1,i),ring(1,i),ring(1,i+1),ring(-1,i+1)],
                  mesh.scale(mesh.rgb(c),.89+.11*sin(i*tau/16)),lit)
        for s in [-1,1]:
            center = list((x,y,z))
            center[axis] += s*h/2
            mesh.face(name,[tuple(center),ring(s,i),ring(s,i+1)],mesh.rgb(c),lit)


def surface(name,project,a,b,c,d,code,step=.23):
    n,m = ceil((b-a)/step),ceil((d-c)/step)
    def point(i,j):
        u = i if i in (0,n) else i+mesh.rng.uniform(-.22,.22)
        v = j if j in (0,m) else j+mesh.rng.uniform(-.22,.22)
        return project(a+(b-a)*u/n,c+(d-c)*v/m)
    grid = [[point(i,j) for i in range(n+1)] for j in range(m+1)]
    for j in range(m):
        for i in range(n):
            q = [grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]]
            for t in (q[:3],q[2:]+q[:1]):
                mesh.face(name,t,mesh.scale(mesh.rgb(code),mesh.rng.uniform(.982,1.018)))


def shell():
    for a,b,c in [(-1.65,.12,'626e70'),(.12,1.21,'9aa8a8'),(1.21,TOP,'e6dec9')]:
        for x in [LEFT,RIGHT]:
            if x == LEFT and b <= 1.21:
                surface('Paint',lambda z,y:(x,y,z),FRONT,5.8,a,b,c)
                surface('RailShadow',lambda z,y:(x,y,z),5.8,END,a,b,c,.043)
            else:
                surface('Paint',lambda z,y:(x,y,z),FRONT,END,a,b,c)
        surface('Paint',lambda x,y:(x,y,END),LEFT,RIGHT,a,b,c)
        for l,r in [(LEFT,-.70),(.70,RIGHT)]:
            surface('Paint',lambda x,y:(x,y,FRONT),l,r,max(a,0),b,c)
    surface('Paint',lambda x,y:(x,y,FRONT),-.70,.70,2.32,TOP,'e6dec9')
    surface('Ceiling',lambda x,z:(x,TOP,z),LEFT,RIGHT,FRONT,END,'c8c4b4',.14)
    surface('Landing',lambda x,z:(x,0,z),LEFT,RIGHT,FRONT,EDGE,'c8bba4')
    block('Slab',-.465,-.143,5.095,4.15,.28,2.29,'918776')
    block('LowerWall',-.465,-.882,FRONT,4.15,1.77,.12,'929996')
    block('LowerFloor',-.465,-1.69,6.715,4.15,.12,5.53,'807b70')
    for x in [LEFT+.008,RIGHT-.008]:
        block('Trim',x,1.52,FRONT+.009,.015,3.04,.018,'948f80')
    for y,r,h,col in [(3.012,.265,.049,'504e45'),(2.978,.245,.03,'929083'),
                      (2.951,.214,.029,'484a45'),(2.918,.204,.045,'eeeeda'),
                      (2.883,.181,.033,'fffff2'),(2.863,.145,.016,'fffff8')]:
        disc('Sensor',-.73,y,5.05,r,h,col,lit=y>2.94)


def stairs():
    length = END-EDGE
    for i in range(9):
        z = EDGE+.36*i
        y = -.095*(i+1)
        block('Steps',.61,y-.078,z+.18,2,.156,.36,'bfb5a2')
        block('Steps',.61,y-.047,z+.361,2,.093,.005,'887f71')
        block('Treads',.61,y+.005,z+.318,1.62,.012,.059,'45433f')
        for dz in [.302,.318,.334]:
            block('Treads',.61,y+.013,z+dz,1.61,.005,.006,'a39f90')
    block('Underside',.61,-1.215,7.86,2,.714,3.24,'72746b')
    # Threshold traction strip on the landing itself.
    block('Treads',.61,.008,EDGE-.07,1.62,.015,.064,'484541')
    for dz in [.05,.07,.09]:
        block('Treads',.61,.019,EDGE-dz,1.61,.008,.008,'a39f90')
    for i in range(12):
        x = LEFT+.06+i*(RAIL-LEFT-.06)/11
        block('Rail',x,.51,EDGE-.073,.033,1.02,.035,'333536')
    for y in [.105,1.035]:
        block('Rail',-1.465,y,EDGE-.073,2.15,.055,.068,'303235')
        block('Rail',-1.465,y+.03,EDGE-.073,2.15,.006,.05,'656463')
    for i in range(19):
        z = EDGE-.073+i*.18
        y = -.095*(i*.5)
        block('Rail',RAIL,y+.43,z,.044,1.19,.041,'303234')
        if i%4==0:
            block('Rail',RAIL,y+.04,z,.093,.09,.09,'222423')
    for y in [1.03,.11]:
        # Extrude a sloped square rail along the actual stair pitch.
        def point(u,v,k):
            return (RAIL+u,y+v-k*.095*length/.36,EDGE-.073+k*length)
        q = [(-.039,-.036),(.039,-.036),(.039,.036),(-.039,.036)]
        for i,c in enumerate(['232425','303132','626160','343334']):
            a,b = q[i],q[(i+1)%4]
            mesh.face('Rail',[point(*a,0),point(*b,0),point(*b,1),point(*a,1)],mesh.rgb(c))


def door(number):
    front = number==302
    leaf = 'Door302' if front else 'Door301'
    span = .68 if front else .60
    def slab(x,y,z,w,h,d,c,frame=False):
        name = 'Frames' if frame else leaf
        if front:
            block(name,x,y,3.86+z,w,h,d,c)
        else:
            block(name,LEFT+.08+z,y,4.88-x,d,h,w,c)
    def button(x,y,z,r,h,c):
        if front:
            disc(leaf,x,y,3.86+z,r,h,c,2)
        else:
            disc(leaf,LEFT+.08+z,y,4.88-x,r,h,c,0)
    for side in [-1,1]:
        slab(side*(span+.04),1.18,.057,.073,2.36,.165,'5b6769',True)
        slab(side*(span+.013),1.15,.074,.024,2.30,.055,'222a2e',True)
        slab(side*(span+.067),1.18,.144,.009,2.36,.008,'929795',True)
    slab(0,2.348,.054,span*2+.16,.076,.171,'647073',True)
    slab(0,2.305,.084,span*2,.027,.068,'293134',True)
    slab(0,.011,.066,span*2,.022,.176,'515251',True)
    slab(0,1.16,-.060,span*2,2.32,.12,'556369')
    slab(0,1.16,.005,span*2-.024,2.285,.012,'77858a')
    for side in [-1,1]:
        slab(side*(span-.026),1.16,.014,.023,2.28,.006,'3b4548')
    for y in [.035,2.285]:
        slab(0,y,.014,span*2-.027,.024,.006,'3c464b')
    for j in range(7):
        for i in range(4):
            def pos(u,v):
                x = (span-.038)*(u/2-1)
                y = .048+v*2.224/7
                return (x,y,3.879) if front else (LEFT+.099,y,4.88-x)
            q = [pos(i,j),pos(i+1,j),pos(i+1,j+1),pos(i,j+1)]
            for tri in [q[:3],q[2:]+q[:1]]:
                mesh.face(leaf,tri,mesh.scale(mesh.rgb('7e8b8e'),mesh.rng.uniform(.974,1.026)))
    for y in [.24,1.98]:
        slab(span-.019,y,.024,.022,.14,.036,'343a3d')
    slab(0,1.862,.022,.334,.139,.015,'343639')
    slab(0,1.862,.034,.305,.113,.012,'d6cfb9')
    for i,digit in enumerate(str(number)):
        x = (i-1)*.078
        for seg in {'3':'abgcd','0':'abcdef','1':'bc','2':'abged'}[digit]:
            dx,dy,v = {'a':(0,1,0),'b':(1,.5,1),'c':(1,-.5,1),'d':(0,-1,0),
                       'e':(-1,-.5,1),'f':(-1,.5,1),'g':(0,0,0)}[seg]
            slab(x+dx*.021,1.862+dy*.037,.043,.011 if v else .049,.042 if v else .011,.005,'292725')
    for r,z,c in [(.027,.019,'242522'),(.021,.027,'b8ac95'),(.012,.035,'272c32')]:
        button(0,1.626,z,r,.012,c)
    hx = -span+.151
    button(hx,1.01,.035,.061,.043,'393b3a')
    button(hx,1.01,.067,.049,.025,'aaa799')
    button(hx,1.01,.105,.028,.06,'686861')
    if front:
        slab(hx+.08,1.01,.142,.206,.035,.043,'9c9a90')
        slab(hx+.08,1.026,.143,.202,.006,.044,'d2cdbf')
        slab(hx,1.296,.04,.12,.267,.055,'232529')
        slab(hx,1.221,.074,.092,.095,.014,'858582')
        button(hx,1.22,.084,.025,.014,'393a39')
        for j in range(4):
            for k in range(3):
                slab(hx+.027*(k-1),1.39-j*.03,.073,.015,.01,.009,'afb2a6')
        slab(hx,1.008,-.153,.128,.334,.07,'2e3336')
        slab(hx+.08,1.01,-.205,.201,.037,.047,'979792')
    else:
        button(hx,1.01,.14,.053,.063,'a3a195')


def notices():
    block('Intercom',-1.26,1.48,4.003,.235,.345,.09,'595852')
    block('Intercom',-1.26,1.485,4.057,.219,.32,.02,'d4cdb9')
    for i in range(7):
        block('Intercom',-1.28,1.605-i*.017,4.069,.126,.007,.006,'666557')
    disc('Intercom',-1.207,1.398,4.072,.034,.009,'4a4944',2)
    disc('Intercom',-1.207,1.398,4.081,.025,.011,'b5ad99',2)
    for x,y,a,w,h,c in [(-.89,1.70,-.15,.162,.216,'d59b45'),(-.985,1.36,.13,.192,.262,'ac6148'),
                         (-1.053,.925,.28,.121,.162,'b77860'),(-.868,1.03,-.16,.154,.102,'498376')]:
        def paper(u,v,width,height,z,color):
            def point(i,j):
                return (x+i*cos(a)+j*sin(a),y+j*cos(a)-i*sin(a),z)
            mesh.face('Flyers',[point(u+i*width/2,v+j*height/2) for i,j in
                      [(-1,-1),(1,-1),(1,1),(-1,1)]],mesh.rgb(color))
        paper(.008,-.013,w+.009,h+.01,3.954,'736f65')
        paper(0,0,w,h,3.958,'f4e9cc')
        paper(0,h*.28,w*.91,h*.32,3.961,c)
        for i in range(3):
            paper(-w*.05,-h*i*.087,w*.73,h*.03,3.962,'877f70')
        paper(w*.16,-h*.35,w*.55,h*.16,3.962,c)


if __name__ == '__main__':
    mesh.light = lighting
    shell()
    stairs()
    door(301)
    door(302)
    notices()
    mesh.export(Path('assets/models/hall_302.glb'))
