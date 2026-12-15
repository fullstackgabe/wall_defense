"""Variações da muralha do menu (14/12, usuário: "não gostei, gere várias e me mostre").
Uso: python3 -I tools/wall_variants.py tools backgrounds <pasta_saida>
Gera title_wall_v1..v6.png (480×200, emendam em x) + prev_vN.png (cena do menu montada)."""
import math, random, sys, os
sys.path.insert(0, sys.argv[1]); import png
BG = sys.argv[2]; OUT = sys.argv[3]; os.makedirs(OUT, exist_ok=True)
W, H = 480, 200; CLEAR = (0, 0, 0, 0)
def hx(s): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
def canvas(): return [CLEAR] * (W * H)
def put(img, x, y, c):
    if 0 <= y < H: img[y * W + (x % W)] = c
def wave(x, terms, seed):
    r = random.Random(seed)
    return sum(a * math.sin(2 * math.pi * k * x / W + r.uniform(0, 6.28)) for k, a in terms)
def pal(*cs): return [hx(c) for c in cs]
def pick(p, k): return p[max(0, min(len(p) - 1, int(k)))]
BOT = 151
def tops_of(base, seed, amp=1.0): return [base + int(wave(x, ((4, 1.5 * amp), (9, 1.0 * amp), (23, 0.6 * amp)), seed)) for x in range(W)]
def snow_cap(img, tops, c1, c2, r, drip=True):
    for x in range(W):
        t0 = tops[x]; s = 2 + int(1.5 + 1.5 * math.sin(x * 0.21) + (1 if (x * 17) % 11 == 0 else 0))
        for y in range(t0 - 1, t0 + s): put(img, x, y, c1 if y < t0 + s - 1 else c2)
        if drip and (x * 29) % 13 == 0:
            for d in range(1 + (x * 7) % 4): put(img, x, t0 + s + d, c2)

# 1 — Geleira: penhasco natural de gelo em facetas verticais (sem tijolos)
def v1():
    img = canvas(); r = random.Random(1); P = pal("c9e6f2", "a6cfe2", "86b6cf", "6a9cba", "5284a3", "3f6d8c", "305a76", "234660", "1a3549")
    tops = tops_of(80, 11, 1.6)
    # facetas: colunas de largura variável que somam W, cada uma com tom e inclinação próprios
    cols = []; x = 0
    while x < W:
        w = r.randint(6, 16); w = min(w, W - x) if W - x >= 6 else W - x
        cols.append((x, w, r.uniform(-0.8, 1.2), r.uniform(-0.25, 0.25))); x += w
    for (cx, cw, tone, slant) in cols:
        for y in range(70, BOT):
            off = int((y - 70) * slant)
            for i in range(cw):
                xx = cx + i + off
                if y < tops[xx % W]: continue
                d = (y - tops[xx % W]) / (BOT - tops[xx % W] + 1)
                k = 1 + d * 6.5 + tone
                if i == 0: k -= 1.5                                    # aresta iluminada
                elif i == cw - 1: k += 1.5                             # sombra da aresta
                if (xx * 7 + y * 3) % 19 == 0: k += 1
                put(img, xx, y, pick(P, k))
    for _ in range(70):
        x = r.randrange(W); y = r.randint(90, 140)
        if y > tops[x] + 3: put(img, x, y, hx("eef9fd"))
    snow_cap(img, tops, hx("e3f2f8"), hx("bcd9e6"), r)
    for x in range(W): put(img, x, BOT, P[-1])
    return img

