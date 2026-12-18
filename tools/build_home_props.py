"""Prepare the supplied single-mesh GLBs for the unlit interior palette.
Run with Python + NumPy + Pillow, passing the directory with the original models.
"""
import json
from pathlib import Path
import struct
import sys
import numpy as np

NAMES = dict(zip("휴지통 짐들 침대 택배 빨래 먹이가방 슬리퍼 노트북 스탠드 행거 복도_가방 의자 컵라면".split(),
                 "trash_bin water_ramen_pack bed parcel_box laundry_basket food_bag slippers_mat laptop desk_lamp hanger hallway_cart chair_jacket ramen_cup".split()))
OUT = Path(__file__).resolve().parents[1] / "assets/models/props"


def repair_cart(doc, data, positions):
    # The source collapses the wheels, handles and shopping bag into spikes.
    # Sample the supplied cloth palette at its UVs, then rebuild a stable cage.
    import io
    from PIL import Image
    import build_room_302 as mesh
    from build_hall_302 import disc
    views = doc['bufferViews']
    uv = np.frombuffer(data, '<f', len(positions)*2, views[2]['byteOffset']).reshape(-1,2)
    tex = Image.open(io.BytesIO(data[views[5]['byteOffset']:])).convert('RGB')
    samples = np.array([tex.getpixel(tuple((xy*(np.array(tex.size)-1)).astype(int))) for xy in uv.clip(0,1)])
    fabric = samples[(samples[:,0]>samples[:,2]+35) & (samples[:,0]>140)]
    palette = np.percentile(fabric,[10,40,65,90],axis=0)
    mesh.parts.clear()
    mesh.light = lambda point, color: color
    def bar(x,y,z,w,h,d,color='353739'):
        mesh.box('Frame',(x,y,z),(w,h,d),color)
    for side in (-1,1):
        x = side*.168
        bar(x,.566,-.129,.023,.979,.024)
        disc('Wheel',side*.207,.091,-.113,.091,.052,'2e3033',0,False)
        disc('Hub',side*.236,.091,-.113,.046,.01,'928d7e',0,False)
        bar(x,.072,.111,.019,.144,.023)
        bar(x,.134,0,.026,.025,.29)
    bar(0,1.047,-.129,.354,.039,.037)
    bar(0,.13,.113,.34,.025,.025)
    bar(0,.09,-.113,.433,.022,.025)
    for cx,cz,w,d,base,height in [(0,.015,.35,.235,.148,.64),(.32,.19,.254,.19,.003,.39)]:
        def ring(t):
            a = w*(.46+.05*np.sin(t*3))
            b = d*(.46+.05*np.sin(t*3))
            return [(cx+u*a,base+t*height,cz+v*b) for u,v in
                    [(-1,-.7),(-.77,-1),(.77,-1),(1,-.7),(1,.7),(.77,1),(-.77,1),(-1,.7)]]
        for j,k in enumerate([0,1,2,3,1,2,3,0]):
            lo,hi = ring(j/8),ring((j+1)/8)
            for i in range(8):
                a,b = i,(i+1)%8
                c = mesh.scale(palette[k],(.63,.76,.92,.81,.63,.78,.96,.72)[i])
                mesh.face('Fabric',[lo[a],lo[b],hi[b],hi[a]],c)
        for t in [0,1]:
            r = ring(t)
            for i in range(8):
                mesh.face('Fabric',[(cx,base+t*height,cz),r[i-1],r[i]],mesh.scale(palette[1],.6))
        if cx:
            for side in [-1,1]:
                bar(cx+side*.063,height+.068,cz,.015,.14,.018)
            bar(cx,height+.137,cz,.14,.016,.018)
        else:
            bar(cx,.783,cz,.35,.035,.235,'856140')
            bar(cx,.73,cz+.118,.31,.1,.022,'b38a5b')
    mesh.export(OUT/'prop_hallway_cart.glb')





def build(source, name):
    raw = source.read_bytes()
    end = 20 + struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:end])
    views = doc['bufferViews']
    assert len(views) == 8 and doc['images'][0]['bufferView'] == 5
    data = bytearray(raw[end+8:end+8+views[5]['byteOffset']+views[5]['byteLength']])
    data.extend(bytes(-len(data)%4))
    doc['bufferViews'] = views[:6]
    doc['buffers'][0]['byteLength'] = len(data)
    doc['images'] = doc['images'][:1]
    doc['textures'] = doc['textures'][:1]
    mat = doc['materials'][0]
    mat.pop('normalTexture')
    mat['pbrMetallicRoughness'].pop('metallicRoughnessTexture')
    mat['pbrMetallicRoughness']['metallicFactor'] = 0
    def array(i):
        a = doc['accessors'][i]
        return np.frombuffer(data,'<f',a['count']*3,views[a['bufferView']]['byteOffset']).reshape(-1,3)
    p = array(0)
    tilt, yaw = {
        'ramen_cup': (42,0), 'bed': (21,-48), 'chair_jacket': (14,31), 'desk_lamp': (1,0),
        'food_bag': (18,-33), 'hallway_cart': (15,0), 'hanger': (17,-45),
        'laptop': (18,29), 'laundry_basket': (19,-34), 'parcel_box': (25,-45),
        'slippers_mat': (33,29), 'trash_bin': (25,0), 'water_ramen_pack': (22,0),
    }[name]
    t,y = np.radians([-tilt,yaw])
    c,s = np.cos(t),np.sin(t)
    u,v = np.cos(y),np.sin(y)
    rot = np.array([[u,0,v],[0,1,0],[-v,0,u]]) @ np.array([[1,0,0],[0,c,-s],[0,s,c]])
    p[:] = p @ rot.T
    array(3)[:] = array(3) @ rot.T
    tangents = np.frombuffer(data,'<f',len(p)*4,views[4]['byteOffset']).reshape(-1,4)
    tangents[:,:3] = tangents[:,:3] @ rot.T

    if name == 'hallway_cart':
        repair_cart(doc,data,p)
        return
    if name == 'hanger':
        p[p[:,0]<-.32] = [-.25,.16,-.067]
        p[:,0] += (p[:,1]-.4)*.05
        p[:,1] += .047*p[:,0]
    if name == 'parcel_box':
        # Square the corners without stretching the printed label.
        p -= (p.min(0)+p.max(0))/2
        for axis, half in enumerate((.32,.259,.302)):
            v = p[:,axis]
            edge = abs(v)>half*.86
            v[edge] = np.sign(v[edge])*half
    p -= (p.min(0)+p.max(0))/2
    p[:,1] -= p[:,1].min()
    cutoff = {'bed':.032,'chair_jacket':.033,'hanger':.04,'laptop':.016,
              'laundry_basket':.025,'water_ramen_pack':.027,'slippers_mat':.022}.get(name,.014)
    p[:,1] = np.maximum(0,p[:,1]-cutoff)
    doc['accessors'][0].update(min=p.min(0).tolist(),max=p.max(0).tolist())
    header = json.dumps(doc,separators=(',',':')).encode()
    header += b' '*(-len(header)%4)
    (OUT/('prop_'+name+'.glb')).write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(data),
        len(header),b'JSON') + header + struct.pack('<I4s',len(data),b'BIN\0') + data)


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True)
    for original, key in NAMES.items():
        build(Path(sys.argv[1])/(original+'.glb'),key)
