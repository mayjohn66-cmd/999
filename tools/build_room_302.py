"""Rebuild the prop-free 302 shell from the project root with Python 3.
Metres, +Y up. The existing hall hinge is at (-.68, 0, 3.8).
Bake warm light and corner shading into vertex colours for the mobile renderer.
"""
import json
import math
import random
import struct
from pathlib import Path

rng = random.Random(302)
parts = {}
# THREAD-029: 5평. The bed is 3.5 units for 2 m, so 7.2 x 7.4 units is about 4.1 x 4.2 m.
# Only the right wall moved in (4.31 -> 2.9); the bed, window, door and hall kept their places.
WEST, EAST, H, FRONT, BACK = -4.31, 2.9, 4.36, -3.71, 3.65
L, R, B, T = -2.45, 1.0, 1.67, 3.94


def rgb(code):
    return tuple(bytes.fromhex(code))


def scale(c, k):
    return tuple(min(255, max(0, v*k)) for v in c)


def light(p, c):
    x, y, z = p
    d = (x+.67)**2 + (y-1.55)**2 + (z+3.2)**2
    glow = 1/(1+.44*d)
    fill = math.exp(-.055*(x*x + (z+.9)**2))
    # Warm pool over the desk, soft falloff at the baseboards and corners.
    edge = sorted([min(x-WEST,EAST-x), min(z-FRONT, BACK-z), min(y,H-y)])[1]
    shade = (.704+.18*fill-.20*math.exp(-max(edge,0)*4))
    return tuple(min(255, a*shade+b*glow) for a,b in zip(c,(87,62,30)))


def face(name, points, c, baked=True):
    verts, ids = parts.setdefault(name, ([], []))
    i = len(verts)
    for j,p in enumerate(points):
        col = c[j] if isinstance(c,list) else c
        verts.append((p, light(p,col) if baked else col))
    for k in range(1,len(points)-1):
        ids.extend([i,i+k,i+k+1])


def box(name, center, dims, code, baked=True):
    x,y,z = center
    a,b,d = (v/2 for v in dims)
    corners = [(x+i*a,y+j*b,z+k*d) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    for seq,tone in [((4,5,7,6),1),((1,0,2,3),.94),((0,4,6,2),.86),
                     ((5,1,3,7),.91),((6,7,3,2),1.14),((0,1,5,4),.72)]:
        face(name,[corners[n] for n in seq],scale(rgb(code),tone),baked)


def plaster(name, project, x0,x1,y0,y1, code):
    nx,ny = math.ceil((x1-x0)/.36), math.ceil((y1-y0)/.36)
    def point(i,j):
        u = i if i in (0,nx) else i+rng.uniform(-.31,.31)
        v = j if j in (0,ny) else j+rng.uniform(-.31,.31)
        return project(x0+(x1-x0)*u/nx,y0+(y1-y0)*v/ny)
    grid = [[point(i,j) for i in range(nx+1)] for j in range(ny+1)]
    for j in range(ny):
        for i in range(nx):
            q = [grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]]
            if rng.random()<.5:
                q = q[1:]+q[:1]
            for tri in (q[:3],q[2:]+q[:1]):
                face(name,tri,scale(rgb(code),rng.uniform(.987,1.013)))


