"""걸어 다닐 수 있는 바닥 지도를 굽는다: gupo_plaza.glb -> scripts/plaza_ground_data.gd

광장 GLB(tools/build_plaza.py)를 고치면 이 도구도 다시 돌린다.
  python3 tools/build_walkmap.py [확인용.png]

한 칸(0.25m)마다 설 수 있는 가장 낮은 면을 고른다. 사람은 눈높이가 1.95m라서(plaza_player.gd)
면 위 0.35~2.3m가 비어 있어야 한다. 시장 마당과 화단에서 꽃 둔덕(35cm 위)은 뺀다.
값: 0 = 막힘, 그 밖 = 높이(cm)+1. 나무·가로등 같은 소품은 게임이 켜질 때 더한다(plaza_ground.gd).
"""
import base64
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
CELL = .25
X0, Z0, NX, NZ = -26., -25., 208, 168          # x -26..26, z -25..17
PARTS = ['Office', 'Garden', 'Courtyard', 'Paving', 'Stand']
STAND = (13.4, -11.3, 21.2, -5.5)              # 잔디 스탠드: 계단으로 올라가므로 화단보다 높아도 걷는다


def triangles(path, names):
    raw = path.read_bytes()
    size = struct.unpack('<I', raw[12:16])[0]
    doc = json.loads(raw[20:20+size])
    blob = raw[20+size+8:]

    def array(index):
        acc = doc['accessors'][index]
        view = doc['bufferViews'][acc['bufferView']]
        kind = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[acc['componentType']]
        width = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[acc['type']]
        start = view.get('byteOffset', 0)+acc.get('byteOffset', 0)
        step = view.get('byteStride', 0)
        item = np.dtype(kind).itemsize*width
        if step and step != item:
            rows = [np.frombuffer(blob, kind, width, start+i*step) for i in range(acc['count'])]
            return np.array(rows)
        return np.frombuffer(blob, kind, acc['count']*width, start).reshape(-1, width)

    out = []
    for node in doc['nodes']:
        if node.get('name') not in names or 'mesh' not in node:
            continue
        for prim in doc['meshes'][node['mesh']]['primitives']:
            pts = array(prim['attributes']['POSITION']).astype(float)
            idx = array(prim['indices']).reshape(-1) if 'indices' in prim else np.arange(len(pts))
            out.append(pts[idx].reshape(-1, 3, 3))
    return np.concatenate(out)


def build():
    tris = triangles(ROOT/'assets/models/park/gupo_plaza.glb', PARTS)
    # 칸마다 3x3점을 찍어 얇은 난간과 기둥도 놓치지 않는다.
    sub = 3
    nx, nz = NX*sub, NZ*sub
    step = CELL/sub
    layers = [[] for _ in range(nx*nz)]
    walls = {}
    for t in tris:
        lo, hi = t.min(0), t.max(0)
        if lo[1] > 6.5 or hi[1] < .1:
            continue
        normal = np.cross(t[1]-t[0], t[2]-t[0])
        length = np.linalg.norm(normal)
        if length < 1e-9:
            continue
        flat = abs(normal[1])/length > .55
        i0 = max(0, int((lo[0]-X0)/step)); i1 = min(nx-1, int((hi[0]-X0)/step))
        j0 = max(0, int((lo[2]-Z0)/step)); j1 = min(nz-1, int((hi[2]-Z0)/step))
        if i1 < i0 or j1 < j0:
            continue
        if flat:
            x = X0+(np.arange(i0, i1+1)+.5)*step
            z = Z0+(np.arange(j0, j1+1)+.5)*step
            gx, gz = np.meshgrid(x, z, indexing='ij')
            a, b, c = t
            det = (b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2])
            if abs(det) < 1e-12:
                continue
            u = ((b[2]-c[2])*(gx-c[0])+(c[0]-b[0])*(gz-c[2]))/det
            v = ((c[2]-a[2])*(gx-c[0])+(a[0]-c[0])*(gz-c[2]))/det
            w = 1-u-v
            eps = -1e-6
            inside = (u >= eps) & (v >= eps) & (w >= eps)
            h = u*a[1]+v*b[1]+w*c[1]
            for p, q in zip(*np.nonzero(inside)):
                layers[(i0+p)*nz+j0+q].append(h[p, q])
        else:
            # 서 있는 면: 바닥에 그은 선을 따라 칸을 막는다.
            for a, b in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])]:
                n = max(2, int(np.hypot(b[0]-a[0], b[2]-a[2])/(step*.5))+1)
                for s in np.linspace(0, 1, n):
                    p = a+(b-a)*s
                    i, j = int((p[0]-X0)/step), int((p[2]-Z0)/step)
                    if 0 <= i < nx and 0 <= j < nz:
                        key = i*nz+j
                        old = walls.get(key)
                        if old is None:
                            walls[key] = [lo[1], hi[1]]
                        else:
                            old[0] = min(old[0], lo[1]); old[1] = max(old[1], hi[1])
    floor = np.full((nx, nz), np.nan)
    for i in range(nx):
        for j in range(nz):
            hs = sorted(set(round(h, 3) for h in layers[i*nz+j]))
            for k, h in enumerate(hs):
                if any(h+.35 < o < h+HEAD for o in hs[k+1:]):
                    continue
                # 바로 위에 얹힌 얇은 판(데크·줄눈)이면 그 판 위에 선다.
                top = max([o for o in hs[k:] if o <= h+.35])
                w = walls.get(i*nz+j)
                if w and w[1] > top+.35 and w[0] < top+HEAD and w[1]-w[0] > .3:
                    break
                floor[i, j] = top
                break
    grid = np.zeros((NX, NZ), np.uint8)
    for i in range(NX):
        for j in range(NZ):
            part = floor[i*sub:(i+1)*sub, j*sub:(j+1)*sub]
            if np.isnan(part).sum() > 2:
                continue
            high = np.nanmax(part)
            x, z = X0+(i+.5)*CELL, Z0+(j+.5)*CELL
            most = 1.10 if STAND[0] < x < STAND[2] and STAND[1] < z < STAND[3] else .35
            if high > most and z > -19.2:
                continue                       # 계단 앞까지의 광장에서 이보다 높은 것은 화단이다
            grid[i, j] = min(254, int(round(high*100))+1)
    return grid


