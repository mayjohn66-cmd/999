"""전용 모델이 있는 비둘기 7종을 무리가 쓸 수 있는 모습으로 읽는다. tools/build_flock_lod.py가 부른다.

넣은 모델(docs/models/creatures/pigeon_*.glb)은 뼈대도 동작도 없는 한 덩어리다. 생김새는 그대로 두고 다음을 더한다.
  - 비스듬히 선 모델을 정면(-Z)으로 돌리고, 두 발의 가운데를 길비둘기와 같은 자리에 놓는다
  - 점마다 다리 · 숙이는 몸통 · 머리 · 돌리는 고개에 붙은 정도를 적는다. 셰이더가 이 값으로 걷고 쪼고 두리번거린다
  - 나는 자세를 셈한다. 접힌 날개는 몸에 붙은 그림이라 펼 수 없으므로, 길비둘기의 날개를 빌려 와 그 품종의 깃 색을 입힌다.
    서 있을 때는 어깨 속 한 점에 접혀 보이지 않는다. 천사 비둘기는 등에 달린 제 날개로 난다
아래 표의 자리는 모두 돌리고 옮긴 뒤의 좌표다 (키 1, 앞이 -Z, 위가 +Y)."""
import io
import pathlib
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
import pack_companions

SOURCE = pathlib.Path(__file__).resolve().parent.parent/'docs/models/creatures'
FOOT = -.08                     # 두 정강이의 가운데 (길비둘기와 같다)
HIP = (.20,-.02)                # 숙일 때 도는 자리 (y, z)
RISE = dict(up=.447,down=.371,spread=.409)      # 날 때 몸이 떠오르는 높이 (길비둘기와 같다)
TILT = .20                      # 쪼을 때 엉덩이와 꽁지가 기우는 각도
## turn  넣은 모델을 돌리는 각도        at    몸의 가운데(x)와 두 정강이의 가운데(z)
## hip   다리가 몸에 붙는 높이          neck  목의 선 (앞 z, y, 뒤 z, y). 이 위가 머리다
## tail  머리에서 빼는 자리 (이 z부터 이 z까지 옅어진다): 부채 꼬리, 등
## eyes  눈동자   beak  부리 끝   flank 접힌 날개가 그려진 자리 (어깨 z, y, 끝 z, y, 너비)
## wing  빌려 온 날개를 다는 자리 (y, z)와 배율   lean  날 때 앞으로 눕는 각도   hat  산타 모자의 자리와 크기 (0이면 쓰지 않는다)
TABLE = dict(
    fantail=dict(turn=26,at=(.053,-.26),hip=.075,neck=(-.36,.49,-.03,.56),tail=(.02,.18),
        eyes=((-.112,.597,-.333),(.112,.613,-.330)),beak=(.009,.523,-.431),
        flank=(-.25,.40,.28,.28,.20),wing=(.43,-.10,1.35),lean=0,hat=(0,.655,-.225,.82)),
    bread=dict(turn=32,at=(0,-.04),hip=.11,neck=(-.515,.455,-.009,.85),tail=(.1,.3),
        eyes=((-.159,.809,-.427),(.150,.840,-.425)),beak=(.008,.707,-.572),
        flank=(-.26,.45,.40,.22,.24),wing=(.47,-.05,1.4),lean=14,hat=(0,.925,-.27,1.)),
    crowned=dict(turn=32,at=(-.02,-.209),hip=.09,neck=(-.372,.51,-.042,.575),tail=(.1,.3),
        eyes=((-.116,.621,-.338),(.104,.640,-.342)),beak=(.006,.547,-.454),
        flank=(-.26,.42,.45,.23,.22),wing=(.47,-.12,1.35),lean=17,hat=(0,0,0,0)),
    hiphop=dict(turn=32,at=(.012,-.19),hip=.10,neck=(-.471,.433,.013,.785),tail=(.1,.3),
        eyes=(),beak=(0,.710,-.550),
        flank=(-.29,.46,.55,.27,.26),wing=(.50,-.08,1.45),lean=15,hat=(0,.925,-.27,1.)),
    jacobin=dict(turn=26,at=(.025,-.065),hip=.075,neck=(-.44,.33,.05,.63),tail=(.12,.3),
        eyes=((-.113,.659,-.377),(.100,.683,-.382)),beak=(-.004,.595,-.523),
        flank=(-.26,.42,.42,.18,.22),wing=(.44,-.08,1.35),lean=14,hat=(0,.86,-.17,1.05)),
    emperor=dict(turn=30,at=(-.015,-.184),hip=.10,neck=(-.46,.50,0,.68),tail=(.1,.3),
        eyes=((-.135,.685,-.394),(.105,.701,-.405)),beak=(-.008,.601,-.531),
        flank=(-.25,.27,.50,.20,.16),wing=(.44,-.10,1.4),lean=12,hat=(0,0,0,0)),
    angel=dict(turn=40,at=(-.072,-.114),hip=.085,neck=(-.40,.52,0,.68),tail=(.1,.3),
        eyes=((-.184,.713,-.335),(.065,.736,-.387)),beak=(-.087,.627,-.502),
        flank=None,wing=None,lean=10,hat=(0,0,0,0)),
)
## 면 수, 그림의 크기 비율, 다리와 얼굴을 아끼는 정도, 되풀이하는 횟수, 빌려 온 날개의 단계(길비둘기의 0~4)
LEVELS = [dict(faces=3200,scale=1.,keep=2.,reach=.001,rounds=1,wing=1),
          dict(faces=1100,scale=.5,keep=2.5,reach=.001,rounds=2,wing=2),
          dict(faces=440,scale=.3,keep=3.,reach=.001,rounds=4,wing=3),
          dict(faces=210,scale=.2,keep=4.,reach=.001,rounds=4,wing=4),
          dict(faces=130,scale=.14,keep=4.,reach=.001,rounds=4,wing=4)]
