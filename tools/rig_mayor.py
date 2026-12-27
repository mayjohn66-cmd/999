"""대머리 구청장(docs/models/characters/mayor_bald.glb)에 관절과 표정 자리를 넣는다.

    python3 tools/rig_mayor.py        (numpy, scipy, Pillow)

원래 파일은 관절이 없는 한 덩어리다. 점과 삼각형은 그대로 두고
  - 몸을 관절로 나눠 점마다 얼마나 따라 움직일지 정한다 (두 손은 손가락을 오므릴 수 있다)
  - 그림에서 눈동자와 다문 입을 지운다. 그 자리에는 scripts/mayor.gdshader가 움직이는 눈동자와 입을 그린다
    (넥타이 오른쪽에 두 번 찍힌 얼룩은 깨끗한 왼쪽을 뒤집어 덮는다)
  - 얼굴의 자리(UV2)와 눈·입의 구역(COLOR), 외곽선이 부풀 방향(TANGENT)을 적는다
만드는 것: assets/models/npcs/mayor_bald.glb, mayor_bald.png. 앞은 -Z, 오른손은 +X, 단위는 m."""
import hashlib
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

ROOT = Path(__file__).parent.parent
SOURCE = ROOT/'docs/models/characters/mayor_bald.glb'
OUT = ROOT/'assets/models/npcs/mayor_bald.glb'
CREASE = np.cos(np.radians(38))

# 관절: 이름 → (부모, 자리). 오른쪽만 적고 왼쪽은 뒤집는다
S, E, W = np.array([.205,1.105,.070]), np.array([.335,.922,.078]), np.array([.462,.770,.030])
KNUCKLE, TIP, THUMB = np.array([.540,.712,.002]), np.array([.570,.662,-.004]), np.array([.462,.716,-.022])
JOINTS = {'Body':(None,(0,.640,.050)),'Chest':('Body',(0,.900,.050)),'Head':('Chest',(0,1.235,.020)),'Jaw':('Head',(0,1.340,-.010))}
for side,m in (('R',1),('L',-1)):
    def at(p): return (p[0]*m,p[1],p[2])
    JOINTS.update({'Brow'+side:('Head',at((.080,1.464,-.205))),'Clav'+side:('Chest',at((.060,1.120,.060))),'Arm'+side:('Clav'+side,at(S)),
        'Fore'+side:('Arm'+side,at(E)),'Hand'+side:('Fore'+side,at(W)),'Grip'+side:('Hand'+side,at(KNUCKLE)),'Tip'+side:('Grip'+side,at(TIP)),
        'Thumb'+side:('Hand'+side,at(THUMB)),'Leg'+side:('Body',at((.105,.620,.055))),'Shin'+side:('Leg'+side,at((.124,.345,.072))),
        'Foot'+side:('Shin'+side,at((.135,.105,.125)))})
NAMES = list(JOINTS)
BLANK = (1985,1321,63,214)                             # 그림에서 아무 면도 안 쓰는 자리 (왼쪽, 위, 너비, 높이)
EYE = {'R':(.0761,1.4098),'L':(-.0779,1.4098)}       # 그려진 눈동자의 가운데


def smooth(x, a, b):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def read(path):
    b = path.read_bytes()
    n = struct.unpack_from('<I',b,12)[0]
    doc,data = json.loads(b[20:20+n]),b[28+n:]
    def view(k):
        v = doc['bufferViews'][k]
        return data[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
    def array(k):
        a = doc['accessors'][k]
        return np.frombuffer(view(a['bufferView']),{5125:'<u4',5126:'<f4',5123:'<u2'}[a['componentType']]).reshape(a['count'],-1)
    prim = doc['meshes'][0]['primitives'][0]
    base = doc['materials'][prim['material']]['pbrMetallicRoughness']['baseColorTexture']['index']
    art = Image.open(io.BytesIO(view(doc['images'][doc['textures'][base]['source']]['bufferView']))).convert('RGB')
    return (array(prim['attributes']['POSITION']).astype(float),array(prim['attributes']['TEXCOORD_0']).astype(float),
            array(prim['indices']).reshape(-1,3).astype(int),np.asarray(art).astype(float))


def sample(art, uv):
    h,w,_ = art.shape
    return art[np.clip((uv[...,1]*h).astype(int),0,h-1),np.clip((uv[...,0]*w).astype(int),0,w-1)]


def texels(p, uv, faces, size):
    """면마다 그림에서 덮는 칸과 그 칸의 몸 위 자리: (행, 열, 자리)"""
    for f in faces:
        t = uv[f]*size-.5
        lo,hi = np.floor(t.min(0)).astype(int)-1,np.ceil(t.max(0)).astype(int)+1
        gx,gy = np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1))
        q = np.stack([gx.ravel(),gy.ravel()],1)
        a,b = t[1]-t[0],t[2]-t[0]
        d = a[0]*b[1]-a[1]*b[0]
        if abs(d)<1e-9:
            continue
        r = q-t[0]
        u,v = (r[:,0]*b[1]-r[:,1]*b[0])/d,(a[0]*r[:,1]-a[1]*r[:,0])/d
        pad = 1.2/np.sqrt(abs(d))
        inside = (u>-pad)&(v>-pad)&(u+v<1+pad)&(q>=0).all(1)&(q<size).all(1)
        if inside.any():
            u,v = u[inside,None],v[inside,None]
            yield q[inside,1],q[inside,0],p[f[0]]*(1-u-v)+p[f[1]]*u+p[f[2]]*v


