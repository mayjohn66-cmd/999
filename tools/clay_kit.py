"""점토 빚기 도구: 둥근 덩어리를 부드럽게 이어 붙여(거리장) 뼈대가 든 GLB로 내보낸다.
numpy만 쓴다. 앞은 -Z, 위는 +Y, 동물의 왼쪽은 -X. 색은 정점 색(감마 값 그대로)으로 칠한다."""
import json
import struct

import numpy as np

F = np.float32


def rgb(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], F)


def sm(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def blend(c, color, mask):
    m = np.clip(mask, 0, 1)[:, None]
    return c*(1-m)+(rgb(color) if isinstance(color, str) else color)*m


def turn(deg):
    x, y, z = np.radians(np.array(deg, float))
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return ry@rx@rz


# --- 덩어리 -----------------------------------------------------------------
def ball(c, r, rot=(0, 0, 0)):
    c, r = np.array(c, float), np.array([r]*3 if np.isscalar(r) else r, float)
    m = turn(rot)

    def f(p):
        q = (p-c)@m
        k0 = np.sqrt(((q/r)**2).sum(-1))
        k1 = np.sqrt(((q/(r*r))**2).sum(-1))
        return np.where(k1 > 1e-9, k0*(k0-1)/np.maximum(k1, 1e-9), -r.min())
    e = np.sqrt(((m*r)**2).sum(1))
    return f, c-e, c+e


def rope(points, radii):
    """이어진 소시지. 마디마다 굵기가 다르다."""
    pts = [np.array(p, float) for p in points]

    def f(p):
        d = None
        for a, b, ra, rb in zip(pts, pts[1:], radii, radii[1:]):
            ab = b-a
            t = np.clip(((p-a)@ab)/(ab@ab), 0, 1)
            e = np.sqrt(((p-a-t[..., None]*ab)**2).sum(-1))-(ra+(rb-ra)*t)
            d = e if d is None else np.minimum(d, e)
        return d
    r = max(radii)
    return f, np.min(pts, 0)-r, np.max(pts, 0)+r


def brick(c, half, r, rot=(0, 0, 0)):
    c, half, m = np.array(c, float), np.array(half, float)-r, turn(rot)

    def f(p):
        q = np.abs((p-c)@m)-half
        return np.sqrt((np.maximum(q, 0)**2).sum(-1))+np.minimum(q.max(-1), 0)-r
    e = np.abs(m)@(half+r)
    return f, c-e, c+e


def ring(c, big, small, rot=(0, 0, 0), squash=(1, 1)):
    """고리. 눕힌 채(XZ)로 만들고 rot으로 세운다."""
    c, m = np.array(c, float), turn(rot)

    def f(p):
        q = (p-c)@m
        flat = np.sqrt((q[..., 0]/squash[0])**2+(q[..., 2]/squash[1])**2)-big
        return np.sqrt(flat**2+q[..., 1]**2)-small
    e = np.full(3, big*max(squash)+small)
    return f, c-e, c+e


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k-np.abs(a-b), 0)/k
    return np.minimum(a, b)-h*h*k*.25


class Part:
    """한 덩어리로 이어지는 점토. 모양을 차례로 붙이고(add) 파낸다(cut).
    line=False면 게임에서 검은 외곽선 없이 그린다 (수염, 글자, 안경테). ao는 접힌 곳 그늘의 세기."""

    def __init__(self, cell=.028, soft=.012, spread=.04, paint=None, line=True, ao=1.):
        self.cell, self.soft, self.spread, self.paint, self.line, self.ao = cell, soft, spread, paint, line, ao
        self.prims = []

    def add(self, shape, color, bone, k=.05):
        self.prims.append((shape[0], shape[1], shape[2], rgb(color), bone, k, 1))
        return self

    def pair(self, make, color, bone, k=.05):
        """좌우 한 쌍. make(s)는 s=-1(왼쪽)과 1(오른쪽)로 부른다. bone이 '*'로 끝나면 L/R이 붙는다."""
        for s in (-1, 1):
            name = bone[:-1]+('L' if s < 0 else 'R') if bone.endswith('*') else bone
            self.add(make(s), color, name, k)
        return self

    def cut(self, shape, color=None, k=.02):
        self.prims.append((shape[0], shape[1], shape[2], None if color is None else rgb(color), None, k, -1))
        return self

    def skin(self, points, lift=.003):
        """점들을 가장 가까운 겉면으로 옮긴다. 수염이나 입선을 붙일 때 쓴다."""
        p = np.array(points, float)
        for _ in range(12):
            p = p-_grad(self.dist, p, .002)*self.dist(p)[:, None]
        return [tuple(q) for q in p+_grad(self.dist, p, .004)*lift]

    def dist(self, p):
        d = None
        for f, _, _, _, _, k, sign in self.prims:
            e = f(p)
            if d is None:
                d = e
            elif sign > 0:
                d = smin(d, e, k)
            else:
                d = -smin(-d, e, k)
        return d