HEAD = 2.3                                     # 머리 위로 비어 있어야 하는 높이(m)
STEP_UP = 17                                   # 한 걸음에 오르내릴 수 있는 높이(cm)
START = (0., 6.)
# 걸어 나갈 수 없는 바깥: 차도와 길 건너. (x0, z0, x1, z1) 안에서만 걷는다.
BOUNDS = (-22.4, -21.2, 22.4, 15.1)


def reach(grid):
    """시작 자리에서 걸어서 닿는 칸만 남긴다."""
    out = np.zeros_like(grid)
    seen = np.zeros(grid.shape, bool)
    at = (int((START[0]-X0)/CELL), int((START[1]-Z0)/CELL))
    stack = [at]
    seen[at] = True
    while stack:
        i, j = stack.pop()
        out[i, j] = grid[i, j]
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p, q = i+di, j+dj
            if not (0 <= p < NX and 0 <= q < NZ) or seen[p, q] or grid[p, q] == 0:
                continue
            x, z = X0+(p+.5)*CELL, Z0+(q+.5)*CELL
            if not (BOUNDS[0] < x < BOUNDS[2] and BOUNDS[1] < z < BOUNDS[3]):
                continue
            if abs(int(grid[p, q])-int(grid[i, j])) > STEP_UP:
                continue
            seen[p, q] = True
            stack.append((p, q))
    return out


def write(grid):
    raw = grid.tobytes()
    text = base64.b64encode(zlib.compress(raw, 9)).decode()
    lines = [text[i:i+150] for i in range(0, len(text), 150)]
    body = ' +\n\t'.join('"%s"' % line for line in lines)
    (ROOT/'scripts/plaza_ground_data.gd').write_text(
        'extends RefCounted\n\n'
        '# tools/build_walkmap.py가 구운 파일. 손으로 고치지 않는다.\n'
        f'const CELL := {CELL}\nconst ORIGIN := Vector2({X0}, {Z0})\nconst SIZE := Vector2i({NX}, {NZ})\n'
        f'const BYTES := {len(raw)}\nconst DATA := (\n\t{body})\n', encoding='utf-8')


if __name__ == '__main__':
    grid = reach(build())
    write(grid)
    print('칸', grid.size, '설 수 있는 칸', int((grid > 0).sum()), '높이(cm)', sorted(set((grid[grid > 0]-1).tolist()))[:40])
    if len(sys.argv) > 1:
        from PIL import Image
        img = np.zeros((NZ, NX, 3), np.uint8)
        g = grid.T.astype(int)
        for lo, hi, col in [(1, 16, (150, 150, 160)), (16, 18, (236, 219, 195)), (18, 24, (205, 195, 170)), (24, 28, (150, 200, 90)), (28, 36, (196, 140, 96)), (36, 60, (90, 140, 60)), (60, 255, (90, 90, 200))]:
            img[(g > lo-1) & (g <= hi)] = col
        Image.fromarray(img).resize((NX*6, NZ*6), Image.NEAREST).save(sys.argv[1])