# 2 — Blocos enormes talhados à mão, irregulares, azul profundo
def v2():
    img = canvas(); r = random.Random(2); P = pal("9fc4d6", "82aec4", "6b98b2", "5884a0", "47708d", "385d78", "2b4b63", "203a4f")
    J = hx("10202e"); tops = tops_of(82, 21)
    y = 78
    while y < BOT:
        h = r.randint(14, 20); x = r.randrange(40); start = x
        while x < start + W:
            w = r.randint(34, 62)
            if x + w > start + W - 20: w = start + W - x
            tone = r.uniform(-0.8, 0.8); bev = r.randint(1, 2)
            for yy in range(y, min(BOT, y + h)):
                for xx in range(x, x + w):
                    if yy < tops[xx % W]: continue
                    lx, ly = xx - x, yy - y
                    # cantos chanfrados (blocos irregulares)
                    if (lx < 2 and ly < 2) or (lx > w - 3 and ly > h - 3): c = J
                    elif ly == h - 1 or lx == w - 1: c = J
                    else:
                        k = 1.5 + (yy - 80) / 70 * 5 + tone
                        if ly < bev: k -= 2
                        elif lx < bev: k -= 1
                        elif ly >= h - 3: k += 1
                        if (xx * 11 + yy * 7) % 29 == 0: k += 1
                        if (xx * 3 + yy * 5) % 37 == 0 and ly < h // 2: k -= 1
                        c = pick(P, k)
                    put(img, xx, yy, c)
            x += w
        y += h
    snow_cap(img, tops, hx("dceef5"), hx("b4d1df"), r)
    for x in range(W): put(img, x, BOT, J)
    return img

# 3 — Gelo liso com escadaria de madeira em zigue-zague e tochas
def v3():
    img = canvas(); r = random.Random(3); P = pal("b7d8e6", "9cc6da", "84b3cb", "6c9fbb", "578aa8", "457493", "365f7b", "284b62")
    tops = tops_of(80, 31)
    for x in range(W):
        for y in range(tops[x], BOT):
            d = (y - tops[x]) / (BOT - tops[x])
            k = d * 7 + 0.5 * math.sin(x * 0.05 + y * 0.02) + (0.5 if (x + y) % 2 and (y % 9) < 4 else 0)
            if int(y + wave(x, ((5, 2),), 33)) % 13 == 0: k += 1
            put(img, x, y, pick(P, k))
    WOOD, WOOD2, FIRE = hx("5a3b22"), hx("3b2615"), hx("ffb347")
    for sx in (40, 280):                          # 2 escadarias (emendam: x módulo W)
        y = 140; x = sx; dirn = 1
        while y > 92:
            for i in range(46):
                yy = y - i // 3
                put(img, x + dirn * i, yy, WOOD); put(img, x + dirn * i, yy + 1, WOOD2)
                if i % 6 == 0: put(img, x + dirn * i, yy - 1, WOOD2)          # degraus
                if i % 12 == 0:
                    for d in range(2, 6): put(img, x + dirn * i, yy + d, WOOD2)  # escoras
            put(img, x + dirn * 45, y - 16, FIRE); put(img, x + dirn * 45, y - 17, hx("fff0a0"))
            x += dirn * 45; y -= 15; dirn = -dirn
    snow_cap(img, tops, hx("e3f2f8"), hx("bcd9e6"), r)
    for x in range(W): put(img, x, BOT, P[-1])
    return img

# 4 — Base de pedra escura com o gelo escorrendo por cima
def v4():
    img = canvas(); r = random.Random(4)
    S = pal("4a4f5c", "3d424e", "333742", "292c36", "1f222b"); I = pal("cfe8f3", "a9d0e2", "86b8d0", "6aa0bd", "5389a8")
    J = hx("12141b"); tops = tops_of(82, 41); ice_line = [100 + int(wave(x, ((6, 4), (13, 3), (29, 2)), 42)) for x in range(W)]
    y = 82
    while y < BOT:
        h = r.randint(8, 11); x = r.randrange(20); start = x
        while x < start + W:
            w = r.randint(14, 26)
            if x + w > start + W - 10: w = start + W - x
            tone = r.uniform(-0.7, 0.7)
            for yy in range(y, min(BOT, y + h)):
                for xx in range(x, x + w):
                    if yy < tops[xx % W]: continue
                    lx, ly = xx - x, yy - y
                    if ly == h - 1 or lx == w - 1: c = J
                    else:
                        k = 1 + (yy - 82) / 70 * 3 + tone + (-1 if ly == 0 else 0) + (1 if (xx * 5 + yy * 9) % 17 == 0 else 0)
                        c = pick(S, k)
                    put(img, xx, yy, c)
            x += w
        y += h
    for x in range(W):                             # gelo cobrindo o topo e escorrendo
        drip = ice_line[x] + (r.randint(0, 9) if r.random() < 0.25 else 0)
        for yy in range(tops[x], drip):
            k = (yy - tops[x]) / max(1, drip - tops[x]) * 3.5 + (0.6 if (x * 3 + yy) % 7 == 0 else 0)
            put(img, x, yy, pick(I, k))
        put(img, x, drip, I[-1])
    snow_cap(img, tops, hx("eef7fb"), hx("cfe3ec"), r, drip=False)
    for x in range(W): put(img, x, BOT, J)
    return img

