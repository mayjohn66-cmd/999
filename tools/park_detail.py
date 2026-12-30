"""광장의 벤치, 구청 문장, 승용차, 나무, 덤불, 가로등. 단위는 m, +Y가 위, 앞은 +Z, 왼쪽(Left)은 −X.
  python3 tools/park_detail.py [이름 …]   →  assets/models/park/park_<이름>.glb
이름 붙은 부품으로 나뉘어 있다 (부품 이름표: assets/models/park/README.md). 나뭇결과 잎의 얼룩은 점의 색에 그늘까지 구워 둔다."""
from math import cos, sin, pi, tau, sqrt
from pathlib import Path

from facet import baked, baked_box as box, make, part

INK = '303f49'
STEEL = '53636a'
GOLD = 'd5a45c'


face = baked


def join(a,b,c,shade=None):
    for i in range(len(a)):
        face([a[i-1],a[i],b[i],b[i-1]],c,shade(i) if shade else 1)


def lathe(profile,project,n=32):
    prev=None
    for u,r,c in profile:
        ring=[project(u,r*cos(tau*k/n),r*sin(tau*k/n)) for k in range(n)]
        if prev is None:
            face(ring,c,.82)
        else:
            join(prev,ring,c,lambda i:.91+.12*sin(tau*(i-.5)/n))
        prev=ring
    face(prev,c)


def rounded(w,d,r,n=5):
    for i,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for j in range(n+1):
            a=(i+j/n)*pi/2
            yield sx*(w/2-r)+r*cos(a),sz*(d/2-r)+r*sin(a)


def shell(rows,offset=0):
    prev=None
    for y,w,d,r,z,c in rows:
        ring=[(x+offset,y,t+z) for x,t in rounded(w,d,r)]
        if prev:
            join(prev,ring,c,lambda i:.93+.07*cos((i-3)*tau/24))
        else:
            face(ring,c,.76)
        prev=ring
    face(prev,c,1.04)