def mend(p, uv, faces, art):
    """넥타이의 -x쪽에 두 번 찍힌 얼룩을 고친다. 그 면들은 그림에서 자리가 겹쳐 있어서, 빈 자리로 옮긴 뒤 +x쪽을 뒤집어 칠한다.
    돌려주는 것: 면의 모서리마다의 그림 자리, 고친 그림"""
    q = p[faces]
    n = np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
    front = (n[:,2]<0)&(abs(q[...,0]).max(1)<.12)&(q[...,1].min(1)>.90)&(q[...,1].max(1)<1.25)&(q[...,2].max(1)<0)
    # 앞에서 본 그림 (한 칸이 0.5mm)
    size,step = 700,.0005
    screen = np.stack([(p[:,0]+.175)/step/size,(p[:,1]-.90)/step/size],1)
    seen,depth = np.zeros((size,size,3)),np.full((size,size),9.)
    for y,x,at in texels(np.column_stack([uv,p[:,2]]),screen,faces[front],size):
        near = at[:,2]<depth[y,x]
        depth[y[near],x[near]] = at[near,2]
        seen[y[near],x[near]] = sample(art,at[near,:2])
    move = front&(q[...,0].min(1)>-.0625)&(q[...,0].max(1)<.0025)&(q[...,1].min(1)>.980)&(q[...,1].max(1)<1.183)
    left,top,wide,high = BLANK
    scale = np.array([(wide-5)/.065,(high-5)/.203])
    corner = uv[faces].copy()
    corner[move] = (np.array([left+2.5,top+2.5])+(q[move][...,:2]-[-.0625,.980])*scale)/art.shape[0]
    gx,gy = np.meshgrid(np.arange(wide),np.arange(high))
    x = -((gx+.5-2.5)/scale[0]-.0625)
    y = (gy+.5-2.5)/scale[1]+.980
    out = art.copy()
    out[top:top+high,left:left+wide] = seen[np.clip(((y-.90)/step).astype(int),0,size-1),np.clip(((x+.175)/step).astype(int),0,size-1)]
    return corner,out


def wipe(p, uv, faces, art):
    """그려진 눈동자와 다문 입을 지운다."""
    size = art.shape[0]
    out = art.copy()
    mid = p[faces].mean(1)
    near = faces[(mid[:,2]<-.11)&(abs(mid[:,0])<.16)&(mid[:,1]>1.24)&(mid[:,1]<1.48)]
    spots = [np.concatenate(x) for x in zip(*texels(p,uv,near,size))]
    y,x,at = spots
    tone = art[y,x]
    white = (tone.min(1)>175)&(np.ptp(tone,axis=1)<22)
    for cx,cy in EYE.values():
        far = np.hypot(at[:,0]-cx,at[:,1]-cy)
        way = np.arctan2(at[:,1]-cy,at[:,0]-cx)
        ring = (far>.0180)&(far<.0235)&white&(at[:,2]<-.15)
        turn = np.linspace(-np.pi,np.pi,25)
        rim = np.stack([np.average(tone[ring],0,np.exp(-(((way[ring]-t+np.pi)%(2*np.pi)-np.pi)/.35)**2)) for t in turn])
        spot = (far<.0190)&(at[:,2]<-.15)
        edge = np.stack([np.interp(way[spot],turn,rim[:,c]) for c in range(3)],1)
        mix = np.clip(far[spot]/.0190,0,1)[:,None]
        clean = rim[:-1].mean(0)*(1-mix)+edge*mix
        k = (1-smooth(far[spot],.0160,.0190))[:,None]
        out[y[spot],x[spot]] = tone[spot]*(1-k)+clean*k
    # 입: 줄의 위아래에 있는 살색을 이어 붙인다
    line = (abs(at[:,0])<.071)&(at[:,1]>1.264)&(at[:,1]<1.2975)&(at[:,2]<-.12)
    grid = np.linspace(-.075,.075,16)
    def row(low, high):
        band = (at[:,1]>low)&(at[:,1]<high)&(at[:,2]<-.12)
        return np.array([np.median(tone[band&(abs(at[:,0]-g)<.012)],0) for g in grid])
    above,below = row(1.2975,1.3035),row(1.2560,1.2640)
    u = np.clip((at[line,1]-1.264)/(1.2975-1.264),0,1)[:,None]
    def across(table): return np.stack([np.interp(at[line,0],grid,table[:,c]) for c in range(3)],1)
    k = (1-smooth(abs(at[line,0]),.064,.071))[:,None]
    out[y[line],x[line]] = tone[line]*(1-k)+(below_mix(across(below),across(above),u))*k
    return out


