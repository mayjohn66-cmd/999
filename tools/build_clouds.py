#!/usr/bin/env python3
"""하늘에 흐르는 로우폴리 구름 (assets/models/park/sky_clouds.glb).

머리 위에 넓게 펼친 한 장을 가로세로 1인 조각으로 짠 것이다. 사방으로 이어지고, scripts/clouds.gdshader가 하늘에 펼친다.
점의 UV.x는 구름의 두께로, 고르게 펴 두어서 "두께 > 1-c"인 곳이 하늘의 거의 c만큼이다. UV.y는 면이 햇빛을 받은 정도다.
  Fair  맑은 날(cover가 FAIR 아래)에 보일 수 있는 면
  Rest  흐린 날에만 보이는 나머지 면

    python3 tools/build_clouds.py
"""
import pathlib
import numpy as np
from scipy.spatial import Delaunay
import glb_kit as glb

OUT = pathlib.Path(__file__).resolve().parent.parent/'assets/models/park/sky_clouds.glb'
FAIR = .30                      # scripts/plaza_sky.gd의 FAIR와 같다
FLAT = 1.25                     # 구름은 앞뒤로 조금 납작하다
SUN = np.array([-.47, .88])
rng = np.random.default_rng(47)


def gap(p, c):
    """사방으로 이어진 판에서 c에서 p까지. 납작한 만큼 펴서 잰다"""
    return ((np.asarray(p)-c+.5) % 1-.5)*(1., FLAT)


class Cloud:
    """뭉게구름 하나: 큰 공 둘레에 작은 공이 돋아 있다"""
    def __init__(self, at, size):
        self.at, self.size = np.asarray(at), size
        self.balls = [(np.zeros(2), .70*size)]
        turn, count = rng.random()*2*np.pi, 5 if size > .13 else 4 if size > .09 else 3
        for k in range(count):
            a, r = turn+(k+rng.uniform(-.16, .16))*2*np.pi/count, size*rng.uniform(.40, .54)
            self.balls.append(((size-r)*np.array([np.cos(a)*1.30, np.sin(a)*.92]), r))
        self.rim = []                                    # 겹친 공들의 바깥선: 공마다 여섯에서 여덟 모서리, 공과 공이 만나는 오목한 곳
        for i, (c, r) in enumerate(self.balls):
            n, start = 8 if r > .06 else 6, rng.random()*2*np.pi
            edge = [c+r*np.array([np.cos(a), np.sin(a)]) for a in start+(np.arange(n)+rng.uniform(-.12, .12, n))*2*np.pi/n]
            for d, q in self.balls[:i]:
                far = np.hypot(*(c-d))
                if abs(r-q) < far < r+q:
                    x = (far*far+q*q-r*r)/(2*far)
                    way = (c-d)/far
                    edge += [d+way*x+side*np.sqrt(q*q-x*x)*np.array([-way[1], way[0]]) for side in (-1, 1)]
            self.rim += [e for e in edge if all(np.hypot(*(e-d)) > .985*q for d, q in self.balls)]

    def reach(self, a):
        """가운데에서 a 쪽으로 테두리까지"""
        way, best = np.stack([np.cos(a), np.sin(a)], -1), 0.
        for c, r in self.balls:
            along = way @ c
            under = r*r-(c @ c-along**2)
            best = np.maximum(best, np.where(under > 0, along+np.sqrt(np.clip(under, 0, None)), 0))
        return best

    def scale(self, p):
        """p가 테두리에 걸리려면 구름을 몇 배로 키워야 하나. 이것이 두께라서, 날씨에 따라 어디를 잘라도 온전한 뭉게구름이다"""
        d = gap(p, self.at)
        return np.hypot(d[..., 0], d[..., 1])/self.reach(np.arctan2(d[..., 1], d[..., 0]))

    def rise(self, p, grown):
        """그늘을 줄 높이: 공 모양"""
        d = gap(p, self.at)/grown
        return grown*np.max([np.sqrt(np.clip(r*r-((d-c)**2).sum(-1), 0, None)) for c, r in self.balls], 0)