def bench():
    from random import Random
    rng = Random(61)
    iron = '3a3736'

    # Bevelled oak boards. The grain consists of long, subtly varied facets.
    def slat(back,j,oak):
            def pt(x,t,h):
                if back:
                    y=.645+j*.143+t
                    return x,y,-.239-.345*(y-.645)+h
                return x,.479+.016*((j-1.45)**2)+h,.324-j*.167+t
            w=.056 if back else .076
            section=[(-w,-.026),(-w+.008,-.034),(w-.008,-.034),(w,-.026),
                     (w,.026),(w-.008,.034),(-w+.008,.034),(-w,.026)]
            ends=[[pt(x,t,h) for t,h in section] for x in [-1.055,1.055]]
            for i in range(8):
                if i!=6:
                    face([ends[0][i-1],ends[1][i-1],ends[1][i],ends[0][i]],
                         oak,[.62,.67,.72,.8,.88,1.08,1,.81][i])
            for end in ends:
                face(end,oak,.65)
            prev=None
            for i in range(9):
                x=-1.055+i*2.11/8
                def dx():
                    return rng.uniform(-.09,.09) if 0<i<8 else 0
                col=[pt(x+dx(),t,.034) for t in [-w+.008,rng.uniform(-.022,.022),w-.008]]
                if prev:
                    for k in range(2):
                        quad=[prev[k],col[k],col[k+1],prev[k+1]]
                        if (i+j+k)%2:
                            quad=quad[1:]+quad[:1]
                        for tri in (quad[:3],quad[2:]+quad[:1]):
                            face(tri,oak,rng.uniform(.935,1.045)*(1 if back else 1.045))
                prev=col
            for x in [-.99,.99]:
                lathe([(.034,.023,'5d422e'),(.037,.023,'624126'),
                       (.047,.018,'423932'),(.051,.014,'665d54')],
                      lambda a,b,d:pt(x+b,d,a),6)
    for back in [False, True]:
        for j,oak in enumerate(['ad6b34','bb7e40','c18a4d','ca9357']):
            with part(('Back' if back else 'Seat')+str(j+1),'등받이 널' if back else '앉는 널'):
                slat(back,j,oak)

    def casting(x,path,half_width=.042):
        # Path entries describe depth, height and local thickness of the casting.
        prev=None
        for i,(z,y,r) in enumerate(path):
            a,b,_=path[max(0,i-1)]
            u,v,_=path[min(len(path)-1,i+1)]
            mag=sqrt((u-a)**2+(v-b)**2)
            ny,nz=(u-a)/mag,(b-v)/mag
            w=half_width
            ring=[(x+dx,y+ny*h,z+nz*h) for dx,h in [
                (-w,-r*.69),(-w*.76,-r),(w*.76,-r),(w,-r*.69),
                (w,r*.69),(w*.76,r),(-w*.76,r),(-w,r*.69)]]
            if prev:
                join(prev,ring,iron,lambda k:[.93,.98,1-.34*ny,.78,1.02,
                                               1.16,1+.35*ny,1.12][k])
            else:
                face(ring,iron,.79)
            prev=ring
        face(prev,iron,1.22)

    spine=[(.43,.49,.038),(.397,.49,.064),(.32,.483,.072),
           (.09,.448,.054),(-.12,.456,.06),(-.224,.49,.068),
           (-.276,.55,.06),(-.32,.68,.051),(-.408,.962,.05),
           (-.446,1.075,.057),(-.458,1.119,.049),(-.46,1.15,.022)]
    with part('Spine','가운데 받침'):
        casting(0,[(z-.008,y-.025,r*.58) for z,y,r in spine[1:-1]],.028)
        box(0,.401,-.124,2.12,.052,.066,iron)
    def side(s):
        x=s*1.061
        casting(x,spine)
        # Rolled arm and rear haunch join directly into the back standard.
        casting(x,[(.296,.504,.034),(.345,.57,.032),(.361,.647,.031),
                   (.344,.717,.032),(.295,.779,.033),(.218,.801,.033),
                   (.07,.795,.029),(-.137,.776,.03),(-.224,.785,.031),
                   (-.299,.823,.033),(-.378,.93,.041)])
        casting(x,[(-.115,.773,.024),(-.208,.748,.026),(-.254,.692,.027),
                   (-.289,.613,.028)],.031)
        for end in [-1,1]:
            z=.31 if end>0 else -.294
            box(x,.021,z,.124,.042,.151,iron)
            casting(x,[(z,.035,.057),(z-end*.024,.115,.043),
                       (z-end*.052,.242,.04),(z-end*.052,.36,.049),
                       (z-end*.026,.459,.071)])
        casting(x,[(.277,.108,.023),(.197,.254,.029),(.088,.34,.032),
                   (.014,.358,.031),(-.1,.322,.029),(-.2,.217,.028),
                   (-.271,.105,.022)],.029)
        for z in [-.151,.16]:
            casting(x,[(z,.277,.019),(z,.436,.026)],.026)
        # Short inner flanges support each slat at its fasteners.
        for j in range(4):
            box(.99*s,.43+.016*(j-1.45)**2,.324-j*.167,.15,.037,.108,iron)
            box(.99*s,.645+.143*j,-.293-.0493*j,.15,.09,.073,iron)
    for s,name in [(-1,'왼쪽'),(1,'오른쪽')]:
        with part('SideLeft' if s<0 else 'SideRight',name+' 무쇠 다리와 팔걸이'):
            side(s)


