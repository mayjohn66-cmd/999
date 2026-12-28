"""기획 쪽에 온 손 도구와 자동 살포기 모델을 게임에 넣을 꼴로 싼다.  python3 tools/pack_gear.py [이름 …]

docs/models/tools/tool_*.glb, docs/models/props/prop_auto_*.glb  →  assets/models/gear/<이름>.glb
  받은 모델은 비스듬히 서 있고 한 덩어리다. 모양과 그림은 그대로 두고 세 가지만 한다.
  1  바로 세운다. 쏘는 쪽이 -Z, 위가 +Y다. 손 도구는 쥐는 자리가, 살포기는 바닥 한가운데가 원점이다.
  2  움직일 곳을 나눈다. 돌거나 휘둘리는 부분은 따로 떼어 "Move"로 두고(그 원점이 회전축이다),
     새총의 고무줄과 호출기의 단추처럼 늘어나고 눌리는 부분은 모프("Pull", "Press")로 만든다.
     호출기의 덮개("Move")에는 투명한 창("Glass")을 끼운다.
  3  색 그림만 1024px로 줄여 담는다. 게임이 쓰지 않는 요철과 광택 그림은 뺀다.
새 모델이 오면 GEAR의 축을 고치고 다시 돌린다 (몇 초). tests/v5_assets.gd가 낡은 것이 있는지 본다.
NumPy와 Pillow가 필요하다."""
import concurrent.futures, hashlib, io, json, pathlib, struct, sys
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT/'assets/models/gear'
NOTE = OUT/'packed.json'
SIDE = 1024
CREASE = np.cos(np.radians(38))      # 이보다 크게 꺾인 모서리는 각지게 둔다

def unit(v):
    v = np.asarray(v,float)
    return v/np.linalg.norm(v)

def frame(ahead, up):
    """받은 모델의 앞(ahead)과 위(up)를 -Z와 +Y로 돌리는 행렬. 앞은 그대로 지키고 위를 앞에 수직으로 다듬는다."""
    back = -unit(ahead)
    right = unit(np.cross(up,back))
    return np.array([right,np.cross(back,right),back])

# --------------------------------------------------------------------------- 읽고 쓰기
class Model:
    """바로 세운 겉면 하나. p 점, n 법선, uv, f 삼각형, 그리고 삼각형마다 한가운데(c)와 색(색상 hue · 채도 sat · 밝기 val)"""
    def __init__(self, path, turn):
        raw = path.read_bytes()
        size = struct.unpack('<I',raw[12:16])[0]
        doc, blob = json.loads(raw[20:20+size]), raw[28+size:]
        def take(i):
            a = doc['accessors'][i]; v = doc['bufferViews'][a['bufferView']]
            kind = {5126:np.float32,5125:np.uint32,5123:np.uint16}[a['componentType']]
            wide = {'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
            return np.frombuffer(blob,kind,a['count']*wide,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,wide)
        prim = doc['meshes'][0]['primitives'][0]
        self.p = take(prim['attributes']['POSITION']).astype(float)@turn.T
        self.uv = take(prim['attributes']['TEXCOORD_0']).astype(float)
        self.f = take(prim['indices']).astype(int).reshape(-1,3)
        self.round_off()
        look = doc['materials'][prim['material']]['pbrMetallicRoughness']['baseColorTexture']['index']
        view = doc['bufferViews'][doc['images'][doc['textures'][look]['source']]['bufferView']]
        art = Image.open(io.BytesIO(blob[view.get('byteOffset',0):view.get('byteOffset',0)+view['byteLength']])).convert('RGB')
        self.art = art.resize((SIDE,SIDE),Image.BOX)
        self.c = self.p[self.f].mean(1)
        at = np.clip((self.uv[self.f].mean(1)%1*SIDE).astype(int),0,SIDE-1)
        self.hue,self.sat,self.val = np.moveaxis(np.asarray(self.art.convert('HSV'),float)[at[:,1],at[:,0]]/255,-1,0)

    def round_off(self):
        """받은 파일에는 법선이 없다. 완만하게 이어진 면끼리만 고르게 하고, CREASE보다 꺾인 모서리는 각지게 둔다."""
        a,b,c = (self.p[self.f[:,k]] for k in range(3))
        flat = np.cross(b-a,c-a)                       # 길이가 넓이의 두 배라 넓은 면이 더 크게 센다
        ways = flat/np.maximum(np.linalg.norm(flat,axis=1),1e-12)[:,None]
        _,spot = np.unique(np.round(self.p,5),axis=0,return_inverse=True)
        face = np.repeat(np.arange(len(self.f)),3)
        corner = spot.ravel()[self.f.ravel()]
        order = np.argsort(corner,kind='stable')
        n = np.empty((len(corner),3))
        for group in np.split(order,np.flatnonzero(np.diff(corner[order]))+1):
            near = ways[face[group]]@ways[face[group]].T>CREASE
            n[group] = near@flat[face[group]]
        n /= np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
        key = np.concatenate([self.f.reshape(-1,1),np.round(n*200).astype(int)],1)
        _,first,index = np.unique(key,axis=0,return_index=True,return_inverse=True)
        old = self.f.ravel()[first]
        self.p,self.uv,self.n,self.f = self.p[old],self.uv[old],n[first],index.reshape(-1,3)

    def shift(self, by):
        self.p = self.p-by
        self.c = self.c-by

    def add(self, points, faces, uv):
        """새로 만든 면을 보탠다. 돌려주는 것은 보탠 삼각형들이다."""
        points = np.asarray(points,float)
        faces = np.asarray(faces,int)
        a,b,c = (points[faces[:,k]] for k in range(3))
        flat = np.cross(b-a,c-a)
        n = np.zeros_like(points)
        for k in range(3):
            np.add.at(n,faces[:,k],flat)
        n /= np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]
        start = len(self.p)
        self.p = np.concatenate([self.p,points])
        self.n = np.concatenate([self.n,n])
        self.uv = np.concatenate([self.uv,np.broadcast_to(uv,(len(points),2))])
        return faces+start

