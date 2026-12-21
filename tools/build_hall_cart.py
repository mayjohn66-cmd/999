"""Landing shopping trolley and tote. Metres, +Z front, axle along X."""
from math import sin, cos, tau, dist
from pathlib import Path
import build_room_302 as mesh

C = -.119
CLOTH = ['b7d9e8','ffa99b','b5e2bf','ffebc6']
IRON = '676869'
GRIP = '383737'


def face(points, color, light=1):
    mesh.face('Cart', points, mesh.scale(mesh.rgb(color),light), False)


def band(a,b,color):
    for i in range(len(a)):
        face([a[i-1],a[i],b[i],b[i-1]],color,.84+.22*sin(tau*(i-.5)/len(a)))


def cross(a,b):
    x,y,z=a
    u,v,w=b
    return y*w-z*v,z*u-x*w,x*v-y*u


def tube(path,r,color=IRON,axis=(1,0,0),n=8):
    def unit(v):
        length=dist(v,(0,0,0))
        return [x/length for x in v]
    prev=None
    for i,p in enumerate(path):
        start,end=path[max(0,i-1)],path[min(i+1,len(path)-1)]
        t=unit([b-a for a,b in zip(start,end)])
        u=unit(cross(t,axis))
        v=cross(t,u)
        ring=[tuple(x+r*(a*cos(k*tau/n)+b*sin(k*tau/n)) for x,a,b in zip(p,u,v)) for k in range(n)]
        if prev:
            band(prev,ring,color)
        else:
            face(ring,color,.74)
        prev=ring
    face(prev,color,.9)


def bar(x1,x2,y,z,r,color):
    tube([(C+x1,y,z),(C+x2,y,z)],r,color,(0,1,0))


def frame():
    bar(-.176,.176,.082,-.113,.009,IRON)
    for s in (-1,1):
        x=C+s*.136
        tube([(x,.077,-.113),(x,.86,-.113),(x,.973,-.158)],.011,'858789')
        tube([(x,.952,-.15),(x,1.014,-.174),(C+s*.114,1.039,-.182),
              (C+s*.067,1.044,-.182)],.016,GRIP,(0,0,1))
        tube([(x,.65,-.113),(x,.777,-.113),(x,.806,-.071)],.015,GRIP)
        tube([(x,.095,-.113),(x,.185,.109)],.009)
        tube([(x,.152,.108),(x,.203,.097)],.018,GRIP)
        for y,z in [(.18,.103),(.735,-.113),(.67,-.113)]:
            bar(s*.146,s*.154,y,z,.006,'a4a09a')
        # Recessed hub with six spokes, rubber tread and axle cap.
        prev=None
        for w,r,c in [(.142,.049,IRON),(.142,.075,GRIP),(.149,.082,'29282a'),
                      (.172,.082,'303033'),(.179,.075,'252426'),(.179,.058,GRIP),
                      (.175,.053,'858383'),(.166,.05,IRON)]:
            ring=[(C+s*w,.082+r*cos(i*tau/20),-.113+r*sin(i*tau/20)) for i in range(20)]
            if prev:
                band(prev,ring,c)
            prev=ring
        for i in range(6):
            tube([(C+s*.161,.082,-.113),(C+s*.161,.082+.056*cos(i*tau/6),
                  -.113+.056*sin(i*tau/6))],.007)
        bar(.144*s,.18*s,.082,-.113,.016,GRIP)
        bar(.18*s,.183*s,.082,-.113,.009,'999695')
    bar(-.085,.085,1.044,-.182,.022,'464544')
    bar(-.14,.14,.66,-.111,.008,IRON)
    tube([(C+x,.19,z) for x,z in [(-.135,-.116),(-.153,.095),(-.14,.13),(-.109,.14),
          (.109,.14),(.14,.13),(.153,.095),(.135,-.116),(-.135,-.116)]],.012,'888684',(0,1,0))
    tube([(C+x,y,z) for x,y,z in [(-.136,.17,.104),(-.136,.052,.153),(-.126,.026,.16),
          (-.103,.015,.16),(.103,.015,.16),(.126,.026,.16),(.136,.052,.153),
          (.136,.17,.104)]],.011,'848383',(0,1,2))
    for s in (-1,1):
        bar(.06*s,.088*s,.015,.16,.015,GRIP)


def panels(rows,colors,light=1):
    for j,(a,b) in enumerate(zip(rows,rows[1:])):
        for i,c in enumerate(colors):
            k=light*(.97+.04*cos(7*i+4*j))
            face([a[i],a[i+1],b[i]],c,k)
            face([b[i],a[i+1],b[i+1]],c,k+.045*sin(i+3*j))


