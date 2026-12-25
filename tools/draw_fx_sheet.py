"""광장 효과 그림판(assets/ui/fx_sheet.png)을 그린다. 4x2칸, 칸마다 256px.
0 음표  1 이은 음표  2 하트  3 나뭇잎  4 반짝임  5 먼지  6 느낌표  7 깃털
흰색으로 그린 부분은 게임에서 색을 입힌다. 사용: python3 tools/draw_fx_sheet.py"""
from math import cos, pi, sin, tau
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

CELL, UP = 256, 4
N = CELL*UP
INK = (43, 36, 48, 255)


def cell(draw_shape, stroke=15):
    """모양을 한 번 그리고, 같은 모양을 부풀려 먹색 테두리로 깐다."""
    mask = Image.new('L', (N, N), 0)
    draw_shape(ImageDraw.Draw(mask), lambda *p: [tuple(v*UP for v in q) for q in p])
    edge = mask.filter(ImageFilter.GaussianBlur(stroke*UP*.55)).point(lambda v: 255 if v > 26 else 0)
    edge = edge.filter(ImageFilter.GaussianBlur(UP*.8))
    out = Image.new('RGBA', (N, N), INK[:3]+(0,))
    out.paste(INK, (0, 0), edge)
    out.paste((255, 255, 255, 255), (0, 0), mask.filter(ImageFilter.GaussianBlur(UP*.5)))
    return out.resize((CELL, CELL), Image.LANCZOS)


def oval(d, s, x, y, a, b, turn):
    pts = [(x+a*cos(t)*cos(turn)-b*sin(t)*sin(turn), y+a*cos(t)*sin(turn)+b*sin(t)*cos(turn)) for t in [tau*i/60 for i in range(60)]]
    d.polygon(s(*pts), fill=255)


def note(d, s):
    oval(d, s, 104, 184, 37, 27, -.42)
    d.rectangle(s((126, 58), (142, 178)), fill=255)
    d.polygon(s((126, 54), (142, 54), (160, 82), (186, 100), (192, 132), (176, 128), (158, 110), (142, 104), (126, 104)), fill=255)


def beam(d, s):
    oval(d, s, 72, 186, 33, 25, -.42)
    oval(d, s, 174, 168, 33, 25, -.42)
    d.rectangle(s((91, 74), (105, 184)), fill=255)
    d.rectangle(s((193, 56), (207, 166)), fill=255)
    d.polygon(s((91, 72), (207, 48), (207, 84), (91, 108)), fill=255)


def heart(d, s):
    pts = []
    for i in range(120):
        t = tau*i/120
        pts.append((128+5.5*16*sin(t)**3, 122-5.5*(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t))))
    d.polygon(s(*pts), fill=255)


def leaf(d, s):
    def side(k):
        return [(58+140*u, 128+k*44*sin(pi*u)**.8*(1-.25*u)-22*sin(pi*u)) for u in [i/30 for i in range(31)]]
    d.polygon(s(*(side(1)+side(-1)[::-1])), fill=255)


def glint(d, s):
    pts = []
    for i in range(8):
        r = 104 if i % 2 == 0 else 25
        pts.append((128+r*cos(tau*i/8), 128+r*sin(tau*i/8)))
    d.polygon(s(*pts), fill=255)


def bang(d, s):
    d.polygon(s((104, 44), (152, 44), (142, 156), (114, 156)), fill=255)
    d.ellipse(s((106, 172), (150, 216)), fill=255)


def feather(d, s):
    def side(k):
        return [(128+k*(36*sin(pi*u)**.75), 40+168*u) for u in [i/40 for i in range(41)]]
    d.polygon(s(*(side(1)+side(-1)[::-1])), fill=255)
    d.rectangle(s((124, 190), (132, 226)), fill=255)


def puff():
    out = Image.new('RGBA', (N, N), (255, 255, 255, 0))
    mask = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(mask)
    for x, y, r in [(128, 134, 62), (84, 146, 42), (172, 146, 44), (108, 104, 44), (152, 106, 40)]:
        d.ellipse([(x-r)*UP, (y-r)*UP, (x+r)*UP, (y+r)*UP], fill=230)
    out.paste((255, 255, 255, 255), (0, 0), mask.filter(ImageFilter.GaussianBlur(9*UP)))
    return out.resize((CELL, CELL), Image.LANCZOS)


def vein(img, lines):
    d = ImageDraw.Draw(img)
    for a, b, w in lines:
        d.line([a, b], fill=(196, 196, 196, 255), width=w)
    return img


if __name__ == '__main__':
    cells = [cell(note), cell(beam), cell(heart), vein(cell(leaf, 9), [((64, 126), (188, 110), 5)]),
             cell(glint, 9), puff(), cell(bang), vein(cell(feather, 9), [((128, 52), (128, 218), 5)])]
    sheet = Image.new('RGBA', (CELL*4, CELL*2), (255, 255, 255, 0))
    for i, c in enumerate(cells):
        sheet.paste(c, (i % 4*CELL, i//4*CELL))
    sheet.save(Path(__file__).resolve().parents[1]/'assets/ui/fx_sheet.png', optimize=True)
