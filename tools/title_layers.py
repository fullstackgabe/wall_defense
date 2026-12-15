"""Camadas do menu animado (wall_defense): noite gelada no norte, muralha de gelo no horizonte.
Cada camada emenda consigo mesma na horizontal (x módulo W) para rolar em loop sem corte.
Paleta tirada dos tiles do jogo (ice_brick, forest_pine) + Styles.NIGHT.
Uso: python3 -I tools/title_layers.py tools backgrounds   (png.py fica em tools/)"""
import math, random, sys, os
sys.path.insert(0, sys.argv[1]); import png

W, H = 480, 200
OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
CLEAR = (0, 0, 0, 0)

def hx(s, a=255): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (a,)

SKY = [hx(c) for c in ("05070f", "070b17", "0a1020", "0c1628", "101d33", "15263f", "1c3150", "253f62")]
STAR, STAR2 = hx("d5f1fb"), hx("94cde3")
MOON, MOON_SH = hx("e8eff5"), hx("bfddec")
MOUNT, MOUNT2, MOUNT_SNOW = hx("16223a"), hx("1c2b47"), hx("7f9fbe")
ICE = [hx(c) for c in ("d5f1fb", "cbe8f5", "aadcee", "94cde3", "82bdd7", "6bb2c9", "4f8fab", "3a6f8a")]
ICE_DARK = hx("2a4f66")
STONE, STONE2, WINDOW = hx("1a2232"), hx("232d40"), hx("ffb347")
PINE, PINE2, PINE_SNOW = hx("060b1b"), hx("0b1120"), hx("b2d5e7")
GROUND, GROUND2, GROUND3 = hx("cbe8f5"), hx("b2d5e7"), hx("94cde3")

def canvas(fill=CLEAR): return [fill] * (W * H)
def put(img, x, y, c):
    if 0 <= y < H: img[y * W + (x % W)] = c
def wave(x, terms, seed):
    r = random.Random(seed)
    return sum(a * math.sin(2 * math.pi * k * x / W + r.uniform(0, 6.28)) for k, a in terms)


def sky():
    img = canvas(); r = random.Random(1)
    for y in range(H):
        f = min(1.0, y / 150) * (len(SKY) - 1); i = int(f); fr = f - i
        for x in range(W):
            j = i + (1 if fr > 0.5 + 0.35 * (((x + y) % 2) - 0.5) else 0)
            put(img, x, y, SKY[min(j, len(SKY) - 1)])
    for _ in range(140):                                   # estrelas fixas (as que piscam são do Godot)
        x, y = r.randrange(W), r.randrange(0, 95)
        put(img, x, y, STAR if r.random() < 0.3 else STAR2)
    cx, cy, rr = 300, 34, 13                               # lua cheia com manchas
    for y in range(cy - rr, cy + rr + 1):
        for x in range(cx - rr, cx + rr + 1):
            d = math.hypot(x - cx, y - cy)
            if d <= rr:
                c = MOON
                if math.hypot(x - cx + 4, y - cy + 3) < 4 or math.hypot(x - cx - 5, y - cy - 4) < 3: c = MOON_SH
                put(img, x, y, c)
    return img


def aurora():
    """Faixas de aurora verde-azulada, semitransparentes (o Godot pulsa a opacidade)."""
    img = canvas()
    for x in range(W):
        for band, (base, amp, thick, col) in enumerate(((40, 10, 26, (90, 230, 180)), (58, 8, 18, (80, 190, 230)))):
            top = base + wave(x, ((1, amp), (3, amp * 0.5), (5, 3)), 20 + band)
            for y in range(int(top), int(top + thick)):
                t = (y - top) / thick
                a = int(110 * (1 - t) ** 1.5 * (0.6 + 0.4 * math.sin(2 * math.pi * 7 * x / W + band)))
                # cortinas verticais
                if (x + band * 3) % 4 == 0: a = int(a * 1.3)
                if a > 8 and (x + y) % 2 == 0 or a > 60:
                    put(img, x, y, col + (max(0, min(255, a)),))
    return img


