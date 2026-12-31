"""만화 컷의 배우를 만든다: 사진과 아이콘에는 굵은 먹선을 두르고 색을 몇 단으로 줄이고, 폭발 모양 · 구름 · 음표 · 동전은 직접 그린다.

  python3 -I tools/comic/ink.py 사진폴더 [이름 …]      (사진은 tools/comic/shoot.gd가 찍는다)

효과 글씨("두둥!!" 같은 것)도 여기서 그린다: word_*. 결과: assets/ui/comic/*.png. 이름을 적으면 그것만 다시 만든다. 화면에는 이 크기의 절반쯤으로 그리므로, 선 두께도 그만큼 굵게 적는다."""
import math, os, random, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from skimage import color, restoration

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets/ui/comic')
ICONS = os.path.join(ROOT, 'assets/ui/icons')
INK = np.array([.055, .055, .071])
INK8 = (14, 14, 18)
FONT = os.path.join(ROOT, 'assets/fonts/BlackHanSans-Regular.ttf')

# 이름: [원본, 긴 쪽의 크기, 먹선 두께, {더 줄 것}]
CAST = {
    'turret': ['icon/ico_auto_turret', 416, 9, {}],
    'kiosk': ['icon/ico_auto_kiosk', 384, 9, {}],
    'sprinkler': ['icon/ico_auto_sprinkler', 352, 8, {}],
    'catapult': ['icon/ico_auto_catapult', 352, 8, {}],
    'whistle': ['icon/../ui_hud_whistle', 416, 10, {'sat': 1.35}],
    'cat': ['icon/ico_animal_cat', 288, 7, {}],
    'rat': ['icon/ico_animal_rat', 288, 7, {}],
    'toast_a': ['bread_white_b', 256, 8, {'gain': 1.02}],
    'toast_b': ['bread_white_a', 256, 8, {'gain': 1.02}],
    'toast_c': ['bread_white_top', 256, 8, {'gain': 1.02}],
    'loaf': ['bread_loaf_a', 512, 11, {'steps': 6}],
    'croissant': ['bread_croissant_b', 192, 7, {}],
    'morning': ['bread_morning_a', 176, 7, {}],
    'salt': ['bread_salt_a', 192, 7, {}],
    'soboro': ['bread_soboro_a', 176, 7, {}],
    'baguette': ['bread_baguette_b', 896, 13, {'steps': 6, 'turn': -30}],
    'arm': ['hand_d', 448, 9, {'sat': 1.1}],
    'hall': ['hall', 1024, 7, {'inner': .7, 'smooth': .03, 'fit': 672}],
}
for _tier in range(8):
    for _pose in ('up', 'mid', 'down', 'low', 'stand', 'peck'):
        CAST['bird%d_%s' % (_tier, _pose)] = ['bird%d_%s' % (_tier, _pose), 304, 7, {'inner': .55, 'gain': {1: 1.12, 6: 1.16}.get(_tier, 1.04)}]
# 컷에 실제로 나오는 비둘기만 남긴다
BIRDS = ['bird0_up', 'bird0_mid', 'bird0_low', 'bird0_stand', 'bird0_peck', 'bird1_mid', 'bird1_down', 'bird2_up', 'bird2_mid', 'bird2_stand',
         'bird4_mid', 'bird4_stand', 'bird7_mid']
CAST = {k: v for k, v in CAST.items() if not k.startswith('bird') or k in BIRDS}