def shopper():
    # All stripes share boundary vertices, including the folds on the sides.
    body=[]
    for j,(y,w,z) in enumerate([(.201,.143,.13),(.228,.151,.136),(.347,.15,.14),
                              (.449,.145,.137),(.54,.148,.126),(.714,.141,.097),(.75,.141,.098)]):
        row=[]
        for i in range(4):
            t=i/2-1
            row.append((C+t*w,y,z+.009*(1-t*t)))
        for i in range(4):
            row.append((C+w+.008*sin(i*2+j)*bool(i),y,z-(z+.095)*i/4))
        row.extend([(C+w,y,-.095),(C-w,y,-.095)])
        for i in range(3,0,-1):
            row.append((C-w-.008*sin(i*2+j),y,z-(z+.095)*i/4))
        body.append(row+[row[0]])
    panels([p[:5] for p in body],CLOTH)
    panels([p[4:9] for p in body],['9cbac9','df9080','e7cfa9','ecd3b0'],.93)
    panels([p[8:10] for p in body],['aea088'])
    panels([p[9:] for p in body],['ecd3b0','e7cfa9','df9080','9cbac9'],.85)
    face(body[0][:-1],'927660')
    rim=body[-1]
    lining=[(C+.95*(x-C),y,.95*z) for x,y,z in rim]
    panels([rim,lining],['ebcda5']*13)
    bottom=[(x,y-.058,z) for x,y,z in lining]
    panels([lining,bottom],['695344']*13)
    face(bottom[:-1],'473b32')
    pocket=[]
    for y,z,w in [(.245,.157,.123),(.302,.173,.121),(.39,.169,.117),
                  (.441,.165,.121),(.47,.181,.121)]:
        pocket.append([(C+w*t,y,z-.02*t*t) for t in (-1,-.601,-.1,.56,1)])
    panels(pocket,CLOTH,.97)
    for i in [0,-1]:
        edge=[p[i] for p in pocket]
        panels([[(x,y,.117),(x,y,z)] for x,y,z in edge],['d7bd9d'])
    panels([pocket[-1],[(x,y-.004,z-.031) for x,y,z in pocket[-1]]],CLOTH,.58)
    panels([pocket[0],[(x,y,.121) for x,y,z in pocket[0]]],CLOTH,.71)
    flap=[]
    for y,z,w in [(.735,-.102,.145),(.791,-.073,.145),(.803,.021,.145),
                  (.786,.081,.145),(.748,.123,.145),(.661,.15,.145),(.631,.155,.114)]:
        flap.append([(C+max(-w,min(w,.145*t)),y+.004*(1-t*t),z) for t in (-1,-.5,0,.5,1)])
    panels(flap,CLOTH,1.045)
    lining=[[(x,y-.007,z-.004) for x,y,z in row] for row in flap]
    panels(lining,['827162']*4)
    for i in [0,-1]:
        panels([[a[i],b[i]] for a,b in zip(flap,lining)],['b49b80'])
    panels([flap[-1],lining[-1]],CLOTH,.75)


def tote():
    # Open gusseted bag, flexible rim and two folded ribbon handles.
    def point(x,y,z):
        return .222+.91*x+.414*z-.043*y,y,.074-.414*x+.91*z
    rows=[]
    for j,(y,w,d) in enumerate([(0,.148,.061),(.045,.144,.066),(.124,.14,.057),
                               (.211,.147,.063),(.306,.14,.056),(.347,.142,.056)]):
        row=[]
        for i,(u,v) in enumerate([(-1,.86),(-.71,1),(0,1),(.69,1),(1,.8),(.89,0),
                                  (1,-.87),(.68,-1),(0,-1),(-.69,-1),(-1,-.84),(-.91,0)]):
            row.append(point(w*u,y+(.011*cos(i*2.5) if j>=4 else 0),v*d+.005*sin(i*4+j)))
        rows.append(row+[row[0]])
    colors=['ffc554','ef7850','eb7048','ffbe43','e49737','efac44']*2
    panels(rows,colors)
    inside=[[(x*.96+.008,y,z*.95+.004) for x,y,z in row] for row in rows]
    panels(inside,colors,.56)
    panels([rows[-1],inside[-1]],colors,1.12)
    face(rows[0][:-1],'91472d')
    for s in [-1,1]:
        path=[(-.078,.29,.043),(-.078,.355,.047),(-.078,.356,.064),(-.069,.319,.083),
              (-.06,.208,.089),(-.037,.17,.092),(0,.156,.093),(.039,.17,.092),
              (.063,.21,.087),(.075,.322,.078),(.078,.354,.064),(.078,.353,.047),(.078,.29,.041)]
        prev=None
        for i,(x,y,z) in enumerate(path):
            a,b=path[max(i-1,0)],path[min(i+1,len(path)-1)]
            dx,dy=b[0]-a[0],b[1]-a[1]
            length=max(.001,(dx*dx+dy*dy)**.5)
            u,v=(1,0) if i<3 or i>9 else (-dy/length,dx/length)
            if i>9:
                u,v=-u,-v
            ring=[point(x+k*u,y+k*v,s*(z+h)) for k,h in
                  [(-.013,-.002),(.013,-.002),(.013,.002),(-.013,.002)]]
            if prev:
                for k in range(4):
                    face([prev[k-1],prev[k],ring[k],ring[k-1]],'ffcb62',(.79,.88,.85,1)[k])
            prev=ring


def bake(out):
    mesh.parts.clear()
    frame()
    shopper()
    tote()
    mesh.export(out/'prop_hallway_cart.glb')


if __name__ == '__main__':
    bake(Path(__file__).resolve().parents[1]/'assets/models/props')