# 5 — Gelo turquesa translúcido com veios de luz e rede de rachaduras
def v5():
    img = canvas(); r = random.Random(5); P = pal("b6eef2", "8fdde6", "6cc6d6", "52abc2", "3f8faa", "317590", "265d75", "1c475b")
    tops = tops_of(81, 51)
    for x in range(W):
        for y in range(tops[x], BOT):
            d = (y - tops[x]) / (BOT - tops[x])
            k = d * 6.5 + 1.2 * math.sin(x * 0.07 + d * 3) * 0.6
            if ((x * 13 + y * 7) % 31) == 0: k -= 2                     # bolhas de ar
            put(img, x, y, pick(P, k))
    for _ in range(14):                                                  # veios de luz diagonais
        x0 = r.randrange(W); y0 = r.randint(88, 110); L = r.randint(14, 30)
        for i in range(L):
            put(img, x0 + i // 2, y0 + i, P[0]); put(img, x0 + i // 2 + 1, y0 + i, P[1])
    for _ in range(9):                                                   # rachaduras ramificadas
        x, y = r.randrange(W), r.randint(95, 130)
        for i in range(r.randint(10, 22)):
            put(img, x, y, P[-1]); x += r.choice((-1, 0, 1)); y += r.choice((-1, 0, 1, 1))
    snow_cap(img, tops, hx("e8fbfc"), hx("c2ecf0"), r)
    for x in range(W): put(img, x, BOT, P[-1])
    return img

# 6 — Penhasco de gelo em camadas com bordas de neve e fendas diagonais
def v6():
    img = canvas(); r = random.Random(6); P = pal("bcd8e6", "a0c4d8", "86afc8", "6d98b5", "5882a1", "456c8b", "355773", "28445b")
    tops = tops_of(80, 61, 1.3)
    ledges = [(96, 61), (112, 62), (128, 63), (141, 64)]
    for x in range(W):
        for y in range(tops[x], BOT):
            band = sum(1 for (ly, s) in ledges if y > ly + wave(x, ((3, 2), (8, 1.5)), s))
            k = band * 1.6 + 0.6 * ((y + int(wave(x, ((7, 1.2),), 66))) % 5 == 0)
            k += -0.6 if (x // 3 + y) % 11 == 0 else 0
            put(img, x, y, pick(P, k))
        for (ly, s) in ledges:                                           # beiral de neve em cada camada
            yy = int(ly + wave(x, ((3, 2), (8, 1.5)), s))
            if yy >= tops[x] + 2:
                put(img, x, yy, hx("dcedf4")); put(img, x, yy + 1, hx("b4d0de"))
                if (x * 31) % 17 == 0: put(img, x, yy + 2, hx("b4d0de"))
    for _ in range(12):                                                  # fendas
        x, y = r.randrange(W), r.randint(90, 120); dx = r.choice((-1, 1))
        for i in range(r.randint(8, 18)):
            put(img, x, y, P[-1]); put(img, x + 1, y, P[-2]); y += 1; x += dx if i % 2 else 0
    snow_cap(img, tops, hx("e3f2f8"), hx("bcd9e6"), r)
    for x in range(W): put(img, x, BOT, P[-1])
    return img

# 7 — Junção 3 + 5 (usuário 14/12: "algo entre a 3 e a 5… achei muito repetitivo"): gelo translúcido
# entre turquesa e azul-claro, veios de luz e rachaduras, escadarias de madeira com tochas; tudo em
# posições/tamanhos irregulares ao longo dos 480 px para o loop não parecer repetido.
def v7():
    img = canvas(); r = random.Random(77)
    P = pal("c4ecf2", "a3dbe7", "84c7da", "69b0cb", "5597b6", "437e9e", "346784", "27526b", "1d4157")
    tops = tops_of(80, 71, 1.3)
    for x in range(W):
        for y in range(tops[x], BOT):
            d = (y - tops[x]) / (BOT - tops[x])
            # ondulações internas de gelo com períodos diferentes (não se repetem em pouco espaço)
            k = d * 7 + 0.7 * math.sin(x * 0.043 + d * 4) + 0.5 * math.sin(x * 0.11 + y * 0.05 + 1.3)
            if int(y + wave(x, ((5, 2), (12, 1.2)), 72)) % 14 == 0 and (x * 7) % 5 < 3: k += 0.8
            if ((x * 13 + y * 7) % 37) == 0: k -= 2                     # bolhas de ar
            put(img, x, y, pick(P, k))
    # manchas de brilho (gelo mais limpo) em lugares sorteados, de tamanhos diferentes
    for _ in range(6):
        cx, cy, rx, ry = r.randrange(W), r.randint(92, 125), r.randint(10, 30), r.randint(5, 12)
        for y in range(cy - ry, cy + ry):
            for x in range(cx - rx, cx + rx):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1 and y > tops[x % W] + 2 and (x + y) % 2 == 0:
                    i0 = (y * W + x % W); p = img[i0]
                    if p[3]: put(img, x, y, P[max(0, P.index(p) - 1)] if p in P else p)
    # cascata congelada (uma só, larga) e uma caverna escura com brilho na borda
    fx = r.randrange(W)
    for x in range(fx, fx + 16):
        for y in range(tops[x % W] + 2, BOT):
            if (x + y // 3) % 3: put(img, x, y, P[0] if (x - fx) % 5 else P[1])
    cvx = (fx + 170) % W; cvy = 132
    for y in range(cvy - 12, BOT):
        for x in range(cvx - 14, cvx + 15):
            e = ((x - cvx) / 14) ** 2 + ((y - cvy) / 12) ** 2
            if e < 1: put(img, x, y, P[-1] if e < 0.75 else P[-3])
    # veios de luz diagonais: poucos, comprimentos variados
    for _ in range(9):
        x0 = r.randrange(W); y0 = r.randint(86, 112); L = r.randint(8, 34)
        for i in range(L):
            put(img, x0 + i // 2, y0 + i, P[0]); 
            if L > 18: put(img, x0 + i // 2 + 1, y0 + i, P[1])
    # rachaduras ramificadas de tamanhos diferentes
    for _ in range(11):
        x, y = r.randrange(W), r.randint(92, 138)
        for i in range(r.randint(6, 26)):
            put(img, x, y, P[-1]); x += r.choice((-1, 0, 1)); y += r.choice((-1, 0, 1, 1))
            if r.random() < 0.08:                               # galho
                bx, by = x, y
                for j in range(r.randint(3, 8)): put(img, bx, by, P[-2]); bx += r.choice((-1, 1)); by += 1
    # escadarias de madeira com tochas: uma alta (4 lances) e uma curta (2 lances), longe uma da outra
    WOOD, WOOD2, FIRE, FIRE2 = hx("5a3b22"), hx("3b2615"), hx("ffb347"), hx("fff0a0")
    for sx, flights, run, start_y in ((fx + 60, 3, 44, 144),):   ## só 1 escadaria (usuário: "com poucas escadarias")
        y = start_y; x = sx; dirn = 1 if r.random() < 0.5 else -1
        f = 0
        while True:   ## sobe lances até a borda de cima (usuário: "a escada tem que dar no topo da muralha")
            top_here = tops[(x + dirn * run) % W] + 1
            last = y - (run - 1) // 3 - 3 <= top_here
            if last: run = max(6, (y - top_here) * 3)
            f += 1
            for i in range(run):
                yy = y - i // 3
                put(img, x + dirn * i, yy, WOOD); put(img, x + dirn * i, yy + 1, WOOD2)
                if i % 6 == 0: put(img, x + dirn * i, yy - 1, WOOD2)
                if i % 11 == 0:
                    for d in range(2, 6): put(img, x + dirn * i, yy + d, WOOD2)
            ex, ey = x + dirn * (run - 1), y - (run - 1) // 3
            for d in range(2, 6): put(img, ex, ey + d, WOOD2)
            put(img, ex, ey - 4, FIRE); put(img, ex, ey - 5, FIRE2); put(img, ex + 1, ey - 4, FIRE)
            ## (anel de luz em volta da tocha removido a pedido do usuário, 14/12)
            x = ex; y = ey - 3; dirn = -dirn; run = 44
            if last or f > 8: break
    # pingentes em grupos irregulares sob a neve do topo
    snow_cap(img, tops, hx("e6f8fb"), hx("bfe5ee"), r, drip=False)
    x = 0
    while x < W:
        x += r.randint(4, 40)
        for g in range(r.randint(2, 6)):
            xx = x + g * r.randint(1, 3); ln = r.randint(2, 9)
            t0 = tops[xx % W] + 3
            for d in range(ln): put(img, xx, t0 + d, P[1] if d < ln - 2 else P[0])
    for x in range(W): put(img, x, BOT, P[-1])
    return img

def comp(layers):
    out = [(0, 0, 0, 255)] * (W * H)
    for L in layers:
        for i, p in enumerate(L):
            if p[3] > 0:
                a = p[3] / 255; o = out[i]
                out[i] = tuple(int(p[c] * a + o[c] * (1 - a)) for c in range(3)) + (255,)
    return out
bgl = {n: png.read(os.path.join(BG, n + ".png"))[2] for n in ("title_sky", "title_aurora", "title_mountains", "title_forest_far", "title_forest_near", "title_ground")}
SC, CW = (2, 960) if os.environ.get('ONLY7') else (3, 360)
for n, fn in ([(7, v7)] if os.environ.get('ONLY7') else enumerate((v1, v2, v3, v4, v5, v6, v7), 1)):
    wall = fn()
    png.write(os.path.join(OUT, f"title_wall_v{n}.png"), W, H, wall)
    c = comp([bgl["title_sky"], bgl["title_aurora"], bgl["title_mountains"], wall, bgl["title_forest_far"], bgl["title_forest_near"], bgl["title_ground"]])
    prev = []
    for y in range(30 * SC, 170 * SC):
        row = [c[(y // SC) * W + (x // SC) % W] for x in range(CW * SC)]
        prev.extend(row)
    png.write(os.path.join(OUT, f"prev_v{n}.png"), CW * SC, 140 * SC, prev)
if os.environ.get('ONLY7'): sys.exit(0)
# montagem 2×3 com número (dígitos 5×7 desenhados) para mostrar ao usuário
DIG = {1: ["00100","01100","00100","00100","00100","00100","01110"], 2: ["01110","10001","00001","00010","00100","01000","11111"],
       3: ["11110","00001","00001","01110","00001","00001","11110"], 4: ["00010","00110","01010","10010","11111","00010","00010"],
       5: ["11111","10000","11110","00001","00001","10001","01110"], 6: ["00110","01000","10000","11110","10001","10001","01110"]}
PW, PH = CW * SC, 140 * SC; G = 12; MW, MH = PW * 2 + G * 3, PH * 3 + G * 4
mont = [(20, 20, 24, 255)] * (MW * MH)
for n in range(1, 7):
    _, _, p = png.read(os.path.join(OUT, f"prev_v{n}.png"))
    ox = G + ((n - 1) % 2) * (PW + G); oy = G + ((n - 1) // 2) * (PH + G)
    for y in range(PH):
        mont[(oy + y) * MW + ox: (oy + y) * MW + ox + PW] = p[y * PW:(y + 1) * PW]
    for yy in range(7 * 6 + 8):
        for xx in range(5 * 6 + 8): mont[(oy + 6 + yy) * MW + ox + 6 + xx] = (0, 0, 0, 255)
    for yy, row in enumerate(DIG[n]):
        for xx, ch in enumerate(row):
            if ch == "1":
                for a in range(6):
                    for b in range(6): mont[(oy + 10 + yy * 6 + a) * MW + ox + 10 + xx * 6 + b] = (255, 215, 90, 255)
png.write(os.path.join(OUT, "muralhas_opcoes.png"), MW, MH, mont)
print("ok")
