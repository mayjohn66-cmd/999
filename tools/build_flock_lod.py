"""멀리 있는 새의 모델을 원래 모델에서 굽는다.  python3 tools/build_flock_lod.py [--work 폴더] [종 …]

가까운 새(ToonFactory.flock_mesh)를 그대로 읽어 면만 줄인다. 손으로 따로 빚은 모델은 없다.
새 모델이나 그림을 바꾸면 다시 돌린다 (네 종에 1분쯤, tests/v5_assets.gd가 낡았는지 본다).
  1  선 자세와 나는 세 자세(날개를 든 · 내린 · 편)를 한 점의 12차원 자리로 묶어 모서리를 하나씩 합친다.
     그래서 서 있을 때도 날 때도 윤곽이 원래 모델과 같다. 가려진 면이 먼저 줄어든다.
     줄인 뒤 원래 겉면과 어긋난 자리(가는 날개 끝, 꽁지)를 더 아끼면서 몇 번 되풀이해 가장 닮은 것을 고른다.
  2  면을 펼쳐 512 x 512 그림 한 장에 담고, 원래 모델의 가장 가까운 겉면에서 색을 옮겨 온다.
  3  assets/models/flock/<종>.res (면 0~3 = LEVELS의 차례)와 <종>.png로 적는다.
Godot 실행 파일은 GODOT로 바꿀 수 있다. NumPy, SciPy, Pillow가 필요하다."""
import os
os.environ.setdefault('OPENBLAS_NUM_THREADS','1')
import argparse
import hashlib
import heapq
import json
import pathlib
import shutil
import subprocess
import tempfile
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT/'assets/models/flock'
SPECIES = ['pigeon','sparrow','crow','seagull']
POSE = .4                       # 나는 자세의 무게 (선 자세 1)
SMALL = 130                     # 이보다 면이 적은 조각은 이웃과 합쳐도 된다 (비둘기의 깃)
EYES = dict(pigeon=(.114,.835,-.303),sparrow=(.172,.80,-.505),crow=(.133,.835,-.488),seagull=(.142,.835,-.485))
EYE = .08                       # 눈가의 반지름
NEAR = np.repeat([1.,2.5],[3,9])   # 가장 가까운 겉면을 찾을 때의 무게: 선 자세, 나는 자세
TURN = .07                      # 그리고 면의 방향
SIZE = 512
BEAK = 4.                       # 부리를 아끼는 정도 (얼굴 1)
DRIFT = .03                     # 이만큼 어긋난 자리는 다음 번에 두 배로 아낀다
## 면 수, 그림의 크기 비율, 다리와 얼굴을 아끼는 정도, 떨어진 조각끼리 붙이는 거리, 되풀이하는 횟수
LEVELS = [dict(faces=860,scale=1.,keep=2.5,reach=.012,rounds=1),
          dict(faces=320,scale=.52,keep=4.,reach=.07,rounds=4),
          dict(faces=150,scale=.30,keep=9.,reach=.11,rounds=4),
          dict(faces=110,scale=.2,keep=6.,reach=.11,rounds=4)]
VIEWS = 26
GRID = np.array([(i,j,9-i-j) for i in range(10) for j in range(10-i)])/9     # 면 위에 고르게 놓은 점


# --------------------------------------------------------------------------- 읽기
class Bird:
    def __init__(self, folder, name):
        blob = open(folder/f'{name}.bin','rb').read()
        n,m = np.frombuffer(blob,'<u4',2)
        at = 8

        def take(count, wide, kind='<f4'):
            nonlocal at
            a = np.frombuffer(blob,kind,count*wide,at).reshape(-1,wide)
            at += count*wide*4
            return a.astype(int if kind=='<i4' else float)
        rest,normal,uv,tone = take(n,3),take(n,3),take(n,2),take(n,4)[:,:3]
        ids = take(m//3,3,'<i4')
        moves = [take(n,3) for _ in range(3)]
        wing = take(n,1)[:,0]
        # 자리가 같은 점을 하나로 묶는다
        key = np.round(np.concatenate([rest]+moves,1),4)
        _,first,inv = np.unique(key,axis=0,return_index=True,return_inverse=True)
        self.x = np.concatenate([rest[first]]+[POSE*(rest[first]+w[first]) for w in moves],1)
        f = inv.reshape(-1)[ids]
        ok = (f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0])
        self.f,ids = f[ok],ids[ok]
        self.normal,self.uv,self.tone = normal[ids],uv[ids],tone[ids]
        self.wing = wing[first]                 # 날개 뼈에 붙은 정도. 고개를 돌릴 때 날개는 돌지 않는다
        # 호환 렌더러는 ALBEDO를 sRGB로 읽는다. 그림도 점 색도 셰이더에 들어가는 값 그대로 옮긴다.
        self.picture = np.asarray(Image.open(folder/f'{name}.png').convert('RGB'),float)/255