def below_mix(a, b, u):
    return a*(1-u)+b*u


def weights(p):
    """점마다 관절을 따르는 정도 (점, 관절)"""
    w = np.zeros((len(p),len(NAMES)))
    col = {n:i for i,n in enumerate(NAMES)}
    x,y,z = p.T
    ax = abs(x)
    q = np.stack([ax,y,z],1)
    side = np.where(x>=0,0,1)
    def put(name, amount):
        for k,s in enumerate('RL'):
            w[side==k,col[name+s]] = amount[side==k]
    # 팔: 겨드랑이에서 어깨 위로 비스듬히 갈라진다
    edge = np.where(y<.965,.205+(.965-y)*.5,.205-(y-.965)*.75)
    axis = (E-S)/np.linalg.norm(E-S)
    along = (q-S)@axis
    arm = smooth(ax-edge,-.022,.030)*smooth(along,-.085,.060)*(y>.55)*(ax>.10)
    low = y<.955
    arm[low] = (ax-edge>0)[low]*1.
    fore_axis,hand_axis = (W-E)/np.linalg.norm(W-E),(KNUCKLE-W)/np.linalg.norm(KNUCKLE-W)
    bend = (axis+fore_axis)/np.linalg.norm(axis+fore_axis)
    fore = smooth((q-E)@bend,-.050,.050)*arm
    hand = smooth((q-W)@hand_axis,-.012,.014)*arm
    thumb = smooth(THUMB[1]+.004-y,0,.020)*(q[:,0]<.490)*hand
    grip = smooth(KNUCKLE[1]+.008-y,0,.022)*(q[:,0]>=.490)*hand
    tip = smooth(TIP[1]+.010-y,0,.018)*grip
    put('Tip',tip); put('Grip',grip-tip); put('Thumb',thumb); put('Hand',hand-grip-thumb); put('Fore',fore-hand); put('Arm',arm-fore)
    rest = 1-arm
    # 머리: 목깃 위쪽
    neck = y-(1.228+.50*np.clip(z,-.09,.11))
    head = smooth(neck,-.004,.012)*(ax<.215)*rest
    # 턱: 다문 입 아래. 뒤로 갈수록 덜 움직인다
    lip = 1.283-.10*np.clip(ax-.05,0,1)
    jaw = smooth(lip-y,-.006,.010)*smooth(-z,-.02,.12)*head
    w[:,col['Jaw']] = jaw
    w[:,col['Head']] = head-jaw
    rest = rest-head
    # 다리: 웃옷 자락 아래. 가랑이는 두 다리가 나눠 갖는다
    leg = smooth(.625-y,0,.075)*rest*((ax<np.where(y>.40,.215,.32))&(y<.64))
    shin = smooth(.345-y,-.055,.055)*leg
    foot = smooth(.108-y,-.008,.010)*shin
    share = smooth(x,-.018,.018)
    for name,amount in (('Leg',leg-shin),('Shin',shin-foot),('Foot',foot)):
        w[:,col[name+'R']] = amount*share
        w[:,col[name+'L']] = amount*(1-share)
    rest = rest-leg
    chest = smooth(y,.78,1.02)*rest
    clav = smooth(ax,.050,.190)*smooth(y,.96,1.09)*chest
    put('Clav',clav)
    w[:,col['Chest']] = chest-clav
    w[:,col['Body']] = rest-chest
    return w,col


