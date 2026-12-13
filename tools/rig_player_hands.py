"""Run with Blender 5.2 in background mode from the project root.
Authoring coordinates below use millimetres, glTF Y up, X mirrored per side.
Rebuild from the untouched player models, keeping the original embedded maps.
"""
import json
import struct
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector, Quaternion
from math import radians

ROOT = Path(__file__).resolve().parents[1] / "assets/models/first_person"
DIGITS = ["Thumb", "Index", "Middle", "Ring", "Little"]
# Each row defines three rotation centres and a non-deforming tip.
POSES = {
    "right": [
        [(143,15,64),(165,8,139),(196,-9,187),(202,-25,244)],
        [(303,65,9),(340,50,85),(354,20,143),(349,-10,199)],
        [(329,9,7),(365,-16,76),(368,-45,129),(352,-72,182)],
        [(323,-48,4),(360,-70,63),(361,-94,110),(354,-119,146)],
        [(312,-92,0),(345,-110,42),(350,-130,72),(349,-148,111)],
    ],
    "left": [
        [(121,18,92),(154,16,171),(184,1,219),(195,-24,273)],
        [(272,64,93),(305,45,169),(323,15,226),(326,-13,281)],
        [(281,11,86),(324,-9,166),(326,-36,226),(319,-62,281)],
        [(275,-36,74),(319,-57,153),(320,-79,209),(310,-103,258)],
        [(261,-73,66),(299,-95,121),(300,-116,165),(296,-138,210)],
    ],
}
# A thin tapered separation follows each interdigital crease: start Z, intercept, slope.
CUTS = {"right": [(46,56,.535),(40,-16,.545),(30,-72,.60)],
        "left": [(130,68,.423),(118,0,.36),(105,-70,.256)]}


