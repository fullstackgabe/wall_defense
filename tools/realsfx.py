"""Sons "mais realistas" para os dois jogos (usuário 14/12: "em vez de um som 8bit antigo coloque algo
um pouco mais realista nos dois jogos, gere tudo novamente"). Só stdlib, 44,1 kHz.
Técnicas: síntese modal (metal, madeira, osso, gelo, sinos), voz por formantes (gemidos, ganido,
rugidos), ruído filtrado/granular (areia, vento, fogo) e reverb Freeverb simples.
Uso: python3 -I realsfx.py <rise|wall> <pasta_sfx>"""
import math, random, struct, sys, os, wave

SR = 44100
TAU = 2 * math.pi


def N(sec): return max(1, int(sec * SR))


def save(path, x, peak=0.35):
    m = max(1e-9, max(abs(v) for v in x))
    k = peak / m
    # fade de 3 ms no fim para não estalar
    f = min(len(x), N(0.003))
    for i in range(f):
        x[-1 - i] *= i / f
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in x))


def zeros(sec): return [0.0] * N(sec)


def add(base, part, t=0.0, g=1.0):
    i0 = N(t) if t > 0 else 0
    need = i0 + len(part)
    if need > len(base): base.extend([0.0] * (need - len(base)))
    for i, v in enumerate(part): base[i0 + i] += v * g
    return base


def noise(sec, seed):
    r = random.Random(seed)
    return [r.uniform(-1, 1) for _ in range(N(sec))]


def lp(x, fc):
    a = 1 - math.exp(-TAU * fc / SR); y = 0.0; o = []
    for v in x:
        y += a * (v - y); o.append(y)
    return o


def hp(x, fc):
    l = lp(x, fc)
    return [a - b for a, b in zip(x, l)]


def bp(x, f0, q, f1=None):
    """Passa-faixa RBJ (ganho 0 dB no pico); f1 = varredura linear de f0 até f1."""
    o = []; x1 = x2 = y1 = y2 = 0.0; L = len(x)
    b0 = a1 = a2 = 0.0; a0 = 1.0
    for i, v in enumerate(x):
        if i % 32 == 0:
            f = f0 if f1 is None else f0 + (f1 - f0) * i / L
            w = TAU * min(f, SR * 0.45) / SR
            al = math.sin(w) / (2 * q)
            a0 = 1 + al; b0 = al / a0; a1 = -2 * math.cos(w) / a0; a2 = (1 - al) / a0
        y = b0 * v - b0 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = v; y2 = y1; y1 = y
        o.append(y)
    return o


def env(x, att=0.005, tau=None, rel=None, curve=None):
    L = len(x); o = []
    for i, v in enumerate(x):
        t = i / SR
        e = min(1.0, t / att) if att > 0 else 1.0
        if tau is not None: e *= math.exp(-max(0.0, t - att) / tau)
        if curve is not None: e *= (1 - i / L) ** curve
        if rel is not None:
            left = (L - i) / SR
            if left < rel: e *= left / rel
        o.append(v * e)
    return o


def modal(sec, modes, seed=0):
    """modes = [(freq, tau, amp)] — senos que decaem (barra de metal, madeira, sino...)."""
    r = random.Random(seed); o = [0.0] * N(sec)
    for f, tau, a in modes:
        if f >= SR * 0.45: continue
        ph = r.random() * TAU; w = TAU * f / SR; d = math.exp(-1 / (tau * SR))
        g = a
        for i in range(len(o)):
            o[i] += g * math.sin(ph + w * i)
            g *= d
            if g < 1e-5: break
    return o


def voice(sec, f0a, f0b, formants, seed=0, jitter=0.03, breath=0.08, att=0.02, rel=0.08,
          vib=0.0, vibf=5.0, shimmer=0.1, sub=0.0, contour=None):
    """Voz por formantes: fonte glotal (dente de serra suavizado, com jitter) → filtros de formante.
    contour(t01) opcional devolve o fator de f0 (curva de altura)."""
    r = random.Random(seed); L = N(sec); src = []; ph = 0.0; jit = 1.0; amp = 1.0
    for i in range(L):
        t01 = i / L
        f = f0a * (f0b / f0a) ** t01 if contour is None else f0a * contour(t01)
        f *= 1 + vib * math.sin(TAU * vibf * i / SR)
        ph += f * jit / SR
        if ph >= 1.0:
            ph -= 1.0; jit = 1 + r.uniform(-jitter, jitter); amp = 1 + r.uniform(-shimmer, shimmer)
        s = (1 - 2 * ph) * amp
        if sub: s += sub * (1 if (ph < 0.5) else -1) * 0.3
        src.append(s + breath * r.uniform(-1, 1))
    src = lp(src, 2500)
    out = [0.0] * L
    for f, bw, g in formants:
        y = bp(src, f, max(0.5, f / bw))
        for i in range(L): out[i] += y[i] * g
    return env(out, att=att, rel=rel)


