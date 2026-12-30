"""각지고 단색인 저폴리 물건을 빚는 붓. 물건은 이름 붙은 부품으로 나뉘고, 부품은 색마다 재질이 따로다 (GLB로 쓰는 일은 glb_kit.py의 export_parts).
광장 소품(build_props.py), 자동 살포기(build_gear.py), 벤치와 나무(park_detail.py)가 함께 쓴다. 단위는 m, +Y가 위다.
그늘은 굽지 않는다. 게임이 부품을 한 덩어리로 묶으면서 면이 빛을 받는 만큼 밝기를 준다 (scripts/low_poly.gd)."""
import hashlib
import json
from contextlib import contextmanager
from math import cos, sin, pi, radians, sqrt, tau
from pathlib import Path

import glb_kit as glb

SEEN = Path(__file__).with_name('facet_seen.json')
pieces = {}                          # 부품 이름 → 우리말 이름, 딸린 부품, 도는 쪽, 축의 자리, 면들
_part = None
_frame = (((1., 0., 0.), (0., 1., 0.), (0., 0., 1.)), (0., 0., 0.))


def seen(source):
    """생김새를 보고 빚은 원본(docs/models/props)의 도장을 남긴다. 기획에서 새 파일이 오면 tests/v5_assets.gd가 알려 준다."""
    rows = json.loads(SEEN.read_text()) if SEEN.exists() else {}
    rows[source] = hashlib.md5((SEEN.parent.parent/'docs/models/props'/f'{source}.glb').read_bytes()).hexdigest()
    SEEN.write_text(json.dumps(dict(sorted(rows.items())), indent=1)+'\n')


def make(build, path, ko, lit=False):
    """build()가 빚은 물건을 부품째 GLB로 쓴다. lit이면 스티커까지 빛을 받는다 (게임이 그때그때 그늘을 주는 살포기)."""
    pieces.clear()
    build()
    if lit:
        for piece in pieces.values():
            piece['faces'] = [(points, slope, c, 'paint' if kind == 'sticker' else kind, uv) for points, slope, c, kind, uv in piece['faces']]
    glb.export_parts(path, build.__name__, ko, pieces)


# --------------------------------------------------------------------------- 자리
@contextmanager
def part(name, ko='', axis=None):
    """이 안에서 만든 면은 이 이름의 부품이 된다. 안에서 또 쓰면 바깥 부품에 딸려 함께 움직인다.
    axis는 돌거나 미끄러지는 축의 자리(경첩, 바퀴의 가운데). 적지 않으면 부품의 한가운데다. at()으로 돌려 놓은 안에서 쓰면 축도 함께 돈다."""
    global _part
    pieces.setdefault(name, dict(ko=ko, up=_part, turn=_frame[0], axis=axis and place(axis), faces=[]))
    old, _part = _part, name
    yield
    _part = old


@contextmanager
def at(x=0., y=0., z=0., rx=0., ry=0., rz=0., size=1.):
    """이 안에서 만든 것을 돌리고(도, Z → X → Y 차례) 옮긴다. 겹쳐 쓸 수 있다."""
    global _frame
    a, b, c = radians(rx), radians(ry), radians(rz)
    turn = _mul(((cos(b), 0, sin(b)), (0, 1, 0), (-sin(b), 0, cos(b))),
                _mul(((1, 0, 0), (0, cos(a), -sin(a)), (0, sin(a), cos(a))), ((cos(c), -sin(c), 0), (sin(c), cos(c), 0), (0, 0, 1))))
    turn = tuple(tuple(v*size for v in row) for row in turn)
    old = _frame
    _frame = (_mul(old[0], turn), place((x, y, z)))
    yield
    _frame = old


