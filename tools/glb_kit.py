"""정점 색만 쓰는 저폴리 모델을 GLB로 굽는 도구. 광장 도구들이 함께 쓴다.
parts에 이름별로 면을 모으고 export()로 쓴다. 단위는 m, +Y가 위.
export에 더 줄 수 있는 것: uvs {부품: [점마다 (u, v)]}, normals(면마다 각진 법선을 함께 쓸지),
origins {부품: 회전축이 될 자리}, morphs {부품: {모프: [점마다 움직일 만큼]}}."""
import json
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


def box(name, center, dims, code, baked=False):
    x,y,z = center
    a,b,d = (v/2 for v in dims)
    corners = [(x+i*a,y+j*b,z+k*d) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    for seq,tone in [((4,5,7,6),1),((1,0,2,3),.94),((0,4,6,2),.86),
                     ((5,1,3,7),.91),((6,7,3,2),1.14),((0,1,5,4),.72)]:
        face(name,[corners[n] for n in seq],scale(rgb(code),tone),baked)


def slopes(verts, ids):
    """점마다 그 점이 속한 면이 보는 쪽 (면끼리 점을 나누어 쓰지 않는다)"""
    out = [(0., 1., 0.)]*len(verts)
    big = [0.]*len(verts)
    for k in range(0,len(ids),3):
        a,b,c = (verts[i][0] for i in ids[k:k+3])
        u,v = [q-p for p,q in zip(a,b)],[q-p for p,q in zip(a,c)]
        n = (u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
        long = sum(x*x for x in n)**.5
        for i in ids[k:k+3]:
            if long>big[i]:
                big[i],out[i] = long,tuple(x/long for x in n)
    return out


def export(path, uvs={}, normals=False, origins={}, morphs={}):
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
        if name in origins:
            points = [tuple(v-o for v,o in zip(p,origins[name])) for p in points]
        pos = accessor(vec(points),len(points),'VEC3', min=list(map(min,zip(*points))),max=list(map(max,zip(*points))))
        linear = [[(v/255)**2.2 for v in c] for c in colors]
        col = accessor(vec(linear),len(colors),'VEC3')
        ind = accessor(struct.pack('<%dH'%len(ids),*ids),len(ids),'SCALAR',5123)
        prim = dict(attributes=dict(POSITION=pos,COLOR_0=col),indices=ind,material=int(name=='Glass'))
        mesh = dict(name=name,primitives=[prim])
        node = dict(name=name,mesh=len(doc['meshes']))
        if normals:
            prim['attributes']['NORMAL'] = accessor(vec(slopes(verts,ids)),len(verts),'VEC3')
        if name in uvs:
            prim['attributes']['TEXCOORD_0'] = accessor(b''.join(struct.pack('<2f',*uv) for uv in uvs[name]),len(verts),'VEC2')
        if name in origins:
            node['translation'] = list(origins[name])
        if name in morphs:
            prim['targets'] = [dict(POSITION=accessor(vec(move),len(move),'VEC3',min=list(map(min,zip(*move))),max=list(map(max,zip(*move)))))
                               for move in morphs[name].values()]
            mesh.update(weights=[0]*len(morphs[name]),extras=dict(targetNames=list(morphs[name])))
        doc['scenes'][0]['nodes'].append(len(doc['nodes']))
        doc['nodes'].append(node)
        doc['meshes'].append(mesh)
    doc['buffers'].append(dict(byteLength=len(blob)))
    raw = json.dumps(doc,separators=(',',':')).encode()
    raw += b' '*(-len(raw)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(raw)+len(blob),len(raw),b'JSON')+
                     raw+struct.pack('<I4s',len(blob),b'BIN\0')+blob)