def pose(x, k):
    return x[...,3*k:3*k+3]/(1. if k==0 else POSE)


def cross(v, f):
    return np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])


# --------------------------------------------------------------------------- 겉면에 뿌린 점
def scatter(x, f, count, dense=1.):
    """면마다 넓이에 맞춰 고르게 점을 뿌린다 → 면 번호, 세 꼭짓점의 몫"""
    wide = np.maximum(*[np.linalg.norm(cross(pose(x,k),f),axis=1)*.5 for k in (0,3)])*dense
    each = np.maximum(3,np.ceil(wide/wide.sum()*count)).astype(int)
    ids = np.repeat(np.arange(len(f)),each)
    k = np.arange(len(ids))
    u,v = (.5+k*.7548776662)%1,(.5+k*.5698402910)%1
    flip = u+v>1
    u[flip],v[flip] = 1-u[flip],1-v[flip]
    return ids,np.stack([1-u-v,u,v],1)


def seen(x, f, ids, bary):
    """점마다 네 자세에서 보이는 방향의 몫"""
    k = np.arange(VIEWS)+.5
    up = 1-2*k/VIEWS
    r = np.sqrt(1-up*up)
    around = np.stack([r*np.cos(k*2.39996323),up,r*np.sin(k*2.39996323)],1)
    cell = .0085
    out = []
    for p in range(4):
        v = pose(x,p)
        spot = (v[f[ids]]*bary[:,:,None]).sum(1)
        n = cross(v,f)
        n = (n/np.maximum(1e-12,np.linalg.norm(n,axis=1))[:,None])[ids]
        share = np.zeros(len(ids))
        used = 0
        for d in around:
            if p==0 and d[1]<-.3:
                continue                        # 서 있는 새의 배는 보이지 않는다
            used += 1
            a = np.cross([0,1,0] if abs(d[1])<.95 else [0,0,1.],d)
            a /= np.linalg.norm(a)
            b = np.cross(d,a)
            i = ((spot@a+2)/cell).astype(int)*600+((spot@b+2)/cell).astype(int)
            z = spot@d
            top = np.full(600*600,-9.)
            np.maximum.at(top,i,z)
            share += (z>top[i]-.014)&(n@d<-.02)     # 고도의 앞면은 시계 방향이라 법선이 뒤집혀 나온다
        out.append(share/used)
    return np.stack(out,1)


# --------------------------------------------------------------------------- 줄이기
def islands(f, count):
    """이어진 조각마다 번호를 붙인다"""
    root = list(range(count))

    def top(v):
        while root[v]!=v:
            root[v] = root[root[v]]
            v = root[v]
        return v
    for a,b,c in f:
        root[top(b)] = top(a)
        root[top(c)] = top(a)
    return np.array([top(v) for v in range(count)])