def walls():
    for x0,x1,y0,y1 in [(WEST,L,0,H),(R,EAST,0,H),(L,R,0,B),(L,R,T,H)]:
        plaster('Plaster',lambda x,y:(x,y,FRONT),x0,x1,y0,y1,'ebd8bd')
    for s,wall in [(-1,WEST),(1,EAST)]:
        for z in [FRONT+.006,BACK-.006]:
            box('Corners',(wall-s*.006,H/2,z),(.014,H,.014),'a39079')
        plaster('Plaster',lambda z,y:(wall,y,s*z),*(sorted([s*FRONT,s*BACK])),0,H,'e6d4bc')
    for x0,x1,y0,y1 in [(-EAST,-.705,0,H),(.705,-WEST,0,H),(-.705,.705,2.33,H)]:
        plaster('Entry',lambda x,y:(-x,y,BACK),x0,x1,y0,y1,'e9d8c1')
    plaster('Ceiling',lambda x,z:(x,H,z),WEST,EAST,FRONT,BACK,'dfcdb5')
    for y,h,depth,code in [(.081,.162,.072,'956444'),(.166,.022,.079,'704833'),
                           (H-.056,.112,.094,'84563b'),(H-.12,.018,.071,'60402e')]:
        for s,wall in [(-1,WEST),(1,EAST)]:
            box('Trim',(wall-s*depth/2,y,-.025),(depth,h,BACK-FRONT),code)
        box('Trim',((WEST+EAST)/2,y,FRONT+depth/2),(EAST-WEST,h,depth),code)
        gap = .78 if y<1 else 0
        for x0,x1 in [(WEST,-gap),(gap,EAST)]:
            box('Trim',((x0+x1)/2,y,BACK-depth/2),(x1-x0,h,depth),code)
    for s in [-1,1]:
        box('Jamb',(s*.686,1.16,3.692),(.056,2.32,.084),'554438')
        box('DoorCasing',(s*.75,1.21,3.622),(.10,2.42,.076),'675245')
    box('Jamb',(0,2.317,3.692),(1.36,.046,.084),'554438')
    box('DoorCasing',(0,2.38,3.622),(1.40,.10,.076),'675245')
    box('DoorCasing',(0,.012,3.68),(1.4,.024,.24),'85756b')


def oak():
    box('Subfloor',((WEST+EAST)/2,-.126,0),(EAST-WEST+.03,.24,7.6),'855b40')
    w = (EAST-WEST)/27
    for i in range(27):
        x = WEST+i*w+.003
        z = FRONT
        while z < BACK:
            end = min(BACK,z+(rng.uniform(.4,2.1) if z==FRONT else rng.uniform(1.7,2.7)))
            if BACK-end<.24:
                end = BACK
            tint = scale(rgb('b8835a'),rng.uniform(.9,1.07))
            def plank(u,v):
                return (x+(w-.006)*u,0,z+.005+(end-z-.009)*v)
            for j in range(5):
                a,b = j/5,(j+1)/5
                face('Oak',[plank(0,a),plank(0,b),plank(1,b),plank(1,a)],tint)
            for _ in range(5):
                u,v = rng.uniform(.04,.95),rng.uniform(.02,.68)
                points = [plank(u,v),plank(u-.018,v+.11),plank(u+.015,v+rng.uniform(.15,.31))]
                face('Grain',[(a,.0008,b) for a,_,b in points],scale(tint,rng.choice([.87,.91,1.08])))
            z = end


def window():
    mid,cy = (L+R)/2,(B+T)/2
    for y in [B,T]:
        box('Reveal',(mid,y,-3.824),(R-L,.072,.37),'b7a58e')
        box('Casing',(mid,y,-3.686),(R-L+.16,.092,.055),'968778')
    for x in [L,R]:
        box('Reveal',(x,cy,-3.824),(.075,T-B,.37),'b7a58e')
        box('Casing',(x,cy,-3.686),(.088,T-B,.055),'968778')
    box('Sill',(mid,B-.018,-3.707),(R-L+.24,.072,.43),'d1bca0')
    for s in [-1,1]:
        cx = mid+s*(R-L)/4
        z = -3.84+s*.043
        for sign in [-1,1]:
            x = cx+sign*((R-L)/4-.042)
            y = cy+sign*((T-B)/2-.074)
            box('Sash',(x,cy,z),(.084,T-B-.06,.079),'afa799')
            box('Seal',(x-sign*.048,cy,z),(.015,T-B-.14,.052),'403b38')
            box('Sash',(cx,y,z),((R-L)/2-.167,.083,.078),'99968d')
            box('Seal',(cx,y-sign*.047,z),((R-L)/2-.167,.016,.06),'3e3d40')
        hx = cx+s*((R-L)/4-.046)
        box('Pull',(hx,cy-.07,z+.044),(.048,.224,.014),'393b40')
        box('Pull',(hx,cy-.07,z+.052),(.021,.187,.009),'827d71')
        # A pair of diagonal highlights clipped to each sliding pane.
        for offset,width in [(-.76,.28),(-.37,.045)]:
            y0,y1 = cy-.90,cy+.98
            face('Glass',[(cx+offset,y0,z),(cx+offset+width,y0,z),
                          (cx+offset+width+1.02,y1,z),(cx+offset+1.02,y1,z)],rgb('b4cde9'),False)