def read_source(side):
    raw = (ROOT / (side+".glb")).read_bytes()
    end = 20 + struct.unpack_from("<I",raw,12)[0]
    g = json.loads(raw[20:end])
    buf = raw[end+8:]
    def data(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        return np.frombuffer(buf, "<f" if a["componentType"]==5126 else "<I",
                             count=a["count"]*{"VEC3":3,"VEC2":2,"SCALAR":1}[a["type"]],
                             offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(a["count"],-1)
    p = g["meshes"][0]["primitives"][0]
    coords, remap = np.unique(data(p["attributes"]["POSITION"]),axis=0,return_inverse=True)
    faces = data(p["indices"]).reshape(-1,3)
    mesh = bpy.data.meshes.new("arm")
    mesh.from_pydata((coords*1000).tolist(),[],remap[faces].tolist())
    layer = mesh.uv_layers.new()
    uv = data(p["attributes"]["TEXCOORD_0"])
    for loop, idx in zip(layer.data,faces.flat):
        loop.uv = uv[idx]
    arm = bpy.data.objects.new("arm",mesh)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    return arm,g,buf


def separate(arm,side,sign):
    # Cut only the joined membrane, leave the palm, thumb and cuff intact.
    for z0,intercept,slope in CUTS[side]:
        bpy.ops.mesh.primitive_cube_add()
        blade = bpy.context.object
        for v in blade.data.vertices:
            x,y,z = v.co
            z = z0 if z<0 else 330
            v.co = (sign*(247 if x<0 else 470),
                    intercept-slope*z+y*(1.6+.016*(z-z0)),z)
        if sign<0:
            blade.data.flip_normals()
        # New cut faces sample the corresponding palm texture, not the cube atlas.
        for corner in blade.data.uv_layers.active.data:
            corner.uv = (.33947,.05068) if side=="right" else (.09840,.81982)
        blade.data.update()
        bpy.context.view_layer.objects.active = arm
        mod = arm.modifiers.new("web","BOOLEAN")
        mod.object,mod.operation,mod.solver = blade,"DIFFERENCE","EXACT"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(blade,do_unlink=True)
    bm = bmesh.new()
    bm.from_mesh(arm.data)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    print(side, len(bm.verts), "open edges",sum(not e.is_manifold for e in bm.edges))
    assert all(e.is_manifold for e in bm.edges)
    bm.to_mesh(arm.data)
    bm.free()
    arm.data.update()


def smooth(t):
    u = min(1,max(0,t))
    return u*u*(3-2*u)


def build(side):
    sign = -1 if side=="right" else 1
    arm,g,buf = read_source(side)
    separate(arm,side,sign)
    mesh = arm.data
    blob = bytearray()
    views = []
    def store(raw):
        blob.extend(bytes(-len(blob)%4))
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=len(raw)))
        blob.extend(raw)
        return len(views)-1
    for img in g["images"]:
        v = g["bufferViews"][img["bufferView"]]
        k = v["byteOffset"]
        img["bufferView"] = store(buf[k:k+v["byteLength"]])
    g.update(bufferViews=views,accessors=[],nodes=[],animations=[])
    def add(values,kind,dtype="<f4",bounds=False):
        a = np.asarray(values,dtype=dtype)
        info = dict(bufferView=store(a.tobytes()),componentType=5126 if dtype=="<f4" else 5123,
                    count=len(a),type=kind)
        if bounds:
            info.update(min=np.atleast_1d(a.min(0)).tolist(),max=np.atleast_1d(a.max(0)).tolist())
        g["accessors"].append(info)
        return len(g["accessors"])-1
    nodes,world = g["nodes"],[]
    def bone(name,parent,point,frame=None):
        transform = frame.to_4x4() if frame else Matrix.Identity(4)
        transform.translation = Vector((point[0]*sign,point[1],point[2]))*.001
        local = world[parent].inverted() @ transform if parent is not None else transform
        if parent is not None:
            nodes[parent].setdefault("children",[]).append(len(nodes))
        q = local.to_quaternion()
        nodes.append(dict(name=name,translation=list(local.translation),rotation=[q.x,q.y,q.z,q.w]))
        world.append(transform)
    bone("Forearm",None,(-300,0,-80))
    bone("Wrist",0,(98,0,43))
    for digit,points in enumerate(POSES[side]):
        for j,(a,b) in enumerate(zip(points,points[1:])):
            direction = Vector(b)-Vector(a)
            direction.x *= sign
            y = direction.normalized()
            x = y.cross(Vector((sign if digit==0 else -sign,0,0))).normalized()
            frame = Matrix([x,y,x.cross(y)]).transposed()
            bone(DIGITS[digit]+"_"+str(j+1),1 if j==0 else len(nodes)-1,a,frame)
        bone(DIGITS[digit]+"_Tip",len(nodes)-1,points[-1],frame)
    def weights(v):
        x,y,z = v
        x *= sign
        wrist = smooth((x-86)/56)
        d = 0 if x < 247 else 1+sum(y < h-m*z for _,h,m in CUTS[side])
        chain = POSES[side][d]
        if d==0:
            start = 98 if side=="right" else 131
            strength = smooth((z-start+36)/63)*smooth((x-97)/44)
        else:
            start = (16 if side=="right" else 87) - (d-1)*6
            strength = smooth((z-start+25)/58)*smooth((x-244)/33)
        # Below the web, suppress differential motion at the common knuckle.
        if d:
            for cut,h,m in CUTS[side]:
                if z < cut+2 and abs(y-h+m*z)<16:
                    strength *= smooth(abs(y-h+m*z)/16)
        w = {0:1-wrist, 1:wrist*(1-strength)}
        flex = wrist*strength
        idx = 2+4*d
        for j in (1,2):
            lo,mid,hi = [p[2] for p in chain[j-1:j+2]]
            t = smooth((z-mid)/(min(mid-lo,hi-mid)*.88)+.5)
            w[idx+j-1] = flex*(1-t)
            flex *= t
        w[idx+2] = flex
        pairs = sorted(w.items(),key=lambda pair:-pair[1])[:4]
        return [k for k,_ in pairs],[val for _,val in pairs]
    positions,normals,uvs,joints,values,indices = [],[],[],[],[],[]
    seen = {}
    layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            uv = tuple(layer[li].uv)
            key = (vi,uv)
            if key not in seen:
                seen[key] = len(positions)
                v = mesh.vertices[vi]
                positions.append(tuple(v.co*.001))
                normals.append(tuple(v.normal))
                uvs.append(uv)
                ids,ws = weights(v.co)
                joints.append(ids)
                values.append(ws)
            indices.append(seen[key])
    assert np.allclose(np.sum(values,axis=1),1)
    attrs = dict(POSITION=add(positions,"VEC3",bounds=True), NORMAL=add(normals,"VEC3"),
                 TEXCOORD_0=add(uvs,"VEC2"),JOINTS_0=add(joints,"VEC4","<u2"),WEIGHTS_0=add(values,"VEC4"))
    g["meshes"][0]["primitives"][0].update(attributes=attrs,indices=add(indices,"SCALAR","<u2"))
    ibm = add([list(map(list,m.inverted().transposed())) for m in world],"MAT4")
    g["skins"] = [dict(name="Hand",joints=list(range(len(world))),skeleton=0,inverseBindMatrices=ibm)]
    g["scenes"] = [dict(nodes=[0,len(nodes)])]
    nodes.append(dict(name="SleeveHand",mesh=0,skin=0))
    for clip in ("FingerCheck","Grip","Release","Tap"):
        frames = 21 if clip=="FingerCheck" else 5
        times = add(np.linspace(0,3 if frames>5 else .48,frames),"SCALAR",bounds=True)
        anim = dict(name=clip,samplers=[],channels=[])
        for d in range(5):
            if clip=="Tap" and d!=0:
                continue
            for j in range(3):
                idx = 2+4*d+j
                q = nodes[idx]["rotation"]
                rest = Quaternion((q[3],*q[:3]))
                keys = []
                for f in range(frames):
                    pulse = max(0,1-abs(f-(4*d+2))/2) if frames>5 else (0,.45,1,.45,0)[f]
                    amount = {"FingerCheck":-1,"Release":-.8,"Grip":.48,"Tap":.48}[clip]
                    angle = (14,23,16)[j]*pulse*amount
                    rot = rest @ Quaternion((1,0,0),radians(angle))
                    keys.append([rot.x,rot.y,rot.z,rot.w])
                anim["channels"].append(dict(sampler=len(anim["samplers"]),target=dict(node=idx,path="rotation")))
                anim["samplers"].append(dict(input=times,output=add(keys,"VEC4")))
        g["animations"].append(anim)
    blob.extend(bytes(-len(blob)%4))
    g["buffers"] = [dict(byteLength=len(blob))]
    desc = json.dumps(g,separators=(",",":")).encode()
    desc += b" "*(-len(desc)%4)
    out = struct.pack("<4s4I",b"glTF",2,28+len(desc)+len(blob),len(desc),0x4e4f534a)+desc
    (ROOT/(side+"_rig.glb")).write_bytes(out+struct.pack("<II",len(blob),0x004e4942)+blob)
    print(side,len(nodes)-1,"bones", len(positions),"vertices",np.bincount(np.array(joints)[:,0]))
    bpy.data.objects.remove(arm,do_unlink=True)


for name in POSES:
    build(name)