def mountains():
    img = canvas()
    for x in range(W):
        top = 70 + wave(x, ((2, 9), (3, 7), (7, 4), (13, 2)), 31)
        for y in range(int(top), H):
            d = y - top
            snow_depth = max(0.0, (72 - top) * 0.9)          # neve só nos picos, mais funda quanto mais alto
            if d < snow_depth and (d < snow_depth - 2 or (x + y) % 2 == 0):
                c = MOUNT_SNOW
            else:
                c = MOUNT2 if (x // 3 + y // 5) % 4 == 0 else MOUNT
            put(img, x, y, c)
    return img


## Gelo de noite (usuário 14/12: "mais detalhes e não toda branca"): azul-acinzentado iluminado pela lua.
WALL_ICE = [hx(c) for c in ("a9c9d8", "8fb4c8", "7aa2b8", "6890a8", "577e96", "466c84", "385a70", "2b4a5e", "1f3a4c")]
WALL_JOINT, WALL_SNOW, WALL_SNOW2, WALL_GLINT = hx("17293a"), hx("dbeef6"), hx("b9d6e4"), hx("e6f6fc")

def the_wall():
    """Muralha de blocos de gelo talhados: fiadas de blocos desencontrados, cada um com tom próprio,
    luz em cima/esquerda e sombra embaixo, juntas escuras, rachaduras, textura e brilhos;
    uma saliência com pingentes no meio e neve irregular no topo. Emenda em x (larguras somam W)."""
    img = canvas(); r = random.Random(52)
    TOP0, BOT = 84, 151
    tops = [TOP0 + int(wave(x, ((4, 1.5), (9, 1.0)), 41)) for x in range(W)]
    LEDGE = 116                                   # saliência no meio da muralha
    # fiadas: alturas variadas; cada fiada é uma lista de (x0, largura, tom, rachado)
    rows = []; y = TOP0 - 4
    while y < BOT:
        hgt = r.choice((9, 10, 11, 12))
        if y < LEDGE <= y + hgt: hgt = LEDGE - y if LEDGE - y >= 5 else hgt
        xs = []; x = r.randrange(0, 30); start = x
        while True:
            wdt = r.randint(18, 36)
            if x + wdt >= start + W - 14: wdt = start + W - x
            xs.append((x, wdt, r.randint(-1, 1), r.random() < 0.18))
            x += wdt
            if x >= start + W: break
        rows.append((y, hgt, xs)); y += hgt
    for (y0, hgt, blocks) in rows:
        for (bx, bw, dt, cracked) in blocks:
            cx0 = r.randrange(3, max(4, bw - 3)); seed = r.random()
            for yy in range(y0, y0 + hgt):
                if yy >= BOT: break
                depth = (yy - TOP0) / (BOT - TOP0)
                base = 1 + int(depth * 6) + dt              # mais escuro para baixo
                for xx in range(bx, bx + bw):
                    x = xx % W
                    if yy < tops[x]: continue
                    lx, ly = xx - bx, yy - y0
                    k = base
                    if ly == hgt - 1 or lx == bw - 1: c = WALL_JOINT          # juntas
                    else:
                        if ly == 0: k -= 2                                    # luz da lua em cima
                        elif ly == 1 or lx == 0: k -= 1
                        elif ly == hgt - 2: k += 1                            # sombra embaixo
                        if (xx * 7 + yy * 13) % 23 == 0: k += 1               # textura do gelo
                        if (xx * 5 + yy * 3) % 41 == 0 and ly < hgt // 2: k -= 1
                        c = WALL_ICE[max(0, min(len(WALL_ICE) - 1, k))]
                        if cracked:                                           # rachadura diagonal
                            cy = int((lx - cx0) * (0.9 if seed < 0.5 else -0.9)) + hgt // 2
                            if ly == cy and 1 < ly < hgt - 2: c = WALL_JOINT
                            elif ly == cy - 1 and 1 < ly < hgt - 2: c = WALL_ICE[max(0, k - 2)]
                    put(img, x, yy, c)
    # saliência: faixa clara com sombra embaixo e pingentes
    for x in range(W):
        put(img, x, LEDGE - 1, WALL_ICE[1]); put(img, x, LEDGE, WALL_ICE[2]); put(img, x, LEDGE + 1, WALL_JOINT)
        if (x * 37 + 11) % 7 == 0:
            ln = 2 + (x * 13) % 5
            for d in range(ln):
                put(img, x, LEDGE + 2 + d, WALL_ICE[2] if d < ln - 1 else WALL_ICE[0])
    # brilhos soltos (gelo refletindo a lua)
    for _ in range(60):
        x = r.randrange(W); yy = r.randint(TOP0 + 4, BOT - 10)
        if yy >= tops[x] + 2: put(img, x, yy, WALL_GLINT)
    # topo: neve irregular com montinhos e beiral pendurado
    for x in range(W):
        t0 = tops[x]; snow = 2 + int(1.5 + 1.5 * math.sin(x * 0.21) + (1 if (x * 17) % 11 == 0 else 0))
        for yy in range(t0 - 1, t0 + snow):
            put(img, x, yy, WALL_SNOW if yy < t0 + snow - 1 else WALL_SNOW2)
        if (x * 29) % 13 == 0:                     # pingentes do beiral
            for d in range(1 + (x * 7) % 4):
                put(img, x, t0 + snow + d, WALL_SNOW2)
    for x in range(W):                              # pé escuro (a floresta cobre)
        put(img, x, BOT, WALL_JOINT)
    return img


# ---------------------------------------------------------------- pinheiros da IA (tools/title_art)
def _load_sprite(name):
    """Carrega o PNG e fica só com o maior pedaço conectado (tira restos como a "lua" do pine_c)."""
    w, h, px = png.read(os.path.join(os.path.dirname(__file__), "title_art", name + ".png"))
    seen = [False] * (w * h); best = []
    for s in range(w * h):
        if seen[s] or px[s][3] < 128: continue
        comp = []; stack = [s]; seen[s] = True
        while stack:
            q = stack.pop(); comp.append(q); x, y = q % w, q // w
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    k = ny * w + nx
                    if not seen[k] and px[k][3] >= 128: seen[k] = True; stack.append(k)
        if len(comp) > len(best): best = comp
    keep = set(best)
    return w, h, [px[i] if i in keep else CLEAR for i in range(w * h)]

PINES = [_load_sprite(n) for n in ("pine_a", "pine_b", "pine_c")]

def stamp(img, spr, cx, base, scale=1.0, tint=None, k=0.0):
    """Desenha o sprite com o pé em (cx, base). scale < 1 reduz pegando o pixel mais opaco do bloco.
    tint/k: mistura as cores com `tint` (névoa da distância)."""
    w, h, px = spr
    nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
    for y in range(nh):
        for x in range(nw):
            sx, sy = min(w - 1, int(x / scale)), min(h - 1, int(y / scale))
            p = px[sy * w + sx]
            if p[3] < 128: continue
            if tint: p = tuple(int(p[c] * (1 - k) + tint[c] * k) for c in range(3)) + (255,)
            put(img, cx - nw // 2 + x, base - nh + y, p)


def forest(base_y, n_trees, smin, smax, seed, tint=None, k=0.0, fill=None):
    img = canvas(); r = random.Random(seed)
    xs = sorted(r.randrange(W) for _ in range(n_trees))
    trees = [(x, base_y + r.randint(-3, 3), r.uniform(smin, smax), r.randrange(len(PINES))) for x in xs]
    trees.sort(key=lambda t: t[1])                       # de trás para a frente
    for x, b, s, i in trees:
        stamp(img, PINES[i], x, b, s, tint, k)
    if fill:                                              # faixa de neve no pé das árvores
        for x in range(W):
            top = base_y - 2 + int(wave(x, ((3, 1.5), (7, 1)), seed))
            for y in range(top, H):
                put(img, x, y, fill[0] if y - top < 2 else fill[1])
    return img


def ground():
    img = canvas(); r = random.Random(7)
    tops = []
    for x in range(W):
        top = 176 + int(wave(x, ((1, 4), (3, 2)), 71)); tops.append(top)
        for y in range(top, H):
            d = y - top
            c = GROUND if d < 2 else (GROUND2 if (x * 3 + y) % 7 else GROUND3)
            put(img, x, y, c)
    # montes de neve com brilho em cima
    for cx in (60, 190, 300, 420):
        for dx in range(-14, 15):
            hgt = int(4 * (1 - (dx / 14) ** 2))
            for dy in range(hgt):
                put(img, cx + dx, tops[(cx + dx) % W] - dy, GROUND if dy < hgt - 1 else hx("e8f6fd"))
    # pedras meio enterradas
    for cx in (120, 260, 370):
        for dx in range(-4, 5):
            for dy in range(0, 4 - abs(dx) // 2):
                c = hx("2b2b37") if dx < 1 else hx("1c1c2d")
                if dy == 3 - abs(dx) // 2: c = GROUND        # neve em cima da pedra
                put(img, cx + dx, tops[(cx + dx) % W] + 1 - dy, c)
    # troncos secos (árvore morta) em silhueta
    for cx, hgt, lean in ((150, 34, 1), (330, 26, -1)):
        x = cx; base = tops[cx % W] + 1
        for i in range(hgt):
            put(img, x, base - i, PINE); put(img, x + 1, base - i, PINE)
            if i % 9 == 4:                                  # galhos tortos
                for j in range(1, 7):
                    put(img, x + lean * j, base - i - j // 2, PINE)
            if i % 6 == 5: x += lean if i < hgt * 0.6 else 0
    # pinheiros grandes da frente (da IA, sem névoa)
    for i, (x, s) in enumerate(((30, 1.25), (250, 1.1), (410, 1.35))):
        stamp(img, PINES[i % 3], x, tops[x % W] + 4, s)
    return img


layers = {
    "title_sky": sky(),
    "title_aurora": aurora(),
    "title_mountains": mountains(),
    "title_wall": the_wall(),
    "title_forest_far": forest(152, 70, 0.45, 0.6, 3, hx("1c3150"), 0.55, (hx("6f8fae"), hx("4f6f8e"))),
    "title_forest_near": forest(170, 34, 0.75, 0.95, 5, hx("0c1628"), 0.2, (hx("a6c6d5"), hx("90b0c2"))),
    "title_ground": ground(),
}
for name, img in layers.items():
    png.write(os.path.join(OUT, name + ".png"), W, H, img)

if len(sys.argv) > 3:   # prévia: 2 larguras lado a lado
    comp = list(layers["title_sky"])
    for name in list(layers)[1:]:
        for i, c in enumerate(layers[name]):
            if c[3] == 255: comp[i] = c
            elif c[3]:
                a = c[3] / 255; b = comp[i]
                comp[i] = tuple(int(b[k] * (1 - a) + c[k] * a) for k in range(3)) + (255,)
    SC = 2; prev = []
    for y in range(H * SC):
        for x in range(W * 2 * SC):
            prev.append(comp[(y // SC) * W + (x // SC) % W])
    png.write(sys.argv[3], W * 2 * SC, H * SC, prev)
print("ok")