def comic(src, size, line, inner=1., steps=5, sat=1.25, gain=1., smooth=.09, turn=0, fit=0):
    im = Image.open(src).convert('RGBA')
    if turn:
        im = im.rotate(turn, Image.BICUBIC, expand=True)
    im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
    pad = int(line * 1.3 + 3)
    k = (size - 2 * pad) / max(im.size)
    small = (max(1, round(im.width * k)), max(1, round(im.height * k)))
    full = (small[0] + 2 * pad, small[1] + 2 * pad)
    # 색: 결과 크기에서 부드럽게 뭉갠 뒤 밝기를 몇 단으로 끊는다
    page = Image.new('RGBA', full)
    page.paste(im.resize(small, Image.LANCZOS), (pad, pad))
    a = np.asarray(page).astype(float) / 255
    solid = a[..., 3] > .6
    near = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    rgb = a[..., :3][near[0], near[1]]
    lab = color.rgb2lab(restoration.denoise_bilateral(rgb, sigma_color=smooth, sigma_spatial=4.5, channel_axis=2))
    light = lab[..., 0].copy()
    low, high = np.percentile(light[solid], [1, 99])
    span = max(high - low, 1)
    q = (light - low) / span * steps
    step = np.floor(q)
    lab[..., 0] = np.clip(((low + (step + 1 / (1 + np.exp(-(q - step - .5) * 22))) / steps * span) - 50) * 1.12 * gain + 53, 0, 99)
    lab[..., 1:] *= sat
    out = np.clip(color.lab2rgb(lab), 0, 1)
    # 안쪽의 먹선: 갑자기 어두워지는 골을 따라 긋는다
    edge = nd.gaussian_filter(light, 1.1) - nd.gaussian_filter(light, 3.)
    pen = np.clip((-edge - 1.6) / 2.6, 0, 1) * inner * nd.binary_erosion(solid, iterations=2)
    out = out * (1 - pen[..., None]) + INK * pen[..., None]
    # 바깥의 먹선: 세 배로 키운 그림에서 둥글게 부풀려 계단이 지지 않게 한다
    big = 3
    mask = Image.new('L', (full[0] * big, full[1] * big))
    mask.paste(im.getchannel('A').resize((small[0] * big, small[1] * big), Image.BICUBIC), (pad * big, pad * big))
    soft = nd.gaussian_filter(np.asarray(mask).astype(float) / 255, 1.6 * big / k if k > 1 else big * .8)
    far = nd.distance_transform_edt(soft <= .5)
    cover = np.clip(line * big - far + .5, 0, 1)
    body = np.clip((soft - .5) * 3 + .5, 0, 1)
    shrink = lambda m: np.asarray(Image.fromarray((m * 255 + .5).astype('uint8')).resize(full, Image.BOX)).astype(float) / 255
    alpha, inside = shrink(cover), shrink(body)
    art = out * inside[..., None] + INK * (1 - inside[..., None])
    done = Image.fromarray((np.clip(np.dstack([art, alpha]), 0, 1) * 255 + .5).astype('uint8'), 'RGBA')
    # 잔무늬가 많은 건물은 크게 그린 뒤 줄여야 무늬가 뭉치지 않는다
    return done.resize((fit, round(fit * done.height / done.width)), Image.LANCZOS) if fit else done


# --- 직접 그리는 것. 네 배로 그려 줄인다 -------------------------------------
BIG = 4


def _sheet(w, h):
    im = Image.new('RGBA', (w * BIG, h * BIG))
    return im, ImageDraw.Draw(im)


