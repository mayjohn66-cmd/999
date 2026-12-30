"""기획 쪽에 온 손 도구와 자동 살포기 모델을 게임에 넣을 꼴로 싼다.  python3 tools/pack_gear.py [이름 …]

docs/models/tools/tool_*.glb, docs/models/props/prop_auto_*.glb  →  assets/models/gear/<이름>.glb
  받은 모델은 비스듬히 서 있고 한 덩어리다. 손에 쥐거나 광장에 놓을 수 있도록 다음과 같이 준비한다.
  1  바로 세운다. 쏘는 쪽이 -Z, 위가 +Y다. 손 도구는 쥐는 자리가, 살포기는 바닥 한가운데가 원점이다.
  2  움직일 곳을 나눈다. 돌거나 휘둘리는 부분은 따로 떼어 "Move"로 두고(그 원점이 회전축이다),
     새총의 고무줄과 호출기의 단추처럼 늘어나고 눌리는 부분은 모프("Pull", "Press")로 만든다.
     호출기는 상판 위의 소켓과 단추를 동심으로 다시 깎고 덮개("Move")에 투명한 창("Glass")을 끼운다.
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
    """전선, 손잡이, 모서리 볼트와 경고띠는 원본을 쓴다. 케이스 위는 고정 소켓과 강체 버튼, 경첩으로 나눈다."""
    height = m.p[m.f,1].max(1)
    bolt = (abs(m.c[:,0])>.174)&(abs(m.c[:,2])>.185)&(height<=.04)
    base = [m.f[(height<=.0245)|bolt]]
    lid, glass, cap = [], [], []
    sides = 12  # 버튼과 소켓은 앞변이 수평인 같은 정다각형이다.
    hinge = np.array([0.,.097,-.277])
    angle = np.radians(-71.)  # 닫힌 자리에서 모델의 기본 자세로. orbital_call.gd의 LID_SHUT과 짝이다.
    turn = np.array([[1,0,0],[0,np.cos(angle),-np.sin(angle)],[0,np.sin(angle),np.cos(angle)]])

    # 원본 그림에서 고른 단색 자리. 면의 굴곡은 텍스처에 그려진 명암 대신 실제 법선으로 보인다.
    ink, steel, grey, silver, light = (633,429),(519,756),(51,520),(878,204),(259,113)
    gold, dark, red, warm = (704,733),(893,519),(188,547),(184,520)
    def add(part, points, faces, color):
        points = np.asarray(points)
        if part is lid or part is glass:
            points = (points-hinge)@turn.T+hinge
        part.append(m.add(points,faces,(np.asarray(color)+.5)/SIDE))

    def ring(r,y,n,faceted=False):
        if n==8 and not faceted:   # 케이스와 맞물리는 모따기 사각형
            x,z = np.array([(.65,1),(1,.65),(1,-.65),(.65,-1),(-.65,-1),(-1,-.65),(-1,.65),(-.65,1)]).T
        else:
            a = (np.arange(n)+(.5 if faceted else 0.))*(2*np.pi/n)
            x,z = np.sin(a), np.cos(a)
        return np.stack([r*x,np.full(n,y),r*z],1)

    def band(part, a,b,color,faceted=False):
        n = len(a)
        faces = []
        for k in range(n):
            j = (k+1)%n
            faces.append((k,j,n+k))
            if not np.array_equal(b[k],b[j]):
                faces.append((j,n+j,n+k))
        points = np.concatenate([a,b])
        if faceted:  # 단추의 빗면마다 법선을 나눠 모서리를 살린다
            points = points[faces].reshape(-1,3)
            faces = np.arange(len(points)).reshape(-1,3)
        add(part,points,faces,color)

    def profile(part, n, start, rows, faceted=False):
        a = ring(*start,n,faceted)
        for r,y,color in rows:
            b = ring(r,y,n,faceted)
            band(part,a,b,color,faceted)
            a = b

    # 상판 이음새와 소켓. 안쪽 검은 홈 아래까지 단추가 이동할 공간을 둔다.
    profile(base,8,(.247,.018),[(.247,.029,ink),(.238,.037,grey),(.222,.037,steel),
        (.206,.075,grey),(.198,.082,light),(.0,.082,silver)])
    # 가드는 소켓을 피해 바깥쪽의 고무 받침에 닿는다.
    profile(base,8,(.209,.070),[(.204,.096,ink),(.194,.096,steel),(.194,.081,ink)])
    profile(base,sides,(.192,.081),[(.188,.090,grey),(.179,.094,light),(.166,.094,steel),(.161,.088,ink),(.0,.088,ink)],faceted=True)
    # 짙은 밑단, 수직 옆면, 넓은 빗면, 평평한 윗면을 한 덩어리로 내린다.
    profile(cap,sides,(.147,.010),[(.147,.103,dark),(.155,.112,red),(.155,.144,red),
        (.106,.182,warm),(.096,.187,red),(0.,.187,red)],faceted=True)

    # 경첩 받침과 금속 핀. 양쪽 축받이는 본체에 있고 가운데 통만 뚜껑과 함께 돈다.
    def block(part, center, size, color):
        p = np.array([(x,y,z) for x in (-.5,.5) for y in (-.5,.5) for z in (-.5,.5)])
        f = []
        for a,b,c,d in [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]:
            f.extend([(a,b,c),(a,c,d)])
        add(part,p*size+center,f,color)
    block(base,(0,.024,-.288),(.38,.014,.092),grey)
    block(base,(0,.034,-.285),(.264,.020,.067),steel)
    for sign in (-1,1):
        block(base,(sign*.105,.067,-.277),(.043,.064,.052),grey)
    def barrel(r,x):
        return ring(r,x,12)[:,[1,0,2]]*[1,-1,1]+hinge
    for lo,hi,tint in [(-.14,-.127,gold),(-.127,-.082,silver),(-.082,.082,steel),(.082,.127,silver),(.127,.14,gold)]:
        part = lid if tint==steel else base
        r = .022 if tint==gold else .033
        band(part,barrel(r,lo),barrel(r,hi),tint)
        band(part,barrel(r,hi),barrel(0,hi),grey)
        band(part,barrel(r,lo)[::-1],barrel(0,lo),grey)
    block(lid,(0,.109,-.243),(.134,.032,.070),steel)
    # 가드 안팎의 경사, 고무 패킹과 앞쪽의 작은 잠금쇠
    profile(lid,8,(.225,.097),[(.231,.103,steel),(.231,.128,grey),(.224,.136,light),
        (.192,.136,silver),(.183,.133,grey),(.177,.127,steel),(.177,.106,ink),
        (.184,.097,steel),(.209,.097,grey),(.225,.097,steel)])
    block(lid,(0,.113,.232),(.116,.036,.020),steel)
    block(lid,(0,.119,.243),(.072,.014,.006),gold)
    # 같은 경계에서 시작하는 볼록한 투명창. 단추와 틀 양쪽에 여유를 둔다.
    edge = ring(.177,.123,8)
    edge = np.array([a+(b-a)*k/4 for a,b in zip(edge,np.roll(edge,-1,0)) for k in range(4)])
    a = edge.copy()
    for r in (.94,.81,.65,.46,.24,0.):
        b = edge*r
        b[:,1] = .123+.117*(1.-r**3.2)
        band(glass,a,b,silver)
        a = b

    button_faces = np.concatenate(cap)
    press = np.zeros_like(m.p)
    press[np.unique(button_faces),1] = -.065
    return [('Body',ZERO,np.concatenate(base),{}),('Button',ZERO,button_faces,{'Press':press}),
            ('Move',hinge,np.concatenate(lid),{}),('Glass',hinge,np.concatenate(glass),{})]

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
