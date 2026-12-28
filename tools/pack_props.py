"""기획 쪽에 온 광장 소품을 게임에 넣을 꼴로 싼다.  python3 tools/pack_props.py [이름 …]

docs/models/props/prop_*.glb  →  assets/models/park/park_<이름>.glb
  1  바로 세운다. 받은 모델은 위에서 보면 11~17도 돌아가 있고, 정류장은 2도 남짓 기울어 있다.
     넓은 면들이 가리키는 직각의 세 방향을 재서 똑바로 돌린다. 앞은 +Z, 위는 +Y, 원점은 바닥 한가운데다 (광장 소품의 규칙).
  2  색 그림만 줄여 담는다. 게임이 쓰지 않는 요철과 광택 그림은 뺀다.
  3  판판해야 할 면의 법선을 똑바로 맞춘다. 살짝 우그러진 판이 삼각형마다 다르게 밝아 보이지 않는다.
  4  정류장의 유리는 불투명하게 칠해져 있다. 떼어 내고 비치는 판("Glass")을 끼운다.
     분수대는 말라 있다. 수반과 두 접시의 안쪽 벽에 딱 맞는 물낯("Pool")을 넣는다. 떨어지는 물은 scripts/plaza_fountain.gd가 그린다.
     쓰레기통과 정류장은 색이 번지거나 낙서처럼 뭉개진 면이 있어 고쳐 칠한다.
새 소품이 오면 PROPS에 한 줄을 더하고 돌린다 (몇 초). tests/v5_assets.gd가 낡은 것이 있는지 본다.
NumPy와 Pillow가 필요하다."""
import concurrent.futures, json, sys
import numpy as np
from PIL import Image
import pack_gear as gear

FROM = gear.ROOT/'docs/models/props'
OUT = gear.ROOT/'assets/models/park'
NOTE = OUT/'packed.json'             # 받은 파일 → 게임의 이름과 md5
FLAT = np.cos(np.radians(12))        # 세 축에서 이만큼 안쪽을 보는 면은 판판한 면으로 친다
DARK = (27,30,38)                    # 광장에서 가장 어두운 색. 새까만 구멍은 여기까지 밝힌다

def slopes(m):
    """삼각형마다 보는 쪽, 넓이, 한가운데"""
    a,b,c = (m.p[m.f[:,k]] for k in range(3))
    way = np.cross(b-a,c-a)
    long = np.linalg.norm(way,axis=1)
    return way/np.maximum(long,1e-12)[:,None],long/2,(a+b+c)/3

# --------------------------------------------------------------------------- 바로 세우기
def upright(m):
    """받은 모델 → 바로 선 모델의 회전. 옆면의 방향을 90도마다 접어 가장 넓은 쪽을 찾고, 세 축에 7도 안으로 드는 면들이
    축에 가장 잘 맞는 회전을 거듭 구한다. 앞은 -Z에서 45도 안쪽에 있다고 본다."""
    way,size,_ = slopes(m)
    side = abs(way[:,1])<.25
    fold = (np.degrees(np.arctan2(way[side,0],way[side,2]))+45)%90-45
    count,edge = np.histogram(fold,360,(-45,45),weights=size[side])
    count = np.convolve(np.r_[count[-8:],count,count[:8]],np.hanning(9),'same')[8:-8]
    k = count.argmax()
    t = np.radians((edge[k]+edge[k+1])/2)
    turn = np.array([[np.cos(t),0,-np.sin(t)],[0,1,0],[np.sin(t),0,np.cos(t)]])
    for _ in range(30):
        now = way@turn.T
        goal = np.where(abs(now)>np.cos(np.radians(7)),np.sign(now),0)
        u,_,v = np.linalg.svd((way*(size*goal.any(1))[:,None]).T@goal)
        turn = v.T@np.diag([1,1,np.sign(np.linalg.det(v.T@u.T))])@u.T
    return turn

def flatten(m):
    m.n = np.where((abs(m.n)>FLAT).any(1)[:,None],np.where(abs(m.n)>FLAT,np.sign(m.n),0),m.n)

