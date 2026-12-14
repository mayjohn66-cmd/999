"""Generate temporary palm-sized food and matching bite meshes in metres."""
from math import sin, cos, tau
from pathlib import Path
from random import Random
import build_room_302 as glb

OUT = Path(__file__).resolve().parents[1]/'assets/models/baits'
rng = Random(150)
glb.light = lambda p,c: c


def face(points, color, k=1):
    glb.face(part,[tuple(x*.001 for x in p) for p in points],glb.scale(glb.rgb(color),k))


def box(p,size,c):
    glb.box(part,[x*.001 for x in p],[x*.001 for x in size],c)


def lathe(p, rings, colors, aspect=1, n=12, stripe=None):
    x,y,z = p
    def ring(r,h):
        return [(x+r*cos(i*tau/n),y+h,z+aspect*r*sin(i*tau/n)) for i in range(n)]
    last = None
    for j,(radius,height) in enumerate(rings):
        row = ring(radius,height)
        if j in [0,len(rings)-1]:
            for i in range(n):
                face([(x,y+height,z),row[i-1],row[i]],colors[-1 if j else 0])
        if last:
            for i in range(n):
                tone = stripe if stripe and j==2 and i%2 else colors[j-1]
                face([last[i-1],row[i-1],row[i],last[i]],tone,.84+.13*sin((i-.5)*tau/n)+.04*j)
        last = row


def puff(p,r,c,aspect=1,h=1):
    lathe(p,[(r*.48,-r*h*.85),(r,0),(r*.69,r*h*.67),(r*.38,r*h*.82)],
          [c]*3,aspect,8)


def toast():
    edge=[(-71,-37),(-80,-53),(-74,-72),(-45,-83),(0,-88),(45,-83),(74,-72),(80,-53),(71,-37),(71,66),(61,73),(-61,73),(-71,66)]
    for k,y,c in [(1,-22,'9e4a20'),(1,15,'c57630'),(.94,22,'e0a055'),(.81,23,'ae5821'),(.8,24,'ffebbf')]:
        q=[(x*k,y,z*k) for x,z in edge]
        if y>-22:
            for i in range(len(q)):
                face([last[i-1],q[i-1],q[i],last[i]],c)
        if y in [-22,24]:
            for i in range(len(q)):
                face([(0,y,0),q[i-1],q[i]],c)
        last=q
    for x,z in [(25,14),(-32,-40),(42,-29),(-19,41)]:
        puff((x,24,z),3,'ebc28a',1,.25)


def corn(p,r):
    x,y,z=p
    for dx,dy,dz,c in [(-.45,0,0,'ffeab0'),(.4,0,.2,'fff5d0'),(0,.6,-.2,'fffbdd')]:
        puff((x+dx*r,y+dy*r,z+dz*r),r*.78,c)


def make(key):
    global part
    glb.parts.clear()
    part='Held'
    if key=='bread_white':
        toast()
    if key=='bread_salt':
        for i in range(-2,3):
            r=51-abs(i)*10
            puff((i*33,11-abs(i)*8,i*i*7),r,'d37a25' if i%2 else 'ef9b3e',1.16,.9)
            for j in range(3):
                box((i*33+j*6-6,11-abs(i)*8+r*.83,i*i*7+j*7-8),(4,3,4),'fff3ca')
    if key=='bread_baguette':
        lathe((0,0,0),[(22,-89),(45,-65),(48,163),(40,190),(22,208)],['ad5822','d67e29','e8973a','ffbf65'])
        for y in range(-31,180,44):
            for i in range(-4,4):
                def slit(a,side):
                    return (a*8, y+a*4+side*(1-abs(a)/4)*11, 49-a*a*.72)
                face([slit(i,1),slit(i+1,1),slit(i+1,-1),slit(i,-1)],'ffdf96')
    if key=='snack_shrimp':
        for j in range(-2,3):
            for i in range(-4,5):
                puff((j*24+i*2,23-i*i*1.5,i*15),14,'ffad54' if i%2 else 'ffcc7d',1,.89)
    if key=='snack_chips':
        for i in range(5):
            puff((0,10*i,0),64,'ffd150' if i%2 else 'f6b431',.83,.12)
            for side in [-1,1]:
                puff((side*44,10*i+7,0),25,'ffdc72',1.45,.26)
    if key=='snack_popcorn':
        lathe((0,0,0),[(57,-71),(57,-63),(79,70),(82,79)],['ffebca','eb4133','ffe9bb'],1,16,'fff3df')
        for i in range(19):
            a=i*2.4
            r=63*(i/19)**.5
            corn((r*cos(a),104-.34*r,r*sin(a)),20)
    if key=='feed_kibble':
        lathe((0,0,0),[(47,-48),(54,-36),(71,46),(73,54)],['317477','3ab7aa','c4fff0'])
        for i in range(24):
            r=60*(i/24)**.5
            puff((r*cos(i*2.4),66-.23*r,r*sin(i*2.4)),13,'965128' if i%2 else 'c47a44',1,.72)
    if key=='feed_cheese':
        q=[(-72,-56),(73,-53),(77,41),(57,63),(-65,5)]
        for i in range(len(q)):
            a,b=q[i-1],q[i]
            face([(x,y,z) for (x,z),y in [(a,-42),(b,-42),(b,44),(a,44)]],'f7ad26',.92 if i%2 else 1)
            for y in [-42,44]:
                face([(0,y,0),(a[0],y,a[1]),(b[0],y,b[1])],'ffe161')
        for x,z,r in [(-34,-23,12),(16,9,9),(46,-25,15)]:
            puff((x,44,z),r,'e29315',1,.17)
    if key=='feed_tuna':
        lathe((0,0,0),[(79,-58),(84,-50),(83,40),(86,48),(76,51)],['a9c5cf','2483bc','dfedf1','a4bcc3'],1,20)
        lathe((0,0,0),[(74,51),(74,54)],['e78267'],1,20)
        for i in range(12):
            puff((rng.uniform(-43,43),55,rng.uniform(-40,40)),15,'ffa083',.67,.4)
        puff((3,-4,83),22,'fff4d5',.16,.67)
        face([(-14,-5,84),(-33,9,78),(-33,-18,78)],'fff4d5')
        puff((13,-2,88),3,'23334c')
    part='Bite'
    if key.startswith('bread'):
        puff((0,0,0),46,'d7842b',.87,.79)
        puff((0,15,9),39,'ffebbb',.83,.62)
    elif key=='snack_popcorn':
        corn((0,0,0),39)
    elif key=='snack_shrimp':
        for j in range(-2,3):
            puff((j*18,5*j*j,0),18,'ffb860')
    elif key=='snack_chips':
        puff((0,0,0),49,'ffce40',.84,.22)
    elif key=='feed_cheese':
        box((0,0,0),(68,55,58),'ffcb3b')
    else:
        puff((0,0,0),38,'bc7141' if key=='feed_kibble' else 'f9947b',1,.7)
    glb.export(OUT/(key+'.glb'))


if __name__=='__main__':
    OUT.mkdir(exist_ok=True)
    for key in 'bread_white bread_salt bread_baguette snack_shrimp snack_chips snack_popcorn feed_kibble feed_cheese feed_tuna'.split():
        make(key)