def _nets(d, origin, h):
    """부호가 바뀌는 칸마다 점 하나를 두고 이어 메시를 만든다."""
    s = d < 0
    corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    n = np.array(d.shape)-1
    view = lambda a, c: a[c[0]:c[0]+n[0], c[1]:c[1]+n[1], c[2]:c[2]+n[2]]
    count = sum(view(s, c).astype(np.int8) for c in corner)
    cells = np.argwhere((count > 0) & (count < 8))
    index = np.full(n, -1, np.int64)
    index[tuple(cells.T)] = np.arange(len(cells))
    total, hits = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for a in corner:
        for axis in range(3):
            if a[axis]:
                continue
            b = list(a)
            b[axis] = 1
            da = d[tuple((cells+np.array(a)).T)]
            db = d[tuple((cells+np.array(b)).T)]
            on = (da < 0) != (db < 0)
            t = np.where(on, da/np.where(on, da-db, 1), 0)
            at = cells+np.array(a, float)
            at[:, axis] += t
            total += at*on[:, None]
            hits += on
    points = origin+total/hits[:, None]*h
    quads = []
    for axis in range(3):
        u, v = (axis+1) % 3, (axis+2) % 3
        lo = [slice(None)]*3
        hi = [slice(None)]*3
        lo[axis], hi[axis] = slice(0, -1), slice(1, None)
        cross = s[tuple(lo)] != s[tuple(hi)]
        e = np.argwhere(cross)
        e = e[(e[:, u] > 0) & (e[:, v] > 0) & (e[:, u] < n[u]) & (e[:, v] < n[v])]
        flip = s[tuple(e.T)]
        ring4 = []
        for du, dv in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = e.copy()
            c[:, u] += du
            c[:, v] += dv
            ring4.append(index[tuple(c.T)])
        q = np.stack(ring4, 1)
        q[~flip] = q[~flip][:, ::-1]
        quads.append(q)
    q = np.concatenate(quads)
    a, b, c, e = (points[q[:, i]] for i in range(4))
    short = ((a-c)**2).sum(1) <= ((b-e)**2).sum(1)
    tris = np.concatenate([q[short][:, [0, 1, 2]], q[short][:, [0, 2, 3]], q[~short][:, [0, 1, 3]], q[~short][:, [1, 2, 3]]])
    return points, tris


def _grad(f, p, e):
    out = np.empty_like(p)
    for i in range(3):
        o = np.zeros(3)
        o[i] = e
        out[:, i] = f(p+o)-f(p-o)
    return out/np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


