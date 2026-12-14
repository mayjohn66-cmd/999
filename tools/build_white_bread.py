"""Pack 식빵1..3.glb from the supplied directory. Requires NumPy and Pillow."""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image
import build_room_302 as glb


def read_mesh(path, bite=False):
    raw = path.read_bytes()
    end = 20 + struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:end])
    data = raw[end+8:]

    def view(i):
        v = doc['bufferViews'][i]
        start = v.get('byteOffset', 0)
        return data[start:start+v['byteLength']]

    def array(index, width):
        a = doc['accessors'][index]
        dtype = {5126:'<f', 5123:'<H', 5125:'<I'}[a['componentType']]
        return np.frombuffer(view(a['bufferView']), dtype, count=a['count']*width,
                             offset=a.get('byteOffset', 0)).reshape(-1, width)

    prim = doc['meshes'][0]['primitives'][0]
    p = array(prim['attributes']['POSITION'], 3).astype(float)
    uv = array(prim['attributes']['TEXCOORD_0'], 2)
    indices = array(prim['indices'], 1).reshape(-1,3)
    image = Image.open(io.BytesIO(view(doc['images'][0]['bufferView']))).convert('RGB')
    # Register both scanned slices to the same width, height and crust thickness.
    if not bite:
        a,b = np.radians([27,-16])
        c,s = np.cos(a),np.sin(a)
        p = p @ np.array([[c,0,-s],[0,1,0],[s,0,c]])
        c,s = np.cos(b),np.sin(b)
        p = p @ np.array([[1,0,0],[0,c,s],[0,-s,c]])
    p -= (p.min(0)+p.max(0))/2
    p *= ([.086,.078,.074] if bite else [.337,.347,.061])/np.ptp(p,axis=0)
    # Sample inside each UV island to retain the baked colours at seams.
    coords = uv[indices]
    samples = (.7*coords+.3*coords.mean(axis=1,keepdims=True)).clip(0,.99999)
    x,y = (samples * image.size).astype(int).transpose(2,0,1)
    return p[indices], np.asarray(image)[y,x].astype(float)


# (height, right edge) in mm. Follow the missing corner of the second
# reference, but keep the first scan's colour and silhouette everywhere else.
def corner(reference):
    points = reference[0].reshape(-1, 3)*1000
    profile = [(58,180),(64,146),(69,130),(73,137),(78,114),(84,116),
               (86,99),(92,89),(96,95)]
    for y, offset in [(101,8),(107,14),(111,4),(117,9),(122,0),(127,7),
                      (132,0),(136,5),(141,-3),(147,2),(152,-6),(159,-3)]:
        row = points[np.abs(points[:,1]-y)<4]
        edge = np.clip(row[:,0].max(initial=65),70,88)
        profile.append((y,edge+offset-15))
    return profile + [(180,43)]


SHOULDER = [(2,180),(9,146),(16,149),(19,126),(27,113),(31,121),
            (36,91),(44,86),(49,68),(53,77),(60,56),(71,60),(76,49),
            (84,64),(88,59),(92,75),(98,82),(105,110)]
LOWER = [(-99,180),(-89,147),(-81,151),(-75,122),(-67,118),(-64,103),
         (-56,107),(-48,101),(-46,83),(-38,89),(-31,67),(-22,69),
         (-17,53),(-7,57),(0,48),(6,65),(12,58),(19,83),(23,78),
         (28,95),(32,90),(37,103)]


def clip(poly, distance):
    result, edge = [], []
    for k, b in enumerate(poly):
        a = poly[k-1]
        da,db = distance(a),distance(b)
        if (da>0) != (db>0):
            q = a+(b-a)*(da/(da-db))
            result.append(q)
            edge.append(q[:3])
        if db<=0:
            result.append(b)
    return result,edge


def emit(name, mesh):
    for tri,rgb in zip(*mesh):
        glb.face(name,tri,rgb.tolist(),False)


def split(source, name, piece, profile):
    # Split the previous result, including its cut surface. Both halves
    # retain the original local coordinates until the fingers separate.
    vertices, indices = glb.parts[source]
    triangles = np.array([[*p,*c] for p,c in vertices])[indices].reshape(-1,3,6)
    rows = np.array(profile)/1000
    # Preserve untouched triangles without repeatedly subdividing the crust.
    outside = (triangles[:,:,0].max(axis=1) < rows[:,1].min())
    outside |= (triangles[:,:,1].max(axis=1) < rows[0,0])
    outside |= (triangles[:,:,1].min(axis=1) > rows[-1,0])
    emit(name,(triangles[outside,:,:3],triangles[outside,:,3:]))
    triangles = triangles[~outside]
    rows = np.vstack(([-.2,.18],rows,[.2,.18]))
    low = triangles[:,:,1].min(axis=1)
    high = triangles[:,:,1].max(axis=1)
    for (y0,x0),(y1,x1) in zip(rows,rows[1:]):
        edges = []
        for tri in triangles[(low<y1)&(high>y0)]:
            poly,_ = clip(tri,lambda p:y0-p[1])
            poly,_ = clip(poly,lambda p:p[1]-y1)
            def distance(p):
                return p[0]-x0-(x1-x0)*(p[1]-y0)/(y1-y0)
            kept,edge = clip(poly,distance)
            removed,_ = clip(poly,lambda p:-distance(p))
            for obj,polygon in ((name,kept),(piece,removed)):
                if len(polygon)>=3:
                    glb.face(obj,[q[:3] for q in polygon],[q[3:].tolist() for q in polygon],False)
            if len(edge)==2 and np.linalg.norm(edge[0]-edge[1])>1e-9:
                edges.append(edge)
        if not edges:
            continue
        verts = np.concatenate(edges)
        for y in (y0,y1):
            ends = sorted(verts[abs(verts[:,1]-y)<1e-8],key=lambda v:v[2])
            edges.extend(zip(ends[::2],ends[1::2]))
        center = verts.mean(axis=0)
        center[0] += .003*np.sin(y0*533)
        for i,(a,b) in enumerate(edges):
            tone = glb.rgb(('ffe8c0','ffefcf','ebcfab','fff1d1')[i%4])
            glb.face(name,[a,b,center],tone,False)
            glb.face(piece,[b,a,center],tone,False)


if __name__=='__main__':
    folder = Path(sys.argv[1])
    emit('Held',read_mesh(folder/'식빵1.glb'))
    split('Held','Torn','Pinch1',corner(read_mesh(folder/'식빵2.glb')))
    split('Torn','TornTwice','Pinch2',SHOULDER)
    split('TornTwice','Remainder','Pinch3',LOWER)
    emit('Bite',read_mesh(folder/'식빵3.glb',True))
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/baits/bread_white.glb')