def thin(x, f, weight, target, reach, edge=2.):
    """이차 오차가 가장 작은 모서리부터 합친다 (Garland-Heckbert, 12차원).
    따로 놓인 작은 깃은 reach보다 가까운 이웃 조각과 합쳐서 흩어지지 않고 날개 한 장이 되게 한다.
    → 자리, 면, 점마다 원래 조각의 번호, 합쳐진 조각의 짝"""
    x,n,m = x.copy(),x.shape[1],len(x)
    eye = np.eye(n)
    p = x[f[:,0]]
    e1 = x[f[:,1]]-p
    e1 /= np.maximum(1e-12,np.linalg.norm(e1,axis=1))[:,None]
    e2 = x[f[:,2]]-p
    e2 -= (e2*e1).sum(1)[:,None]*e1
    e2 /= np.maximum(1e-12,np.linalg.norm(e2,axis=1))[:,None]
    s,t = (p*e1).sum(1),(p*e2).sum(1)
    w = np.linalg.norm(cross(x[:,:3],f),axis=1)*.5*weight+1e-9
    qa = (eye[None]-e1[:,:,None]*e1[:,None,:]-e2[:,:,None]*e2[:,None,:])*w[:,None,None]
    qb = (s[:,None]*e1+t[:,None]*e2-p)*w[:,None]
    qc = ((p*p).sum(1)-s*s-t*t)*w
    A,B,C = np.zeros((m,n,n)),np.zeros((m,n)),np.zeros(m)
    for k in range(3):
        np.add.at(A,f[:,k],qa)
        np.add.at(B,f[:,k],qb)
        np.add.at(C,f[:,k],qc)
    faces = [tuple(map(int,i)) for i in f]
    alive = [True]*len(faces)
    count = len(faces)
    of = [set() for _ in range(m)]
    lines = {}
    for i,t3 in enumerate(faces):
        for v in t3:
            of[v].add(i)
        for a,b in ((t3[0],t3[1]),(t3[1],t3[2]),(t3[2],t3[0])):
            lines.setdefault((min(a,b),max(a,b)),[]).append(i)
    # 열린 가장자리는 그 선을 벗어나지 않게 붙든다
    for (a,b),fs in lines.items():
        if len(fs)==1:
            d = x[b]-x[a]
            size = np.linalg.norm(d)
            if size<1e-9:
                continue
            d /= size
            k,t0 = edge*size*size*weight[fs[0]],x[a]@d
            for v in (a,b):
                A[v] += (eye-np.outer(d,d))*k
                B[v] += (t0*d-x[a])*k
                C[v] += (x[a]@x[a]-t0*t0)*k
    stamp,dead,heap = [0]*m,[False]*m,[]

    def push(pairs):
        if not pairs:
            return
        a,b = np.array(pairs).T
        q,l,c = A[a]+A[b],B[a]+B[b],C[a]+C[b]
        xa,xb = x[a],x[b]
        mid,size = (xa+xb)*.5,np.linalg.norm(xa-xb,axis=1)
        soft = np.trace(q,axis1=1,axis2=2)/n*2e-3+1e-12
        best = np.linalg.solve(q+soft[:,None,None]*eye,(soft[:,None]*mid-l)[:,:,None])[:,:,0]
        far = np.linalg.norm(best-mid,axis=1)>1.2*size+1e-9
        best[far] = mid[far]
        cost = None
        for y in (best.copy(),xa,xb,mid):
            e = np.maximum(0,np.einsum('ij,ijk,ik->i',y,q,y)+2*(l*y).sum(1)+c)
            if cost is None:
                cost = e
            else:
                k = e<cost*.999
                cost = np.where(k,e,cost)
                best[k] = y[k]
        for (i,j),e,y in zip(pairs,cost+1e-9*size*size,best):
            heapq.heappush(heap,(float(e),i,j,stamp[i],stamp[j],y))

    def turned(v, other, y):
        """점을 옮기면 뒤집히거나 바늘처럼 되는 면이 있는가"""
        ids = np.array([faces[i] for i in of[v] if other not in faces[i]])
        if not len(ids):
            return False
        mine = ids==v
        for k in (0,3):
            a = pose(x[ids],k)
            b = a.copy()
            b[mine] = pose(y,k)
            na,nb = np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]),np.cross(b[:,1]-b[:,0],b[:,2]-b[:,0])
            la,lb = np.linalg.norm(na,axis=1),np.linalg.norm(nb,axis=1)
            if (((na*nb).sum(1)<.25*la*lb)&(la>1e-7)).any():
                return True
            if k==0:
                long = np.max([((b[:,(j+1)%3]-b[:,j])**2).sum(1) for j in range(3)],axis=0)
                if ((lb<.04*long)&(lb<.5*la)).any():
                    return True
        return False

    piece = islands(f,m)
    size_of = np.bincount(piece[f[:,0]],minlength=m)
    joined = []
    beside = [set() for _ in range(m)]
    for a,b in cKDTree(x).query_pairs(reach):
        if piece[a]!=piece[b] and min(size_of[piece[a]],size_of[piece[b]])<SMALL:
            beside[a].add(b)
            beside[b].add(a)
    pairs = list(lines)+[(a,b) for a in range(m) for b in beside[a] if a<b]
    for i in range(0,len(pairs),512):
        push(pairs[i:i+512])
    while count>target and heap:
        _,a,b,sa,sb,y = heapq.heappop(heap)
        if dead[a] or dead[b] or stamp[a]!=sa or stamp[b]!=sb or turned(a,b,y) or turned(b,a,y):
            continue
        if piece[a]!=piece[b]:
            joined.append((piece[a],piece[b]))
        x[a] = y
        A[a] += A[b]
        B[a] += B[b]
        C[a] += C[b]
        dead[b] = True
        stamp[a] += 1
        for i in list(of[b]):
            if a in faces[i]:
                alive[i] = False
                count -= 1
                for v in faces[i]:
                    of[v].discard(i)
            else:
                faces[i] = tuple(a if v==b else v for v in faces[i])
                of[a].add(i)
        of[b].clear()
        # 세 점도 앞면도 같은 면이 겹치면 하나만 남긴다. 등을 맞댄 면은 얇은 날개라서 둘 다 남긴다.
        met = set()
        for i in list(of[a]):
            t3 = faces[i]
            k = t3.index(min(t3))
            key = t3[k:]+t3[:k]
            if key in met:
                alive[i] = False
                count -= 1
                for v in t3:
                    of[v].discard(i)
            met.add(key)
        for v in beside[b]:
            beside[v].discard(b)
            if v!=a:
                beside[v].add(a)
                beside[a].add(v)
        near = ({v for i in of[a] for v in faces[i]}|beside[a])-{a}
        push([(min(a,v),max(a,v)) for v in near])
    left = np.array([t3 for t3,l in zip(faces,alive) if l])
    ids,inv = np.unique(left,return_inverse=True)
    return x[ids],inv.reshape(-1,3),piece[ids],joined


