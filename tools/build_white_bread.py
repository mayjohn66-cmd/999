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


# (height, right edge) in mm. The second pinch hollows out the shoulder,
# the third removes a lower scallop while leaving a tuft between the two.
SHOULDER = [(2,180),(9,146),(16,149),(19,126),(27,113),(31,121),
            (36,91),(44,86),(49,68),(53,77),(60,56),(71,60),(76,49),
            (84,69),(88,63),(92,82),(98,76),(105,97),(111,91),(119,132)]
LOWER = [(-110,180),(-99,147),(-91,151),(-85,122),(-77,118),(-74,103),
         (-66,107),(-58,101),(-56,83),(-48,89),(-41,67),(-32,69),
         (-27,53),(-17,57),(-10,48),(-4,65),(2,58),(9,83),(13,78),
         (18,95),(22,90),(27,103)]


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


def emit(name, mesh, profile=None):
    if profile is None:
        for tri,rgb in zip(*mesh):
            glb.face(name,tri,rgb.tolist(),False)
        return
    # Intersect the original coloured triangles with narrow horizontal bands.
    # Close each band locally so no triangle bridges a concave bite.
    rows = np.array([(-200,180),*profile,(200,180)])/1000
    triangles = np.concatenate(mesh,axis=2)
    low = triangles[:,:,1].min(axis=1)
    high = triangles[:,:,1].max(axis=1)
    for (y0,x0),(y1,x1) in zip(rows,rows[1:]):
        edges = []
        for tri in triangles[(low<y1)&(high>y0)]:
            poly,_ = clip(tri,lambda p:y0-p[1])
            poly,_ = clip(poly,lambda p:p[1]-y1)
            poly,edge = clip(poly,lambda p:p[0]-x0-(x1-x0)*(p[1]-y0)/(y1-y0))
            if len(poly)>=3:
                glb.face(name,[q[:3] for q in poly],[q[3:].tolist() for q in poly],False)
            if len(edge)==2:
                edges.append(edge)
        if not edges:
            continue
        verts = np.concatenate(edges)
        for y in (y0,y1):
            ends = sorted(verts[abs(verts[:,1]-y)<1e-8],key=lambda v:v[2])
            edges.extend(zip(ends[::2],ends[1::2]))
        center = verts.mean(axis=0)
        center[0] += .005*np.sin(y0*533)
        for i,(a,b) in enumerate(edges):
            tone = ('ffe8bb','ffefcf','f1ce92','fff1d1')[i%4]
            glb.face(name,[a,b,center],glb.rgb(tone),False)


if __name__=='__main__':
    folder = Path(sys.argv[1])
    emit('Held',read_mesh(folder/'식빵1.glb'))
    torn = read_mesh(folder/'식빵2.glb')
    emit('Torn',torn)
    emit('TornTwice',torn,SHOULDER)
    emit('Remainder',torn,LOWER+SHOULDER[5:])
    emit('Bite',read_mesh(folder/'식빵3.glb',True))
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/baits/bread_white.glb')
