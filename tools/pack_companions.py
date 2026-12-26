"""기획 쪽에 온 동물 모델을 게임에 넣을 크기로 싼다.  python3 tools/pack_companions.py [이름 …]

docs/models/creatures/<이름>.glb  →  assets/models/companions/<이름>.glb
  모양은 점 하나 바꾸지 않는다. 색 그림만 1024px로 줄이고, 게임이 쓰지 않는 요철과 광택 그림은 뺀다.
  한 마리에 6MB가 넘던 파일이 1MB 안팎이 되어 받기와 불러오기가 빨라진다.
  좌우 대칭을 재서 얼굴이 앞(-Z)에서 몇 도 돌아가 있는지 찾고, assets/data/companion_models.csv의 turn_deg에 적는다.
새 모델이 오면 한 번 돌린다. 원본이 그대로인 동물은 건너뛴다. tests/v5_assets.gd가 빠뜨린 것이 있는지 본다.
assets/models/companions/ 에 파일을 직접 넣어도 게임은 똑같이 쓴다. 그런 동물은 이 도구가 덮어쓰지 않는다.
"""
import concurrent.futures, csv, hashlib, io, json, pathlib, re, struct, sys
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

ROOT = pathlib.Path(__file__).resolve().parent.parent
FROM = ROOT/'docs/models/creatures'
TO = ROOT/'assets/models/companions'
NOTE = TO/'packed.json'          # 이름 → 원본과 싼 파일의 md5
SHEET = ROOT/'assets/data/companion_models.csv'
SIDE = 1024

def md5(path): return hashlib.md5(path.read_bytes()).hexdigest()

def read(path):
    raw = path.read_bytes()
    size = struct.unpack('<I',raw[12:16])[0]
    return json.loads(raw[20:20+size]), raw[20+size+8:]

