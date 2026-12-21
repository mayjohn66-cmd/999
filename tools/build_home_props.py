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


def build(source, name):
    if name == 'hallway_cart':
        import build_hall_cart
        build_hall_cart.bake(OUT)
        return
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
        'food_bag': (18,-33), 'hanger': (17,-45),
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