def emblem_crest():
    # Enamel field with two stepped, sixteen-sided metal rims.
    def panel(z,x,y):
        return x,.86+y,z
    with part('Plate','둥근 판'):
        lathe([(-.085,.824,'154556'),(-.049,.86,'18536a'),(.035,.86,'206077'),
               (.066,.832,'28758a'),(.068,.766,'257e93'),(.034,.752,'174253'),
               (.033,.734,'c9bfa4'),(.033,.708,'eee5d1'),(.057,.695,'216474'),
               (.058,.66,'248699'),(.034,.646,'174956'),(.033,.626,'cbbfa3'),
               (.033,.604,'e8dfc9')],panel,16)

    # Coordinates on the sign face in millimetres relative to its centre.
    def p(x,y,z):
        return (x*.001,.86+y*.001,z*.001)
    def relief(outline,base,peak,colors):
        low=[p(x,y,base) for x,y in outline]
        rim=[p(x,y,base+15) for x,y in outline]
        join(low,rim,colors[0],lambda k:.66)
        for i,c in enumerate(colors):
            face([rim[i-1],rim[i],p(*peak)],c)

    # Faceted sunrise and separate tapered rays.
    for k in range(-4,5):
        a=k*.333
        r=[565,458,510,388,315][abs(k)]
        w=[54,38,49,37,22][abs(k)]
        def radial(l,d):
            return l*sin(a)+d*cos(a),l*cos(a)-d*sin(a)+20
        with part('Ray%d'%(k+5),'햇살'):
            relief([radial(258,-w),radial(r,0),radial(258,w)],34,
                   (*radial(258+(r-258)*.19,0),98),['a45514','c27619','f1ae37'])
    border=[(227*cos(i*pi/8),20+242*sin(i*pi/8)) for i in range(9)]
    border += [(-66,-75),(0,-157),(66,-75)]
    inner=[(.64*x,20+.65*(y-20)) for x,y in border]
    with part('Sun','가운데 해'):
        join([p(x,y,34) for x,y in border],[p(x,y,64) for x,y in border],'994811')
        join([p(x,y,64) for x,y in border],[p(x,y,112) for x,y in inner],
             'e99f26',lambda i:.91+.17*cos((i-.5)*pi/8))
        face([p(x,y,112) for x,y in inner[:9]],'efaf22')
        for i in range(9,12):
            face([p(0,20,112),p(*inner[i-1],112),p(*inner[i],112)],'db8d1e')
        face([p(0,20,112),p(*inner[-1],112),p(*inner[0],112)],'db8d1e')

    # Each plume has its own raised central ridge and darker underside.
    def plume(path,base,hue):
        prev=None
        for i,(x,y,w) in enumerate(path):
            ax,ay,_=path[max(0,i-1)]
            bx,by,_=path[min(len(path)-1,i+1)]
            mag=sqrt((by-ay)**2+(bx-ax)**2)
            nx,ny=(ay-by)/mag,(bx-ax)/mag
            ring=[p(s*(x+nx*t),y+ny*t,z) for t,z in [
                (-w,base),(-w,base+14),(0,base+16+min(w*.52,24)),
                (w,base+14),(w,base)]]
            if prev:
                join(prev,ring,hue,lambda k:[.61,.65,.84,1.17,.69][k]*(1+.042*i))
            else:
                face(ring,hue,.72)
            prev=ring
        face(prev,hue)

    for s in [-1,1]:
        outer=[
            [(102,-202,39),(277,-100,67),(398,68,60),(438,178,33),(443,284,3)],
            [(97,-234,41),(297,-160,58),(428,-49,49),(492,34,32),(506,121,3)],
            [(99,-270,40),(315,-221,54),(435,-167,48),(491,-110,30),(519,-43,3)],
            [(100,-296,43),(297,-276,52),(394,-254,39),(480,-190,3)],
            [(92,-326,39),(246,-353,50),(326,-347,36),(403,-311,3)],
            [(83,-353,34),(187,-416,40),(248,-426,31),(324,-415,3)],
            [(69,-377,23),(123,-444,35),(214,-477,3)]]
        side,ko=('Left','왼쪽') if s<0 else ('Right','오른쪽')
        with part('OuterFeathers'+side,ko+' 바깥 깃'):
            for feather in outer:
                plume(feather,36,'196962')
        with part('InnerFeathers'+side,ko+' 안쪽 깃'):
            for tip,mid,root in [
                ((340,54),(268,-33),(96,-201)),((344,-45),(267,-86),(94,-221)),
                ((338,-126),(252,-149),(87,-242)),((307,-214),(220,-208),(82,-263)),
                ((247,-280),(190,-261),(79,-284)),((195,-339),(152,-309),(76,-301)),
                ((140,-374),(120,-342),(73,-326))]:
                plume([(*root,28),(*mid,32),(*tip,2)],82,'20827a')
        with part('LongFeather'+side,ko+' 가운데 긴 깃'):
            plume([(135,-525,3),(76,-448,36),(57,-314,41),(72,-202,42),
                   (120,-137,35),(229,-78,28),(333,56,3)],119,'1b8074')