def brows(p, w, col, grey, white):
    """눈썹은 통째로, 둘레의 이마 살은 조금 따라 움직인다."""
    for s,m in (('R',1),('L',-1)):
        own = grey&(p[:,0]*m>0)
        far,_ = cKDTree(p[own]).query(p)
        pull = np.where(own,1.,.55*(1-smooth(far,.004,.050)))
        pull = pull*(p[:,2]<-.12)*(p[:,1]>1.40)*(p[:,0]*m>.004)*np.where(white&~own,.0,1.)
        head = w[:,col['Head']]
        w[:,col['Brow'+s]] = head*pull
        w[:,col['Head']] = head*(1-pull)


def normals(p, faces):
    """꺾인 곳은 각지게, 완만한 곳은 매끈하게. 외곽선은 늘 매끈한 방향으로 부푼다."""
    flat = np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
    ways = flat/np.maximum(np.linalg.norm(flat,axis=1),1e-12)[:,None]
    face = np.repeat(np.arange(len(faces)),3)
    corner = faces.ravel()
    order = np.argsort(corner,kind='stable')
    hard,soft = np.empty((len(corner),3)),np.empty((len(corner),3))
    for group in np.split(order,np.flatnonzero(np.diff(corner[order]))+1):
        near = ways[face[group]]@ways[face[group]].T>CREASE
        hard[group] = near@flat[face[group]]
        soft[group] = flat[face[group]].sum(0)
    unit = lambda n: n/np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
    return unit(hard),unit(soft)


def write(path, arrays, faces):
    chunks,views,accessors = [],[],[]
    def put(a, kind, shape, target=None, limits=False):
        a = np.ascontiguousarray(a,kind)
        data = a.tobytes()
        views.append({'buffer':0,'byteOffset':sum(map(len,chunks)),'byteLength':len(data),**({'target':target} if target else {})})
        chunks.append(data+b'\0'*(-len(data)%4))
        row = {'bufferView':len(views)-1,'componentType':{'<f4':5126,'<u2':5123,'u1':5121}[kind],'count':len(a),'type':shape}
        if limits:
            row.update(min=a.reshape(len(a),-1).min(0).tolist(),max=a.reshape(len(a),-1).max(0).tolist())
        accessors.append(row)
        return len(accessors)-1
    shapes = {'POSITION':('<f4','VEC3'),'NORMAL':('<f4','VEC3'),'TANGENT':('<f4','VEC4'),'TEXCOORD_0':('<f4','VEC2'),'TEXCOORD_1':('<f4','VEC2'),
        'COLOR_0':('<f4','VEC4'),'JOINTS_0':('u1','VEC4'),'WEIGHTS_0':('<f4','VEC4')}
    prim = {'attributes':{k:put(arrays[k],*shapes[k],34962,k=='POSITION') for k in shapes},'indices':put(faces.ravel(),'<u2','SCALAR',34963),'material':0}
    nodes = [{'name':'Mayor','mesh':0,'skin':0}]
    for name in NAMES:
        parent,at = JOINTS[name]
        base = np.array(JOINTS[parent][1]) if parent else np.zeros(3)
        nodes.append({'name':name,'translation':[float(v) for v in np.array(at)-base]})
        if parent:
            nodes[1+NAMES.index(parent)].setdefault('children',[]).append(len(nodes)-1)
    bind = np.tile(np.eye(4),(len(NAMES),1,1))
    bind[:,3,:3] = [-np.array(JOINTS[n][1]) for n in NAMES]          # 열 우선이라 옮긴 만큼이 마지막 줄에 온다
    doc = {'asset':{'version':'2.0','generator':'tools/rig_mayor.py','extras':{'source':hashlib.md5(SOURCE.read_bytes()).hexdigest()}},'scene':0,'scenes':[{'nodes':[0,1]}],'nodes':nodes,
        'meshes':[{'name':'Mayor','primitives':[prim]}],'materials':[{'name':'Mayor','pbrMetallicRoughness':{'metallicFactor':0.,'roughnessFactor':1.}}],
        'skins':[{'joints':list(range(1,1+len(NAMES))),'skeleton':1,'inverseBindMatrices':put(bind,'<f4','MAT4')}],
        'accessors':accessors,'bufferViews':views,'buffers':[{'byteLength':sum(map(len,chunks))}]}
    head = json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode()
    head += b' '*(-len(head)%4)
    body = b''.join(chunks)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(head)+len(body))+struct.pack('<I4s',len(head),b'JSON')+head+struct.pack('<I4s',len(body),b'BIN\0')+body)