class Model:
    def __init__(self, name, bones):
        """bones: 이름 → (부모, 자리) 또는 (부모, 자리, 돌린 각도)"""
        self.name, self.bones, self.parts = name, bones, []

    def part(self, **kw):
        self.parts.append(Part(**kw))
        return self.parts[-1]

    def dist(self, p):
        d = np.full(p.shape[:-1], 1e9)
        for part in self.parts:
            d = np.minimum(d, part.dist(p))
        return d

    def build(self):
        names = list(self.bones)
        out = {'p': [], 'n': [], 'c': [], 'j': [], 'w': [], 'i': [], 'fine': []}
        base = 0
        for part in self.parts:
            h = part.cell
            solid = [q for q in part.prims if q[6] > 0]
            lo = np.min([q[1] for q in solid], 0)-h*2.5
            hi = np.max([q[2] for q in solid], 0)+h*2.5
            shape = np.ceil((hi-lo)/h).astype(int)+1
            axes = [lo[i]+np.arange(shape[i])*h for i in range(3)]
            grid = np.stack(np.meshgrid(*axes, indexing='ij'), -1)
            d = np.stack([part.dist(slab) for slab in grid])
            p, tris = _nets(d, lo, h)
            for _ in range(3):
                p = p-_grad(part.dist, p, h*.15)*np.clip(part.dist(p), -h, h)[:, None]
            n = _grad(part.dist, p, h*.35)
            each = np.stack([q[0](p) for q in solid], 1)
            w = np.exp(-(each-each.min(1, keepdims=True))/part.soft)
            w /= w.sum(1, keepdims=True)
            c = w@np.stack([q[3] for q in solid])
            for q in part.prims:
                if q[6] < 0 and q[3] is not None:
                    c = blend(c, q[3], 1-sm(.0, part.soft, np.abs(q[0](p))))
            if part.paint:
                c = part.paint(p, c, n)
            # 접힌 곳은 어둡게, 붉은 기를 조금 섞는다
            shade = np.zeros(len(p))
            for step, weight in ((.02, 1.), (.05, .7), (.10, .45), (.17, .28)):
                shade += np.clip(step-self.dist(p+n*step), 0, step)/step*weight
            ao = np.clip(shade/2.43*1.35, 0, .62)[:, None]*part.ao
            c = c*(1-ao*np.array([.72, .84, .86]))
            bones = [q[4] for q in solid]
            reach = np.stack([np.min(np.stack([each[:, i] for i in range(len(solid)) if bones[i] == b], 1), 1)
                              if b in bones else np.full(len(p), 9.) for b in names], 1)
            g = np.exp(-(reach-reach.min(1, keepdims=True))/part.spread)
            j = np.argsort(-g, 1)[:, :4]
            g = np.take_along_axis(g, j, 1)
            g[g < .02] = 0
            out['p'].append(p)
            out['n'].append(n)
            out['c'].append(np.clip(c, 0, 1))
            out['j'].append(j)
            out['w'].append(g/g.sum(1, keepdims=True))
            out['i' if part.line else 'fine'].append(tris+base)
            base += len(p)
        return {k: np.concatenate(v) for k, v in out.items() if v}

    def export(self, path):
        m = self.build()
        names = list(self.bones)
        blob, views, accs = bytearray(), [], []

        def put(a, kind, comp, target=None, bounds=False):
            while len(blob) % 4:
                blob.append(0)
            view = {'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes}
            if target:
                view['target'] = target
            views.append(view)
            blob.extend(a.tobytes())
            acc = {'bufferView': len(views)-1, 'componentType': comp, 'count': len(a), 'type': kind}
            if bounds:
                acc['min'], acc['max'] = a.min(0).tolist(), a.max(0).tolist()
            accs.append(acc)
            return len(accs)-1
        rgba = np.concatenate([m['c'], np.ones((len(m['c']), 1))], 1)
        attributes = {
            'POSITION': put(m['p'].astype(F), 'VEC3', 5126, 34962, True),
            'NORMAL': put(m['n'].astype(F), 'VEC3', 5126, 34962),
            'COLOR_0': put(rgba.astype(F), 'VEC4', 5126, 34962)}
        rigged = len(names) > 1                  # 뼈가 하나뿐이면 움직이지 않는 모델이다
        if rigged:
            attributes['JOINTS_0'] = put(m['j'].astype(np.uint8), 'VEC4', 5121, 34962)
            attributes['WEIGHTS_0'] = put(m['w'].astype(F), 'VEC4', 5126, 34962)
        looks = [k for k in ('i', 'fine') if k in m]
        faces = [put(m[k].astype(np.uint32).reshape(-1), 'SCALAR', 5125, 34963) for k in looks]
        nodes, world = [], {}
        for k, name in enumerate(names):
            row = self.bones[name]
            parent, at = row[0], np.array(row[1], float)
            basis = turn(row[2]) if len(row) > 2 else np.eye(3)
            full = np.eye(4)
            full[:3, :3], full[:3, 3] = basis, at
            world[name] = full
            local = np.linalg.inv(world[parent])@full if parent else full
            node = {'name': name, 'translation': local[:3, 3].tolist(), 'rotation': _quat(local[:3, :3])}
            kids = [i for i, other in enumerate(names) if self.bones[other][0] == name]
            if kids:
                node['children'] = kids
            nodes.append(node)
        nodes.append({'name': self.name, 'mesh': 0})
        if rigged:
            nodes[-1]['skin'] = 0
            bind = put(np.stack([np.linalg.inv(world[b]).T for b in names]).astype(F).reshape(-1, 16), 'MAT4', 5126)
        doc = {'asset': {'version': '2.0', 'generator': 'tools/build_collectors.py'},
               'scene': 0, 'scenes': [{'nodes': [0, len(nodes)-1]}], 'nodes': nodes,
               'materials': [{'name': {'i': 'Clay', 'fine': 'Fine'}[k], 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': 1}} for k in looks],
               'meshes': [{'name': self.name, 'primitives': [{'attributes': attributes, 'indices': f, 'material': i} for i, f in enumerate(faces)]}],
               'accessors': accs, 'bufferViews': views}
        if rigged:
            doc['skins'] = [{'joints': list(range(len(names))), 'skeleton': 0, 'inverseBindMatrices': bind}]
        while len(blob) % 4:
            blob.append(0)
        doc['buffers'] = [{'byteLength': len(blob)}]
        text = json.dumps(doc, separators=(',', ':')).encode()
        text += b' '*(-len(text) % 4)
        with open(path, 'wb') as out:
            out.write(struct.pack('<4sII', b'glTF', 2, 28+len(text)+len(blob)))
            out.write(struct.pack('<I4s', len(text), b'JSON')+text)
            out.write(struct.pack('<I4s', len(blob), b'BIN\0')+bytes(blob))
        return len(m['p']), sum(len(m[k]) for k in looks)


def _quat(m):
    w = np.sqrt(max(0, 1+m[0, 0]+m[1, 1]+m[2, 2]))/2
    x = np.copysign(np.sqrt(max(0, 1+m[0, 0]-m[1, 1]-m[2, 2]))/2, m[2, 1]-m[1, 2])
    y = np.copysign(np.sqrt(max(0, 1-m[0, 0]+m[1, 1]-m[2, 2]))/2, m[0, 2]-m[2, 0])
    z = np.copysign(np.sqrt(max(0, 1-m[0, 0]-m[1, 1]+m[2, 2]))/2, m[1, 0]-m[0, 1])
    return [float(v) for v in (x, y, z, w)]