def lamppost():
    iron='333941'
    rim='484f57'
    def post(rows):
        lathe([(y,r,c) for y,r,c in rows],lambda y,x,z:(x,y,z),8)
    with part('Base','받침',(0,0,0)):
        post([(0,.322,iron),(.11,.31,iron),(.13,.27,rim),(.22,.19,iron),
              (.24,.224,'242931'),(.29,.224,iron),(.312,.19,rim)])
    with part('Column','아래 기둥',(0,.312,0)):
        post([(.312,.19,rim),(.71,.142,iron),(.73,.17,'202832'),(.79,.17,iron),(.81,.145,rim),
              (.9,.11,iron)])
    with part('Pole','긴 기둥',(0,.9,0)):
        post([(.9,.11,iron),(2.44,.082,iron),(2.46,.108,'242931'),
              (2.61,.108,iron),(2.63,.08,rim),(2.86,.079,iron)])
    for i,(y,r) in enumerate([(.92,.14),(1.64,.119),(2.73,.105)]):
        with part('Collar%d'%(i+1),'기둥의 고리'):
            post([(y-.05,r*.75,iron),(y-.03,r,'202832'),(y+.025,r,iron),(y+.043,r*.82,rim)])
    with part('Arm','가로대'):
        lathe([(-.46,.044,rim),(-.44,.07,iron),(-.38,.07,iron),(-.379,.047,'22282e'),
               (.379,.047,iron),(.38,.07,rim),(.44,.07,iron),(.46,.044,rim)],
              lambda u,x,z:(u,2.53+z,x),8)
    def rib(a,path,width):
        prev=None
        for y,r in path:
            ring=[((r+u)*cos(a)-v*sin(a),y,(r+u)*sin(a)+v*cos(a))
                  for u,v in rounded(width,width,width*.18,1)]
            if prev:
                join(prev,ring,iron,lambda i:.88+.22*cos(i*pi/4+a))
            prev=ring
    with part('Holder','등을 받친 받침',(0,2.86,0)):
        for i in range(4):
            rib(i*pi/2,[(2.716,.072),(2.746,.124),(2.83,.179),(2.865,.231)],.048)
        post([(2.835,.17,iron),(2.85,.254,'252b33'),(2.895,.254,rim),(2.91,.224,iron)])
    globe=[(2.9,.224),(3,.28),(3.134,.309),(3.265,.291),(3.37,.235)]
    with part('Globe','등'):
        post([(y,r,c) for (y,r),c in zip(globe,['deb36f','f2cc87','ffe5a9','fff0c6','f5d79a'])])
    with part('Ribs','등을 두른 살'):
        for i in range(8):
            rib(i*pi/4,globe,.035)
    with part('Cap','지붕',(0,3.36,0)):
        post([(3.352,.233,iron),(3.369,.34,'21262c'),(3.402,.34,iron),
              (3.43,.25,rim),(3.521,.124,'404750'),(3.545,.049,rim),
              (3.57,.049,iron),(3.59,.069,'232831'),(3.63,.069,iron),(3.66,.035,rim)])


def foliage(name,x,y,z,r,color,angle,flowers=()):
    with part(name,'잎 덩어리'):
        leaves(x,y,z,r,color,angle)
        if flowers:
            with part(name.replace('Leaf','Flowers'),'꽃'):
                blossom(x,y,z,r,angle,flowers)


def leaves(x,y,z,r,color,angle):
    # Staggered latitude bands with independent triangular planes.
    def point(a,b):
        return (x+r*cos(a)*cos(b),max(0,y+r*sin(b)),z+r*sin(a)*cos(b))
    def leaf(tri):
        h=sum(p[1]-y for p in tri)/(3*r)
        face(tri,color,.87+.22*h+.055*sin(31*tri[0][0]+17*tri[1][2]))
    prev=None
    for j in range(5):
        ring=[point(angle+tau*(i+.5*j)/9,(j-2)*.55) for i in range(9)]
        for i in range(9):
            if prev:
                leaf([prev[i-1],prev[i],ring[i-1]])
                leaf([ring[i-1],ring[i],prev[i]])
            else:
                leaf([ring[i-1],ring[i],point(0,-pi/2)])
            if j==4:
                leaf([ring[i-1],ring[i],point(0,pi/2)])
        prev=ring