def skyline():
    face('Night',[(-55,-14,-18),(55,-14,-18),(55,20,-18),(-55,20,-18)],
         [rgb(c) for c in ['46546a','46546a','111f36','111f36']],False)
    for side in [-1,1]:
        box("Night",(side*20,4,-11),(.12,32,14),"253552",False)
    for z,offset in [(-14,0),(-10,1.5),(-7.4,0)]:
        for i in range(-5,6):
            x = i*3.25+offset
            roof = rng.uniform(2.5,5.3) if z<-9 else rng.uniform(1.75,2.85)
            width = rng.uniform(2.7,3.2)
            col = rng.choice(['303949','343e4b','414657','384250']) if z>-12 else '2b3549'
            box('Villas',(x,roof/2-1,z-1),(width,roof+2,2),col,False)
            box('Villas',(x,roof,z-1),(width+.14,.09,2.16),'20293a',False)
            box('Villas',(x-.42,roof+.23,z-1.33),(1.15,.42,.89),col,False)
            box('Villas',(x-.42,roof+.46,z-1.33),(1.26,.055,.98),'242c3d',False)
            for row in range(3):
                for side in [-1,1]:
                    wx,wy = x+side*.7,roof-.6-row*1.17
                    pane = rng.choice(['edbf80','cda77a','eed3a5']) if rng.random()<.46 or (i==0 and row==0) else '222d40'
                    box('Windows',(wx,wy,z+.02),(.74,.62,.056),'1c2534',False)
                    for dx in [-.16,.16]:
                        box('Windows',(wx+dx,wy,z+.054),(.297,.50,.018),pane,False)
                    box('Windows',(wx,wy-.31,z+.06),(.81,.046,.16),'465060',False)


def export(path):
    blob = bytearray()
    doc = dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[])],
               extensionsUsed=["KHR_materials_unlit"],nodes=[],meshes=[],accessors=[],bufferViews=[],buffers=[],materials=[])
    for alpha in [1,.093]:
        mat = dict(extensions={"KHR_materials_unlit":{}},doubleSided=True,
                   pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,alpha],metallicFactor=0,roughnessFactor=1))
        if alpha<1:
            mat['alphaMode']='BLEND'
        doc['materials'].append(mat)

    def accessor(data,count,kind,component=5126,**kwargs):
        idx = len(doc['bufferViews'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(blob),byteLength=len(data)))
        blob.extend(data)
        blob.extend(bytes(-len(blob)%4))
        doc['accessors'].append(dict(bufferView=idx,count=count,type=kind,componentType=component,**kwargs))
        return idx

    def vec(data):
        return b''.join(struct.pack('<3f',*p) for p in data)

    for name,(verts,ids) in parts.items():
        points,colors = zip(*verts)
        pos = accessor(vec(points),len(points),'VEC3', min=list(map(min,zip(*points))),max=list(map(max,zip(*points))))
        linear = [[(v/255)**2.2 for v in c] for c in colors]
        col = accessor(vec(linear),len(colors),'VEC3')
        ind = accessor(struct.pack('<%dH'%len(ids),*ids),len(ids),'SCALAR',5123)
        prim = dict(attributes=dict(POSITION=pos,COLOR_0=col),indices=ind,material=int(name=='Glass'))
        doc['scenes'][0]['nodes'].append(len(doc['nodes']))
        doc['nodes'].append(dict(name=name,mesh=len(doc['meshes'])))
        doc['meshes'].append(dict(name=name,primitives=[prim]))
    doc['buffers'].append(dict(byteLength=len(blob)))
    raw = json.dumps(doc,separators=(',',':')).encode()
    raw += b' '*(-len(raw)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(raw)+len(blob),len(raw),b'JSON')+
                     raw+struct.pack('<I4s',len(blob),b'BIN\0')+blob)


if __name__ == '__main__':
    walls()
    oak()
    window()
    rng.seed(3027)          # the view must not change when the room does
    skyline()
    export(Path('assets/models/room_302.glb'))