def grains(sec, count, seed, f_lo=2000, f_hi=8000, dur=0.003, shape=2.0, amp=(0.2, 1.0)):
    """Grãos curtos (areia, cascalho, crepitar), mais densos no começo (shape)."""
    r = random.Random(seed); o = zeros(sec)
    for _ in range(count):
        t0 = sec * (r.random() ** shape)
        g = noise(dur, r.randint(0, 99999))
        g = env(bp(g, r.uniform(f_lo, f_hi), 2.0), att=0.0005, tau=dur / 3)
        add(o, g, t0, r.uniform(*amp) * (1 - t0 / sec) ** 0.7)
    return o


def reverb(x, wet=0.25, room=0.78, damp=0.35, tail=0.8):
    x = x + [0.0] * N(tail)
    k = SR / 44100
    combs = [int(l * k) for l in (1116, 1188, 1277, 1356, 1422, 1491)]
    out = [0.0] * len(x)
    for L in combs:
        buf = [0.0] * L; idx = 0; store = 0.0
        for i, v in enumerate(x):
            y = buf[idx]
            store = y * (1 - damp) + store * damp
            buf[idx] = v + store * room
            idx += 1
            if idx == L: idx = 0
            out[i] += y
    for L in (int(556 * k), int(441 * k)):
        buf = [0.0] * L; idx = 0
        for i, v in enumerate(out):
            b = buf[idx]; y = -v + b
            buf[idx] = v + b * 0.5
            idx += 1
            if idx == L: idx = 0
            out[i] = y
    g = wet / len(combs)
    return [d + w * g for d, w in zip(x, out)]


def thump(sec, f0, f1, tau, seed=0):
    o = []; ph = 0.0
    for i in range(N(sec)):
        t = i / SR; f = f1 + (f0 - f1) * math.exp(-t / (tau * 0.6))
        ph += f / SR; o.append(math.sin(TAU * ph) * math.exp(-t / tau))
    return o


def whoosh(sec, f0, f1, q=1.2, seed=0, att=0.3):
    return env(bp(noise(sec, seed), f0, q, f1), att=sec * att, curve=1.5)


def fire(sec, seed, crackles=40):
    roar = env(lp(hp(noise(sec, seed), 120), 700), att=sec * 0.25, curve=1.2)
    cr = grains(sec, crackles, seed + 1, 1500, 5000, dur=0.004, shape=1.0, amp=(0.3, 1.0))
    return add(roar, cr, 0.0, 0.6)


def bell(sec, f, seed=0, bright=1.0):
    # sino/glockenspiel: parciais inarmônicas com decaimentos diferentes
    return modal(sec, [(f * 1.0, 1.2, 1.0), (f * 2.76, 0.5, 0.45 * bright), (f * 5.40, 0.25, 0.25 * bright),
                       (f * 8.93, 0.12, 0.12 * bright)], seed)


def church_bell(sec, f, seed=0):
    return modal(sec, [(f * 0.5, 2.5, 0.6), (f, 1.8, 1.0), (f * 1.2, 1.4, 0.5), (f * 1.5, 1.1, 0.35),
                       (f * 2.0, 0.9, 0.4), (f * 2.5, 0.6, 0.2), (f * 3.0, 0.4, 0.12)], seed)


def hz(m): return 440.0 * 2 ** ((m - 69) / 12)


# vogais (formantes: freq, largura, ganho)
UH = [(570, 90, 1.0), (840, 110, 0.55), (2410, 160, 0.22), (3200, 200, 0.1)]
AH = [(700, 110, 1.0), (1220, 120, 0.6), (2600, 170, 0.25), (3300, 220, 0.1)]
OH_LOW = [(400, 150, 1.0), (800, 180, 0.6), (2400, 300, 0.15)]


def scale_f(fs, k): return [(f * k, b * k, g) for f, b, g in fs]


