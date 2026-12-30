"""저폴리 모델을 GLB로 굽는 도구. 광장 도구들이 함께 쓴다. 단위는 m, +Y가 위.
  export()        parts에 이름별로 모은 면을 한 덩어리씩 쓴다. 색과 그늘은 점에 적는다 (건물, 거리, 구름)
  export_parts()  facet.py로 빚은 물건을 부품마다 마디, 색마다 재질로 나누어 쓴다 (소품, 살포기, 버스)"""
from math import sqrt
import json
import re
import struct

parts = {}


def rgb(code):
    return tuple(bytes.fromhex(code))


def scale(c, k):
    return tuple(min(255, max(0, v*k)) for v in c)


def face(name, points, c, baked=False):
    verts, ids = parts.setdefault(name, ([], []))
    i = len(verts)
    for j,p in enumerate(points):
        verts.append((p, c[j] if isinstance(c,list) else c))
    for k in range(1,len(points)-1):
        ids.extend([i,i+k,i+k+1])


def box_faces(center, dims, code):
    x,y,z = center
    a,b,d = (v/2 for v in dims)
    corners = [(x+i*a,y+j*b,z+k*d) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    for seq,tone in [((4,5,7,6),1),((1,0,2,3),.94),((0,4,6,2),.86),
                     ((5,1,3,7),.91),((6,7,3,2),1.14),((0,1,5,4),.72)]:
        yield [corners[n] for n in seq],scale(rgb(code),tone)


def box(name, center, dims, code, baked=False):
    for points,c in box_faces(center,dims,code):
        face(name,points,c,baked)


class Doc:
    """GLB 한 벌. 배열은 accessor()로 쌓고 write()로 쓴다."""
    def __init__(self):
        self.blob = bytearray()
        self.doc = dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[])],
                        extensionsUsed=["KHR_materials_unlit"],nodes=[],meshes=[],accessors=[],bufferViews=[],buffers=[],materials=[])

    def accessor(self,data,count,kind,component=5126,**more):
        views = self.doc['bufferViews']
        views.append(dict(buffer=0,byteOffset=len(self.blob),byteLength=len(data)))
        self.blob.extend(data)
        self.blob.extend(bytes(-len(self.blob)%4))
        self.doc['accessors'].append(dict(bufferView=len(views)-1,count=count,type=kind,componentType=component,**more))
        return len(views)-1

    def vec(self,rows,n=3,**more):
        return self.accessor(b''.join(struct.pack('<%df'%n,*row) for row in rows),len(rows),'VEC%d'%n,**more)

    def points(self,rows):
        return self.vec(rows,min=list(map(min,zip(*rows))),max=list(map(max,zip(*rows))))

    def ids(self,rows):
        return self.accessor(struct.pack('<%dH'%len(rows),*rows),len(rows),'SCALAR',5123)

    def write(self,path):
        self.doc['buffers'].append(dict(byteLength=len(self.blob)))
        raw = json.dumps(self.doc,separators=(',',':'),ensure_ascii=False).encode()
        raw += b' '*(-len(raw)%4)
        path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(raw)+len(self.blob),len(raw),b'JSON')+
                         raw+struct.pack('<I4s',len(self.blob),b'BIN\0')+self.blob)


def painted(color):
    """점에 적는 색. 게임의 셰이더가 1/2.2로 되돌린다"""
    return [(v/255)**2.2 for v in color]


def export(path, uvs={}):
    out = Doc()
    doc = out.doc
    for alpha in [1,.093]:
        mat = dict(extensions={"KHR_materials_unlit":{}},doubleSided=True,
                   pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,alpha],metallicFactor=0,roughnessFactor=1))
        if alpha<1:
            mat['alphaMode']='BLEND'
        doc['materials'].append(mat)
    for name,(verts,ids) in parts.items():
        points,colors = zip(*verts)
        pos = out.points(points)
        col = out.vec([painted(c) for c in colors])
        ind = out.ids(ids)
        prim = dict(attributes=dict(POSITION=pos,COLOR_0=col),indices=ind,material=int(name=='Glass'))
        if name in uvs:
            prim['attributes']['TEXCOORD_0'] = out.vec(uvs[name],2)
        doc['scenes'][0]['nodes'].append(len(doc['nodes']))
        doc['nodes'].append(dict(name=name,mesh=len(doc['meshes'])))
        doc['meshes'].append(dict(name=name,primitives=[prim]))
    out.write(path)


# --------------------------------------------------------------------------- 부품으로 나눈 모델
def _back(turn, v):
    """turn으로 돌려 놓은 것을 되돌린다 (돌린 행렬의 전치)"""
    return tuple(sum(turn[k][i]*v[k] for k in range(3)) for i in range(3))