def blossom(x,y,z,r,angle,flowers):
    for a,b,n in flowers:
        def local(u,v,d):
            t=(r+d)*cos(b)-v*sin(b)
            return x+t*cos(a)-u*sin(a),y+(r+d)*sin(b)+v*cos(b),z+t*sin(a)+u*cos(a)
        lathe([(-.052,.012,'497233'),(.006,.014,'618738'),(.008,.018,'d69c26'),
               (.018,.014,'ffcf48')],lambda d,u,v:local(u,v,d),7)
        for i in range(n):
            t=tau*i/n+angle
            def petal(d):
                return [local(u*cos(t)-v*sin(t),u*sin(t)+v*cos(t),d+.23*u)
                        for u,v in [(.009,-.008),(.036,-.021),(.055,-.015),
                                    (.06,.002),(.052,.017),(.032,.02),(.009,.008)]]
            join(petal(-.012),petal(-.003),'d0b065' if n==4 else 'ddd4ac')
            face(petal(-.003),'ffe574' if n==4 else 'fffae5')


def bush_cluster():
    foliage('Leaf1',0,.531,-.046,.318,'6ca73d',.22,[(1.19,.47,4),(.21,.79,5),(2.85,.83,4),(-1.4,.41,5)])
    foliage('Leaf2',-.349,.235,0,.269,'568e38',.51,[(1.84,.46,4),(2.76,.77,5),(-1.74,.32,4)])
    foliage('Leaf3',.351,.224,0,.251,'609837',.13,[(1.11,.51,4),(-.42,.74,5)])
    foliage('Leaf4',-.025,.199,-.274,.24,'558b32',.21,[(-1.47,.42,5),(-2.24,.29,4)])
    foliage('Leaf5',.028,.207,.266,.259,'77b33c',.85,[(1.19,.58,5),(2.21,.06,4)])


def tree_round():
    wood='84502c'
    with part('Trunk','줄기',(0,0,0)):
        lathe([(0,.418,wood),(.25,.32,'764323'),(.61,.243,wood),
               (1.37,.214,'754221'),(2.67,.155,'663f26')],lambda y,x,z:(x,y,z),9)
    for k in range(5):
        a=tau*k/5+.34
        with part('Root%d'%(k+1),'뿌리'):
            lathe([(0,.171,wood),(.183,.134,wood),(.423,.086,'895431')],
                  lambda h,x,z:((.465-.83*h+x)*cos(a)-z*sin(a),h,(.465-.83*h+x)*sin(a)+z*cos(a)),6)
    for k in range(4):
        a=k*pi/2+.11
        with part('Branch%d'%(k+1),'가지'):
            lathe([(0,.139,wood),(.54,.099,'744323'),(.94,.066,'704022')],
                  lambda u,x,z:((u+x)*cos(a)-z*sin(a),1.07+.11*(k%3)+u*.54+max(0,u-.54),(u+x)*sin(a)+z*cos(a)),7)
    foliage('Leaf1',0,3.015,0,.705,'94c849',.44)
    for i in range(4):
        a=i*pi/2+.08
        foliage('Leaf%d'%(2+i*2),.962*cos(a),1.997+.061*i,.962*sin(a),.625 if i%2==0 else .554,
                ['689f36','7cb63e','7ab135','629839'][i],a)
        a+=pi/4
        foliage('Leaf%d'%(3+i*2),.74*cos(a),2.578+.09*sin(i*4),.74*sin(a),.601+.065*sin(i*2),
                ['83b83c','92c744','7bb43c','78ae38'][i],a)


