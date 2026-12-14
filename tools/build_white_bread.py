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


def emit(name, mesh, limit=None):
    edges = []
    for tri, rgb in zip(*mesh):
        if limit is None:
            glb.face(name,tri,rgb.tolist(),False)
            continue
        # Cut successively deeper across the existing torn corner.
        dist = tri[:,0]+.65*tri[:,1]-limit
        points,colors,seam = [],[],[]
        for k in range(3):
            a,b = dist[k-1],dist[k]
            if (a>0)!=(b>0):
                u = a/(a-b)
                q = tri[k-1]*(1-u)+tri[k]*u
                q[0] += .004*np.sin(169*q[1]+83*q[2])
                seam.append(q)
                points.append(q)
                colors.append(rgb[k-1]*(1-u)+rgb[k]*u)
            if b<=0:
                points.append(tri[k])
                colors.append(rgb[k])
        if len(points)>=3:
            glb.face(name,points,colors,False)
        if len(seam)==2:
            edges.append(seam)
    if edges:
        center = np.mean(edges,axis=(0,1))
        for i,edge in enumerate(edges):
            glb.face(name,[center,*edge],glb.rgb('ffedc5' if i%3 else 'ffe3ac'),False)


if __name__=='__main__':
    folder = Path(sys.argv[1])
    emit('Held',read_mesh(folder/'식빵1.glb'))
    torn = read_mesh(folder/'식빵2.glb')
    emit('Torn',torn)
    emit('TornTwice',torn,.144)
    emit('Remainder',torn,.076)
    emit('Bite',read_mesh(folder/'식빵3.glb',True))
    glb.export(Path(__file__).resolve().parents[1]/'assets/models/baits/bread_white.glb')
