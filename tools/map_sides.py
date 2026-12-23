## Cenário das laterais para telas mais largas que 16:9: a mesma floresta, muralha e pátio, sem estradas
## (ali ninguém anda). Gera backgrounds/map_sides.png: metade esquerda = lado esquerdo do mapa, metade
## direita = lado direito. Rodar depois de mudar o map_bg.png.  Uso: python3 tools/map_sides.py
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'backgrounds')
W, H, P = png.read(D + '/map_bg.png')
aw, ah, A = png.read(D + '/map_fg.png')
pecas = json.load(open(D + '/map_fg.json'))['pieces']
CHAO, SOMBRA = (105, 109, 128, 255), (61, 65, 75, 255)
def molde(pos):
    p = next(p for p in pecas if p['pos'] == pos); ax, ay, w, h = p['atlas']
    return {(x, y): A[(ay + y) * aw + ax + x] for y in range(h) for x in range(w) if A[(ay + y) * aw + ax + x][3]}
M = [molde([56, 3]), molde([276, 22])]
def onda(x): x %= 350; return x if x < 175 else 349 - x   # muralha sem o portão, vai e volta
def topo_muro(x):
    c = onda(x); y = 99
    esc = lambda c: sum(P[104 * W + max(0, c)][:3]) < 60
    return (104 if esc(c - 1) and esc(c + 1) else 101) if esc(c) else (100 if esc(c - 1) or esc(c + 1) else 99)
def lado(borda):
    ## x = distância até a borda do mapa; borda(x) = coluna do mapa
    o = {}
    for y in range(H):
        for x in range(W):
            if x < 17: c = P[y * W + borda(x)]
            elif y < 99: c = CHAO
            elif y < 143: c = P[y * W + onda(x)] if y >= topo_muro(x) else CHAO
            elif y < 156: c = P[y * W + 22 + (x - 17) % 150]
            else:
                yy = y if y >= 176 else 144 + (y - 156) % 12
                c = P[yy * W + (34 if y >= 176 else 22) + (x - 17) % 150]
            o[(x, y)] = c
    k = 0
    for r, t in enumerate([-16, 3, 20, 37, 54, 70, 86]):
        x0 = 19 + (r % 2) * 11
        while x0 < W + 10:
            k += 1; dy = [0, 2, -1, 1][k * 7 % 4]
            if r < 5:
                for i in range(-7, 8):
                    for j in range(0, 5):
                        q = (x0 + 9 + i, t + dy + 27 + j)
                        if abs(i) + j * 1.5 < 9 and q in o and q[0] >= 17 and q[1] < 96 and o[q] == CHAO: o[q] = SOMBRA
            for (x, y), c in M[k % 2].items():
                q = (x0 + x, t + dy + y)
                if q in o and q[0] >= 17 and q[1] < topo_muro(q[0]): o[q] = c
            x0 += 23 if r < 6 else 17
    return o
E1, E2 = lado(lambda x: x), lado(lambda x: W - 1 - x)
png.write(D + '/map_sides.png', 2 * W, H, [E1[(W - 1 - x, y)] if x < W else E2[(x - W, y)] for y in range(H) for x in range(2 * W)])