# --------------------------------------------------------------------------- 펼치기
def unfold(x, f, scale, eyes):
    """비스듬하지 않은 이웃끼리 묶어 평면에 펼친다 → [(면들, 면마다 세 꼭짓점의 자리)]"""
    n0,n3 = cross(pose(x,0),f),cross(pose(x,3),f)
    a0,a3 = np.linalg.norm(n0,axis=1),np.linalg.norm(n3,axis=1)
    open_ = a3>2.2*a0                      # 날개를 펴야 드러나는 면은 편 자세로 펼친다
    n = np.where(open_[:,None],n3,n0)
    size = np.linalg.norm(n,axis=1)
    n = n/np.maximum(1e-12,size)[:,None]
    middle = pose(x,0)[f].mean(1)
    head = (middle[:,1]>.62)&(middle[:,2]<-.05)     # 얼굴은 크게 담아 눈동자가 뭉개지지 않게 한다
    kind = open_+2*head
    # 눈에 걸친 면은 한 조각으로 펼친다. 이음매가 눈동자를 지나가지 않는다.
    for k,(middle,view,_,_) in enumerate(eyes):
        dots = (pose(x,0)[f][:,None]*GRID[None,:,:,None]).sum(2)-middle
        dots = dots@view
        on = ((np.hypot(dots[...,1],dots[...,2])<EYE*.85)&(abs(dots[...,0])<EYE)).any(1)&(-n0@view[:,0]>.05*a0)
        kind[on],head[on],open_[on],n[on] = 4+k,True,False,unit(n0[on])
    beside = {}
    for i,t in enumerate(f):
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])):
            beside.setdefault((min(a,b),max(a,b)),[]).append(i)
    left = set(range(len(f)))
    out = []
    while left:
        seed = max(left,key=lambda i: size[i])
        left.discard(seed)
        group,facing,queue = [seed],n[seed]*size[seed],[]
        v = pose(x,3 if open_[seed] else 0)

        def reach(i):
            for a,b in ((f[i][0],f[i][1]),(f[i][1],f[i][2]),(f[i][2],f[i][0])):
                for j in beside[(min(a,b),max(a,b))]:
                    if j in left and kind[j]==kind[seed]:
                        queue.append(j)
        reach(seed)
        while queue:
            axis = facing/np.linalg.norm(facing)
            queue = [j for j in queue if j in left]
            if not queue:
                break
            j = max(queue,key=lambda i: n[i]@axis)
            if kind[seed]<4 and (n[j]@axis<.62 or n[j]@n[seed]<.45):
                break
            left.discard(j)
            group.append(j)
            facing = facing+n[j]*size[j]
            reach(j)
        axis = facing/np.linalg.norm(facing) if kind[seed]<4 else -eyes[kind[seed]-4][1][:,0]
        side = np.cross(axis,[0,1,0] if abs(axis[1])<.9 else [1,0,0.])
        side /= np.linalg.norm(side)
        flat = v[f[group]]@np.stack([side,np.cross(axis,side)],1)
        # 자리를 가장 적게 먹는 각도로 돌린다
        best = None
        for turn in np.linspace(0,np.pi/2,16,endpoint=False):
            c,s = np.cos(turn),np.sin(turn)
            q = flat@np.array([[c,-s],[s,c]])
            box = np.ptp(q.reshape(-1,2),axis=0)
            if best is None or box.prod()<best[0]:
                best = (box.prod(),q)
        q = best[1]-best[1].reshape(-1,2).min(0)
        out.append((group,q*scale*(2.4 if head[seed] else 1.)))
    return out