def _done(im, tint=None):
    """투명한 곳도 옆 색으로 채워, 줄일 때 가장자리가 어두워지지 않게 한다."""
    a = np.asarray(im).astype(float)
    al = a[..., 3:] / 255
    small = lambda m: np.asarray([np.asarray(Image.fromarray(m[..., i].astype('float32'), 'F').resize((im.width // BIG, im.height // BIG), Image.BOX)) for i in range(m.shape[2])]).transpose(1, 2, 0)
    al2 = small(al)
    rgb = small(a[..., :3] * al) / np.maximum(al2, 1e-4)
    rgb[al2[..., 0] < .004] = INK8
    return Image.fromarray(np.clip(np.dstack([rgb, al2 * 255]) + .5, 0, 255).astype('uint8'), 'RGBA')


def _grow(im, line, fill=INK8):
    """그려 둔 모양 뒤로 먹선을 두른다."""
    far = nd.distance_transform_edt(np.asarray(im.getchannel('A')) < 128)
    ring = Image.fromarray((np.clip(line * BIG - far + .5, 0, 1) * 255).astype('uint8'))
    back = Image.new('RGBA', im.size, fill + (255,))
    back.putalpha(ring)
    back.alpha_composite(im)
    return back


def star(w, h, spikes, deep, seed, inset=0., wild=.22):
    """들쭉날쭉한 폭발 모양의 꼭짓점"""
    rng = random.Random(seed)
    cx, cy = w * BIG / 2, h * BIG / 2
    pts = []
    for i in range(spikes * 2):
        a = math.tau * (i + (rng.uniform(-.28, .28) if i % 2 == 0 else rng.uniform(-.16, .16))) / (spikes * 2) - math.pi / 2
        r = (1 - wild * rng.random()) if i % 2 == 0 else deep * (1 - .10 * rng.random())
        pts.append((cx + math.cos(a) * r * (cx - inset * BIG), cy + math.sin(a) * r * (cy - inset * BIG)))
    return pts


def _dots(im, tone, start, end, pitch=9, turn=.4):
    """망점: start에서 end로 갈수록 점이 굵어진다. (0~1 자리)"""
    w, h = im.size
    y, x = np.mgrid[0:h, 0:w].astype('float32')
    u, v = math.cos(turn), math.sin(turn)
    p = pitch * BIG
    gx, gy = ((x * u + y * v) / p) % 1 - .5, ((-x * v + y * u) / p) % 1 - .5
    d = np.array([end[0] - start[0], end[1] - start[1]])
    along = np.clip(((x / w - start[0]) * d[0] + (y / h - start[1]) * d[1]) / (d @ d), 0, 1)
    hit = np.hypot(gx, gy) < along * .56
    ink = Image.new('RGBA', im.size, tone + (255,))
    ink.putalpha(Image.fromarray((hit * np.asarray(im.getchannel('A'))).astype('uint8')))
    im.alpha_composite(ink)


def burst(w, h, layers, spikes, deep, seed, line=7, dots=None):
    im, d = _sheet(w, h)
    for k, (tone, shrink) in enumerate(layers):
        d.polygon(star(w, h, spikes, deep, seed, 6 + line + shrink * min(w, h) / 2), fill=tone + (255,))
        if k == 0 and dots:
            _dots(im, dots, (.35, .2), (.9, 1.))
    return _done(_grow(im, line))


def puff(w, h, balls, fill, shade, line=7, flat=None):
    im, d = _sheet(w, h)
    for x, y, r in balls:
        d.ellipse([(x - r) * BIG, (y - r) * BIG, (x + r) * BIG, (y + r) * BIG], fill=shade + (255,))
    top = Image.new('RGBA', im.size)
    t = ImageDraw.Draw(top)
    for x, y, r in balls:
        q = r * .9
        t.ellipse([(x - r * .10 - q) * BIG, (y - r * .20 - q) * BIG, (x - r * .10 + q) * BIG, (y - r * .20 + q) * BIG], fill=fill + (255,))
    top.putalpha(Image.fromarray(np.minimum(np.asarray(top.getchannel('A')), np.asarray(im.getchannel('A')))))
    im.alpha_composite(top)
    if flat is not None:
        cut = np.asarray(im).copy()
        cut[int(flat * BIG):] = 0
        im = Image.fromarray(cut, 'RGBA')
    return _done(_grow(im, line))


def note(two):
    """음표. 바탕이 희어서 색을 곱하면 그 색이 된다."""
    w, h = (150, 150) if two else (104, 150)
    im, d = _sheet(w, h)
    white = (255, 255, 255, 255)

    def head(x, y):
        h2 = Image.new('RGBA', im.size)
        ImageDraw.Draw(h2).ellipse([(x - 23) * BIG, (y - 17) * BIG, (x + 23) * BIG, (y + 17) * BIG], fill=white)
        im.alpha_composite(h2.rotate(22, center=(x * BIG, y * BIG), resample=Image.BICUBIC))
    q = lambda *pts: d.polygon([(x * BIG, y * BIG) for x, y in pts], fill=white)
    if two:
        head(36, 122); head(108, 110)
        q((49, 118), (59, 116), (59, 30), (49, 32)); q((121, 106), (131, 104), (131, 16), (121, 18)); q((49, 26), (131, 10), (131, 36), (49, 52))
    else:
        head(36, 122)
        q((49, 118), (59, 116), (59, 14), (49, 14)); q((55, 14), (66, 34), (90, 52), (84, 84), (78, 64), (55, 50))
    return _done(_grow(im, 7))


def coin():
    im, d = _sheet(168, 168)
    c = 84 * BIG
    ring = lambda r, tone: d.ellipse([c - r * BIG, c - r * BIG, c + r * BIG, c + r * BIG], fill=tone + (255,))
    ring(74, (255, 196, 36)); ring(62, (222, 142, 14)); ring(58, (255, 214, 72))
    font = ImageFont.truetype(FONT, 56 * BIG)
    d.text((c, c + 3 * BIG), '500', font=font, anchor='mm', fill=(255, 240, 170, 255), stroke_width=5 * BIG, stroke_fill=(196, 112, 6, 255))
    shine = Image.new('RGBA', im.size)
    s = ImageDraw.Draw(shine)
    s.polygon([(44 * BIG, 0), (70 * BIG, 0), (22 * BIG, 168 * BIG), (-4 * BIG, 168 * BIG)], fill=(255, 255, 255, 120))
    shine.putalpha(Image.fromarray(np.minimum(np.asarray(shine.getchannel('A')), np.asarray(im.getchannel('A')))))
    im.alpha_composite(shine)
    return _done(_grow(im, 7))


def bolt():
    im, d = _sheet(120, 190)
    d.polygon([(x * BIG, y * BIG) for x, y in [(70, 12), (18, 104), (54, 100), (34, 178), (104, 74), (66, 78), (100, 16)]], fill=(255, 226, 60, 255))
    return _done(_grow(im, 7))


def spark():
    """네 갈래로 반짝이는 별. 색을 곱해서 쓴다."""
    im, d = _sheet(120, 120)
    pts = []
    for i in range(8):
        r = 50 if i % 2 == 0 else 11
        a = math.tau * i / 8
        pts.append(((60 + math.cos(a) * r) * BIG, (60 + math.sin(a) * r) * BIG))
    d.polygon(pts, fill=(255, 255, 255, 255))
    return _done(_grow(im, 6))


def shout(text, tones, line=9, rim=5, deep=9, seed=3, swell=0., wave=0.):
    """효과 글씨. 글자마다 크기와 기울기가 다르고, 흰 테 · 검은 테 · 아래로 두꺼운 그늘이 겹친다.
    tones: 위와 아래의 색. swell: 뒤로 갈수록 커지는 정도. wave: 글자가 오르내리는 정도"""
    rng = random.Random(seed)
    px = 120
    font = ImageFont.truetype(FONT, px * BIG)
    pad = line + rim + deep + 26
    glyphs = []
    x = 0
    for i, ch in enumerate(text):
        grow = (1 + swell * i / max(1, len(text) - 1)) * (1.07 if i % 2 == 0 and ch != '!' else .97)
        wide = font.getlength(ch) / BIG * grow
        glyphs.append((ch, x + wide / 2, grow, rng.uniform(-7, 7) + (6 if ch == '!' else 0), wave * math.sin(i * 1.9) + rng.uniform(-3, 3)))
        x += wide * (.80 if ch == '!' else .93)
    tall = px * (1 + swell) * 1.12
    w, h = int(x + 2 * pad), int(tall + 2 * pad)
    mask = Image.new('L', (w * BIG, h * BIG))
    for ch, at, grow, turn, up in glyphs:
        one = Image.new('L', (w * BIG, h * BIG))
        ImageDraw.Draw(one).text(((pad + at) * BIG, (h / 2 + up) * BIG), ch, font=ImageFont.truetype(FONT, int(px * BIG * grow)), anchor='mm', fill=255)
        one = one.rotate(turn, Image.BICUBIC, center=((pad + at) * BIG, (h / 2 + up) * BIG))
        mask = Image.fromarray(np.maximum(np.asarray(mask), np.asarray(one)))
    m = np.asarray(mask)
    far = nd.distance_transform_edt(m < 128)
    rows = np.where(m.max(axis=1) > 128)[0]
    y = np.clip((np.mgrid[0:h * BIG, 0:w * BIG][0] - rows[0]) / max(1, rows[-1] - rows[0]), 0, 1)
    top, low = (np.array(c, float) for c in tones)
    face = Image.fromarray(np.dstack([top + (low - top) * (y[..., None] > .56), m]).astype('uint8'), 'RGBA')
    _dots(face, tuple(int(c) for c in low), (.5, .12), (.5, .62), 8, .5)
    white = Image.new('RGBA', face.size, (255, 253, 247, 255))
    white.putalpha(Image.fromarray((np.clip(rim * BIG - far + .5, 0, 1) * 255).astype('uint8')))
    ring = np.clip((rim + line) * BIG - far + .5, 0, 1)
    thick = ring.copy()
    for k in range(0, deep * BIG, 3):
        thick = np.maximum(thick, np.pad(ring, ((k, 0), (k, 0)))[:ring.shape[0], :ring.shape[1]])
    back = Image.new('RGBA', face.size, INK8 + (255,))
    back.putalpha(Image.fromarray((thick * 255).astype('uint8')))
    back.alpha_composite(white)
    back.alpha_composite(face)
    im = _done(back)
    return im.crop(im.getchannel('A').getbbox())


RED, FIRE, SUN, SKY, PINK, LIME, GOLD = [(255, 72, 60), (214, 24, 40)], [(255, 214, 64), (255, 112, 24)], [(255, 240, 110), (255, 190, 30)], [(120, 226, 255), (24, 140, 236)], \
    [(255, 150, 196), (240, 44, 120)], [(214, 255, 110), (86, 190, 40)], [(255, 236, 130), (246, 158, 12)]
WORDS = {
    'dudung': ['두둥!!', RED, {'line': 10, 'deep': 12, 'swell': .12}],
    'tadadak': ['타다다닥!!', SUN, {'swell': .28, 'wave': 7}],
    'kwaang': ['콰앙!!', RED, {'swell': .15}],
    'peong': ['펑!!', [(214, 150, 255), (122, 52, 224)], {}],
    'ppiik': ['삐이이이익!!', PINK, {'swell': .55, 'wave': 9}],
    'ppik': ['삑!!', RED, {}],
    'jjallang': ['짤랑~!', GOLD, {'wave': 6}],
    'buang': ['부아아앙!!', FIRE, {'swell': .35}],
    'ureureu': ['우르르!', SKY, {'wave': 8}],
    'cheok': ['척척척!', LIME, {'swell': .2, 'wave': 4}],
    'kugung': ['쿠구구궁!!', FIRE, {'swell': .3, 'deep': 12}],
    'beonjjeok': ['번쩍!!', GOLD, {}],
    'kwang': ['쾅!', RED, {}],
}

DRAWN = {
    'burst_white': lambda: burst(560, 440, [((255, 255, 255), 0)], 15, .62, 4, 8, (255, 214, 120)),
    'burst_fire': lambda: burst(560, 440, [((255, 92, 40), 0), ((255, 176, 40), .20), ((255, 240, 150), .42)], 17, .66, 9, 8),
    'burst_small': lambda: burst(220, 200, [((255, 255, 255), 0), ((255, 224, 71), .24)], 11, .58, 21, 6),
    'puff': lambda: puff(240, 200, [(70, 118, 46), (116, 82, 56), (170, 112, 50), (120, 134, 48)], (255, 255, 255), (196, 206, 224)),
    'cloud': lambda: puff(420, 200, [(80, 142, 52), (150, 98, 66), (236, 92, 74), (318, 124, 58), (360, 154, 40)], (255, 255, 255), (190, 218, 242), 8, 168),
    'note_one': lambda: note(False),
    'note_two': lambda: note(True),
    'coin': coin,
    'bolt': bolt,
    'spark': spark,
}


def _one(job):
    shots, name = job
    if name in DRAWN:
        im = DRAWN[name]()
    elif name.startswith('word_'):
        text, tones, more = WORDS[name[5:]]
        im = shout(text, tones, **more)
    else:
        src, size, line, more = CAST[name]
        path = os.path.join(ICONS, src[5:] + '.png') if src.startswith('icon/') else os.path.join(shots, src + '.png')
        im = comic(path, size, line, **more)
    im.save(os.path.join(OUT, name + '.png'), optimize=True)
    return name, im.size


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    want = sys.argv[2:] or list(CAST) + list(DRAWN) + ['word_' + w for w in WORDS]
    with ProcessPoolExecutor(4) as pool:
        for name, size in pool.map(_one, [(sys.argv[1], n) for n in want]):
            print('%-12s %d×%d' % (name, *size))