def _spin(m):
    """회전 행렬 → 쿼터니언 (x, y, z, w)"""
    w = sqrt(max(0.,1+m[0][0]+m[1][1]+m[2][2]))/2
    x = sqrt(max(0.,1+m[0][0]-m[1][1]-m[2][2]))/2
    y = sqrt(max(0.,1-m[0][0]+m[1][1]-m[2][2]))/2
    z = sqrt(max(0.,1-m[0][0]-m[1][1]+m[2][2]))/2
    if w>1e-6:
        x,y,z = (abs(v) if s>=0 else -abs(v) for v,s in ((x,m[2][1]-m[1][2]),(y,m[0][2]-m[2][0]),(z,m[1][0]-m[0][1])))
    elif x>1e-6:                                                      # 반 바퀴
        y,z = (abs(v) if s>=0 else -abs(v) for v,s in ((y,m[0][1]),(z,m[0][2])))
    elif y>1e-6:
        z = abs(z) if m[1][2]>=0 else -abs(z)
    return x,y,z,w


def _cut(points, slope):
    """면을 삼각형으로 나눈다. 안으로 꺾인 윤곽(식빵 허리)을 첫 점에서 부채꼴로 자르면 뒤집힌 조각이 생기므로 튀어나온 귀부터 잘라 낸다."""
    def area(i, j, k):
        a,b = ([points[q][n]-points[i][n] for n in range(3)] for q in (j,k))
        return (a[1]*b[2]-a[2]*b[1])*slope[0]+(a[2]*b[0]-a[0]*b[2])*slope[1]+(a[0]*b[1]-a[1]*b[0])*slope[2]
    fan = [(0,k,k+1) for k in range(1,len(points)-1)]
    if all(area(*three)>-1e-9 for three in fan):
        return fan
    left,out = list(range(len(points))),[]
    while len(left)>3:
        for m,j in enumerate(left):
            i,k = left[m-1],left[(m+1)%len(left)]
            if area(i,j,k)>1e-9 and not any(min(area(i,j,q),area(j,k,q),area(k,i,q))>-1e-9 for q in left if q not in (i,j,k)):
                out.append((i,j,k))
                left.pop(m)
                break
        else:
            raise ValueError(f'나눌 수 없는 면 {points}')
    return out+[tuple(left)]


def _outward(faces, heart):
    """면이 모두 바깥을 보게 한다. 그늘까지 칠해 둔 부품은 뒤집힌 면도 게임에서 똑같이 보이지만, 모델링 도구에서 새 색을 주면 그늘이 거꾸로 든다.
    모서리를 맞댄 면끼리 방향을 맞춘 다음, 한 덩어리의 가운데에서 먼 쪽이 겉이 되게 한다. 납작한 조각(창문, 앞등)은 물건의 한가운데(heart)에서 먼 쪽이다."""
    spots = [[tuple(round(v,4) for v in p) for p in points] for points,*_ in faces]
    edges,home = {},{}
    def root(a):                                                      # 점이 닿은 면은 한 덩어리
        while home.setdefault(a,a)!=a:
            a = home[a]
        return a
    for i,ring in enumerate(spots):
        for k,a in enumerate(ring):
            if ring[k-1]!=a:
                edges.setdefault(frozenset((ring[k-1],a)),[]).append((i,ring[k-1]))
            home[root(a)] = root(ring[0])
    solids = {}
    for ring in spots:
        solids.setdefault(root(ring[0]),[]).extend(ring)
    middle = {key:[sum(v)/len(ring) for v in zip(*ring)] for key,ring in solids.items()}
    turned = {}
    for first in range(len(faces)):
        if first in turned:
            continue
        turned[first] = False
        patch,out,far,area = [first],0.,0.,0.
        for i in patch:
            points,slope = faces[i][:2]
            ring,mid = spots[i],middle[root(spots[i][0])]
            size = sum(((points[k-1][1]*q[2]-points[k-1][2]*q[1])*slope[0]+(points[k-1][2]*q[0]-points[k-1][0]*q[2])*slope[1]+
                        (points[k-1][0]*q[1]-points[k-1][1]*q[0])*slope[2]) for k,q in enumerate(points))
            away = sum((sum(p[n] for p in points)/len(points)-mid[n])*slope[n] for n in range(3))
            sign = -1 if turned[i] else 1
            out += sign*size*away
            area += size
            far += sign*size*sum((sum(p[n] for p in points)/len(points)-heart[n])*slope[n] for n in range(3))
            for k,a in enumerate(ring):
                pair = edges.get(frozenset((ring[k-1],a)),())
                if len(pair)==2:
                    (j,start) = pair[0] if pair[0][0]!=i else pair[1]
                    if j not in turned:
                        turned[j] = turned[i]!=(start==ring[k-1])
                        patch.append(j)
        if (out if abs(out)>.001*area**1.5 else far)<0:
            for i in patch:
                turned[i] = not turned[i]
    return [(points[:1]+points[:0:-1],tuple(-v for v in slope),*more) if turned[i] else (points,slope,*more) for i,(points,slope,*more) in enumerate(faces)]