def arrange(boxes, gap):
    """윤곽선(skyline) 위에 큰 조각부터 쌓는다. 다 들어가면 자리를, 아니면 None을 돌려준다."""
    tall = np.zeros(SIZE,int)
    spots = [None]*len(boxes)
    for i in sorted(range(len(boxes)),key=lambda i: -max(boxes[i])*1000-min(boxes[i])):
        best = None
        for turn in (0,1):
            w,h = boxes[i][turn]+gap*2,boxes[i][1-turn]+gap*2
            if w>SIZE or h>SIZE:
                continue
            level = np.lib.stride_tricks.sliding_window_view(tall,w).max(1)
            at = int(np.argmin(level))
            if level[at]+h<=SIZE and (best is None or level[at]+h<best[0]):
                best = (level[at]+h,at,int(level[at]),turn,w)
        if best is None:
            return None
        top,at,y,turn,w = best
        tall[at:at+w] = top
        spots[i] = (at+gap,y+gap,turn)
    return spots


# --------------------------------------------------------------------------- 굽기
def unit(v):
    return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1))[...,None]


class Skin:
    """원래 모델의 겉면. 자리, 방향, 조각이 맞는 가장 가까운 점에서 색과 법선을 옮겨 온다."""
    def __init__(self, bird, name):
        x,f = bird.x,bird.f
        middle = pose(x,0)[f].mean(1)
        face = (middle[:,1]>.62)&(middle[:,2]<-.05)
        self.care = np.where((middle[:,1]<.21)|face,1.,0.)      # 줄일 때 아낄 자리: 발, 얼굴, 정강이, 눈
        shin = pose(x,0)[(x[:,1]>.055)&(x[:,1]<.105)]
        for one in (-1,1):                                      # 가는 정강이는 넓이가 작아 먼저 사라지려고 한다
            axis = shin[shin[:,0]*one>0].mean(0)
            self.care[(np.hypot(middle[:,0]-axis[0],middle[:,2]-axis[2])<.07)&(middle[:,1]>.03)&(middle[:,1]<.24)] = 6.
            self.care[np.linalg.norm(middle-np.array(EYES[name])*[one,1,1],axis=1)<.085] = 2.5
        beak = pose(x,0)[x[:,1]>.62]
        self.care[np.linalg.norm(middle-beak[beak[:,2].argmin()],axis=1)<.1] = BEAK
        ids,bary = scatter(x,f,170_000,np.where(face,4.,1.))
        look = seen(x,f,ids,bary)
        share = np.stack([np.bincount(ids,look[:,k],len(f)) for k in range(4)],1)/np.bincount(ids,minlength=len(f))[:,None]
        self.show = np.minimum(1,share[:,0]*2.6+share[:,1:].mean(1)*.8)
        uv = (bird.uv[ids]*bary[:,:,None]).sum(1)
        tone = (bird.tone[ids]*bary[:,:,None]).sum(1)
        printed = bird.uv[ids][:,0,0]>-1.5
        side = bird.picture.shape[0]
        at = np.clip((uv[printed]%1*side).astype(int),0,side-1)
        tone[printed] *= bird.picture[at[:,1],at[:,0]]
        outer = look.max(1)>0
        self.tone = tone[outer]
        self.facing = unit((bird.normal[ids]*bary[:,:,None]).sum(1))[outer]
        self.wing = (bird.wing[f[ids]]*bary).sum(1)[outer]
        self.look = (look[:,0]*3+look[:,1:].mean(1))[outer]
        self.spot = (x[f[ids]]*bary[:,:,None]).sum(1)[outer]
        self.piece = islands(f,len(x))[f[ids[outer],0]]
        # 눈은 줄어든 면이 어떻게 기울든 정면에서 본 그대로 옮긴다 → (한가운데, 앞 · 옆 · 위 방향, 원래 점의 나무와 번호)
        self.eyes = []
        for one in (-1,1):
            middle = np.array(EYES[name])*[one,1,1]
            near = np.linalg.norm(self.spot[:,:3]-middle,axis=1)
            axis = unit(self.facing[near<EYE].sum(0)[None])[0]
            side = unit(np.cross(axis,[0,1.,0])[None])[0]
            view = np.stack([axis,side,np.cross(side,axis)],1)
            own = np.nonzero((near<EYE*2)&(self.facing@axis>.2))[0]
            self.eyes.append((middle,view,cKDTree(((self.spot[own,:3]-middle)@view)[:,1:]),own))

    def index(self, joined):
        """합쳐진 조각끼리는 같은 조각으로 본다. 겹친 겉깃과 속깃, 접힌 날개와 몸통의 색이 섞이지 않는다."""
        top = {k: k for k in np.unique(self.piece)}

        def find(k):
            while top[k]!=k:
                k = top[k]
            return k
        for a,b in joined:
            top[find(a)] = find(b)
        self.family = np.vectorize(find)
        own = self.family(self.piece)
        self.tree = cKDTree(np.concatenate([self.spot*NEAR,self.facing*TURN,own[:,None]*9.],1))

    def ask(self, spot, facing, piece, k):
        return self.tree.query(np.concatenate([spot*NEAR,facing*TURN,self.family(piece)[:,None]*9.],1),k=k)

    def eye(self, spot, facing, dist, who):
        """눈가의 점은 눈의 정면에서 겹쳐 보이는 원래 점으로 바꾼다"""
        for middle,view,tree,own in self.eyes:
            at = (spot[:,:3]-middle)@view
            on = (np.hypot(at[:,1],at[:,2])<EYE)&(abs(at[:,0])<EYE)&(facing@view[:,0]>.05)
            if on.any():
                dist[on],near = tree.query(at[on,1:],k=dist.shape[1])
                who[on] = own[near]