def main():
    raw,uv,faces,art = read(SOURCE)
    p,spot = np.unique(np.round(raw,5),axis=0,return_inverse=True)
    weld = spot.ravel()[faces]
    solid = (weld[:,0]!=weld[:,1])&(weld[:,1]!=weld[:,2])&(weld[:,2]!=weld[:,0])
    faces,weld = faces[solid],weld[solid]
    # 점의 색: 둘레 면 안쪽의 색을 평균 낸다
    tone,count = np.zeros((len(p),3)),np.zeros(len(p))
    for k in range(3):
        mix = np.full(3,.15); mix[k] = .70
        c = sample(art,(uv[faces]*mix[None,:,None]).sum(1))
        np.add.at(tone,weld[:,k],c); np.add.at(count,weld[:,k],1)
    tone /= np.maximum(count,1)[:,None]
    dull = np.ptp(tone,axis=1)
    face = (p[:,2]<-.12)&(p[:,1]>1.36)&(p[:,1]<1.50)&(abs(p[:,0])<.15)
    white = face&(tone.min(1)>172)&(dull<32)&(p[:,1]<1.456)
    for at in EYE.values():                                 # 눈동자가 그려진 자리는 어두워서 색으로는 안 잡힌다
        white |= face&(np.hypot(p[:,0]-at[0],p[:,1]-at[1])<.024)&(p[:,2]<-.19)
    # 눈썹: 회색 면에 닿은 점 전부
    mid = p[weld].mean(1)
    shade = np.mean([sample(art,(uv[faces]*np.array(m)[None,:,None]).sum(1)) for m in ((.5,.25,.25),(.25,.5,.25),(.25,.25,.5),(.34,.33,.33),(.7,.15,.15),(.15,.7,.15),(.15,.15,.7))],0)
    ash = (np.ptp(shade,axis=1)<58)&(shade.mean(1)<176)&(mid[:,2]<-.14)&(mid[:,1]>1.428)&(mid[:,1]<1.50)&(abs(mid[:,0])>.012)&(abs(mid[:,0])<.145)
    ash &= mid[:,1]>1.430+.18*np.clip(abs(mid[:,0])-.05,0,.05)
    grey = np.zeros(len(p),bool)
    grey[weld[ash]] = True
    white &= ~grey
    w,col = weights(p)
    brows(p,w,col,grey,white)
    assert abs(w.sum(1)-1).max()<1e-6 and w.min()>-1e-9,(w.sum(1).min(),w.sum(1).max(),w.min())
    order = np.argsort(-w,axis=1)[:,:4]
    four = np.take_along_axis(w,order,1)
    lost = 1-four.sum(1)
    four /= four.sum(1,keepdims=True)
    hard,soft = normals(p,weld)
    # 같은 점이라도 그림 자리나 면의 방향이 다르면 나눈다
    # 눈썹과 눈알을 잇는 면: 눈썹이 들리면 늘어나서 따로 표시한다
    under = grey[weld].any(1)&white[weld].any(1)
    corner,art = mend(raw,uv,faces,art)
    key = np.concatenate([weld.reshape(-1,1),np.round(corner.reshape(-1,2)*16384).astype(int),np.repeat(under,3)[:,None],np.round(hard*200).astype(int)],1)
    _,first,index = np.unique(key,axis=0,return_index=True,return_inverse=True)
    v = weld.ravel()[first]
    front = p[v,2]<-.09
    skin = front&(abs(p[v,0])<.12)&(p[v,1]>1.19)&(p[v,1]<1.312)&(w[v,col['Head']]+w[v,col['Jaw']]>.9)&(p[v,2]>-.215)
    paint = np.stack([white[v]*1.,skin*1.,grey[v]*1.,np.repeat(under,3)[first]*1.],1)
    inside = np.where((w[v][:,[col['Head'],col['Jaw'],col['BrowR'],col['BrowL']]].sum(1)>.5)[:,None],p[v,:2],9.)
    write(OUT,{'POSITION':p[v],'NORMAL':hard[first],'TANGENT':np.concatenate([soft[first],np.ones((len(v),1))],1),
        'TEXCOORD_0':corner.reshape(-1,2)[first],'TEXCOORD_1':inside,'COLOR_0':paint,'JOINTS_0':order[v],'WEIGHTS_0':four[v]},index.reshape(-1,3))
    Image.fromarray(np.clip(np.round(wipe(raw,uv,faces,art)),0,255).astype(np.uint8)).save(OUT.with_suffix('.png'),optimize=True)
    print(f'구청장: 점 {len(v)}, 삼각형 {len(faces)}, 관절 {len(NAMES)}, 눈 {white.sum()}점, 눈썹 {grey.sum()}점(면 {ash.sum()}), 눈꺼풀 면 {under.sum()}, 버린 무게 {lost.max():.3f}, {OUT.stat().st_size//1024} KB')


if __name__=='__main__':
    main()
