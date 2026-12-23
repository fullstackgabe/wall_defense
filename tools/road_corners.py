## Curvas das estradas do map_bg.png: todas com o mesmo raio (cantos de dentro e cruzamentos R_IN,
## curvas de fora R_OUT). Não encosta nos pixels das árvores/portão (map_fg). Uso: python3 tools/road_corners.py
import json, math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import png
D = os.path.join(os.path.dirname(__file__), '..', 'backgrounds')
W, H, P = png.read(D + '/map_bg.png')
aw, ah, A = png.read(D + '/map_fg.png')
keep = set()
for p in json.load(open(D + '/map_fg.json'))['pieces']:
    ax, ay, w, h = p['atlas']; px, py = p['pos']
    for y in range(h):
        for x in range(w):
            if A[(ay + y) * aw + ax + x][3] > 0: keep.add((px + x, py + y))
R_IN, R_OUT = 9, 17
NAVY, NAVY2, SNOW = (38, 41, 73, 255), (48, 56, 88, 255), (247, 249, 237, 255)
src = list(P)
def road(x, y): return src[y * W + 194 + (x * 5 + 3) % 12]
def put(x, y, c):
    if (x, y) not in keep and 0 <= x < W and 0 <= y < H: P[y * W + x] = c
def snow(ang): return int(ang / (math.pi / 2) * 7) % 2 == 0
def is_road(c): return c[0] > c[2] + 25 and c[0] < 140
## (x, y) = pixel azul-marinho da borda encostado na estrada; (sx, sy) = para que lado fica o chão
def inner(ex, ey, sx, sy):
    cx, cy = ex + sx * (R_IN - .5) , ey + sy * (R_IN - .5)
    for j in range(-3, R_IN + 3):
        for i in range(-3, R_IN + 3):
            x, y = ex + sx * i, ey + sy * j
            if i < 0 or j < 0:
                if (i < 0 and i >= -2 and j >= -2) and not is_road(src[y * W + x]): put(x, y, road(x, y))
                elif (j < 0 and j >= -2) and not is_road(src[y * W + x]): put(x, y, road(x, y))
                continue
            if i >= R_IN or j >= R_IN: continue
            dx, dy = abs(x - cx), abs(y - cy); d = math.hypot(dx, dy)
            if d > R_IN: put(x, y, road(x, y))
            elif d > R_IN - 1.15: put(x, y, NAVY)
            elif d > R_IN - 2.2: put(x, y, SNOW if snow(math.atan2(dy, dx)) else NAVY2)
            elif sum(src[y * W + x][:3]) > 690 or sum(src[y * W + x][:3]) < 200: put(x, y, ground(x, y))
def ground(x, y):
    return (105, 109, 128, 255) if y < 90 else src[(y + (12 if y > 165 else -12)) * W + x]
## curva de fora: (ex, ey) = pixel da borda; o chão fica para fora
def outer(ex, ey, sx, sy):
    cx, cy = ex + sx * (R_OUT + .5), ey + sy * (R_OUT + .5)
    for j in range(-1, R_OUT + 1):
        for i in range(-1, R_OUT + 1):
            x, y = ex + sx * i, ey + sy * j
            dx, dy = abs(x - cx), abs(y - cy); d = math.hypot(dx, dy)
            if d <= R_OUT:
                if d > R_OUT - 4 and not is_road(src[y * W + x]): put(x, y, road(x, y))
            elif d <= R_OUT + 1.1: put(x, y, NAVY)
            elif d <= R_OUT + 2.1: put(x, y, SNOW if snow(math.atan2(dy, dx)) else NAVY2)
            elif d <= R_OUT + 5:
                c = src[y * W + x]
                if is_road(c) or sum(c[:3]) > 690 or sum(c[:3]) < 200:
                    put(x, y, (105, 109, 128, 255) if y < 90 else src[(y - 8) * W + x])
L, M0, M1, RR = 32, 192, 207, 367
for a in [(19, 159, 1, 1), (380, 159, -1, 1), (19, 81, 1, -1), (380, 81, -1, -1)]: outer(*a)
src = list(P)
for a in [(L, 171, 1, 1), (M0, 171, -1, 1), (M1, 171, 1, 1), (RR, 171, -1, 1), (M0, 159, -1, -1), (M1, 159, 1, -1),
          (L, 69, 1, -1), (193, 69, -1, -1), (206, 69, 1, -1), (RR, 69, -1, -1), (M0, 81, -1, 1), (M1, 81, 1, 1)]: inner(*a)
for x, y in [(208, 67), (208, 68), (208, 69)]:   ## pontinhos soltos do desenho antigo
    if not is_road(P[y * W + x]): put(x, y, road(x, y))
png.write(D + '/map_bg.png', W, H, P)