# =============================================================== Hordas do Deserto
def rise(d):
    p = lambda x: os.path.join(d, x + ".wav")
    # Thompson .45: estalo + corpo + baque + mecanismo + sala
    s = zeros(0.3)
    add(s, env(hp(noise(0.02, 1), 900), att=0.0003, tau=0.005), 0, 1.0)
    add(s, env(bp(noise(0.12, 2), 520, 0.9), att=0.0005, tau=0.025), 0, 0.9)
    add(s, thump(0.12, 120, 55, 0.03), 0, 0.8)
    add(s, modal(0.05, [(2600, 0.008, 1), (4100, 0.006, 0.6)], 3), 0.0, 0.25)
    s = lp(reverb(s, wet=0.18, room=0.7, tail=0.25), 7000)
    save(p("shoot"), s, 0.4)
    # bala na múmia: baque em pano + areia espirrando
    h = zeros(0.18)
    add(h, env(bp(noise(0.1, 11), 380, 1.0), att=0.001, tau=0.02), 0, 1.0)
    add(h, thump(0.08, 150, 80, 0.02), 0, 0.5)
    add(h, hp(grains(0.15, 60, 12, 3000, 9000, dur=0.002, shape=1.5, amp=(0.1, 0.4)), 2000), 0.005, 1.0)
    save(p("enemy_hit"), lp(h, 8000), 0.26)
    # múmia virando areia: sopro + chuva de grãos + baque leve
    dd = zeros(0.8)
    add(dd, whoosh(0.5, 400, 1400, 0.8, 21, att=0.08), 0, 0.7)
    add(dd, hp(grains(0.75, 420, 22, 2500, 9000, dur=0.0025, shape=1.6, amp=(0.1, 0.5)), 1500), 0.02, 1.2)
    add(dd, thump(0.15, 110, 60, 0.04), 0, 0.35)
    save(p("enemy_die"), reverb(dd, wet=0.15, tail=0.3), 0.3)
    # gemidos: homem "uf" grave, mulher "uf" agudo
    for name, f0a, f0b, k, seed in (("player_hurt", 135, 95, 1.0, 31), ("player_hurt_f", 285, 210, 1.17, 32)):
        v = voice(0.24, f0a, f0b, scale_f(UH, k), seed=seed, jitter=0.03, breath=0.18, att=0.012, rel=0.1)
        b = zeros(0.3); add(b, v, 0.0, 1.0); add(b, thump(0.1, 120, 70, 0.03), 0, 0.25)
        save(p(name), reverb(b, wet=0.1, tail=0.2), 0.36)
    # subir de nível: sininhos (glockenspiel) em arpejo + brilho
    lv = zeros(1.4)
    for i, m in enumerate((76, 80, 83, 88)):
        add(lv, bell(1.0, hz(m), 40 + i, bright=0.8), i * 0.085, 0.8)
    save(p("level_up"), reverb(lv, wet=0.35, tail=0.8), 0.33)