def _material(color, kind):
    """색 하나가 재질 하나. 이름은 색 번호다. 빛을 안 받는 스티커는 unlit으로 표시한다"""
    if kind=='baked':
        return dict(name='paint',doubleSided=True,extensions={"KHR_materials_unlit":{}},pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=1))
    alpha = {'glass':.25,'water':.8}.get(kind,1)
    if kind=='water':
        color = (125,205,225)
    linear = [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in (c/255 for c in color)]
    mat = dict(name=kind if alpha<1 else '%02x%02x%02x'%tuple(round(c) for c in color)+('_sticker' if kind=='sticker' else ''),doubleSided=True,
               pbrMetallicRoughness=dict(baseColorFactor=[round(v,8) for v in linear]+[alpha],metallicFactor=0,roughnessFactor=1))
    if kind=='sticker':
        mat['extensions'] = {"KHR_materials_unlit":{}}
    if alpha<1:
        mat['alphaMode'] = 'BLEND'
    return mat


def export_parts(path, title, ko, pieces):
    """facet.pieces를 쓴다. 부품마다 축이 제자리에 있는 마디가 되고, 모양과 색이 똑같은 부품은 메쉬 하나를 함께 쓴다."""
    out = Doc()
    doc = out.doc
    doc['nodes'].append(dict(name=title,extras=dict(ko=ko),children=[]))
    doc['scenes'][0]['nodes'] = [0]
    spots,slots,made = {},{},[]                                       # 부품의 자리, 재질의 번호, 만들어 둔 메쉬
    every = [p for piece in pieces.values() for points,*_ in piece['faces'] for p in points]
    heart = [(min(v)+max(v))/2 for v in zip(*every)]
    for name,piece in pieces.items():
        size = sqrt(sum(piece['turn'][k][0]**2 for k in range(3)))
        turn = tuple(tuple(v/size for v in row) for row in piece['turn'])
        axis = piece['axis']
        if axis is None:
            own = [_back(turn,p) for points,*_ in piece['faces'] for p in points]
            if own:
                mid = [(min(v)+max(v))/2 for v in zip(*own)]
                axis = tuple(sum(turn[i][k]*mid[k] for k in range(3)) for i in range(3))
            else:
                axis = (0.,0.,0.)
        up,(base,origin) = 0,(((1,0,0),(0,1,0),(0,0,1)),(0.,0.,0.))
        if piece['up']:
            up,base,origin = spots[piece['up']]
        node = dict(name=name,extras=dict(ko=piece['ko']))
        spots[name] = (len(doc['nodes']),turn,axis)
        doc['nodes'][up].setdefault('children',[]).append(len(doc['nodes']))
        doc['nodes'].append(node)
        move = _back(base,[a-o for a,o in zip(axis,origin)])
        if any(abs(v)>1e-9 for v in move):
            node['translation'] = [round(v,7) for v in move]
        spin = _spin([[sum(base[k][i]*turn[k][j] for k in range(3)) for j in range(3)] for i in range(3)])
        if abs(spin[3])<1-1e-9:
            node['rotation'] = [round(v,8) for v in spin]
        # 색별로 면을 모은다
        prims = {}
        faces = piece['faces']
        for points,slope,color,kind,uv in _outward(faces,heart) if any(f[3]=='baked' for f in faces) else faces:
            key = (kind,) if kind in ('baked','glass','water') else (kind,)+tuple(round(v,2) for v in color)
            if key not in slots:
                slots[key] = len(doc['materials'])
                doc['materials'].append(_material(color,kind))
            at,up_,tint,uvs,ids = prims.setdefault(slots[key],([],[],[],[],[]))
            i = len(at)
            at += [_back(turn,[a-o for a,o in zip(p,axis)]) for p in points]
            up_ += [_back(turn,slope)]*len(points)
            if kind=='baked':
                tint += [painted(color)]*len(points)
            uvs += uv or []
            ids += [i+k for three in _cut(points,slope) for k in three]
        if not prims:
            continue
        flat = [v for at,*_ in prims.values() for p in at for v in p]
        sign = [(slot,ids,tint,uvs) for slot,(_,_,tint,uvs,ids) in prims.items()]
        for number,(old_sign,old_flat) in enumerate(made):
            if old_sign==sign and max(abs(a-b) for a,b in zip(old_flat,flat))<2e-6:
                node['mesh'] = number
                break
        else:
            node['mesh'] = len(made)
            made.append((sign,flat))
            rows = []
            for slot,(at,up_,tint,uvs,ids) in prims.items():
                attributes = dict(POSITION=out.points(at),NORMAL=out.vec(up_))
                if tint:
                    attributes['COLOR_0'] = out.vec(tint)
                if uvs:
                    attributes['TEXCOORD_0'] = out.vec(uvs,2)
                rows.append(dict(attributes=attributes,indices=out.ids(ids),material=slot))
            doc['meshes'].append(dict(name=re.sub(r'(\d+|Left|Right)$','',name) or name,primitives=rows))
    out.write(path)
    low,high = (tuple(round(f(v),3) for v in zip(*every)) for f in (min,max))
    count = sum(len(points)-2 for piece in pieces.values() for points,*_ in piece['faces'])
    print(f"{path.name}: 부품 {sum(bool(v['faces']) for v in pieces.values())} (모양 {len(made)}), 재질 {len(slots)}, 면 {count}, {path.stat().st_size//1024}KB, 상자 {low} ~ {high}")