def car_compact():
    # Lower sill and wheel arches are separate from the continuous belt line.
    paint='eceae3'
    tire='252c33'
    sides=[(-1,'Left','왼쪽 '),(1,'Right','오른쪽 ')]
    with part('Belt','차체 허리'):
        shell([(.633,1.415,2.66,.25,0,'c8bead'),(.644,1.434,2.67,.25,0,'ded4bd'),
               (.728,1.404,2.596,.26,0,paint),(.773,1.32,2.48,.23,0,'edebe5')])
    with part('Underbody','바닥'):
        shell([(.218,1.06,2.48,.18,0,INK),(.6,1.06,2.48,.18,0,'4b5456')])
    with part('Doors','문'):
        box(0,.419,-.03,1.396,.435,.961,'d4d2cb')
        box(0,.221,-.03,1.404,.046,.93,'918f86')
        for s in [-1,1]:
            for z in [-.77,-.072]:
                box(s*.717,.679,z,.04,.032,.138,'aca897')
                box(s*.732,.686,z,.025,.022,.132,'efe9dc')
            box(s*.704,.434,-.295,.009,.4,.009,'a09e95')
            face([(s*x,y,-.295+d) for x,y,d in [(.72,.635,-.005),(.72,.635,.005),
                  (.666,.77,.005),(.666,.77,-.005)]],'a09e95')
    for s,name,ko in [(1,'BumperFront','앞 범퍼'),(-1,'BumperRear','뒤 범퍼')]:
        # Rounded bumper ends terminate at the wheel opening, with a dark liner.
        def bumper(y,ext,w,r):
            return [(x,y,s*(ext-r+v)) for x,v in rounded(w,2*r+.002,r-.001)
                    if v>0]
        prev=None
        lip=1.129 if s>0 else 1.189
        with part(name,ko):
            for y,ext,w,c in [(.204,1.306,1.30,'687074'),(.245,1.332,1.37,'aeaa9c'),
                              (.35,1.354,1.407,'dcdbd4'),(.626,1.331,1.407,'dfddd5'),
                              (.645,1.328,1.38,'ebdfcb')]:
                ring=bumper(y,ext,w,ext-lip)
                if prev:
                    join(prev,ring,c,lambda i:.94+.05*sin(pi*i/len(ring)))
                else:
                    face(ring,c)
                prev=ring
            face(prev,'ede4cf')
    for k,(s,z) in enumerate([(s,z) for s in [-1,1] for z in [-.849,.789]]):
        where=('앞 ' if z>0 else '뒤 ')+sides[s>0][2]
        def axle(u,a,b):
            return s*u,.284+a,z+b
        with part('Wheel%d'%(k+1),where+'바퀴',(s*.62,.284,z)):
            lathe([(.508,.235,tire),(.536,.274,tire),(.557,.284,'333b40'),
                   (.681,.284,'30383d'),(.705,.268,tire),(.722,.235,'21282e'),
                   (.722,.19,tire),(.726,.181,'43484e'),(.728,.157,'24272e'),
                   (.728,.142,'464b52')],axle,20)
            for i in range(8):
                a=i*tau/8
                face([axle(.731,r*cos(a+t),r*sin(a+t)) for r,t in
                      [(.099,-.16),(.137,-.22),(.137,.22),(.099,.16)]],'22252a')
            lathe([(.729,.084,INK),(.74,.067,'53575b'),(.742,.032,STEEL)],axle,20)
        with part('Arch%d'%(k+1),where+'바퀴 덮개'):
            arc=[(-.34,.204)]+[(.34*cos(i*pi/24),.284+.34*sin(i*pi/24))
                                  for i in range(24,-1,-1)]+[(.34,.204)]
            face([(s*.69,b,z+a) for a,b in arc],'202830')
            for i in range(1,len(arc)):
                a,b=arc[i-1],arc[i]
                def edge(p,r):
                    return s*r,p[1],z+p[0]
                face([edge(a,.512),edge(a,.707),edge(b,.707),edge(b,.512)],tire)
                face([edge(a,.701),edge(b,.701),(s*.701,.639,z+b[0]),
                      (s*.701,.639,z+a[0])],'d4d2cb')
                face([edge(a,.709),edge(b,.709),(s*.709,b[1]+.021,z+1.04*b[0]),
                      (s*.709,a[1]+.021,z+1.04*a[0])],'aeac9e')
            for dz in [-.34,.34]:
                box(s*.612,.42,z+dz,.18,.43,.015,'d4d2cb')
    # Tapered glasshouse, painted pillars, window seals and four door handles.
    with part('Cabin','지붕과 기둥'):
        shell([(.768,1.316,1.965,.105,-.244,paint),(1.264,1.138,1.45,.105,-.319,paint),
               (1.324,1.06,1.32,.136,-.32,'eae9e2'),(1.36,.905,1.12,.15,-.32,'f0efe8')])
    for s,name,ko in sides:
        def window(f,outline):
            for d,scale,c in [(.005,1,'31363d'),(.011,.924,'97bfd6')]:
                cx=sum(p[0] for p in outline)/len(outline)
                ring=[f(cx+(x-cx)*scale,.244+(t-.244)*scale,d) for x,t in outline]
                if scale==1:
                    face(ring,c)
                else:
                    for i in range(len(ring)):
                        face([ring[i-1],ring[i],f(cx,.244,d)],c,.97+.033*sin(i*1.7))
        def side(x,t,d):
            return s*(.658-.089*t/.496+d),.768+t,x
        with part('Windows'+name,ko+'옆 창문'):
            window(side,[(-1.092,.029),(-1.062,.273),(-.94,.43),(-.84,.463),
                         (-.331,.475),(-.29,.029)])
            window(side,[(-.317,.475),(.214,.469),(.309,.424),(.592,.029),(-.297,.029)])
        def screen(x,t,d):
            return x,.768+t,(.7385-.3325*t/.496+d) if s>0 else (-1.2265+.1825*t/.496-d)
        with part('Windshield' if s>0 else 'RearWindow','앞 유리' if s>0 else '뒤 유리'):
            window(screen,[(-.553,.018),(-.574,.053),(-.48,.44),(-.431,.475),
                           (0,.482),(.431,.475),(.48,.44),(.574,.053),(.553,.018)])
        with part('Mirror'+name,ko+'거울'):
            box(s*.693,.847,.381,.16,.044,.051,INK)
            shell([(.84,.178,.081,.033,.393,INK),(.915,.176,.094,.035,.393,paint),
                   (.934,.102,.069,.027,.393,paint)],s*.766)
        with part('Headlight'+name,ko+'앞등'):
            lathe([(1.19,.139,INK),(1.312,.14,'66747b'),(1.332,.116,'818183'),
                   (1.342,.102,'f1ebd3'),(1.352,.065,'fffbed')],
                  lambda u,x,y:(s*.457+x,.608+y,u+.016-.13*y-.09*x*s),12)
        with part('Vent'+name,ko+'앞 바람구멍'):
            box(s*.49,.349,1.339,.158,.098,.043,INK)
            for y in [.33,.353,.376]:
                box(s*.49,y,1.364,.132,.007,.009,'485058')
        with part('Taillight'+name,ko+'뒷등'):
            box(s*.477,.558,-1.327,.172,.178,.071,'a8493d')
            box(s*.477,.552,-1.366,.17,.033,.012,'ffdd97')
    with part('Grille','앞 그릴'):
        for y,z,w,h in [(.56,1.344,.627,.081),(.315,1.357,.762,.128)]:
            face([(x,y+t,z) for x,t in rounded(w,h,.032)],INK)
            for dy in [-.19,.19]:
                box(0,y+h*dy,z+.002,w*.88,.008,.005,'687578')
    for s,name,ko in [(1,'PlateFront','앞 번호판'),(-1,'PlateRear','뒤 번호판')]:
        with part(name,ko):
            box(0,.455,s*1.357,.361,.093,.025,'c5cac3')
    with part('Antenna','안테나'):
        lathe([(1.352,.044,INK),(1.381,.026,INK),(1.384,.007,INK),(1.483,.006,INK)],
              lambda y,x,z:(x,y,z-.697-(y-1.35)*.53),8)


BUILDERS = {'bench':(bench,'벤치'),'emblem_crest':(emblem_crest,'구청 문장'),'car_compact':(car_compact,'승용차'),
            'tree_round':(tree_round,'나무'),'bush_cluster':(bush_cluster,'덤불'),'lamppost':(lamppost,'가로등')}


def bake(key,directory):
    build,ko=BUILDERS[key]
    make(build,directory/('park_'+key+'.glb'),ko)


if __name__ == '__main__':
    import sys
    for key in sys.argv[1:] or BUILDERS:
        bake(key,Path(__file__).resolve().parents[1]/'assets/models/park')