# 구름 일곱 점은 맑은 날 떨어져 있고, 흐려지면 함께 커져 서로 붙는다
RINGS = (1.08, 1.95)            # 테두리를 두는 배율: 맑은 날(cover .15)과 구름 사이로 갤 때(.50)의 바로 바깥
clouds = []
for size in (.165, .140, .118, .100, .085, .072, .060):
    free = lambda p: min([np.hypot(*gap(p, c.at))-1.5*c.size for c in clouds] or [0])
    clouds.append(Cloud(max(rng.random((900, 2)), key=free), size))

spots = []
def add(p, room):
    p = np.asarray(p) % 1
    if all(np.hypot(*((p-q+.5) % 1-.5)) > room for q in spots):
        spots.append(p)
for p in rng.random((6000, 2)):                       # 두 구름의 한가운데 골짜기. 없으면 가까운 구름끼리 실 같은 다리가 놓인다
    near = np.sort([c.scale(p) for c in clouds])
    if near[0] > 1.12*RINGS[0] and near[1]-near[0] < .05:
        add(p, .036)
for grown in RINGS:
    for c in clouds:
        for e in c.rim:
            at = c.at+grown*e/(1., FLAT)
            if min(o.scale(at) for o in clouds if o is not c) > grown-.04:
                add(at, .017*grown)
        for e, r in c.balls:
            add(c.at+e/(1., FLAT), .30*r)
for p in rng.random((9000, 2)):
    if min(c.scale(p) for c in clouds) > 1.12*RINGS[1]:
        add(p, .060)
spots = np.array(spots)

even = -np.min([c.scale(spots) for c in clouds], 0)
hill = np.max([.55*c.rise(spots, RINGS[0])+.45*c.rise(spots, RINGS[1]) for c in clouds], 0)+.012*sum(
    w*np.sin(2*np.pi*(spots @ np.array(k)+f)) for w, k, f in [(.5, (1, 2), .1), (.3, (3, -1), .4), (.2, (-2, 4), .7)])+rng.normal(0, .004, len(spots))

tiles = np.array([(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)])
every = np.concatenate([spots+t for t in tiles])
mesh = Delaunay(every)
middle = every[mesh.simplices].mean(1)
mine = mesh.simplices[((middle >= 0) & (middle < 1)).all(1)]
who = np.arange(len(every)) % len(spots)

# 두께를 고르게 편다: 넓이로 줄을 세운 자리가 곧 값이 될 때까지
grid = np.stack(np.meshgrid(*[(np.arange(320)+.5)/320]*2), -1).reshape(-1, 2)
where = mesh.find_simplex(grid)
part = mesh.transform[where]
two = np.einsum('nij,nj->ni', part[:, :2], grid-part[:, 2])
three = np.column_stack([two, 1-two.sum(1)])
corner = who[mesh.simplices[where]]
for _ in range(12):
    shown = np.sort((even[corner]*three).sum(1))
    even = np.interp(even, shown, np.linspace(0, 1, len(shown)))

uvs = {'Fair': [], 'Rest': []}
for tri in mine:
    p, h, v = every[tri], hill[who[tri]], even[who[tri]]
    a, b = p[1]-p[0], p[2]-p[0]
    if a[0]*b[1]-a[1]*b[0] > 0:
        tri, p, h, v = tri[::-1], p[::-1], h[::-1], v[::-1]
        a, b = p[1]-p[0], p[2]-p[0]
    slope = np.linalg.solve(np.array([a, b]), np.array([h[1]-h[0], h[2]-h[0]]))
    n = np.array([-slope[0], 1., -slope[1]])/np.sqrt(1+slope @ slope)
    light = float(np.clip(.54+1.0*(n[0]*SUN[0]+n[2]*SUN[1])+.6*(n[1]-.80)+rng.uniform(-.09, .09), 0, 1))
    name = 'Fair' if v.max() > 1-FAIR else 'Rest'
    glb.face(name, [(q[0], 0., q[1]) for q in p], (255, 255, 255))
    uvs[name] += [(float(t), light) for t in v]
glb.export(OUT, uvs=uvs)
for c in (.12, .15, .22, .5):
    print('cover %.2f → 하늘의 %.2f' % (c, ((even[corner]*three).sum(1) > 1-c).mean()))
print(OUT.name, {k: len(v)//3 for k, v in uvs.items()}, '면', OUT.stat().st_size//1024, 'KB')