# --------------------------------------------------------------------------- 색으로 고르고 고쳐 칠하기
def paint_of(m, n=6):
    """삼각형마다 고르게 짚은 여러 점의 색상 · 채도 · 밝기. 한가운데 한 점만 보면 이웃 색이 번진 면을 잘못 고른다."""
    w = np.array([(i,j,n-i-j) for i in range(n+1) for j in range(n+1-i)],float)+.35
    w /= w.sum(1)[:,None]
    side = m.art.width
    at = np.clip((np.einsum('sk,fkx->fsx',w,m.uv[m.f])%1*side).astype(int),0,side-1)
    return np.moveaxis((np.asarray(m.art.convert('HSV'),float)/255)[at[...,1],at[...,0]],-1,0)

def loosen(m, faces):
    """faces의 점을 이웃과 나누어 쓰지 않게 따로 뗀다. 돌려주는 것은 새 점의 번호"""
    old = m.f[faces].ravel()
    new = np.arange(len(old))+len(m.p)
    m.f[faces] = new.reshape(-1,3)
    m.p,m.n,m.uv = (np.concatenate([a,a[old]]) for a in (m.p,m.n,m.uv))
    return new

def recolor(m, faces, like):
    """faces를 like의 면들 가운데 밝기가 한가운데인 한 점의 색으로 칠한다. 얼룩이 번진 면을 지울 때 쓴다."""
    like = np.flatnonzero(like)
    spot = m.uv[m.f[like[np.argsort(m.val[like])[len(like)//2]]]].mean(0)
    new = loosen(m,faces)
    m.uv[new] = spot

# --------------------------------------------------------------------------- 소품마다 다른 것
def whole(m):
    return [('Body',gear.ZERO,m.f,{})]

def bins(m):
    """초록이 번진 남색 뚜껑을 남색으로 칠하고, 낙서처럼 뭉개진 왼쪽과 뒤의 판에는 깨끗한 오른쪽 판의 그림을 입힌다."""
    way,size,mid = slopes(m)
    x,y = mid[:,0],mid[:,1]
    hue,sat,val = paint_of(m)
    green = ((hue>.2)&(hue<.48)&(sat>.2)).mean(1)>.02
    navy = ((hue>.5)&(hue<.72)&(val>.2)&(val<.6)).mean(1)>.95
    lid = (x>.02)&(y>.68)
    recolor(m,lid&green,lid&navy)
    body = y<.68
    clean = np.flatnonzero(body&(way[:,0]>.95)&(x>.42))
    part = clean[[size[clean].argmax()]]                # 가장 큰 면과 같은 그림 조각에 드는 면만 남긴다
    for _ in range(6):
        at = np.unique(m.f[part])
        fit = np.linalg.lstsq(np.c_[m.p[at][:,[2,1]],np.ones(len(at))],m.uv[at],rcond=None)[0]
        near = np.concatenate([m.p[m.f[clean]][:,:,[2,1]],np.ones((len(clean),3,1))],2)@fit
        part = clean[abs(near-m.uv[m.f[clean]]).max((1,2))<.006]
    (back,_),(front,_) = m.p[np.unique(m.f[part])][:,[2,1]].min(0),m.p[np.unique(m.f[part])][:,[2,1]].max(0)
    for deep,along,(low,high) in ((0,2,(back,front)),(2,0,(-.476,.476))):
        edge = m.p[:,deep].min()
        inner = (abs(mid[:,along])<high-.03)&(y>.04)&(y<.64)&(mid[:,deep]<edge+.05)      # 판 안쪽은 우그러진 주름까지
        new = loosen(m,body&((way[:,deep]<-.95)&(mid[:,deep]<edge+.08)|inner))
        u = np.clip((m.p[new][:,along]-low)/(high-low),0,1)*(front-back)+back
        m.uv[new] = np.c_[u,np.clip(m.p[new][:,1],.012,.635),np.ones(len(new))]@fit
        m.n[new] = -np.eye(3)[deep]
    return whole(m)

def shelter(m):
    """유리를 비치는 판으로 바꾸고, 유리와 의자의 색이 번진 틀을 고쳐 칠한다."""
    way,size,(x,y,z) = *slopes(m)[:2],slopes(m)[2].T
    hue,sat,val = paint_of(m)
    sky = ((hue>.40)&(hue<.64)&(val>.45)).mean(1)>.5
    wood = ((hue<.13)&(sat>.4)&(val>.25)).mean(1)>.6
    dark = (val<.40).mean(1)>.6
    left,right,back = (x>-1.5)&(x<-1.3),(x>1.2)&(x<1.4),(z>-.84)&(z<-.62)
    wall = (y>.2)&(y<2.2)&(left|right|back)
    glass = wall&sky
    seat = (abs(x+.05)<1.)&(y>.28)&(y<.6)&(z>-.66)&(z<-.05)
    stain = ((hue<.16)&(sat>.3)&(val>.2)|(val>.46)).any(1)
    recolor(m,wall&~sky&~wood&(~dark|stain),dark&~stain)
    recolor(m,seat&~wall&~wood&~dark&(y>.42),wood)
    recolor(m,seat&~wall&~wood&~dark&(y<=.42),dark)
    keep = m.f[~glass]
    points,faces,uv = [],[],[]
    for pane in (glass&left,glass&right,glass&back&(x<-.45),glass&back&(abs(x)<.44),glass&back&(x>.44)):
        across = 2 if pane is None or (pane&(left|right)).sum()>(pane&back).sum() else 0        # 판이 뻗은 쪽
        deep = 2-across
        flat = pane&(abs(way[:,deep])>.9)
        fit = np.stack([np.ones(flat.sum()),slopes(m)[2][flat][:,across],y[flat]],1)
        plane = np.linalg.lstsq(fit*np.sqrt(size[flat])[:,None],slopes(m)[2][flat][:,deep]*np.sqrt(size[flat]),rcond=None)[0]
        corners = m.p[np.unique(m.f[flat])]
        (a,b),(low,high) = np.quantile(corners[:,across],[.02,.98]),np.quantile(corners[:,1],[.02,.98])
        for u,v in ((a-.012,low-.012),(b+.012,low-.012),(b+.012,high+.012),(a-.012,high+.012)):
            p = np.zeros(3)
            p[across],p[1],p[deep] = u,v,plane@(1,u,v)
            points.append(p)
            uv.append((u+z[flat].mean()*.7+x[flat].mean()*.3,v))
        faces += [(len(points)-4,len(points)-3,len(points)-2),(len(points)-4,len(points)-2,len(points)-1)]
    return [('Body',gear.ZERO,keep,{}),('Glass',gear.ZERO,add(m,points,faces,uv),{})]

def add(m, points, faces, uv):
    """점마다 uv가 다른 면을 보탠다."""
    start = len(m.p)
    out = m.add(points,faces,(0,0))
    m.uv[start:] = uv
    return out

## 물낯의 높이와, 그 높이에서 안쪽 벽이 있는 반지름의 범위. 수반 · 가운데 접시 · 위 접시
POOLS = [(.47,1.2,1.6),(1.445,.45,.65),(1.975,.2,.34)]
def fountain(m, rays=48):
    """물낯은 벽까지의 거리를 방향마다 재서 벽 속으로 2cm 들어가게 한다. UV는 벽이 1인 둥근 자리이고,
    몇 번째 물낯인지는 UV.x에 4를 곱해 더해 둔다. 수반 바닥의 뚫린 구멍 밑에는 돌판을 깐다."""
    way,_,mid = slopes(m)
    a,b,c = (m.p[m.f[:,k]] for k in range(3))
    stone = (way[:,1]>.9)&(mid[:,1]<.25)&(np.hypot(mid[:,0],mid[:,2])<1.3)&(np.hypot(mid[:,0],mid[:,2])>.7)
    turn = np.linspace(0,2*np.pi,rays,endpoint=False)
    floor = np.concatenate([[(0,.205,0)],np.stack([1.42*np.cos(turn),np.full(rays,.205),1.42*np.sin(turn)],1)])
    fan = [(0,(k+1)%rays+1,k+1) for k in range(rays)]
    plate = m.add(floor,fan,m.uv[m.f[np.flatnonzero(stone)[np.argsort(m.val[stone])[stone.sum()//2]]]].mean(0))
    points,faces,uv = [],[],[]
    for number,(high,near,far) in enumerate(POOLS):
        reach = np.full(rays,np.nan)
        for k,t in enumerate(turn):
            ahead = np.array([np.cos(t),0,np.sin(t)])
            p = np.cross(ahead,c-a)                       # 축에서 옆으로 쏜 빛줄기와 삼각형이 만나는 곳
            det = (p*(b-a)).sum(1)
            ok = abs(det)>1e-12
            s = np.array([0,high,0])-a
            q = np.cross(s,b-a)
            with np.errstate(divide='ignore',invalid='ignore'):
                u,v,r = (s*p).sum(1)/det,q@ahead/det,(q*(c-a)).sum(1)/det
            hit = r[ok&(u>=0)&(v>=0)&(u+v<=1)&(r>near)&(r<far)&(way@ahead<-.2)]
            if len(hit): reach[k] = hit.min()
        gap = np.isnan(reach)
        reach[gap] = np.interp(np.flatnonzero(gap),np.flatnonzero(~gap),reach[~gap],period=rays)
        start = len(points)
        points += [(0,high,0),*((np.cos(t)*(r+.02),high,np.sin(t)*(r+.02)) for t,r in zip(turn,reach))]
        uv += [(4*number,0),*((np.cos(t)*(r+.02)/r+4*number,np.sin(t)*(r+.02)/r) for t,r in zip(turn,reach))]
        faces += [tuple(start+i for i in tri) for tri in fan]
        print(f'  물낯 {number}: 높이 {high}, 벽까지 {reach.min():.3f} ~ {reach.max():.3f}, 못 잰 방향 {gap.sum()}')
    return [('Body',gear.ZERO,np.concatenate([m.f,plate]),{}),('Pool',gear.ZERO,add(m,points,faces,uv),{})]

## 받은 파일 → 게임의 이름, 손보는 법. round는 둥글어서 돌아간 각도를 따지지 않는 것, art는 색 그림의 한 변
PROPS = {
    'prop_vending': dict(id='vending'),
    'prop_trashcan': dict(id='trash_bin',cut=bins),
    'prop_postbox': dict(id='mailbox'),
    'prop_nopigeon_sign': dict(id='nopigeon_sign'),
    'prop_fountain': dict(id='fountain',cut=fountain,round=True),
    'prop_busstop': dict(id='bus_stop',cut=shelter),
}

def pack(name):
    row = PROPS[name]
    gear.SIDE = row.get('art',1024)
    m = gear.Model(FROM/(name+'.glb'),np.eye(3))
    m.art = Image.fromarray(np.maximum(np.asarray(m.art),DARK).astype(np.uint8))
    turn = np.eye(3) if row.get('round') else upright(m)
    front = np.degrees(np.arctan2(-turn[2,0],turn[2,2]))
    tilt = np.degrees(np.arccos(turn[1,1]))
    turn = np.diag([-1,1,-1])@turn                      # 앞을 +Z로
    m.p,m.n = m.p@turn.T,m.n@turn.T
    low,high = m.p.min(0),m.p.max(0)
    m.shift(np.array([(low[0]+high[0])/2,low[1],(low[2]+high[2])/2]))
    if not row.get('round'):
        flatten(m)
    parts = row.get('cut',whole)(m)
    to = OUT/f"park_{row['id']}.glb"
    gear.write(to,m,parts)
    size = high-low
    return (f"{name} → {to.name}: {(FROM/(name+'.glb')).stat().st_size/1e6:.1f}MB → {to.stat().st_size/1e6:.1f}MB, 앞을 {front:+.1f}도 · 기울기를 {tilt:.1f}도 바로잡음, "
        f"너비 {size[0]:.2f} · 높이 {size[1]:.3f} · 깊이 {size[2]:.2f}m, "+', '.join(f'{part} 면 {len(faces)}' for part,_,faces,_ in parts))

def main():
    note = json.loads(NOTE.read_text()) if sys.argv[1:] and NOTE.exists() else {}
    names = sys.argv[1:] or list(PROPS)
    with concurrent.futures.ProcessPoolExecutor(3) as pool:
        for name,line in zip(names,pool.map(pack,names)):
            note[name] = dict(id=PROPS[name]['id'],source=gear.md5(FROM/(name+'.glb')))
            print(line)
    NOTE.write_text(json.dumps(dict(sorted(note.items())),indent=1)+'\n')

if __name__=='__main__':
    main()