def write(path, model, parts):
    """parts: [(이름, 원점, 삼각형, {모프: 점마다 움직일 만큼})]. 색 그림은 하나를 함께 쓴다."""
    chunks, views, accessors, nodes, meshes = [], [], [], [], []
    def put(data, target=None):
        chunks.append(data+b'\0'*(-len(data)%4))
        views.append({'buffer':0,'byteOffset':sum(map(len,chunks[:-1])),'byteLength':len(data),**({'target':target} if target else {})})
        return len(views)-1
    def array(a, kind, shape, target=None):
        a = np.ascontiguousarray(a,kind)
        flat = a.reshape(len(a),-1)
        accessors.append({'bufferView':put(a.tobytes(),target),'componentType':{'<f4':5126,'<u2':5123}[kind],'count':len(a),'type':shape,
            'min':flat.min(0).tolist(),'max':flat.max(0).tolist()})
        return len(accessors)-1
    for name,origin,faces,morphs in parts:
        used,index = np.unique(faces,return_inverse=True)
        p = model.p[used]-origin
        prim = {'attributes':{'POSITION':array(p,'<f4','VEC3',34962),'NORMAL':array(model.n[used],'<f4','VEC3',34962),
            'TEXCOORD_0':array(model.uv[used],'<f4','VEC2',34962)},'indices':array(index.ravel(),'<u2','SCALAR',34963),'material':0}
        mesh = {'name':name,'primitives':[prim]}
        if morphs:
            prim['targets'] = [{'POSITION':array(move[used],'<f4','VEC3',34962)} for move in morphs.values()]
            mesh.update(weights=[0.]*len(morphs),extras={'targetNames':list(morphs)})
        meshes.append(mesh)
        nodes.append({'name':name,'mesh':len(meshes)-1,'translation':[float(v) for v in origin]})
    out = io.BytesIO()
    model.art.save(out,'PNG',optimize=True)
    image = put(out.getvalue())
    doc = {'asset':{'version':'2.0','generator':'tools/pack_gear.py'},'scene':0,'scenes':[{'nodes':list(range(len(nodes)))}],'nodes':nodes,'meshes':meshes,
        'accessors':accessors,'bufferViews':views,'buffers':[{'byteLength':sum(map(len,chunks))}],'images':[{'mimeType':'image/png','bufferView':image,'name':path.stem}],
        'textures':[{'source':0}],'materials':[{'name':path.stem,'doubleSided':True,
            'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0.,'roughnessFactor':1.}}]}
    head = json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode()
    head += b' '*(-len(head)%4)
    body = b''.join(chunks)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(head)+len(body))+struct.pack('<I4s',len(head),b'JSON')+head+struct.pack('<I4s',len(body),b'BIN\0')+body)

# --------------------------------------------------------------------------- 모델마다 다른 것
ZERO = np.zeros(3)

def whole(m):
    return [('Body',ZERO,m.f,{})]

def tidy(m, moves, small=14):
    """색과 자리로 고르면 모서리에서 조각이 떨어진다. 이웃과 끊긴 작은 조각은 붙어 있던 쪽으로 돌려보낸다."""
    _,spot = np.unique(np.round(m.p,4),axis=0,return_inverse=True)
    corner = spot.ravel()[m.f]
    moves = moves.copy()
    for side in (True,False):
        faces = np.flatnonzero(moves==side)
        group = np.arange(spot.max()+1)
        def root(i):
            while group[i]!=i:
                group[i] = group[group[i]]
                i = group[i]
            return i
        for a,b,c in corner[faces]:
            group[root(a)] = group[root(b)] = root(c)
        which = np.array([root(i) for i in corner[faces][:,0]])
        name,count = np.unique(which,return_counts=True)
        other = np.unique(corner[moves!=side])
        for g in name[count<small]:
            piece = faces[which==g]
            if np.isin(corner[piece],other).any():
                moves[piece] = not side
    return moves

def split(m, moves, pivot):
    moves = tidy(m,moves)
    return [('Body',ZERO,m.f[~moves],{}),('Move',np.asarray(pivot,float),m.f[moves],{})]

def sprinkler(m):
    """노란 삼발이는 서 있고, 그 위의 네 팔과 빵가루 병이 돈다."""
    legs = (m.hue>.1)&(m.hue<.17)&(m.sat>.75)&(m.c[:,1]<.21)
    return split(m,(m.c[:,1]>.2)&~legs,(0,.2,0))

def catapult(m):
    """숟가락 팔(과 목에 묶인 밧줄)이 밧줄 다발을 축으로 넘어간다."""
    low, high = np.array([0,.17,-.28]), np.array([0,.8,.65])
    along = unit(high-low)
    t = (m.c-low)@along
    off = (m.c-low-t[:,None]*along)@np.array([0,along[2],-along[1]])
    x = abs(m.c[:,0])
    shaft = (x<.062)&(off>-.12)&(off<.07)&(t>.25)
    root = (x<.05)&(off>-.08)&(off<.02)&(t<=.25)&(m.sat>.7)
    spoon = (x<.2)&(off>-.13)&(t>.66)
    rope = (x<.045)&(m.c[:,2]>.31)&(m.c[:,1]>.235)&(m.c[:,1]<.62)&(m.sat<.7)
    return split(m,shaft|root|spoon|rope,(0,.235,-.15))

def kiosk(m):
    """빵이 나오는 서랍이 앞으로 열린다."""
    move = np.zeros_like(m.p)
    move[(m.p[:,2]<-.375)&(m.p[:,1]>.125)&(m.p[:,1]<.45)] = (0,0,-.1)
    return [('Body',ZERO,m.f,{'Open':move})]

def turret(m):
    """줄무늬 받침은 서 있고 그 위가 통째로 돈다. 쏠 때 포구가 한 쪽씩 뒤로 밀린다."""
    body,head = split(m,m.c[:,1]>.243,(0,.24,0))
    morphs = {}
    for name,side in (('KickL',-1),('KickR',1)):
        move = np.zeros_like(m.p)
        move[(m.p[:,2]<-.57)&(m.p[:,0]*side>0)] = (0,0,.13)
        morphs[name] = move
    return [body,(*head[:3],morphs)]

def slingshot(m):
    """고무줄과 가죽을 갈래 높이까지 들어 뒤로 당긴다. 갈래에서 멀수록 더 따라온다."""
    t = np.clip((m.p[:,2]-.16)/(.76-.16),0,1)
    return [('Body',ZERO,m.f,{'Pull':np.stack([-.45*m.p[:,0]*t,.55*t,.35*t],1)})]

def button(m):
    """빨간 단추가 눌리고 덮개가 경첩에서 여닫힌다. 단추는 둥근 단추 위의 점을 모두 받침 가까이로 낮춘다."""
    red = ((m.hue<.035)|(m.hue>.97))&(m.sat>.75)&(m.val>.45)&(m.c[:,1]>.06)
    dome = m.p[np.unique(m.f[red])]
    mid, low = (dome.min(0)+dome.max(0))/2, dome[:,1].min()
    far = np.hypot(m.p[:,0]-mid[0],m.p[:,2]-mid[2])
    on = (far<np.ptp(dome[:,0])*np.where(m.p[:,2]>mid[2],.68,.53))&(m.p[:,1]>low+.004)&(m.p[:,1]<dome[:,1].max()+.01)      # 뒤에는 뚜껑이 붙어 있다
    press = np.zeros_like(m.p)
    press[on,1] = -.7*(m.p[on,1]-low)
    lid,frame,glass = cover(m)
    press = np.concatenate([press,np.zeros((len(m.p)-len(press),3))])
    return [('Body',ZERO,m.f[~lid],{'Press':press}),('Move',HINGE,frame,{}),('Glass',HINGE,glass,{})]

HINGE = np.array([0,.08,-.31])
def cover(m):
    """받은 덮개는 단추를 덮기에 작고 막혀 있다. 틀만 단추가 들어갈 크기로 늘리고, 가운데를 뚫어 둥근 투명 창을 끼운다.
    덮개에서 잰 자리: x 옆, u 경첩에서 뻗은 쪽, v 안쪽(닫으면 아래)."""
    along = unit((0,.947,.326))
    inside = np.array([0,-along[2],along[1]])
    to = lambda p: np.stack([p[...,0],(p-HINGE)@along,(p-HINGE)@inside],-1)
    back = lambda q: HINGE+np.stack([q[...,0]*1.2,np.zeros(q.shape[:-1]),np.zeros(q.shape[:-1])],-1)+q[...,1:2]*1.36*along+q[...,2:3]*inside
    c, p = to(m.c), to(m.p)
    lid = ((c[:,1]>.012)&(c[:,2]<.06)&(m.c[:,2]<-.12)&(m.c[:,1]>.09))|((m.c[:,1]>.1)&(m.c[:,2]<-.3))
    a,b,d = (p[m.f[:,k]] for k in range(3))
    way = np.cross(b-a,d-a)
    way = way[:,2]/np.maximum(np.linalg.norm(way,axis=1),1e-12)
    plate = lid&(((way>.8)&(c[:,2]<-.028))|((way<-.8)&(c[:,2]<-.045)))          # 안팎의 막힌 판
    frame = m.f[lid&~plate]
    moved = np.unique(m.f[lid])
    outer = [(-.137,.012),(.115,.012),(.187,.08),(.187,.345),(.117,.395),(-.12,.393),(-.189,.345),(-.189,.078)]
    hole = [(-.10,.062),(.10,.058),(.14,.095),(.142,.305),(.112,.366),(-.10,.370),(-.141,.33),(-.141,.093)]
    # 틀의 윗면과 창의 안쪽 벽
    ring = np.array([(x,u,-.074) for x,u in outer]+[(x,u,-.074) for x,u in hole]+[(x,u,-.074) for x,u in hole]+[(x,u,-.036) for x,u in hole])
    faces = []
    for i in range(8):
        j = (i+1)%8
        faces += [(i,8+i,j),(j,8+i,8+j),(16+i,24+i,16+j),(16+j,24+i,24+j)]
    # 둥근 창: 테두리에서 가운데로 갈수록 둥글고 높다
    edge = []
    for i in range(8):
        (x0,u0),(x1,u1) = hole[i],hole[(i+1)%8]
        edge += [(x0+(x1-x0)*k/4,u0+(u1-u0)*k/4) for k in range(4)]
    edge = np.array(edge)
    mid = edge.mean(0)
    turn = np.arctan2(edge[:,1]-mid[1],edge[:,0]-mid[0])
    oval = np.stack([np.cos(turn)*.146,np.sin(turn)*.158],-1)
    rows = []
    for r in (1.,.93,.82,.66,.46,.24):
        flat = mid+(edge-mid)*r*r+oval*r*(1-r)
        rows.append(np.concatenate([flat,np.full((len(flat),1),-.066-.090*(1-r**2.6))],1))
    dome = np.concatenate(rows+[[(*mid,-.156)]])
    n, tip = len(edge), len(dome)-1
    skin = []
    for k in range(len(rows)-1):
        for i in range(n):
            j = (i+1)%n
            skin += [(k*n+i,(k+1)*n+i,k*n+j),(k*n+j,(k+1)*n+i,(k+1)*n+j)]
    skin += [((len(rows)-1)*n+i,tip,(len(rows)-1)*n+(i+1)%n) for i in range(n)]
    m.p[moved] = back(p[moved])
    # 틀의 색: 받은 덮개에서 가장 흔한 밝은 회색 자리를 짚는다
    light = np.flatnonzero(plate&(way<-.8)&(m.sat<.2)&(m.val>.5))
    spot = m.uv[m.f[light[np.argsort(m.val[light])[len(light)//2]]]].mean(0)
    top = m.add(back(ring),faces,spot)
    return lid,np.concatenate([frame,top]),m.add(back(dome),skin,spot)

## 이름 → 받은 모델에서 본 앞과 위, 원점(바로 세운 자리에서 잰 곳. 손 도구는 쥐는 자리, 살포기는 바닥 한가운데), 나누는 법.
## 앞과 위는 좌우 대칭과 넓은 면의 방향으로 쟀다. 앞을 지키고 위를 다듬되, level이면 위를 지킨다.
GEAR = {
    'tool_basket': dict(ahead=(.549,-.405,-.701),up=(0,.866,-.5),level=True,at=None,cut=whole),
    'tool_slingshot': dict(ahead=(.516,0,-.856),up=(-.24,.96,-.145),at=(.116,.17,-.368),cut=slingshot),
    'tool_racket': dict(ahead=(.382,.368,-.848),up=(-.461,.871,.171),at=(.182,-.008,-.227),cut=whole),
    'tool_blower': dict(ahead=(.756,-.36,-.546),up=(.032,.923,-.384),at=(.066,.501,.374),cut=whole),
    'tool_bazooka': dict(ahead=(.74,-.355,-.571),up=(-.02,.95,-.36),at=(.058,.07,.28),cut=whole),
    'tool_drone_remote': dict(ahead=(-.204,-.33,.925),up=(-.32,.911,.261),at=(-.084,.42,.12),cut=whole),
    'tool_orbital_btn': dict(ahead=(-.68,.42,.6),up=(0,.81,-.588),level=True,at=(-.069,.42,-.2),cut=button),
    'prop_auto_sprinkler': dict(ahead=(0,0,-1),at=(0,0,0),cut=sprinkler),
    'prop_auto_catapult': dict(ahead=(.643,0,-.765),at=(.006,0,-.05),cut=catapult),
    'prop_auto_kiosk': dict(ahead=(-.62,0,-.784),at=(.02,0,.015),cut=kiosk),
    'prop_auto_turret': dict(ahead=(.677,0,-.735),at=(.005,0,.165),cut=turret),
}

def source(name):
    return ROOT/'docs/models'/('tools' if name.startswith('tool') else 'props')/(name+'.glb')

def stand(name):
    """받은 모델을 바로 세워 원점을 옮긴다."""
    row = GEAR[name]
    ahead, up = unit(row['ahead']), unit(row.get('up',(0,1,0)))
    if row.get('level'):
        ahead = unit(ahead-(ahead@up)*up)
    model = Model(source(name),frame(ahead,up))
    at = row['at']
    if at is None:                                     # 소쿠리: 테의 한가운데
        low, high = model.p.min(0), model.p.max(0)
        at = ((low[0]+high[0])/2,high[1]-.03,(low[2]+high[2])/2)
    model.shift(np.asarray(at,float))
    return model

def pack(name):
    model = stand(name)
    parts = GEAR[name]['cut'](model)
    write(OUT/(name+'.glb'),model,parts)
    low, high = model.p.min(0), model.p.max(0)
    return (f"{name}: {source(name).stat().st_size/1e6:.1f}MB → {(OUT/(name+'.glb')).stat().st_size/1e6:.1f}MB, "
        +', '.join(f"{part} 면 {len(faces)}{' ('+' · '.join(morphs)+')' if morphs else ''}" for part,_,faces,morphs in parts)
        +f", 상자 {low.round(2).tolist()} ~ {high.round(2).tolist()}")

def md5(path): return hashlib.md5(path.read_bytes()).hexdigest()

def main():
    OUT.mkdir(exist_ok=True)
    note = json.loads(NOTE.read_text()) if NOTE.exists() else {}
    names = sys.argv[1:] or list(GEAR)
    with concurrent.futures.ProcessPoolExecutor(3) as pool:
        for name,line in zip(names,pool.map(pack,names)):
            note[name] = md5(source(name))
            print(line)
    NOTE.write_text(json.dumps(dict(sorted(note.items())),indent=1)+'\n')

if __name__=='__main__':
    main()