def shrink(bird, skin, level):
    """한 단계를 만든다 → 자리, 면, 점마다의 조각 번호, 합쳐진 조각"""
    own,part = scatter(bird.x,bird.f,40_000)
    spot = (bird.x[bird.f[own]]*part[:,:,None]).sum(1)*NEAR
    # 가려진 면은 버리지 않고 가장 먼저 줄어들게 한다 (버리면 날개 뿌리에 검은 틈이 보인다)
    weight = first = (skin.show+.015)*np.maximum(1.,skin.care*level['keep'])
    best = None
    for _ in range(level['rounds']):
        goal = level['faces']
        for _ in range(3):
            x,f,piece,joined = thin(bird.x,bird.f,weight,goal,level['reach'])
            ids,bary = scatter(x,f,50_000)
            shown = np.bincount(ids,seen(x,f,ids,bary).sum(1),len(f))>0
            if shown.sum()>=level['faces']*.97:
                break
            goal += level['faces']-int(shown.sum())
        # 원래 겉면에서 얼마나 어긋났는지 잰다. 넓이가 작은 날개 끝은 이차 오차만으로는 잘려 나간다.
        off = cKDTree((x[f[ids]]*bary[:,:,None]).sum(1)*NEAR).query(spot)[0]
        score = np.sqrt(np.average(off*off,weights=first[own]))+.1*np.quantile(off[skin.show[own]>.1],.99)
        if (best is None or score<best[0]) and shown.sum()<=level['faces']*1.05:
            used,left = np.unique(f[shown],return_inverse=True)
            best = (score,x[used],left.reshape(-1,3),piece[used],joined)
        weight = weight*(1+(np.bincount(own,off,len(bird.f))/np.bincount(own,minlength=len(bird.f))/DRIFT)**2)
    return best[1:]