def pack(path):
    """색 그림 하나만 남기고 다시 묶는다."""
    doc, blob = read(path)
    chunks, views = [], []
    def put(data):
        chunks.append(data+b'\0'*(-len(data)%4))
        views.append({'buffer':0,'byteOffset':sum(map(len,chunks[:-1])),'byteLength':len(data)})
        return len(views)-1
    def view(i):
        v = doc['bufferViews'][i]
        return blob[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']], v
    moved = {}
    for part in doc['accessors']:
        i = part['bufferView']
        if i not in moved:
            data, old = view(i)
            moved[i] = put(data)
            views[-1].update({k:old[k] for k in ('byteStride','target') if k in old})
        part['bufferView'] = moved[i]
    images, textures = [], []
    for mat in doc.get('materials',[]):
        for extra in ('normalTexture','occlusionTexture','emissiveTexture'):
            mat.pop(extra,None)
        look = mat.setdefault('pbrMetallicRoughness',{})
        look.pop('metallicRoughnessTexture',None)
        look['metallicFactor'] = 0.
        if 'baseColorTexture' in look:
            art = doc['images'][doc['textures'][look['baseColorTexture']['index']]['source']]
            picture = Image.open(io.BytesIO(view(art['bufferView'])[0]))
            picture = picture.convert('RGBA' if mat.get('alphaMode','OPAQUE')!='OPAQUE' else 'RGB')
            if max(picture.size)>SIDE:
                picture = picture.resize([max(1,round(n*SIDE/max(picture.size))) for n in picture.size],Image.BOX)
            out = io.BytesIO()
            picture.save(out,'PNG',optimize=True)
            images.append({'mimeType':'image/png','bufferView':put(out.getvalue()),'name':path.stem})
            textures.append({'source':len(images)-1})
            look['baseColorTexture'] = {**look['baseColorTexture'],'index':len(textures)-1}
    doc.update(bufferViews=views,images=images,textures=textures,buffers=[{'byteLength':sum(map(len,chunks))}])
    doc.pop('samplers',None)
    head = json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode()
    head += b' '*(-len(head)%4)
    body = b''.join(chunks)
    return struct.pack('<4sII',b'glTF',2,28+len(head)+len(body))+struct.pack('<I4s',len(head),b'JSON')+head+struct.pack('<I4s',len(body),b'BIN\0')+body

def points(path, n=2500):
    """겉면에 고르게 뿌린 점"""
    doc, blob = read(path)
    rng = np.random.default_rng(3)
    def part(i):
        a = doc['accessors'][i]; v = doc['bufferViews'][a['bufferView']]
        kind = {5126:np.float32,5125:np.uint32,5123:np.uint16}[a['componentType']]
        wide = {'VEC3':3,'SCALAR':1}[a['type']]
        return np.frombuffer(blob,kind,a['count']*wide,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,wide)
    corners = []
    for shape in doc['meshes']:
        for prim in shape['primitives']:
            at = part(prim['attributes']['POSITION']).astype(float)
            corners.append(at[part(prim['indices']).ravel().astype(int)] if 'indices' in prim else at)
    a, b, c = np.concatenate(corners).reshape(-1,3,3).transpose(1,0,2)
    area = np.linalg.norm(np.cross(b-a,c-a),axis=1)
    k = rng.choice(len(area),n,p=area/area.sum())
    u, v = rng.random((2,n))
    over = u+v>1
    u[over], v[over] = 1-u[over], 1-v[over]
    return a[k]+(b[k]-a[k])*u[:,None]+(c[k]-a[k])*v[:,None]

def front(path):
    """몸을 몇 도 돌려야 좌우가 가장 잘 맞는지. (도, 믿을 만한지)를 돌려준다. 앞뒤는 가리지 못하므로 ±60도 안에서 찾는다."""
    cloud = points(path)
    def apart(deg, shifts):           # 거울에 비춘 몸이 제 몸과 얼마나 어긋나는가. 비대칭인 15%(꼬리 따위)는 뺀다
        r = np.radians(deg); c, s = np.cos(r), np.sin(r)
        body = np.stack([c*cloud[:,0]+s*cloud[:,2],cloud[:,1],-s*cloud[:,0]+c*cloud[:,2]],1)
        tree, best = cKDTree(body), (9.,0.)
        for middle in (np.median(body[:,0]) if shifts is None else shifts[0])+np.linspace(-.12,.12,9)*(1. if shifts is None else shifts[1]):
            other = body.copy(); other[:,0] = 2*middle-other[:,0]
            gap = np.sort(tree.query(other)[0])
            best = min(best,(gap[:int(len(gap)*.85)].mean(),middle))
        return best
    wide = sorted((apart(d,None),d) for d in range(-60,64,4))
    (gap,middle), deg = wide[0]
    rival = next(row[0][0] for row in wide if abs(row[1]-deg)>14)
    for step in (2,1,.5):
        (gap,middle), deg = min((apart(d,(middle,.17)),d) for d in (deg-step,deg,deg+step))
    return round(deg), gap<rival*.85

def straighten(name, deg):
    """표의 turn_deg 한 칸만 고친다."""
    rows = SHEET.read_text(encoding='utf-8')
    SHEET.write_text(re.sub(rf'^({name},[^,]*,[^,]*,)[^,]*(,.*)$',rf'\g<1>{deg}\g<2>',rows,flags=re.M),encoding='utf-8')

def main():
    ids = [row['id'] for row in csv.DictReader(open(ROOT/'assets/data/animal_companions.csv',encoding='utf-8'))]
    note = json.loads(NOTE.read_text()) if NOTE.exists() else {}
    todo = []
    for name in sys.argv[1:] or ids:
        source, out = FROM/(name+'.glb'), TO/(name+'.glb')
        if not source.exists():
            continue
        was = note.get(name)
        if out.exists() and (was is None or md5(out)!=was['packed']):
            print(f'{name}: 직접 넣은 파일이 있어 그대로 둡니다')
            continue
        if out.exists() and was['source']==md5(source):
            continue
        todo.append((name,source,out))
    with concurrent.futures.ProcessPoolExecutor(3) as pool:
        files = [row[1] for row in todo]
        for (name,source,out),data,(deg,sure) in zip(todo,pool.map(pack,files),pool.map(front,files)):
            out.write_bytes(data)
            note[name] = {'source':md5(source),'packed':md5(out)}
            straighten(name,deg)
            print(f'{name}: {source.stat().st_size/1e6:.1f}MB → {len(data)/1e6:.1f}MB, 정면으로 {deg}도 돌림'+('' if sure else ' (확실하지 않으니 모델 확인 창에서 봐 주세요)'))
    NOTE.write_text(json.dumps(dict(sorted(note.items())),indent=1)+'\n')

if __name__=='__main__':
    main()