def _mul(a, b):
    return tuple(tuple(sum(a[i][k]*b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def place(p):
    m, t = _frame
    return tuple(sum(m[i][k]*p[k] for k in range(3))+t[i] for i in range(3))


# --------------------------------------------------------------------------- 면
def slope(points):
    """면이 보는 쪽 (바깥에서 보아 반시계 방향으로 적은 점)"""
    n = [0., 0., 0.]
    for k in range(len(points)):
        a, b = points[k], points[(k+1) % len(points)]
        n[0] += (a[1]-b[1])*(a[2]+b[2])
        n[1] += (a[2]-b[2])*(a[0]+b[0])
        n[2] += (a[0]-b[0])*(a[1]+b[1])
    long = sqrt(sum(v*v for v in n)) or 1.
    return [v/long for v in n]


def _add(points, c, kind, uv=None):
    points = [place(p) for p in points]
    pieces[_part]['faces'].append((points, slope(points), c, kind, uv))


def face(points, c, k=1.):
    """한 색으로 칠한 면. k는 밝기"""
    _add(points, glb.scale(glb.rgb(c), k), 'paint')


def flat(points, c, k=1.):
    """빛을 받지 않는 그림 (스티커, 표시등)"""
    _add(points, glb.scale(glb.rgb(c), k), 'sticker')


def baked(points, c, k=1.):
    """그늘까지 미리 칠해 둔 면. 색을 재질이 아니라 점에 적는다"""
    _add(points, glb.scale(glb.rgb(c) if isinstance(c, str) else c, k), 'baked')


def baked_box(x, y, z, w, h, d, c):
    for points, color in glb.box_faces((x, y, z), (w, h, d), c):
        baked(points, color)


def clear(points, kind, uv=None):
    """게임이 따로 칠하는 투명한 면: 유리('glass'), 물낯('water')"""
    _add(points, (255, 255, 255), kind, uv)


# --------------------------------------------------------------------------- 윤곽: 평면의 점들 (반시계 방향)
def rect(w, h, e=0., x=0., y=0.):
    """모서리를 e만큼 깎은 네모. 얇은 판에서는 윤곽이 스스로 엇갈리지 않을 만큼만 깎는다."""
    a, b = w/2, h/2
    e = min(e, a*.9, b*.9)
    if e <= 0:
        return [(x-a, y-b), (x+a, y-b), (x+a, y+b), (x-a, y+b)]
    return [(x-a+e, y-b), (x+a-e, y-b), (x+a, y-b+e), (x+a, y+b-e), (x+a-e, y+b), (x-a+e, y+b), (x-a, y+b-e), (x-a, y-b+e)]


def ngon(r, n, phase=0., x=0., y=0., squash=1.):
    return [(x+r*cos(tau*(k+phase)/n), y+r*squash*sin(tau*(k+phase)/n)) for k in range(n)]


def lift(outline, h, axis='y'):
    """평면의 윤곽을 높이 h에 놓는다. 축이 y면 (x, z), z면 (x, y), x면 (z, y)로 읽는다."""
    if axis == 'y':
        return [(a, h, b) for a, b in outline]
    if axis == 'z':
        return [(a, b, h) for a, b in outline]
    return [(h, b, a) for a, b in outline]


# --------------------------------------------------------------------------- 덩어리
def loft(rings, c, caps=(True, True), inward=False, k=1., skip=(), cap=None):
    """점의 수가 같은 고리들을 차례로 이은 겉면. c는 색 하나, 또는 층마다 하나. skip은 뺄 옆면의 번호, cap은 (아래, 위) 마개의 색.
    어느 쪽이 바깥인지는 부피의 부호로 안다. inward면 안쪽을 보는 벽(구멍)이다."""
    n = len(rings[0])
    sides = [(b, i, [lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]]) for b, (lo, hi) in enumerate(zip(rings, rings[1:])) for i in range(n)]
    ends = [list(reversed(rings[0])), list(rings[-1])]
    volume = 0.
    for quad in [q for _, _, q in sides]+ends:
        o = quad[0]
        for u, v in zip(quad[1:], quad[2:]):
            volume += o[0]*(u[1]*v[2]-u[2]*v[1])-o[1]*(u[0]*v[2]-u[2]*v[0])+o[2]*(u[0]*v[1]-u[1]*v[0])
    turn = (volume < 0) != inward
    colors = c if isinstance(c, (list, tuple)) else [c]*(len(rings)-1)
    for b, i, quad in sides:
        if i in skip:
            continue
        clean = [p for j, p in enumerate(quad) if p != quad[j-1]]
        if len(clean) > 2:
            face(clean[::-1] if turn else clean, colors[b], k(b, i) if callable(k) else k)
    tint = cap or (colors[0], colors[-1])
    for end, on, color in zip(ends, caps, tint):
        if on and len(set(end)) > 2:
            face(end[::-1] if turn else end, color, 1. if callable(k) else k)


def slab(outline, lo, hi, c, axis='y', **more):
    """윤곽을 축을 따라 lo에서 hi까지 뽑은 기둥"""
    loft([lift(outline, lo, axis), lift(outline, hi, axis)], c, **more)


def block(x, y, z, w, h, d, c, edge=0., **more):
    """상자. edge만큼 옆 모서리와 윗모서리를 깎는다."""
    if edge <= 0:
        return slab(rect(w, d, 0., x, z), y-h/2, y+h/2, c, **more)
    side = rect(w, d, edge, x, z)
    top = rect(w-2*edge, d-2*edge, edge*.6, x, z)
    loft([lift(side, y-h/2), lift(side, y+h/2-edge), lift(top, y+h/2)], c, **more)


def turned(rows, n=12, phase=.5, **more):
    """(반지름, 높이, 색)을 이어 +Y를 축으로 돌린 덩어리. 색은 그 점까지 올라오는 띠의 색이다."""
    loft([lift(ngon(r, n, phase), y) for r, y, *_ in rows], [row[2] for row in rows[1:]], **more)


def _along(a, b):
    """a에서 b로 뻗은 쪽과, 거기에 수직인 옆과 위"""
    way = [q-p for p, q in zip(a, b)]
    long = sqrt(sum(v*v for v in way))
    way = [v/long for v in way]
    up = (0., 1., 0.) if abs(way[1]) < .9 else (0., 0., -1.)
    side = [way[1]*up[2]-way[2]*up[1], way[2]*up[0]-way[0]*up[2], way[0]*up[1]-way[1]*up[0]]
    size = sqrt(sum(v*v for v in side))
    side = [v/size for v in side]
    return side, [side[1]*way[2]-side[2]*way[1], side[2]*way[0]-side[0]*way[2], side[0]*way[1]-side[1]*way[0]]


def beam(a, b, w, h, c, edge=0., **more):
    """a에서 b까지 뻗은 각목. w는 옆 두께, h는 위아래 두께"""
    side, up = _along(a, b)
    ring = lambda p: [tuple(p[i]+side[i]*u+up[i]*v for i in range(3)) for u, v in rect(w, h, edge)]
    loft([ring(a), ring(b)], c, **more)


def rod(a, b, r, c, n=8, r2=None, phase=.5, **more):
    """a에서 b까지 뻗은 각진 막대. r2는 b쪽의 반지름"""
    side, up = _along(a, b)
    ring = lambda p, r: [tuple(p[i]+side[i]*u+up[i]*v for i in range(3)) for u, v in ngon(r, n, phase)]
    loft([ring(a, r), ring(b, r if r2 is None else r2)], c, **more)


def pipe(path, r, c, n=6, **more):
    """점을 따라 구부러진 관. 앞 고리의 옆을 이어받아 굽이에서 꼬이지 않는다."""
    rings, side = [], None
    for i, p in enumerate(path):
        a, b = path[max(0, i-1)], path[min(len(path)-1, i+1)]
        if side is None:
            side, up = _along(a, b)
        else:
            way = [w-v for v, w in zip(a, b)]
            long = sqrt(sum(v*v for v in way))
            way = [v/long for v in way]
            off = sum(s*w for s, w in zip(side, way))
            side = [s-off*w for s, w in zip(side, way)]
            long = sqrt(sum(v*v for v in side))
            side = [v/long for v in side]
            up = [side[1]*way[2]-side[2]*way[1], side[2]*way[0]-side[0]*way[2], side[0]*way[1]-side[1]*way[0]]
        rings.append([tuple(p[k]+side[k]*u+up[k]*v for k in range(3)) for u, v in ngon(r, n, .5)])
    loft(rings, c, **more)


# --------------------------------------------------------------------------- 앞(+Z)을 보는 벽과 구멍
def wall(x0, x1, y0, y1, z, holes, c, k=1.):
    """네모난 구멍들이 뚫린 벽. holes는 (x0, x1, y0, y1)"""
    ys = sorted({y0, y1, *(v for hole in holes for v in hole[2:])})
    for lo, hi in zip(ys, ys[1:]):
        x = x0
        for a, b, *_ in sorted(h for h in holes if h[2] <= lo and hi <= h[3]):
            if a > x:
                face([(x, lo, z), (a, lo, z), (a, hi, z), (x, hi, z)], c, k)
            x = b
        if x1 > x:
            face([(x, lo, z), (x1, lo, z), (x1, hi, z), (x, hi, z)], c, k)


def pocket(outline, z, deep, c, back=None, k=1.):
    """앞에서 안으로 파인 자리. outline은 (x, y)의 윤곽"""
    loft([lift(outline, z-deep, 'z'), lift(outline, z, 'z')], c, caps=(False, False), inward=True, k=k)
    face(lift(outline, z-deep, 'z'), back or c, k)


def rim(outer, inner, z, c, k=1., axis='z'):
    """점의 수가 같은 두 윤곽 사이의 테"""
    a, b = lift(outer, z, axis), lift(inner, z, axis)
    for i in range(len(a)):
        j = (i+1) % len(a)
        quad = [a[i], a[j], b[j], b[i]]
        face(quad if axis == 'z' else quad[::-1], c, k)


# --------------------------------------------------------------------------- 앞(+Z)에 붙은 그림
def disc(x, y, z, r, c, n=14, k=1.):
    flat(lift(ngon(r, n, 0., x, y), z, 'z'), c, k)


def ring(x, y, z, r, r2, c, n=20, k=1., sweep=(0., 1.)):
    """동그란 테. sweep은 그릴 만큼 (0 ~ 1바퀴)"""
    span = [tau*(sweep[0]+(sweep[1]-sweep[0])*i/n) for i in range(n+1)]
    for a, b in zip(span, span[1:]):
        flat([(x+r*cos(a), y+r*sin(a), z), (x+r2*cos(a), y+r2*sin(a), z), (x+r2*cos(b), y+r2*sin(b), z), (x+r*cos(b), y+r*sin(b), z)], c, k)


def panel(x, y, z, w, h, c, k=1., r=0.):
    """(모서리가 둥근) 판"""
    if r <= 0:
        flat([(x-w/2, y-h/2, z), (x+w/2, y-h/2, z), (x+w/2, y+h/2, z), (x-w/2, y+h/2, z)], c, k)
        return
    pts = []
    for sx, sy, a0 in ((1, -1, -pi/2), (1, 1, 0), (-1, 1, pi/2), (-1, -1, pi)):
        for i in range(4):
            a = a0+pi/2*i/3
            pts.append((x+sx*(w/2-r)+r*cos(a), y+sy*(h/2-r)+r*sin(a), z))
    flat(pts, c, k)


def shape(points, z, c, k=1.):
    """(x, y) 점을 이은 볼록한 그림"""
    flat([(x, y, z) for x, y in points], c, k)


def stroke(a, b, z, wide, c, k=1.):
    """a에서 b까지 그은 굵은 선"""
    dx, dy = b[0]-a[0], b[1]-a[1]
    long = sqrt(dx*dx+dy*dy)
    u, v = -dy/long*wide/2, dx/long*wide/2
    flat([(a[0]-u, a[1]-v, z), (b[0]-u, b[1]-v, z), (b[0]+u, b[1]+v, z), (a[0]+u, a[1]+v, z)], c, k)