def paint(levels, skin):
    """모든 단계를 그림 한 장에 펼쳐 담고 색을 옮긴다 → 그림, 단계마다의 uv"""
    pieces = [(k,group,q) for k,(x,f,_,_) in enumerate(levels) for group,q in unfold(x,f,LEVELS[k]['scale'],skin.eyes)]
    lo,hi,fit = 40.,600.,None
    for _ in range(11):
        zoom = (lo+hi)*.5
        boxes = [tuple(np.ceil(np.ptp((q*zoom).reshape(-1,2),axis=0)).astype(int)+1) for _,_,q in pieces]
        spots = arrange(boxes,2)
        if spots:
            lo,fit = zoom,(zoom,spots)
        else:
            hi = zoom
    zoom,spots = fit
    sheet,filled = np.zeros((SIZE,SIZE,3)),np.zeros((SIZE,SIZE),bool)
    uvs = [np.zeros((len(f),3,2)) for _,f,_,_ in levels]
    grid = np.array([.25,.75])                  # 한 칸을 2 x 2로 나눠 굽는다
    grid = np.stack(np.meshgrid(grid,grid),-1)
    for k,(x,f,piece,joined) in enumerate(levels):
        skin.index(joined)
        n = -unit(cross(pose(x,0),f))
        cells,spot,facing,part = [],[],[],[]
        for (level,group,q),(px,py,turn) in zip(pieces,spots):
            if level!=k:
                continue
            q = (q[...,::-1] if turn else q)*zoom+[px,py]
            uvs[k][group] = q/SIZE
            low = np.maximum(np.floor(q.reshape(-1,2).min(0)).astype(int)-2,0)
            high = np.minimum(np.ceil(q.reshape(-1,2).max(0)).astype(int)+2,SIZE)
            cell = np.stack(np.meshgrid(np.arange(low[0],high[0]),np.arange(low[1],high[1])),-1).reshape(-1,2)
            dots = (cell[:,None,None,:]+grid[None]).reshape(-1,2)
            # 점마다 조각 안에서 가장 가까운 면의 몫을 구한다 (조금 바깥까지 이어서 칠한다)
            a,e1,e2 = q[:,0],q[:,1]-q[:,0],q[:,2]-q[:,0]
            det = e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0]
            det = np.where(abs(det)<1e-9,1e-9,det)
            d = dots[:,None]-a[None]
            u = (d[...,0]*e2[:,1]-d[...,1]*e2[:,0])/det
            v = (e1[:,0]*d[...,1]-e1[:,1]*d[...,0])/det
            w = np.stack([1-u-v,u,v],-1)
            tall = np.stack([abs(det)/np.maximum(1e-9,np.linalg.norm(q[:,(j+2)%3]-q[:,(j+1)%3],axis=1)) for j in range(3)],1)
            outside = np.maximum(0,(-w*tall[None])).max(-1)
            pick = outside.argmin(1)
            near = outside[np.arange(len(dots)),pick].reshape(-1,4).min(1)<2.2
            use = np.repeat(near,4)
            w = np.clip(w[np.arange(len(dots)),pick][use],-.6,1.6)
            on = np.array(group)[pick[use]]
            cells.append(cell[near])
            spot.append((x[f[on]]*(w/w.sum(1)[:,None])[:,:,None]).sum(1))
            facing.append(n[on])
            part.append(piece[f[on,0]])
        spot,facing = np.concatenate(spot),np.concatenate(facing)
        dist,who = skin.ask(spot,facing,np.concatenate(part),8)
        skin.eye(spot,facing,dist,who)
        ink = np.exp(-(dist/(dist[:,:1]+.0032))**2)*(skin.look[who]+.05)
        colour = (skin.tone[who]*ink[:,:,None]).sum(1)/ink.sum(1)[:,None]
        cx,cy = np.concatenate(cells).T
        sheet[cy,cx] = colour.reshape(-1,4,3).mean(1)
        filled[cy,cx] = True
    # 빈칸은 이웃 색으로 메워 작게 줄여도 새지 않게 한다
    while not filled.all():
        near,mix = np.zeros((SIZE,SIZE)),np.zeros((SIZE,SIZE,3))
        for ax,step in ((0,1),(0,-1),(1,1),(1,-1)):
            near += np.roll(filled,step,ax)
            mix += np.roll(sheet*filled[...,None],step,ax)
        new = (near>0)&~filled
        sheet[new] = mix[new]/near[new][:,None]
        filled |= new
    return sheet,uvs