GAIT = (.42,.055,.045,.030)     # 걸음 한 바퀴의 길이, 발을 드는 높이, 고개를 내미는 길이, 몸이 흔들리는 폭 (다리가 짧아 잔걸음이다)


def ramp(a, b, v):
    t = np.clip((v-a)/(b-a),0,1)
    return t*t*(3-2*t)


def unit(v):
    return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1))[...,None]


def nod(p, pivot, angle):
    """(y, z)를 축으로 앞으로 숙인다. angle은 점마다 달라도 된다. 셰이더(BIRD_VERTEX)의 식과 같다"""
    c,s = np.cos(angle),np.sin(angle)
    y,z = p[:,1]-pivot[0],p[:,2]-pivot[1]
    return np.stack([p[:,0],pivot[0]+c*y+s*z,pivot[1]-s*y+c*z],1)


def spin(p, centre, angle):
    """세로축으로 돌린다"""
    c,s = np.cos(angle),np.sin(angle)
    x,z = p[:,0]-centre[0],p[:,2]-centre[1]
    return np.stack([centre[0]+c*x+s*z,p[:,1],centre[1]-s*x+c*z],1)


def roll(p, root, angle):
    """날개를 뿌리(x, y)에서 위아래로 젓는다"""
    c,s = np.cos(angle),np.sin(angle)
    x,y = p[:,0]-root[0],p[:,1]-root[1]
    return np.stack([root[0]+c*x-s*y,root[1]+s*x+c*y,p[:,2]],1)


