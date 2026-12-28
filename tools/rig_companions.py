"""Skin the 25 packed companion meshes in their forward-facing metre space.

Run from the project root after pack_companions.py. Joint coordinates and gates are specific to the
delivered silhouettes. Preserve the source mesh, UVs and texture bytes.
"""
import hashlib
from pathlib import Path
import csv, json, math, struct

import numpy as np

folder=Path("assets/models/companions")
turns={r['id']:float(r['turn_deg']) for r in csv.DictReader(open("assets/data/companion_models.csv",encoding="utf-8-sig"))}

def unpack(file,b):
    n=struct.unpack_from('<I',b,12)[0]
    j=json.loads(b[20:20+n])
    buf=bytearray(b[28+n:])
    prim=j['meshes'][0]['primitives'][0]
    def read(k):
        a=j['accessors'][k];v=j['bufferViews'][a['bufferView']]
        return np.frombuffer(buf,{5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],a['count']*dict(VEC3=3,SCALAR=1,VEC2=2)[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1).copy()
    p=read(prim['attributes']['POSITION'])
    t=math.radians(turns[file.stem]);c,s=math.cos(t),math.sin(t)
    R=np.array([[c,0,s],[0,1,0],[-s,0,c]])
    q=p@R.T
    return j,buf,q,read(prim['indices']).reshape(-1,3),R

# Body centre x, neck y/z, front/rear contact z (only one pair for birds).
landmarks = {
 'otter':(0,.56,-.07,-.22,-.03), 'raccoon_dog':(.01,.55,-.41,-.31,.33),
 'hedgehog':(0,.40,-.36,-.26,.21), 'parrot':(.055,.56,-.30,-.19),
 'bushtit':(.09,.53,-.22,-.18), 'chick':(.01,.52,-.12,-.07),
 'chicken':(0,.53,-.25,-.13), 'earless_owl':(0,.52,-.20,-.13),
 'horned_owl':(0,.52,-.19,-.12), 'magpie':(.17,.54,-.30,-.13),
 'mallard_duck':(.035,.52,-.27,-.02), 'white_duck':(.055,.54,-.27,-.01),
 'penguin':(-.035,.57,-.13,-.12),
 'capybara':(.03,.55,-.27,-.22,.39),'cat':(.02,.51,-.25,-.20,.40),
 'dog':(.035,.54,-.25,-.22,.43),'fox':(.01,.48,-.24,-.21,.30),
 'raccoon':(.08,.51,-.26,-.21,.28),'red_panda':(.16,.55,-.37,-.35,.32),
 'rat':(.11,.50,-.29,-.30,.19),'rabbit':(.045,.43,-.26,-.28,.17),
 'chipmunk':(.106,.51,-.31,-.40,-.08),'korean_squirrel':(.055,.49,-.34,-.45,-.13),
 'hamster':(.035,.46,-.24,-.32,-.03),'elephant_shrew':(.07,.47,-.29,-.26,.13)
}
# Tail centre lines from sacrum to tip. The second coordinate is height.
tails = {
 'otter':[(.04,.22,.21),(-.14,.17,.31),(-.27,.12,.32),(-.34,.08,.24),(-.36,.06,.12),(-.31,.06,.01)],
 'raccoon_dog':[(.05,.62,.43),(-.06,.54,.57),(-.12,.43,.66),(-.21,.32,.71),(-.29,.23,.77)],
 'rat':[(.09,.22,.43),(-.03,.18,.55),(-.21,.135,.57),(-.36,.09,.48),(-.40,.06,.31),(-.35,.05,.15),(-.27,.045,-.04)],
 'elephant_shrew':[(.02,.19,.41),(-.17,.16,.49),(-.32,.11,.43),(-.42,.08,.27),(-.42,.06,.12),(-.37,.05,-.06)],
 'chipmunk':[(.09,.13,.17),(0,.12,.34),(-.07,.19,.46),(-.10,.34,.47),(-.14,.48,.52),(-.23,.52,.65)],
 'korean_squirrel':[(.06,.15,.08),(.06,.20,.29),(.03,.32,.39),(.01,.50,.32),(-.02,.69,.28),(-.06,.78,.43),(-.06,.71,.57),(-.04,.55,.61)],
 'cat':[(0,.5,.36),(-.08,.58,.42),(-.14,.69,.45),(-.14,.81,.42),(-.15,.93,.49)],
 'dog':[(.03,.51,.4),(0,.58,.53),(-.02,.68,.56),(-.02,.78,.49),(-.04,.79,.38),(-.06,.69,.31),(-.06,.61,.34)],
 'fox':[(0,.43,.31),(-.09,.55,.41),(-.11,.69,.42),(-.10,.81,.45),(-.04,.93,.56)],
 'raccoon':[(.05,.37,.29),(-.09,.42,.47),(-.18,.55,.51),(-.21,.69,.48),(-.23,.86,.5)],
 'red_panda':[(.11,.44,.43),(-.03,.35,.53),(-.14,.29,.57),(-.24,.26,.62),(-.33,.25,.71)],
 'rabbit':[(.04,.16,.29),(.04,.17,.39),(.04,.19,.47)],
 'hamster':[(.03,.12,.30),(.03,.13,.38),(.03,.14,.45)]
}
# Feather root and tip in side elevation.
fans = {'parrot':(.34,.13,.1,.64),'bushtit':(.46,.29,.81,.59),'chick':(.37,.28,.41,.46),
 'chicken':(.40,.19,.70,.48),'magpie':(.37,.24,.76,.66),
 'white_duck':(.39,.32,.60,.61),'mallard_duck':(.38,.34,.61,.61),
 'earless_owl':(.24,.22,.045,.50),'horned_owl':(.26,.18,.06,.43),
 'penguin':(.15,.22,.18,.54)}


def ramp(x,a,b):
    u=np.clip((x-a)/(b-a),0,1)
    return u*u*(3-2*u)


def surface_distance(p, faces, seed):
    # The folded flipper overlaps the belly in side view. Measure along the
    # surface from the tip, welding UV splits, so the belly stays on Spine.
    import heapq
    points, weld = np.unique(p, axis=0, return_inverse=True)
    weld = weld.ravel()
    edges = [set() for _ in points]
    for a, b, c in weld[faces]:
        edges[a].update((b, c))
        edges[b].update((a, c))
        edges[c].update((a, b))
    dist = np.full(len(points), np.inf)
    tip = weld[seed]
    dist[tip] = 0.
    queue = [(0., tip)]
    while queue:
        d, i = heapq.heappop(queue)
        if d > dist[i]:
            continue
        for j in edges[i]:
            cost = d + np.linalg.norm(points[i] - points[j])
            if cost < dist[j]:
                dist[j] = cost
                heapq.heappush(queue, (cost, j))
    return dist[weld]

def build(file,source):
    name=file.stem
    j,buf,p,faces,R=unpack(file,source)
    if 'skins' in j or len(j['nodes'])!=1:
        raise ValueError('Expected original static packed file: '+name)
    x,y,z=p.T
    cx,neck,nz,front,*rear=landmarks[name]
    bird=not rear
    upright=name in ('otter','hamster','chipmunk','korean_squirrel')
    centers={}
    weights={}
    def joint(key,parent,pos):
        point=np.array(pos)@R
        local=point-centers[parent] if parent else point
        centers[key]=point
        if parent:
            j['nodes'][list(centers).index(parent)+1].setdefault('children',[]).append(len(j['nodes']))
        j['nodes'].append(dict(name=key,translation=local.tolist()))
        weights[key]=np.zeros(len(p))
    joint('PlazaRoot',None,(0,0,0))
    joint('Spine','PlazaRoot',(cx,.38,.04))
    joint('Head','Spine',(cx,neck,nz))
    free=np.ones(len(p))
    def assign(key,mask):
        weights[key]=free*mask
        free[:]-=weights[key]
    if name in tails or bird:
        if bird:
            h,d,H,D=fans[name]
            path=np.linspace([cx,h,d],[cx,H,D],3)
            mask=ramp(z,d-.055,d+.105)
            if name=='magpie':mask*=ramp(y,.22,.43)
        else:
            path=np.asarray(tails[name])
            if name in ('rat','elephant_shrew'):
                mask=np.maximum(ramp(-x,.225,.315)*ramp(y,.24,.125),
                                ramp(z,.44,.56)*ramp(y,.29,.17)*ramp(x,.12,-.04))
            elif name=='otter':
                mask=np.maximum(ramp(-x,.17,.29)*ramp(y,.28,.14),ramp(z,.23,.36)*ramp(y,.3,.14))
            elif name=='raccoon_dog':
                mask=ramp(z,.43,.61)*ramp(y,.78,.54)
            elif name=='red_panda':
                mask=ramp(z,.395,.525)*ramp(y,.56,.40)*ramp(x,.18,-.07)
            elif name in ('korean_squirrel','chipmunk'):
                mask=ramp(z,.085,.26)
            elif name in ('rabbit','hamster'):
                mask=ramp(z,.28,.398)*ramp(y,.34,.20)
            else:
                h,d=path[0,1:]
                mask=ramp(z,d-.18,d+.04)*ramp(y,h-.045,h+.13)
                if name=='raccoon':mask=np.maximum(mask,ramp(z,.39,.55)*ramp(x,.08,-.10))
                    # Project onto each segment instead of sorting by height: curled tails double back.
        a,b=path[:-1],np.diff(path,axis=0)
        u=np.clip(((p[:,None]-a)*b).sum(2)/(b*b).sum(1),0,1)
        nearest=np.linalg.norm(p[:,None]-a-u[:,:,None]*b,axis=2).argmin(1)
        t=nearest+u[np.arange(len(p)),nearest]
        for i,pt in enumerate(path):
            key='Tail'+str(i)
            joint(key,'Spine' if i==0 else 'Tail'+str(i-1),pt)
            weights[key]=mask*np.maximum(0,1-abs(t-i))
        free-=mask
    head=ramp(y,neck-.135,neck+.115)*ramp(z,nz+.29,nz-.02)
    head=np.maximum(head,ramp(z,nz-.065,nz-.23)*ramp(y,.21,.39))
    if bird:head=np.maximum(head,ramp(y,neck-.03,neck+.18)*ramp(z,.21,-.10))
    for sign,side in [(-1,'L'),(1,'R')]:
        lateral=(x-cx)*sign
        if bird and name=='penguin':
            joint('Wing'+side,'Spine',(cx+sign*.293,.50,-.10))
            distance = surface_distance(p, faces, lateral.argmax())
            mask = ramp(distance,.365,.22)*ramp(lateral,.242,.345)
            assign('Wing'+side,mask*(1-head))
        elif bird:
            joint('Wing'+side,'Spine',(cx+sign*.16,.51,-.10))
            assign('Wing'+side,ramp(lateral,.14,.30)*ramp(y,.12,.29)*ramp(y,.70,.48)*(1-head))
        elif name not in ['hedgehog','capybara','elephant_shrew']:
            base=.60 if name=='rabbit' else .76 if name!='fox' else .66
            joint('Ear'+side,'Head',(cx+sign*.136,base,nz))
            assign('Ear'+side,ramp(lateral,.02,.12)*ramp(y,base,base+.127)*ramp(z,nz+.21,nz+.02))
        for i,d in enumerate([front]+rear):
            prefix=('Rear' if i else 'Front')+side
            if name=='otter' and not i:
                # The otter curls around its tail. Its chest is not at the
                # bounding-box centre. Trace each paw from its own toes.
                wrist = (.025,.32,-.235) if sign<0 else (.27,.32,-.218)
                joint(prefix,'Spine',(.15+sign*.165,.463,-.14))
                joint(prefix+'Paw',prefix,wrist)
                toe = (.035,.26,-.26) if sign<0 else (.265,.26,-.26)
                dist = surface_distance(p, faces, np.linalg.norm(p-toe,axis=1).argmin())
                mask = ramp(dist,.278,.135)*ramp((x-.15)*sign,.033,.075)
                mask *= ramp(y,.217,.26)*ramp(z,-.115,-.201)
                # Taper the inside edge where the paw joins the chest.
                mask *= ramp((x-.15)*sign-.75*(z+.215),.048,.112)
                w = free*mask
                weights[prefix+'Paw'] = w*ramp(dist,.165,.069)
                weights[prefix] = w-weights[prefix+'Paw']
                free -= w
                continue
            arm=upright and not i
            h=.41 if arm else .24 if bird else .32
            foot=.31 if arm else .074
            axis=cx+sign*(.135 if not bird else .105)
            joint(prefix,'Spine',(axis,h,d))
            joint(prefix+'Paw',prefix,(axis,foot,d))
            section=1
            if not bird:
                mid=(front+rear[0])/2
                section=ramp(z,mid-.055,mid+.055)
                if not i:section=1-section
            influence=ramp(y,h+.058,foot+.018)*ramp(lateral,0,.09)*section
            if arm:influence*=ramp(y,.19,.30)*ramp(z,front+.11,front)
            w=free*influence
            weights[prefix+'Paw']=w*ramp(y,foot+.082,foot-.015)
            weights[prefix]=w-weights[prefix+'Paw']
            free-=w
    assign('Head',head)
    weights['Spine']=free
    def add(data,kind,dt='<f4'):
        data=np.asarray(data,dtype=dt)
        view=len(j['bufferViews'])
        j['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=data.nbytes))
        buf.extend(data.tobytes())
        buf.extend(bytes(-len(buf)%4))
        j['accessors'].append(dict(bufferView=view,componentType=5126 if dt=='<f4' else 5123,count=len(data),type=kind))
        return len(j['accessors'])-1
    w=np.maximum(np.stack(list(weights.values()),axis=1),0.)
    ids=np.argsort(-w,axis=1)[:,:4]
    w=np.take_along_axis(w,ids,axis=1)
    w/=w.sum(axis=1,keepdims=True)
    assert np.isfinite(w).all()
    attrs=j['meshes'][0]['primitives'][0]['attributes']
    attrs['JOINTS_0']=add(ids,'VEC4','<u2')
    attrs['WEIGHTS_0']=add(w,'VEC4')
    inv=np.tile(np.eye(4),(len(centers),1,1))
    inv[:,3,:3]=-np.stack(list(centers.values()))
    j['skins']=[dict(joints=list(range(1,len(centers)+1)),skeleton=1,inverseBindMatrices=add(inv,'MAT4'))]
    j['nodes'][0]['skin']=0
    j['scenes'][0]['nodes'].append(1)
    j['buffers'][0]['byteLength']=len(buf)
    data=json.dumps(j,separators=(',',':')).encode()
    data+=b' '*(-len(data)%4)
    return struct.pack('<4s4I',b'glTF',2,28+len(data)+len(buf),len(data),0x4e4f534a)+data+struct.pack('<II',len(buf),0x004e4942)+buf


def main():
    note=folder/'packed.json'
    records=json.loads(note.read_text())
    for name in landmarks:
        file=folder/(name+'.glb')
        record=records[name]
        source=file.read_bytes()
        if hashlib.md5(source).hexdigest()!=record['packed']:
            raise ValueError(f'{name}: refusing to replace a custom mesh')
        if record.get('rigged'):
            continue
        result=build(file,source)
        file.write_bytes(result)
        record.update(packed=hashlib.md5(result).hexdigest(),rigged=True)
    note.write_text(json.dumps(records,indent=1)+'\n')

if __name__=='__main__':
    main()