def rise_music(path):
    """Ambiente egípcio: oud dedilhado, ney soprado, darbuka leve, drone. Mi frígio dominante,
    84 bpm, 16 compassos em loop sem emenda (cauda volta ao começo). 22 kHz para ficar leve."""
    global SR
    SR = 22050
    BEAT = 60 / 84; BAR = 4 * BEAT; bars = 16; L = N(bars * BAR)
    track = [0.0] * L

    def put(part, t, g):
        i0 = N(t) if t > 0 else 0
        for i, v in enumerate(part): track[(i0 + i) % L] += v * g

    def oud(f, sec, seed):
        r = random.Random(seed); P = max(2, int(SR / f)); buf = [r.uniform(-1, 1) for _ in range(P)]; o = []
        for i in range(N(sec)):
            j = i % P; x = buf[j]; buf[j] = 0.993 * 0.5 * (x + buf[(j + 1) % P]); o.append(x)
        body = bp(o, 260, 1.2)
        return [a * 0.6 + b * 0.8 for a, b in zip(lp(o, 3000), body)]

    def ney(f, sec, seed):
        r = random.Random(seed); o = []; ph = 0.0
        for i in range(N(sec)):
            t = i / SR
            ff = f * (1 + 0.007 * math.sin(TAU * 5 * t) * min(1, t / 0.4))
            ph += ff / SR
            o.append(math.sin(TAU * ph) + 0.15 * math.sin(2 * TAU * ph) + 0.35 * r.uniform(-1, 1))
        o = bp(o, f, 3.0)
        return env(o, att=0.08, rel=0.15)

    def doum(seed):
        return add(thump(0.35, 110, 70, 0.09), env(lp(noise(0.05, seed), 900), att=0.001, tau=0.01), 0, 0.3)

    def tek(seed):
        return env(bp(noise(0.06, seed), 2600, 2.0), att=0.0005, tau=0.012)

    # drone do mi grave (cordas suaves)
    dr = []
    for i in range(L):
        t = i / SR
        dr.append(sum(math.sin(TAU * hz(40) * m * t * (1 + det)) / m for m, det in ((1, 0), (2, 0.002), (3, -0.001))))
    dr = lp(dr, 600)
    for i in range(L): track[i] += dr[i] * 0.10

    CH = [[52, 56, 59], [53, 57, 60], [52, 56, 59], [50, 53, 57]] * 4
    for b in range(bars):
        t0 = b * BAR; v = CH[b]
        for k, idx in enumerate([0, 1, 2, 1, 0, 2, 1, 2]):
            put(oud(hz(v[idx] + 12), 0.9, b * 8 + k), t0 + k * BEAT / 2, 0.30 if k % 2 == 0 else 0.22)
        put(doum(b), t0, 0.45); put(tek(b + 100), t0 + BEAT * 1.5, 0.18)
        put(doum(b + 200), t0 + BEAT * 2, 0.32); put(tek(b + 300), t0 + BEAT * 3, 0.18); put(tek(b + 400), t0 + BEAT * 3.5, 0.12)
    MEL = [(76, 2), (77, 1), (76, 1), (74, 2), (72, 2), (71, 3), (None, 1), (72, 1), (74, 1), (76, 2), (77, 2), (76, 4),
           (79, 2), (77, 1), (76, 1), (74, 2), (72, 2), (71, 2), (72, 1), (71, 1), (68, 4), (None, 4),
           (76, 2), (77, 1), (76, 1), (74, 2), (72, 2), (71, 3), (None, 1), (69, 1), (71, 1), (72, 2), (71, 2), (68, 4), (None, 4)]
    t = 0.0; total = bars * 4
    for m, dbeats in MEL:
        if t >= total: break
        if m is not None:
            put(ney(hz(m), dbeats * BEAT * 0.95, int(t * 10)), t * BEAT, 0.5)
        t += dbeats
    out = reverb(track, wet=0.3, room=0.8, tail=0.0)
    save(path, out, 0.6)
    SR = 44100