def read(name):
    """넣은 파일 → 자리, uv, 면(고도처럼 시계 방향), 그림"""
    doc,blob = pack_companions.read(SOURCE/f'pigeon_{name}.glb')
    views = doc['bufferViews']

    def part(i):
        a = doc['accessors'][i]
        kind = {5126:np.float32,5125:np.uint32,5123:np.uint16}[a['componentType']]
        wide = {'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        at = views[a['bufferView']].get('byteOffset',0)+a.get('byteOffset',0)
        return np.frombuffer(blob,kind,a['count']*wide,at).reshape(-1,wide)
    mesh = doc['meshes'][0]['primitives'][0]
    art = doc['materials'][mesh.get('material',0)]['pbrMetallicRoughness']['baseColorTexture']['index']
    art = views[doc['images'][doc['textures'][art]['source']]['bufferView']]
    at = art.get('byteOffset',0)
    picture = np.asarray(Image.open(io.BytesIO(blob[at:at+art['byteLength']])).convert('RGB'),np.float32)/255
    return (part(mesh['attributes']['POSITION']).astype(float),part(mesh['attributes']['TEXCOORD_0']).astype(float),
        part(mesh['indices']).reshape(-1,3).astype(int)[:,::-1],picture)


class Breed:
    """build_flock_lod.Bird와 같은 값을 갖는다: 네 자세의 자리 x(12차원), 면, 날개에 붙은 정도, 겉면의 색"""
    size,samples,zoom = 1024,620_000,1.7
    levels = LEVELS

    def __init__(self, name, wings, weight):
        """wings = 길비둘기의 날개 [단계마다 (네 자세의 자리, 법선, 면)], weight = 나는 자세의 무게"""
        self.name,self.row,self.weight = name,TABLE[name],weight
        p,uv,f,self.picture = read(name)
        p = spin(p,(0,0),np.radians(self.row['turn']))-[self.row['at'][0],p[:,1].min(),self.row['at'][1]-FOOT]
        _,first,inv = np.unique(np.round(p,5),axis=0,return_index=True,return_inverse=True)
        f0 = inv.reshape(-1)[f]
        ok = (f0[:,0]!=f0[:,1])&(f0[:,1]!=f0[:,2])&(f0[:,2]!=f0[:,0])
        self.v,self.bf = self.trim(p[first]),f0[ok]
        self.buv = uv[f[ok]]
        self.normals = self.smooth(self.v,self.bf)
        self.eyes = [np.array(e) for e in self.row['eyes']]
        self.own = np.zeros(len(self.v))            # 제 날개에 붙은 정도 (천사 비둘기)
        if name=='angel':
            self.square_wings()
        self.joint = self.joints()
        self.look = self.kinds()
        self.bend = self.reach_down()
        self.moves = [self.fly(self.v,self.joint,k) for k in RISE]
        if name=='angel':
            self.flap_own()
        body = self.pack(self.v,self.moves)
        self.wings,self.lent = [self.lend(*w) for w in wings] if self.row['wing'] else [],wings
        self.nb,self.nf = len(self.v),len(self.bf)
        x,faces,facing,wing = [body],[self.bf],[self.normals[self.bf]],[self.own]
        self.fold = np.zeros((0,3))
        self.piece = np.zeros(self.nb,int)
        if self.wings:
            w,n,wf = self.wings[0]
            x.append(w)
            faces.append(wf+self.nb)
            facing.append(n[wf])
            wing.append(np.ones(len(w)))
            self.fold = wings[0][0][0]              # 길비둘기의 접힌 날개에서 그 점이 있던 자리
            self.piece = np.concatenate([self.piece,1+(self.fold[:,0]>0)])
        self.x,self.f = np.concatenate(x),np.concatenate(faces)
        self.normal,self.wing = np.concatenate(facing),np.concatenate(wing)
        self.palette()

    # ---------------------------------------------------------------- 모양
    def trim(self, v):
        """자코뱅 비둘기의 부리 끝에 붙은 바늘 하나를 부리 끝까지 물린다"""
        if self.name=='jacobin':
            v = v.copy()
            v[v[:,2]<self.row['beak'][2]] = self.row['beak']
        return v

    @staticmethod
    def smooth(v, f):
        n = np.zeros_like(v)
        flat = -np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
        for k in range(3):
            np.add.at(n,f[:,k],flat)
        return unit(n)

    @staticmethod
    def islands(edges, on):
        """on인 점끼리 이어진 덩어리의 번호"""
        edges = edges[on[edges].all(1)]
        return connected_components(coo_matrix((np.ones(len(edges)),edges.T),(len(on),)*2),directed=False)[1]

    def pack(self, rest, moves):
        return np.concatenate([rest]+[m*self.weight for m in moves],1)

    def above(self, v):
        """목의 선에서 머리 쪽으로 떨어진 거리"""
        z1,y1,z2,y2 = self.row['neck']
        t = np.array([z2-z1,y2-y1])/np.hypot(z2-z1,y2-y1)
        return (v[:,1]-y1)*t[0]-(v[:,2]-z1)*t[1]

    def neck(self):
        """머리가 끄덕이는 자리 (y, z): 목의 선 한가운데"""
        z1,y1,z2,y2 = self.row['neck']
        return ((y1+y2)*.5,(z1+z2)*.5)

    def joints(self):
        """점마다 [다리, 숙이는 몸통, 머리, 돌리는 고개]에 붙은 정도"""
        v,hip = self.v,self.row['hip']
        low = v[:,1]<hip*1.15
        # 엉덩이 아래로 이어진 덩어리 가운데 바닥에 닿는 것이 발이다. 처진 날개 끝과 꽁지는 닿지 않거나 뒤에 있다.
        e = np.concatenate([self.bf[:,[0,1]],self.bf[:,[1,2]],self.bf[:,[2,0]]])
        kind = self.islands(e,low)
        foot = np.zeros(len(v),bool)
        for k in np.unique(kind[low]):
            own = low&(kind==k)
            if v[own,1].min()<.02 and abs(np.median(v[own,2])-FOOT)<.12:
                foot |= own
        reach = cKDTree(v[foot][:,[0,2]][v[foot,1]>hip*.6]).query(v[:,[0,2]])[0]
        leg = (1-ramp(hip*.35,hip*1.3,v[:,1]))*np.where(foot,1.,1-ramp(.02,.07,reach))*(foot|(v[:,1]>hip*.6))
        d = self.above(v)
        rear = 1-ramp(*self.row['tail'],v[:,2])
        head = ramp(-.07,.05,d)*rear*(1-self.own)
        neck = ramp(-.32,.0,d)*(1-ramp(-.02,.30,v[:,2]))
        neck = np.maximum(neck,head)*(1-leg)
        if self.own.any():
            # 등에 달린 날개는 뿌리가 붙은 등을 따라 통째로 기운다
            root = np.array(list(self.roots.values()))
            neck += (np.mean(ramp(-.32,.0,self.above(root))*(1-ramp(-.02,.30,root[:,2])))-neck)*self.own
        if self.name=='bread':
            # 식빵은 통째로 움직인다. 머리만 구멍 속에서 까딱이고 돌아간다.
            toast = self.toast()
            neck = np.where(toast,1.,ramp(-.30,-.05,d)*(1-ramp(.0,.30,v[:,2])*(d<0))*(1-leg))
            head = np.where(toast,0.,ramp(-.01,.09,d)*(~toast))
        return np.stack([leg,neck,head,head],1)

    def toast(self):
        """식빵: 노란 빵 빛깔인 점"""
        c = self.paints()
        return (c[:,0]-c[:,2]>.22)&(c[:,1]>.35)&(abs(self.above(self.v))<.12)

    def paints(self):
        """점마다 그 둘레 그림의 색"""
        mid = self.buv*.8+self.buv.mean(1)[:,None]*.2
        c = self.pick(mid.reshape(-1,2))
        out,many = np.zeros((len(self.v),3)),np.zeros(len(self.v))
        np.add.at(out,self.bf.reshape(-1),c)
        np.add.at(many,self.bf.reshape(-1),1)
        return out/np.maximum(1,many)[:,None]

    def pick(self, uv):
        side = self.picture.shape[0]
        at = np.clip((uv%1*side).astype(int),0,side-1)
        return self.picture[at[:,1],at[:,0]].astype(float)

    def kinds(self):
        """점마다 셰이더가 특별히 칠할 정도: 황금 깃 1, 무지개 깃 1, 천사의 고리 2"""
        c,v = self.paints(),self.v
        if self.name=='emperor':
            return ramp(.18,.34,c[:,1]-c[:,2])*(c[:,0]>.35)
        if self.name=='angel':
            halo = (v[:,1]>.84)&(c[:,0]-c[:,2]>.28)&(c[:,1]>.55)&(abs(self.above(v))>.12)
            beak = np.linalg.norm(v-np.array(self.row['beak'])-[0,0,.03],axis=1)<.085
            plume = ramp(.05,.12,np.ptp(c,axis=1))*(1-self.joint[:,0])*(1-self.own)*(v[:,1]>self.row['hip'])*~beak
            return np.where(halo,2.,plume)
        return np.zeros(len(v))

    # ---------------------------------------------------------------- 자세
    def peck(self, bend, v=None, joint=None):
        """끝까지 숙인 모습"""
        v,j = (self.v if v is None else v),(self.joint if joint is None else joint)
        q = nod(v,self.neck(),bend[1]*j[:,2])
        return nod(q,HIP,TILT*(1-j[:,0])*(1-j[:,1])+bend[0]*j[:,1])

    def reach_down(self):
        """부리가 바닥에 닿게 몸통과 고개를 숙이는 각도. 가슴이나 식빵이 바닥에 박히지 않는 만큼만 몸통을 숙인다."""
        tip = np.array([self.row['beak']])
        one = np.array([[0,1.,1.,1.]])
        belly = self.joint[:,0]<.02
        for first in np.arange(.95,.40,-.05):
            nods = np.arange(-.1,1.25,.02)
            heights = np.array([self.peck((first,b),tip,one)[0,1] for b in nods])
            second = nods[np.argmin(abs(heights-.012))]
            low = self.peck((first,second))[belly,1].min()
            if low>-.004 and abs(heights-.012).min()<.05:
                break
        self.reach = -self.peck((first,second),tip,one)[0,2]
        self.lowest = low
        return first,second

    def fly(self, v, joint, stroke):
        """날 때: 다리를 뒤로 접고, 몸을 눕히고, 고개는 앞을 본다"""
        lean = np.radians(self.row['lean'])
        q = nod(v,(self.row['hip']*1.2,FOOT),np.radians(78)*joint[:,0])
        q = nod(q,self.neck(),-lean*.85*joint[:,2])
        q = nod(q,HIP,np.full(len(v),lean))
        return q+[0,RISE[stroke],0]

    # ---------------------------------------------------------------- 날개
    def lend(self, poses, normals, f):
        """길비둘기의 날개를 이 품종의 어깨에 단다. poses = 접은 자세와 나는 세 자세 (몸통을 기준으로 한 자리)"""
        y,z,scale = self.row['wing']
        side = np.where(poses[0][:,0]>0,1.,-1.)
        near = (abs(self.v[:,1]-y)<.06)&(abs(self.v[:,2]-z)<.10)
        wide = np.array([np.quantile(self.v[near&(self.v[:,0]*s>0),0]*s,.75) for s in (1,-1)])
        root = np.stack([side*(np.where(side>0,wide[0],wide[1])-.085),np.full(len(side),y),np.full(len(side),z)],1)
        still = np.zeros((len(side),4))
        moves = []
        for stroke,p in zip(RISE,poses[1:]):
            q = root+(p-[0,.507,-.082]-side[:,None]*[.193,0,0])*scale
            moves.append(self.fly(q,still,stroke))
        lean = np.full(len(side),np.radians(self.row['lean']))
        return self.pack(root,moves),unit(nod(normals,(0,0),lean)),f

    def square_wings(self):
        """천사의 날개는 몸과 다른 쪽을 보고 달려 있다. 등을 가운데 두고 돌려 좌우가 같게 한다."""
        c,v = self.paints(),self.v
        white = (np.ptp(c,axis=1)<.12)&(c.min(1)>.45)&(v[:,1]>.45)
        e = np.concatenate([self.bf[:,[0,1]],self.bf[:,[1,2]],self.bf[:,[2,0]]])
        self.roots = {}
        for side,at,way in ((1,(.192,.508,-.051),(.69,.677,-.256)),(-1,(-.044,.508,.097),(-.528,.684,.502))):
            d = (v-at)@unit(np.array(way))
            far = np.linalg.norm(v-at-d[:,None]*unit(np.array(way)),axis=1)
            on = white&(d>-.03)&(far<.28)
            kind = self.islands(e,on)
            on &= kind==np.bincount(kind[on]).argmax()  # 몸에도 흰 깃이 있다. 가장 큰 덩어리가 날개다
            kind = self.islands(e,~on)
            on |= kind!=np.bincount(kind[~on]).argmax() # 날개 속 그늘진 점까지 채운다
            self.own = np.maximum(self.own,ramp(-.02,.08,d)*on)
            self.roots[side] = np.array(at)
        middle = (self.roots[1]+self.roots[-1])*.5
        turn = np.radians(-32.)
        shift = -middle*[1,0,0]                     # 두 날개의 한가운데가 몸보다 오른쪽에 치우쳐 있다
        moved = spin(v,middle[[0,2]],turn)+shift
        self.v = v+(moved-v)*self.own[:,None]
        for side in self.roots:
            self.roots[side] = spin(self.roots[side][None],middle[[0,2]],turn)[0]+shift
        self.normals = self.smooth(self.v,self.bf)

    def flap_own(self):
        """등에 달린 날개를 뿌리에서 젓는다. 선 모습에서 이미 43도쯤 들려 있다."""
        still = np.zeros_like(self.joint)
        for k,(stroke,angle) in enumerate(dict(up=22.,down=-72.,spread=-34.).items()):
            for side,root in self.roots.items():
                on = (self.own>0)&(self.v[:,0]*side>0)
                q = roll(self.v[on],root[:2],np.radians(angle)*side)
                q = self.fly(q,still[on],stroke)
                w = self.own[on,None]
                self.moves[k][on] = self.moves[k][on]*(1-w)+q*w

    # ---------------------------------------------------------------- 색
    def palette(self):
        """빌려 온 날개에 입힐 색: 옆구리에 접혀 그려진 날개를 편 날개로 옮긴다"""
        if not self.wings:
            return
        self.flanks = {}
        z1,y1,z2,y2,self.across = self.row['flank']
        self.mid,self.long = np.array([(z1+z2)*.5,(y1+y2)*.5]),np.hypot(z2-z1,y2-y1)
        self.along = np.array([z2-z1,y2-y1])/self.long
        a,b,c = (self.v[self.bf[:,k]] for k in range(3))
        flat = -np.cross(b-a,c-a)
        area = np.linalg.norm(flat,axis=1)
        flat = unit(flat)
        rng = np.random.default_rng(7)
        ids = rng.choice(len(area),160_000,p=area/area.sum())
        u,w = rng.random((2,len(ids)))
        over = u+w>1
        u[over],w[over] = 1-u[over],1-w[over]
        part = np.stack([1-u-w,u,w],1)
        spot = (self.v[self.bf[ids]]*part[:,:,None]).sum(1)
        tone = self.pick((self.buv[ids]*part[:,:,None]).sum(1))
        for side in (1,-1):
            on = (flat[ids,0]*side>.35)&(spot[:,0]*side>.06)&(self.joint[self.bf[ids,0],2]<.1)&(spot[:,1]>self.row['hip'])
            if self.name=='emperor':
                on &= (tone[:,1]-tone[:,2]>.2)         # 망토가 아니라 황금 깃
            self.flanks[side] = (cKDTree(spot[on][:,[2,1]]),tone[on])

    def colour(self, ids, bary):
        """겉면의 점마다의 색"""
        out = np.zeros((len(ids),3))
        body = ids<self.nf
        out[body] = self.pick((self.buv[ids[body]]*bary[body][:,:,None]).sum(1))
        if (~body).any():
            w = self.f[ids[~body]]-self.nb
            spot = (self.fold[w]*bary[~body][:,:,None]).sum(1)
            zy = spot[:,[2,1]]-[.086,.372]
            axis = np.array([.809,-.588])
            side_axis = np.array([.588,.809])
            a,b = zy@axis/.563,zy@side_axis/.284
            to = self.mid+np.outer(a*self.long,self.along)+np.outer(b*self.across,[-self.along[1],self.along[0]])
            tone = np.zeros((len(to),3))
            for side in (1,-1):
                on = spot[:,0]*side>0
                tree,shades = self.flanks[side]
                tone[on] = shades[tree.query(to[on],k=6)[1]].mean(1)
            out[~body] = tone
        return out

    # ---------------------------------------------------------------- 줄일 때 아낄 자리
    def is_face(self, spot):
        if self.eyes:
            middle = (self.eyes[0]+self.eyes[1])*.5
        else:
            middle = np.array([0,.80,-.44])
        return (np.linalg.norm((spot-middle)*[.75,1,1],axis=1)<.17)&(spot[:,2]<middle[2]+.10)

    def care(self):
        middle = self.v[self.bf].mean(1)
        leg = self.joint[self.bf,0].max(1)
        out = np.where(self.is_face(middle),1.,0.)
        out[leg>.05] = 1.
        out[(leg>.3)&(middle[:,1]>self.row['hip']*.45)] = 5.
        for eye in self.eyes:
            out[np.linalg.norm(middle-eye,axis=1)<.07] = 2.5
        out[np.linalg.norm(middle-np.array(self.row['beak'])-[0,0,.03],axis=1)<.085] = 3.
        out[self.look[self.bf].max(1)>1.5] = 2.             # 천사의 고리
        if self.name=='hiphop':                             # 선글라스
            out[(middle[:,1]>.755)&(middle[:,1]<.93)&(self.paints()[self.bf].mean(1).max(1)<.24)] = 2.5
        if self.name in ('crowned','emperor'):              # 볏과 왕관
            out[middle[:,1]>.80] = 1.6
        return np.concatenate([out,np.zeros(len(self.f)-self.nf)])

    def worn(self):
        """꼭짓점마다 함께 적을 값: 날개, 관절 넷, 반짝이는 정도"""
        more = len(self.x)-self.nb
        gold = 1. if self.name=='emperor' else 0.
        return [self.wing]+[np.concatenate([self.joint[:,k],np.zeros(more)]) for k in range(4)]+[np.concatenate([self.look,np.full(more,gold)])]

    def assemble(self, level, x, f):
        """줄인 몸에 빌려 온 날개를 붙인다 → 자리, 면, 점마다의 조각 번호, 합쳐진 조각"""
        piece = np.zeros(len(x),int)
        if not self.wings:
            return x,f,piece,[]
        pick = self.levels[level]['wing']
        w,_,wf = self.wings[pick]
        side = 1+(self.lent[pick][0][0][:,0]>0)
        return np.concatenate([x,w]),np.concatenate([f,wf+len(x)]),np.concatenate([piece,side]),[]

    def notes(self):
        """셰이더와 게임이 읽을 값"""
        y,z = self.neck()
        head = self.v[self.joint[:,2]>.5]
        return dict(hip=list(HIP),neck=[y,z],bend=list(map(float,self.bend)),tilt=TILT,gait=list(GAIT),sink=float(self.row['hip']*.9),
            reach=float(self.reach),girth=float(np.quantile(abs(self.v[(self.v[:,1]<.75)&(self.own<.01),0]),.97)),hat=list(self.row['hat']),crown=float(head[:,1].max()))