def shade(x, f, piece, joined, skin):
    """꼭짓점마다 부드러운 법선과 날개에 붙은 정도를 원래 모델에서 얻는다"""
    skin.index(joined)
    n = -unit(cross(pose(x,0),f))
    corner = x[f]
    inside = (corner*.8+corner.mean(1)[:,None]*.2).reshape(-1,12)
    flat = np.repeat(n,3,0)
    _,who = skin.ask(inside,flat,piece[f].reshape(-1),20)
    near = skin.facing[who]
    wing = np.bincount(f.reshape(-1),skin.wing[who].mean(1),len(x))/np.maximum(1,np.bincount(f.reshape(-1),minlength=len(x)))
    fit = np.maximum(0,(near*flat[:,None]).sum(2)-.45)
    soft = unit((near*fit[...,None]).sum(1)+flat*1e-3)
    # 한 점에 모인 면끼리 각도가 비슷하면 같은 법선을 쓴다 (외곽선이 갈라지지 않는다)
    who = f.reshape(-1)
    order = np.argsort(who,kind='stable')
    for own in np.split(order,np.nonzero(np.diff(who[order]))[0]+1):
        rest = list(own)
        while rest:
            group = [i for i in rest if soft[i]@soft[rest[0]]>.5]
            soft[group] = unit(soft[group].sum(0)[None])
            rest = [i for i in rest if i not in group]
    return np.concatenate([soft,wing[f.reshape(-1),None]],1)


def bake(job):
    name,folder = job
    bird = Bird(folder,name)
    skin = Skin(bird,name)
    levels = [shrink(bird,skin,level) for level in LEVELS]
    sheet,uvs = paint(levels,skin)
    Image.fromarray((np.clip(sheet,0,1)*255+.5).astype('u1')).save(folder/f'{name}_sheet.png',optimize=True)
    with open(folder/f'{name}_lod.bin','wb') as out:
        np.array([len(levels)],'<u4').tofile(out)
        for (x,f,piece,joined),uv in zip(levels,uvs):
            whole = np.concatenate([x[f.reshape(-1)],shade(x,f,piece,joined,skin),uv.reshape(-1,2)],1)
            _,first,inv = np.unique(np.round(whole,5),axis=0,return_index=True,return_inverse=True)
            whole = whole[first]
            np.array([len(whole),f.size],'<u4').tofile(out)
            rest = whole[:,:3]
            for a in (rest,whole[:,12:15],whole[:,16:18],*[whole[:,3*k:3*k+3]/POSE-rest for k in (1,2,3)],whole[:,15]):
                a.astype('<f4').tofile(out)
            inv.reshape(-1).astype('<i4').tofile(out)
    return name,len(bird.f),[(len(level[1]),len(level[0])) for level in levels]


def godot(*args, **env):
    home = tempfile.mkdtemp()
    done = subprocess.run([os.environ.get('GODOT','godot'),'--headless','--path',str(ROOT),'-s','res://tools/flock_lod_io.gd','--',*map(str,args)],
        env={**os.environ,'HOME':home,**env},stdin=subprocess.DEVNULL,capture_output=True,text=True,timeout=120)
    shutil.rmtree(home,ignore_errors=True)
    if 'FLOCK_IO_OK' not in done.stdout:
        raise SystemExit(done.stdout[-2000:]+done.stderr[-2000:])


if __name__=='__main__':
    ask = argparse.ArgumentParser()
    ask.add_argument('--work',type=pathlib.Path,help='중간 파일을 남길 폴더')
    ask.add_argument('species',nargs='*',default=SPECIES)
    ask = ask.parse_args()
    work = ask.work or pathlib.Path(tempfile.mkdtemp())
    work.mkdir(parents=True,exist_ok=True)
    OUT.mkdir(parents=True,exist_ok=True)
    if not all((work/f'{s}.bin').exists() for s in ask.species):
        godot('dump',work,*ask.species)
    with Pool(4) as pool:
        for row in pool.imap_unordered(bake,[(s,work) for s in ask.species]):
            print(*row,flush=True)
    for s in ask.species:
        shutil.copy(work/f'{s}_sheet.png',OUT/f'{s}.png')
    godot('save',work,*ask.species)
    # 어느 모델에서 구웠는지 적어 둔다. 모델이 바뀌면 시험이 알려 준다.
    note = OUT/'sources.json'
    made = json.loads(note.read_text()) if note.exists() else {}
    made.update({s: hashlib.md5((ROOT/f'assets/models/{s}2_rig.glb').read_bytes()).hexdigest() for s in ask.species})
    note.write_text(json.dumps(made,indent='\t',sort_keys=True)+'\n')
    if not ask.work:
        shutil.rmtree(work)
