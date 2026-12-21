"""Prepare the eight stylized plaza models. Usage: python tools/prepare_park.py <source-dir>."""
from pathlib import Path
import json
import struct
import sys
import numpy as np
import build_plaza as plaza
import park_detail

NAMES = {"공원의자":"bench","가로등":"lamppost","나무":"tree_round","덤불":"bush_cluster","공원쓰레기통":"trash_bin","심볼":"emblem_crest","동상":"statue_pigeon","차량":"car_compact"}
DEST = Path(__file__).resolve().parents[1] / "assets/models/park"
# The source models were exported in presentation poses.
POSE = {
    "tree_round": ((.012,1,-.013),0),
    "bush_cluster": ((.016,.974,.225),0),
    "statue_pigeon": ((-.017,.991,.135),34),
}

def bake(path, key):
    if key in park_detail.BUILDERS:
        park_detail.bake(key,DEST)
        return
    if key == "lamppost":
        plaza.glb.parts.clear()
        plaza.group = key
        plaza.lamppost()
        plaza.glb.export(DEST/"park_lamppost.glb")
        return
    data = path.read_bytes()
    size, = struct.unpack_from("<I", data, 12)
    doc = json.loads(data[20:20+size])
    raw = data[28+size:]
    mesh = doc["meshes"][0]["primitives"][0]
    assert len(doc["meshes"]) == len(doc["nodes"]) == len(doc["meshes"][0]["primitives"]) == 1
    assert doc["nodes"][0] == {"mesh": 0}
    def unpack(slot, dtype="<f4", n=3):
        idx = mesh["indices"] if slot=="indices" else mesh["attributes"][slot]
        accessor = doc["accessors"][idx]
        view = doc["bufferViews"][accessor["bufferView"]]
        offset = view.get("byteOffset",0) + accessor.get("byteOffset",0)
        return np.frombuffer(raw, dtype, count=accessor["count"]*n, offset=offset).reshape(-1,n).copy()
    p = unpack("POSITION")
    normals = unpack("NORMAL")
    uv = unpack("TEXCOORD_0",n=2)
    index_type = doc["accessors"][mesh["indices"]]["componentType"]
    faces = unpack("indices",{5123:"<u2",5125:"<u4"}[index_type],1).reshape(-1,3)
    assert faces.max() < len(p) and np.isfinite(p).all()
    p, normals, faces = orient(key, p, normals, faces)
    # Discard unreferenced vertices left behind by the lantern repair.
    keep, remap = np.unique(faces.reshape(-1),return_inverse=True)
    p,normals,uv = p[keep],normals[keep],uv[keep]
    faces = remap.reshape(-1,3)
    # These meshes are instanced with baked flat colours. Keep their original
    # albedo PNG byte-for-byte, omit unused metallic and normal textures.
    src = doc["bufferViews"][doc["images"][0]["bufferView"]]
    off = src.get("byteOffset",0)
    image = raw[off:off+src["byteLength"]]
    assert image.startswith(b"\x89PNG")
    views, accessors, buf = [], [], bytearray()
    def append(chunk):
        views.append({"buffer":0,"byteOffset":len(buf),"byteLength":len(chunk)})
        buf.extend(chunk)
        buf.extend(bytes(-len(buf)%4))
        return len(views)-1
    for values, kind in [(p,"VEC3"),(normals,"VEC3"),(uv,"VEC2"),(faces,"SCALAR")]:
        indices = kind=="SCALAR"
        view = append(values.astype("<u4" if indices else "<f4").tobytes())
        acc = dict(bufferView=view, componentType=5125 if indices else 5126,
                   type=kind, count=int(values.size if indices else len(values)))
        if values is p:
            acc.update(min=values.min(axis=0).tolist(),max=values.max(axis=0).tolist())
        accessors.append(acc)
    png = append(image)
    obj = dict(asset={"version":"2.0"},scene=0,scenes=[{"nodes":[0]}],
               nodes=[dict(name=key,mesh=0)],meshes=[dict(primitives=[dict(
                   attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2),indices=3,material=0)])],
               materials=[dict(name="GupoPaint",doubleSided=True,extensions={"KHR_materials_unlit":{}},
                   pbrMetallicRoughness=dict(baseColorTexture={"index":0},metallicFactor=0))],
               extensionsUsed=["KHR_materials_unlit"],textures=[{"source":0}],
               images=[dict(bufferView=png,mimeType="image/png")],accessors=accessors,
               bufferViews=views,buffers=[dict(byteLength=len(buf))])
    desc = json.dumps(obj,separators=(",",":")).encode()
    desc += b" "*(-len(desc)%4)
    header = struct.pack("<4sIII4s",b"glTF",2,28+len(desc)+len(buf),len(desc),b"JSON")
    (DEST/("park_"+key+".glb")).write_bytes(header+desc+struct.pack("<I4s",len(buf),b"BIN\0")+buf)

def orient(key,p,normals,faces):
    # Y axis measured from the supporting feet. Turn the front toward +Z.
    up, yaw = POSE[key]
    up = np.asarray(up)/np.linalg.norm(up)
    side = np.cross(up, (0,0,1))
    side /= np.linalg.norm(side)
    a = np.deg2rad(yaw)
    rot = np.array([[np.cos(a),0,-np.sin(a)],[0,1,0],[np.sin(a),0,np.cos(a)]])
    matrix = np.stack([side,up,np.cross(side,up)],axis=1) @ rot
    p = p @ matrix
    normals = normals @ matrix
    p -= (p.min(axis=0)+p.max(axis=0))*.5
    p[:,1] -= p[:,1].min()
    p /= np.ptp(p[:,1])
    return p,normals,faces

if __name__ == "__main__":
    for name,key in NAMES.items():
        bake(Path(sys.argv[1])/(name+".glb"), key)
