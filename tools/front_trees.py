## Afasta da estrada os pinheiros da fileira da frente (os que ficavam com a ponta em cima da estrada
## horizontal e tapavam as pernas dos inimigos): descem para trás da muralha. Refaz map_bg e map_fg.
## Rodar uma vez só sobre o mapa original; depois rodar road_corners.py.
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'backgrounds')
W, H, P = png.read(D + '/map_bg.png')
aw, ah, A = png.read(D + '/map_fg.png')
info = json.load(open(D + '/map_fg.json'))
pecas = []
for p in info['pieces']:
    ax, ay, w, h = p['atlas']; px, py = p['pos']
    pecas.append(({(px + x, py + y): A[(ay + y) * aw + ax + x] for y in range(h) for x in range(w) if A[(ay + y) * aw + ax + x][3]}, p['base']))
frente = [i for i, p in enumerate(info['pieces']) if 64 <= p['pos'][1] <= 82 and p['pos'][0] not in (0, 381)]
def soma(c): return sum(c[:3])
def terra(c): return c[0] > c[2] + 25 and 95 < c[0] < 140
PRETO, CHAO = (0, 0, 0, 255), (105, 109, 128, 255)
usado = set().union(*[set(q) for q, _ in pecas])
meu = set().union(*[set(pecas[i][0]) for i in frente])
orig = list(P)
# contorno da muralha: ameia (interior claro na linha 104) ou vão (linha 104 preta)
esc = [soma(orig[104 * W + x]) < 60 for x in range(W)]
muro = {}
for x in range(W):
    e, d = esc[max(x - 1, 0)], esc[min(x + 1, W - 1)]
    if esc[x]: muro[x] = 104 if e and d else 101
    else: muro[x] = 100 if e or d else 99
LADO = [x for x in range(19, 387) if not 180 <= x <= 219]
def fora(x, y):
    for cx, l in ((36.5, -1), (362.5, 1)):
        if (x - cx) * l > 0 and y > 63.5 and math.hypot(x - cx, y - 63.5) > 17: return True
    return False
limpo = {y: [orig[y * W + x] for x in range(40, 360) if (x, y) not in usado and not 176 <= x <= 224
             and (y < 70 or y > 80 or terra(orig[y * W + x]))
             and (y >= 70 or soma(orig[y * W + x]) >= 60)] for y in range(64, 83)}
n = {}
for y in range(64, 105):
    for x in LADO:
        if y >= muro[x]: continue
        c = orig[y * W + x]
        perto = any((x + i, y + j) in meu for i in range(-2, 3) for j in range(-2, 3))
        if y >= 83 or fora(x, y):
            if (x, y) in meu or (x < 381 and y >= 83) or (perto and c != CHAO): P[y * W + x] = CHAO
        elif (x, y) in meu or (70 <= y <= 80 and not terra(c)) or (y > 80 and 41 <= x <= 358 and (x < 178 or x > 221)) or (perto and soma(c) < 60):
            n[y] = n.get(y, y * 37) + 1; P[y * W + x] = limpo[y][n[y] % len(limpo[y])]
for x in LADO:   # contorno das ameias que os galhos tinham comido
    if x >= 381: continue
    if not esc[x]: P[muro[x] * W + x] = PRETO
    elif muro[x] == 101:
        for y in range(101, 104): P[y * W + x] = PRETO
# árvores novas: cópias de dois pinheiros inteiros da floresta, com a base atrás da muralha
def molde(i):
    q, x0 = pecas[i][0], info['pieces'][i]['pos'][0]; y0 = info['pieces'][i]['pos'][1]
    return {(x - x0, y - y0): c for (x, y), c in q.items()}
M = [molde(11), molde(29)]
XS = [(10, 87), (27, 86), (43, 88), (57, 85), (74, 87), (91, 85), (107, 88), (124, 86), (141, 84), (158, 87)]
novas = []
for y in range(83, 88):   # risco solto ao lado do portão
    for x in (217, 218, 219):
        if soma(P[y * W + x]) < 60: P[y * W + x] = CHAO
def poe(m, x0, t, base):
    q = {(x + x0, y + t): c for (x, y), c in m.items() if x + x0 < W and y + t < muro[x + x0] and not 180 <= x + x0 <= 219}
    for (x, y), c in q.items(): P[y * W + x] = c
    novas.append((q, base))
frente.append(next(i for i, p in enumerate(info['pieces']) if p['pos'] == [381, 64]))   # pinheiro da borda direita: refeito inteiro
poe(M[0], 381, 65, 94)
for k, (x0, t) in enumerate(sorted(XS + [(W - 20 - x, y + (1 if i % 2 else 0)) for i, (x, y) in enumerate(XS)], key=lambda a: a[1])):
    poe(M[k % 2], x0, t, 100)
for q, _ in novas:
    for (x, y) in q: q[(x, y)] = P[y * W + x]
# a borda da estrada não pode ficar na peça do portão: era desenhada por cima do inimigo que passava
portao = next(q for i, (q, b) in enumerate(pecas) if info['pieces'][i]['pos'] == [180, 86])
for (x, y) in list(portao):
    i = x - 180
    if y < 88 or y > 142 or (y < 93 and i in (11, 12, 13, 26, 27, 28)) or (y > 130 and 10 <= i <= 29): del portao[(x, y)]
todas = [x for i, x in enumerate(pecas) if i not in frente] + novas
AW = 512; cx = cy = sh = 0; pos = []; ent = []
for q, b in todas:
    x0, y0 = min(x for x, _ in q), min(y for _, y in q); w, h = max(x for x, _ in q) + 1 - x0, max(y for _, y in q) + 1 - y0
    if cx + w > AW: cx, cy, sh = 0, cy + sh + 1, 0
    pos.append((q, cx - x0, cy - y0)); ent.append({"atlas": [cx, cy, w, h], "pos": [x0, y0], "base": b}); cx += w + 1; sh = max(sh, h)
AH = cy + sh; O = [(0, 0, 0, 0)] * (AW * AH)
for q, ox, oy in pos:
    for (x, y), c in q.items(): O[(y + oy) * AW + x + ox] = c
png.write(D + '/map_bg.png', W, H, P); png.write(D + '/map_fg.png', AW, AH, O)
json.dump({"source_size": [W, H], "pieces": ent}, open(D + '/map_fg.json', 'w'))
print(len(novas), 'arvores da frente')