# =============================================================== A Última Muralha
def wall(d):
    p = lambda x: os.path.join(d, x + ".wav")
    # esqueleto levando golpe: estalo de osso + ressonância de madeira seca
    h = zeros(0.2)
    for k, t0 in enumerate((0.0, 0.012, 0.03)):
        add(h, env(bp(noise(0.02, 100 + k), 3000, 2.0), att=0.0003, tau=0.003), t0, 0.8)
    add(h, modal(0.15, [(620, 0.03, 1), (1350, 0.02, 0.6), (2300, 0.012, 0.4)], 103), 0, 0.6)
    add(h, thump(0.08, 140, 80, 0.02), 0, 0.4)
    save(p("enemy_hurt"), reverb(h, wet=0.12, tail=0.2), 0.32)
    # lobo levando dano: ganido (voz nasal aguda, sobe e cai)
    def yelp_c(t): return 1.0 + 0.5 * math.sin(math.pi * min(1, t * 2.5)) if t < 0.3 else 1.5 - 0.7 * (t - 0.3) / 0.7
    w = voice(0.45, 620, 620, [(900, 160, 1.0), (2100, 220, 0.5), (3300, 300, 0.2)], seed=110,
              jitter=0.02, breath=0.15, att=0.01, rel=0.15, vib=0.02, vibf=14, contour=yelp_c)
    save(p("wolf_hurt"), reverb(w, wet=0.12, tail=0.25), 0.32)
    # Jon levando golpe: cota de malha tilintando + baque no couro + "uf"
    j = zeros(0.4)
    add(j, grains(0.15, 40, 120, 3500, 7500, dur=0.01, shape=1.3, amp=(0.2, 0.6)), 0, 0.6)
    add(j, env(bp(noise(0.08, 121), 300, 1.0), att=0.001, tau=0.02), 0, 0.9)
    add(j, thump(0.1, 130, 70, 0.03), 0, 0.5)
    add(j, voice(0.22, 120, 88, UH, seed=122, breath=0.2, att=0.015, rel=0.1), 0.03, 0.9)
    save(p("jon_hurt"), reverb(j, wet=0.12, tail=0.2), 0.36)
    # esqueleto desmontando: ossos caindo + baque
    e = zeros(0.8); r = random.Random(130)
    for k in range(26):
        t0 = 0.55 * (r.random() ** 1.4)
        f = r.uniform(500, 1800)
        add(e, modal(0.08, [(f, 0.02, 1), (f * 2.3, 0.01, 0.5)], 131 + k), t0, r.uniform(0.2, 0.6))
        add(e, env(bp(noise(0.01, 200 + k), 3500, 2), att=0.0003, tau=0.002), t0, 0.4)
    add(e, thump(0.2, 120, 60, 0.05), 0.05, 0.5)
    save(p("enemy_die"), reverb(e, wet=0.18, tail=0.3), 0.32)
    # vida perdida: sino grave ao longe
    save(p("life_lost"), reverb(church_bell(2.2, 196, 140), wet=0.3, tail=1.0), 0.34)
    # barricada: madeira batida / quebrando
    b = zeros(0.35)
    add(b, modal(0.3, [(180, 0.07, 1), (410, 0.05, 0.7), (760, 0.03, 0.5), (1250, 0.02, 0.3)], 150), 0, 0.8)
    add(b, env(bp(noise(0.05, 151), 1800, 1.2), att=0.0005, tau=0.008), 0, 0.5)
    add(b, thump(0.12, 100, 55, 0.04), 0, 0.6)
    save(p("barricade_hit"), reverb(b, wet=0.12, tail=0.25), 0.36)
    br = zeros(1.0); r = random.Random(160)
    for k in range(14):
        t0 = 0.5 * (r.random() ** 1.3); f = r.uniform(150, 500)
        add(br, modal(0.25, [(f, 0.05, 1), (f * 2.2, 0.03, 0.6), (f * 4.1, 0.015, 0.3)], 161 + k), t0, r.uniform(0.3, 0.8))
    add(br, env(hp(noise(0.5, 170), 1500), att=0.002, tau=0.08), 0, 0.5)
    add(br, thump(0.3, 90, 40, 0.08), 0, 0.8)
    save(p("barricade_break"), reverb(br, wet=0.22, tail=0.5), 0.4)
    # golpe genérico (couro/carne)
    m = zeros(0.2)
    add(m, env(bp(noise(0.1, 180), 260, 1.0), att=0.001, tau=0.025), 0, 1.0)
    add(m, env(bp(noise(0.05, 181), 900, 1.5), att=0.0005, tau=0.01), 0, 0.5)
    add(m, thump(0.1, 110, 60, 0.03), 0, 0.6)
    save(p("melee_hit"), m, 0.3)
    # Rei do Gelo: rugido gelado (voz grave áspera + vento)
    def roar_c(t): return 1.0 + 0.25 * math.sin(math.pi * min(1, t * 1.6)) - 0.2 * t
    rr = voice(1.6, 78, 78, scale_f(AH, 0.85), seed=190, jitter=0.12, shimmer=0.35, breath=0.5, att=0.15,
               rel=0.5, sub=0.6, contour=roar_c)
    add(rr, env(bp(noise(1.6, 191), 900, 0.6), att=0.3, curve=1.0), 0, 0.25)
    save(p("boss_roar"), reverb(rr, wet=0.35, tail=1.0), 0.45)
    # passo do gigante: baque grave + terra + pedrinhas
    g = zeros(0.6)
    add(g, thump(0.5, 70, 32, 0.13), 0, 1.0)
    add(g, env(lp(noise(0.3, 200), 300), att=0.002, tau=0.08), 0, 0.6)
    add(g, grains(0.4, 25, 201, 800, 3000, dur=0.006, shape=1.2, amp=(0.1, 0.4)), 0.03, 0.4)
    save(p("giant_stomp"), reverb(g, wet=0.15, tail=0.3), 0.45)
    # dragão: rugido enorme, sopro de vento gelado, gelo trincando
    def dr_c(t): return 1.0 + 0.3 * math.sin(math.pi * min(1, t * 1.3)) - 0.25 * t
    dg = voice(2.3, 52, 52, scale_f(AH, 0.75), seed=210, jitter=0.15, shimmer=0.4, breath=0.6, att=0.25,
               rel=0.8, sub=0.8, contour=dr_c)
    add(dg, env(bp(noise(2.3, 211), 500, 0.5), att=0.4, curve=1.0), 0, 0.3)
    save(p("dragon_roar"), reverb(dg, wet=0.45, room=0.85, tail=1.4), 0.5)
    bz = zeros(1.4)
    add(bz, env(bp(noise(1.3, 220), 600, 0.7, 1500), att=0.35, curve=1.3), 0, 1.0)
    add(bz, env(hp(noise(1.3, 221), 5000), att=0.4, curve=1.5), 0, 0.15)
    add(bz, grains(1.2, 60, 222, 4000, 9000, dur=0.003, shape=1.0, amp=(0.05, 0.2)), 0.2, 1.0)
    save(p("dragon_breath"), reverb(bz, wet=0.2, tail=0.4), 0.3)
    ic = zeros(0.9); r = random.Random(230)
    for k in range(6):
        add(ic, env(hp(noise(0.03, 231 + k), 2000), att=0.0002, tau=0.006), 0.025 * k * r.uniform(0.5, 1.5), 0.7)
    for k in range(18):
        f = r.uniform(2500, 6500)
        add(ic, modal(0.25, [(f, 0.06, 1), (f * 1.47, 0.04, 0.5)], 240 + k), 0.03 + 0.5 * r.random() ** 1.5, r.uniform(0.1, 0.35))
    add(ic, thump(0.15, 120, 60, 0.04), 0, 0.5)
    save(p("ice_crack"), reverb(ic, wet=0.25, tail=0.6), 0.36)
    # espada: corte no ar + tinido de aço (barra livre) + estalo do impacto
    def sword(seed):
        s = zeros(0.6)
        add(s, whoosh(0.1, 500, 2200, 1.0, seed, att=0.6), 0, 0.5)
        add(s, env(hp(noise(0.01, seed + 1), 1500), att=0.0002, tau=0.002), 0.07, 0.8)
        f = 880 * random.Random(seed).uniform(0.95, 1.05)
        add(s, modal(0.5, [(f, 0.35, 1), (f * 2.76, 0.2, 0.55), (f * 5.40, 0.1, 0.35), (f * 8.93, 0.05, 0.2)], seed + 2), 0.07, 0.4)
        return s
    save(p("sword_hit"), reverb(sword(250), wet=0.15, tail=0.3), 0.32)
    sf = sword(260)
    add(sf, fire(0.5, 261, crackles=25), 0.05, 0.8)
    add(sf, whoosh(0.35, 250, 900, 0.8, 262, att=0.2), 0.04, 0.6)
    save(p("sword_fire_hit"), reverb(sf, wet=0.15, tail=0.3), 0.34)
    ig = zeros(1.3)
    add(ig, whoosh(0.7, 200, 1400, 0.9, 270, att=0.7), 0, 0.8)
    add(ig, fire(1.2, 271, crackles=60), 0.2, 0.8)
    save(p("sword_ignite"), reverb(ig, wet=0.2, tail=0.4), 0.35)
    # vitória: sinos em acorde maior + coro "ah"; derrota: sino grave + coro menor
    for name, notes, bellf in (("victory", (60, 64, 67, 72), 523.25), ("defeat", (57, 60, 64, 69), 130.8)):
        v = zeros(3.0)
        for i, m in enumerate(notes):
            add(v, voice(2.6, hz(m), hz(m) * (0.985 if name == "defeat" else 1.0), scale_f(AH, 1.1), seed=280 + i,
                         jitter=0.01, breath=0.1, att=0.4, rel=1.0, vib=0.006, vibf=5), 0.05 * i, 0.45)
        if name == "victory":
            for i, m in enumerate((72, 76, 79, 84)):
                add(v, bell(1.6, hz(m), 290 + i), i * 0.12, 0.5)
        else:
            add(v, church_bell(3.0, bellf, 295), 0, 0.9)
        save(p(name), reverb(v, wet=0.4, tail=1.2), 0.4)


if __name__ == "__main__":
    game, out = sys.argv[1], sys.argv[2]
    if game != "rise_music": os.makedirs(out, exist_ok=True)
    if game == "rise":
        rise(out)
    elif game == "rise_music":
        rise_music(out)
    else:
        wall(out)
