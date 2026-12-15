"""Sintetizador de efeitos retrô (estilo sfxr) + músicas simples em loop, só stdlib.
Uso: python3 -I synth.py <pasta_saida> <imhotep|wall>"""
import math, random, struct, sys, wave, os

SR = 22050
TAU = 2 * math.pi


def save(path, s, vol=0.9):
    peak = max(1e-9, max(abs(x) for x in s))
    k = vol / peak if peak > vol else 1.0
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * k)) * 32767)) for x in s))


def n(sec): return int(sec * SR)


def env(i, total, a=0.005, d=None, curve=2.0):
    t = i / SR; T = total / SR
    if t < a: return t / a
    d = d if d is not None else T - a
    x = max(0.0, 1 - (t - a) / max(d, 1e-6))
    return x ** curve


def osc(kind, ph):
    p = ph % 1.0
    if kind == "sin": return math.sin(TAU * p)
    if kind == "sq": return 1.0 if p < 0.5 else -1.0
    if kind == "saw": return 2 * p - 1
    if kind == "tri": return 4 * abs(p - 0.5) - 1
    raise ValueError(kind)


def tone(sec, f0, f1=None, kind="sq", a=0.005, curve=2.0, vib=0.0, vibf=6.0):
    f1 = f0 if f1 is None else f1
    N = n(sec); out = []; ph = 0.0
    for i in range(N):
        r = i / N
        f = f0 * (f1 / f0) ** r
        f *= 1 + vib * math.sin(TAU * vibf * i / SR)
        ph += f / SR
        out.append(osc(kind, ph) * env(i, N, a, curve=curve))
    return out


def noise(sec, a=0.002, curve=2.0, lp=1.0, seed=0):
    rnd = random.Random(seed); N = n(sec); out = []; y = 0.0
    for i in range(N):
        y += lp * (rnd.uniform(-1, 1) - y)
        out.append(y * env(i, N, a, curve=curve))
    return out


def lowpass(s, k):
    y = 0.0; o = []
    for x in s:
        y += k * (x - y); o.append(y)
    return o


def mix(*parts):
    L = max(len(p) for p, _ in parts); o = [0.0] * L
    for p, g in parts:
        for i, x in enumerate(p): o[i] += x * g
    return o


def cat(*parts):
    o = []
    for p in parts: o += p
    return o


def silence(sec): return [0.0] * n(sec)


def at(base, part, t, g=1.0):
    i0 = n(t)
    need = i0 + len(part)
    if need > len(base): base += [0.0] * (need - len(base))
    for i, x in enumerate(part): base[i0 + i] += x * g
    return base


def arp(freqs, step, kind="sq", dur=None):
    o = []
    for f in freqs: o += tone(dur or step, f, kind=kind, curve=1.5)[: n(step)] + [0.0] * max(0, n(step) - n(dur or step))
    return o


def note_hz(m): return 440.0 * 2 ** ((m - 69) / 12)


# --------------------------------------------------------------- músicas
def music(bpm, bars, scale_root, scale, melody, bass, lead="sq", drum="tribal", pad=None, seed=1):
    """melody/bass: listas de (grau_da_escala | None, duração_em_colcheias)."""
    beat = 60 / bpm; eighth = beat / 2
    total = bars * 4 * beat
    out = [0.0] * n(total)

    def deg(d, octv=0):
        o, i = divmod(d, len(scale))
        return note_hz(scale_root + scale[i] + 12 * (o + octv))

    def seq(pattern, octv, kind, g, legato=0.9, curve=1.2, vib=0.0):
        t = 0.0
        while t < total - 1e-6:
            for d, l in pattern:
                if t >= total - 1e-6: break
                dur = l * eighth
                if d is not None:
                    at(out, tone(dur * legato, deg(d, octv), kind=kind, a=0.01, curve=curve, vib=vib), t, g)
                t += dur

    seq(melody, 1, lead, 0.18, vib=0.004)
    seq(bass, -1, "tri", 0.32, legato=0.95, curve=0.6)
    if pad:
        for k in range(int(total / (2 * beat * 4))):
            for d in pad:
                at(out, tone(beat * 8, deg(d), kind="tri", a=0.6, curve=0.8), k * beat * 8, 0.06)
    rnd = random.Random(seed)
    for b in range(int(total / beat)):
        t = b * beat
        if drum == "tribal":
            if b % 4 in (0, 2): at(out, mix((tone(0.22, 110, 45, "sin", curve=3), 1), (noise(0.05, lp=0.3, seed=b), 0.3)), t, 0.55)
            if b % 4 == 3: at(out, tone(0.12, 220, 150, "sin", curve=3), t + beat / 2, 0.3)
            at(out, noise(0.04, lp=0.9, seed=rnd.randint(0, 9999)), t + beat / 2, 0.12)
        elif drum == "march":
            if b % 2 == 0: at(out, tone(0.3, 80, 40, "sin", curve=3), t, 0.6)
            if b % 4 == 2: at(out, noise(0.12, lp=0.6, seed=b), t, 0.25)
            at(out, noise(0.025, lp=0.95, seed=rnd.randint(0, 9999)), t, 0.07)
    # emenda suave do loop
    f = n(0.02)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    return out


# --------------------------------------------------------------- Rise of Imhotep
def imhotep(d):
    p = lambda name: os.path.join(d, name + ".wav")
    # Thompson: estalo curto + ruído grave
    save(p("shoot"), mix((noise(0.09, lp=0.8, curve=4, seed=1), 1), (tone(0.07, 180, 60, "sq", curve=4), 0.35)), 0.5)
    save(p("enemy_hit"), mix((noise(0.06, lp=0.35, curve=3, seed=2), 1), (tone(0.06, 300, 120, "sq", curve=3), 0.3)), 0.6)
    # múmia desfazendo: gemido descendo + poeira
    groan = tone(0.45, 160, 70, "saw", a=0.02, curve=1.5, vib=0.04, vibf=9)
    save(p("enemy_die"), mix((lowpass(groan, 0.25), 1), (noise(0.4, lp=0.15, curve=2, seed=3), 0.6)), 0.6)
    save(p("player_hurt"), mix((tone(0.18, 420, 160, "sq", curve=2), 0.7), (noise(0.12, lp=0.5, seed=4), 0.5)), 0.7)
    # subir de nível: arpejo frígio dominante (clima egípcio)
    lv = arp([note_hz(m) for m in (64, 65, 68, 71, 76)], 0.07, "sq", 0.12)
    save(p("level_up"), mix((lv, 1), (tone(0.5, note_hz(88), kind="tri", curve=1.5), 0.0)), 0.6)
    save(p("upgrade_pick"), mix((tone(0.08, 660, 880, "sq", curve=2), 0.6), (tone(0.25, 1320, kind="tri", curve=2), 0.5)), 0.6)
    save(p("ui_click"), tone(0.05, 900, 600, "sq", curve=3), 0.4)
    # gongo de onda nova
    gong = mix((tone(2.2, 98, 96, "sin", a=0.005, curve=1.6, vib=0.003, vibf=4), 1), (tone(2.0, 247, 245, "sin", curve=2.2), 0.4),
               (tone(1.6, 333, kind="sin", curve=2.8), 0.25), (noise(0.08, lp=0.5, seed=5), 0.3))
    save(p("wave_start"), gong, 0.7)
    go = arp([note_hz(m) for m in (64, 63, 60, 56)], 0.28, "saw", 0.3)
    save(p("game_over"), lowpass(go, 0.35), 0.7)
    # música: E frígio dominante, 100 bpm, 16 compassos
    E = 52; scale = [0, 1, 4, 5, 7, 8, 10]
    mel = [(4, 2), (5, 1), (4, 1), (2, 2), (1, 2), (0, 3), (None, 1), (1, 1), (2, 1), (4, 2), (5, 2), (4, 4),
           (7, 2), (6, 1), (5, 1), (4, 2), (2, 2), (1, 2), (2, 1), (1, 1), (0, 4), (None, 4)]
    bass = [(0, 3), (0, 1), (None, 2), (0, 2), (0, 3), (0, 1), (1, 2), (0, 2)]
    save(p("music"), music(100, 16, E, scale, mel, bass, lead="saw", drum="tribal", pad=[0, 4]), 0.55)


# --------------------------------------------------------------- wall_defense
def wall(d):
    p = lambda name: os.path.join(d, name + ".wav")
    # flecha: corda + assobio
    twang = tone(0.12, 220, 180, "tri", curve=3)
    whoosh = lowpass(noise(0.22, a=0.03, curve=1.5, lp=0.9, seed=11), 0.5)
    save(p("arrow_shoot"), mix((twang, 0.8), (whoosh, 0.5)), 0.45)
    save(p("arrow_hit"), mix((noise(0.05, lp=0.5, curve=3, seed=12), 1), (tone(0.04, 500, 200, "sq", curve=3), 0.25)), 0.5)
    # barril de fogo: lançamento + explosão
    save(p("fire_launch"), lowpass(noise(0.35, a=0.05, curve=1.2, lp=0.7, seed=13), 0.3), 0.5)
    boom = mix((lowpass(noise(0.7, lp=0.4, curve=2, seed=14), 0.2), 1), (tone(0.5, 90, 35, "sin", curve=2.5), 0.8))
    save(p("fire_explode"), boom, 0.65)
    # obsidiana: zap cristalino
    zap = mix((tone(0.25, 1800, 700, "sin", curve=2), 0.6), (tone(0.25, 2400, 900, "tri", curve=2.5), 0.3),
              (noise(0.08, lp=0.95, curve=3, seed=15), 0.2))
    save(p("crystal_shoot"), zap, 0.45)
    save(p("enemy_die"), mix((noise(0.3, lp=0.25, curve=2, seed=16), 1), (tone(0.25, 300, 90, "saw", curve=2), 0.35)), 0.55)
    # osso / passo pesado de gigante
    save(p("giant_stomp"), mix((tone(0.4, 70, 35, "sin", curve=2), 1), (lowpass(noise(0.25, lp=0.3, seed=17), 0.3), 0.6)), 0.7)
    save(p("boss_roar"), lowpass(mix((tone(1.2, 110, 55, "saw", a=0.08, curve=1.2, vib=0.06, vibf=7), 1),
                                     (noise(1.2, a=0.1, lp=0.3, curve=1.4, seed=18), 0.7)), 0.18), 0.75)
    save(p("melee_hit"), mix((noise(0.07, lp=0.7, curve=3, seed=19), 1), (tone(0.08, 900, 400, "sq", curve=4), 0.3)), 0.55)
    save(p("barricade_hit"), mix((tone(0.12, 160, 110, "tri", curve=3), 1), (noise(0.1, lp=0.4, curve=3, seed=20), 0.7)), 0.55)
    save(p("barricade_break"), mix((lowpass(noise(0.6, lp=0.5, curve=1.8, seed=21), 0.35), 1),
                                   (cat(tone(0.1, 140, 90, "tri"), tone(0.1, 120, 80, "tri"), tone(0.15, 100, 60, "tri")), 0.8)), 0.65)
    save(p("tower_build"), cat(*(mix((tone(0.09, f, f * 0.8, "tri", curve=3), 1), (noise(0.05, lp=0.4, seed=22 + k), 0.6))
                                 for k, f in enumerate((180, 200, 240)))), 0.55)
    save(p("coin"), cat(tone(0.06, 988, kind="sq", curve=1.5), tone(0.22, 1319, kind="sq", curve=2)), 0.35)
    save(p("life_lost"), mix((tone(0.35, 330, 165, "sq", curve=1.5), 0.6), (tone(0.35, 311, 155, "sq", curve=1.5), 0.4)), 0.55)
    # trompa de guerra (onda nova)
    horn = lowpass(mix((tone(1.6, 110, 116, "saw", a=0.15, curve=0.8, vib=0.008, vibf=5), 1),
                       (tone(1.6, 165, 172, "saw", a=0.2, curve=0.8, vib=0.008, vibf=5), 0.5)), 0.12)
    save(p("wave_start"), horn, 0.7)
    save(p("victory"), arp([note_hz(m) for m in (60, 64, 67, 72, 67, 72)], 0.14, "sq", 0.2) + tone(0.6, note_hz(76), kind="sq", curve=1.2), 0.5)
    save(p("defeat"), lowpass(arp([note_hz(m) for m in (57, 56, 55, 52)], 0.35, "saw", 0.4), 0.3), 0.65)
    save(p("ui_click"), tone(0.05, 900, 600, "sq", curve=3), 0.4)
    # música: Ré menor natural, 84 bpm, clima frio
    D = 50; scale = [0, 2, 3, 5, 7, 8, 10]
    mel = [(0, 2), (2, 2), (4, 4), (3, 2), (2, 2), (1, 4), (0, 2), (1, 2), (2, 3), (4, 1), (5, 4), (4, 4),
           (7, 4), (6, 2), (5, 2), (4, 4), (2, 4), (3, 2), (1, 2), (0, 8), (None, 4)]
    bass = [(0, 4), (0, 4), (5, 4), (5, 4), (3, 4), (3, 4), (4, 4), (4, 4)]
    save(p("music"), music(84, 16, D, scale, mel, bass, lead="tri", drum="march", pad=[0, 2, 4]), 0.55)


if __name__ == "__main__":
    out, which = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    {"imhotep": imhotep, "wall": wall}[which](out)
    print("ok", sorted(os.listdir(out)))


# --------------------------------------------------------------- música de menu (Rise of Imhotep)
def imhotep_menu(d):
    """Calma: alaúde dedilhado (triângulo com ataque rápido) em E frígio dominante, drone grave,
    pandeiro leve. 72 bpm, 16 compassos (~53 s), emenda suave."""
    bpm = 72; beat = 60 / bpm; e8 = beat / 2; bars = 16
    total = bars * 4 * beat; out = [0.0] * n(total)
    root = 52; sc = [0, 1, 4, 5, 7, 8, 10]
    def deg(dg, o=0):
        q, i = divmod(dg, 7); return note_hz(root + sc[i] + 12 * (q + o))
    def pluck(f, dur, g):
        # duas cordas levemente desafinadas = timbre de alaúde
        return mix((tone(dur, f, kind="tri", a=0.003, curve=3.2), g), (tone(dur, f * 1.004, kind="saw", a=0.003, curve=5), g * 0.25))
    mel = [(4, 2), (5, 1), (4, 1), (2, 4), (1, 2), (2, 1), (1, 1), (0, 4), (None, 2),
           (0, 1), (1, 1), (2, 2), (4, 2), (5, 3), (4, 1), (2, 2), (1, 2), (0, 6), (None, 2),
           (7, 2), (6, 1), (5, 1), (4, 4), (5, 2), (4, 1), (2, 1), (1, 4), (None, 2),
           (2, 1), (1, 1), (0, 2), (1, 2), (2, 2), (1, 2), (0, 8), (None, 4)]
    t = 0.0
    while t < total - 1e-6:
        for dg, l in mel:
            if t >= total - 1e-6: break
            if dg is not None:
                at(out, pluck(deg(dg, 1), min(l * e8 * 1.6, 2.0), 0.22), t)
                if l >= 4:  # trêmulo de alaúde nas notas longas
                    for k in range(1, int(l)):
                        at(out, pluck(deg(dg, 1), e8 * 1.2, 0.08), t + k * e8)
            t += l * e8
    # drone (tônica + quinta), respirando
    for k in range(int(total / (beat * 8))):
        at(out, tone(beat * 8, deg(0, -1), kind="tri", a=1.2, curve=0.7), k * beat * 8, 0.16)
        at(out, tone(beat * 8, deg(4, -1), kind="sin", a=1.5, curve=0.8), k * beat * 8, 0.07)
    # percussão de mão bem leve: dum (grave) e tak (agudo)
    for b in range(int(total / beat)):
        tb = b * beat
        if b % 4 == 0: at(out, tone(0.25, 95, 55, "sin", curve=3), tb, 0.35)
        if b % 4 == 2: at(out, tone(0.18, 120, 70, "sin", curve=3), tb + e8, 0.22)
        at(out, noise(0.03, lp=0.95, seed=900 + b), tb + e8, 0.05)
    f = n(0.03)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    save(os.path.join(d, "music_menu.wav"), out, 0.5)


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "imhotep_menu":
    pass


# --------------------------------------------------------------- música de menu (wall_defense)
def wall_menu(d):
    """Épica e fria: cordas graves sustentadas (dente de serra filtrado, ataque lento), violoncelo
    marcando um ostinato em colcheias, trompas na melodia, tímpanos lentos e vento. Ré menor,
    66 bpm, 16 compassos (~58 s), emenda suave. Melodia original."""
    bpm = 66; beat = 60 / bpm; e8 = beat / 2; bars = 16
    total = bars * 4 * beat; out = [0.0] * n(total)
    root = 50; sc = [0, 2, 3, 5, 7, 8, 10]                 # Ré menor natural
    def deg(dg, o=0):
        q, i = divmod(dg, 7); return note_hz(root + sc[i] + 12 * (q + o))
    def strings(f, dur, g, a=0.35):
        s = mix((tone(dur, f, kind="saw", a=a, curve=0.6, vib=0.004, vibf=5), 1),
                (tone(dur, f * 1.003, kind="saw", a=a, curve=0.6, vib=0.004, vibf=5.5), 0.8))
        return [x * g for x in lowpass(s, 0.12)]
    # acordes por compasso (graus): i  VI  III  VII  | i  iv  v  i ...
    prog = [(0, 2, 4), (5, 7, 9), (2, 4, 6), (6, 8, 10), (0, 2, 4), (3, 5, 7), (4, 6, 8), (0, 2, 4)]
    for b in range(bars):
        ch = prog[b % len(prog)]
        for k, dg in enumerate(ch):
            at(out, strings(deg(dg, -1 if k == 0 else 0), beat * 4.2, 0.10 if k else 0.14), b * 4 * beat)
        # ostinato de violoncelo: tônica do acorde em colcheias, com acento no 1 e no 3
        for i in range(8):
            f = deg(ch[0], -2 if i % 4 else -1) if i % 2 == 0 else deg(ch[0] + 4, -2)
            g = 0.16 if i % 4 == 0 else 0.10
            at(out, lowpass(tone(e8 * 0.9, f, kind="saw", a=0.01, curve=1.6), 0.2), b * 4 * beat + i * e8, g)
        # tímpano no 1 de cada compasso, rufo curto no fim de cada 4
        at(out, mix((tone(0.9, deg(ch[0], -2), deg(ch[0], -2) * 0.97, "sin", a=0.005, curve=2.2), 1),
                    (lowpass(noise(0.15, lp=0.5, seed=300 + b), 0.3), 0.4)), b * 4 * beat, 0.5)
        if b % 4 == 3:
            for r in range(6):
                at(out, tone(0.25, deg(0, -2), kind="sin", curve=3), b * 4 * beat + 3 * beat + r * beat / 6, 0.12 + r * 0.03)
    # trompa (melodia) entra no compasso 5 e repete — frases longas e graves
    mel = [(4, 4), (5, 2), (4, 2), (2, 6), (None, 2),
           (3, 4), (2, 2), (1, 2), (0, 6), (None, 2),
           (4, 3), (5, 1), (7, 4), (6, 4), (5, 2), (4, 2), (2, 8), (None, 4)]
    t = 4 * 4 * beat
    while t < total - 1e-6:
        for dg, l in mel:
            if t >= total - 1e-6: break
            if dg is not None:
                h = lowpass(mix((tone(l * e8 * 0.95, deg(dg), kind="saw", a=0.12, curve=0.9, vib=0.005, vibf=5), 1),
                                (tone(l * e8 * 0.95, deg(dg) * 0.5, kind="tri", a=0.12, curve=0.9), 0.5)), 0.09)
                at(out, h, t, 0.20)
            t += l * e8
    # vento gelado de fundo
    wind = lowpass(noise(total, a=2.0, curve=0.01, lp=0.6, seed=77), 0.02)
    for i in range(len(wind)):
        out[i] += wind[i] * 0.5 * (0.6 + 0.4 * math.sin(2 * math.pi * i / (SR * 7.0)))
    f = n(0.05)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    save(os.path.join(d, "music_menu.wav"), out, 0.55)


def wall_menu_dark(d):
    """Mais sombria (usuário 14/12): 52 bpm, Ré frígio (2ª menor), drone grave contínuo, coro
    sintético sem palavras (dente de serra bem filtrado + vibrato lento), sino grave tocando
    devagar, dissonâncias de 2ª menor, tambor distante e vento forte. Sem melodia alegre."""
    bpm = 52; beat = 60 / bpm; bars = 12
    total = bars * 4 * beat; out = [0.0] * n(total)
    root = 38; sc = [0, 1, 3, 5, 7, 8, 10]                # Ré frígio, uma oitava abaixo
    def deg(dg, o=0):
        q, i = divmod(dg, 7); return note_hz(root + sc[i] + 12 * (q + o))
    def choir(f, dur, g):
        s = mix((tone(dur, f, kind="saw", a=1.2, curve=0.5, vib=0.006, vibf=4.2), 1),
                (tone(dur, f * 1.006, kind="saw", a=1.4, curve=0.5, vib=0.006, vibf=3.7), 0.9),
                (tone(dur, f * 0.995, kind="tri", a=1.0, curve=0.5), 0.6))
        return [x * g for x in lowpass(lowpass(s, 0.06), 0.1)]
    # drone: tônica + quinta, o compasso inteiro, sempre
    for b in range(bars):
        at(out, lowpass(tone(beat * 4.3, deg(0, -1), kind="saw", a=0.8, curve=0.4), 0.04), b * 4 * beat, 0.30)
        at(out, tone(beat * 4.3, deg(4, -1), kind="sin", a=0.8, curve=0.4), b * 4 * beat, 0.10)
    # coro: acordes lentos de 2 compassos, com a 2ª menor (grau 1) roçando na tônica
    prog = [(0, 2, 4), (1, 3, 5), (5, 0, 2), (1, 4, 6), (0, 2, 4), (6, 1, 3)]
    for k in range(bars // 2):
        ch = prog[k % len(prog)]
        for v, dg in enumerate(ch):
            at(out, choir(deg(dg, 1 if v else 0), beat * 8.4, 0.07), k * 8 * beat)
    # sino grave: um toque a cada 2 compassos (parciais inarmônicas, decaimento longo)
    for k in range(bars // 2):
        f0 = deg(0) if k % 3 else deg(1)
        bell = mix((tone(5.0, f0, kind="sin", a=0.003, curve=2.2), 1), (tone(4.0, f0 * 2.76, kind="sin", curve=3), 0.35),
                   (tone(3.0, f0 * 5.4, kind="sin", curve=4), 0.15), (tone(5.0, f0 * 0.5, kind="sin", curve=1.8), 0.4))
        at(out, bell, k * 8 * beat + beat * 2, 0.22)
    # tambor distante, abafado: 1 e o "e" do 3
    for b in range(bars):
        for off, g in ((0.0, 0.45), (2.5, 0.25)):
            at(out, lowpass(mix((tone(0.7, 55, 38, "sin", curve=2.5), 1), (noise(0.2, lp=0.3, seed=b * 7 + int(off)), 0.3)), 0.3), b * 4 * beat + off * beat, g)
    # vento forte, subindo e descendo
    wind = lowpass(noise(total, a=2.0, curve=0.01, lp=0.7, seed=91), 0.03)
    for i in range(len(wind)):
        out[i] += wind[i] * 0.9 * (0.5 + 0.5 * math.sin(2 * math.pi * i / (SR * 9.0)))
    f = n(0.06)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    save(os.path.join(d, "music_menu.wav"), out, 0.6)


def hurt_sounds(d):
    """Sons de dano separados (usuário 14/12: "um som diferente do inimigo levando dano e um do Jon
    levando dano"). Antes os dois tocavam o mesmo `melee_hit`. Suaves, sem agudo cortante."""
    p = lambda x: os.path.join(d, x + ".wav")
    # inimigo (morto-vivo) levando golpe: estalo seco de osso + ruído gelado curto
    bone = mix((tone(0.05, 520, 300, "tri", a=0.001, curve=4), 1), (lowpass(noise(0.07, a=0.001, curve=3, seed=201), 0.4), 0.6))
    save(p("enemy_hurt"), lowpass(bone, 0.5), 0.32)
    # Jon levando golpe: baque de metal na armadura + "uf" grave
    jon = [0.0] * n(0.24)
    at(jon, lowpass(noise(0.06, a=0.001, curve=3, seed=202), 0.3), 0.0, 0.7)
    at(jon, tone(0.05, 260, 220, "tri", a=0.001, curve=3.5), 0.0, 0.5)
    at(jon, lowpass(tone(0.16, 210, 140, "sin", a=0.008, curve=2.2), 0.3), 0.04, 0.9)
    save(p("jon_hurt"), jon, 0.36)


def dragon_sounds(d):
    """Dragão de gelo (usuário 14/12: "o dragão tem que fazer um som também"): rugido grave ao
    entrar, sopro de gelo chiando enquanto congela a torre, gelo trincando quando ela quebra."""
    p = lambda x: os.path.join(d, x + ".wav")
    # rugido: serra grave descendo com vibrato + rosnado de ruído, filtrado (sem estourar)
    roar = mix((tone(1.6, 120, 62, "saw", a=0.12, curve=1.4, vib=0.05, vibf=11), 1),
               (tone(1.6, 181, 95, "saw", a=0.12, curve=1.4, vib=0.04, vibf=13), 0.5),
               (lowpass(noise(1.6, a=0.15, curve=1.6, seed=301), 0.12), 0.8))
    save(p("dragon_roar"), lowpass(roar, 0.18), 0.5)
    # sopro de gelo: chiado de vento frio que cresce e some (1,2 s = BREATH_TIME)
    s = noise(1.3, a=0.25, curve=1.2, seed=302)
    lo = lowpass(s, 0.05)
    breath = lowpass([x - y for x, y in zip(s, lo)], 0.4)
    save(p("dragon_breath"), breath, 0.3)
    # gelo trincando: estalos agudos curtos rareando + baque abafado
    crack = [0.0] * n(0.6); r = random.Random(303)
    at(crack, lowpass(noise(0.15, a=0.001, curve=3, seed=304), 0.15), 0.0, 0.8)
    for _ in range(40):
        t0 = 0.4 * r.random() ** 1.5
        at(crack, tone(0.012, r.uniform(1800, 3800), None, "tri", a=0.0005, curve=4), t0, r.uniform(0.15, 0.4) * (1 - t0 / 0.5))
    save(p("ice_crack"), lowpass(crack, 0.55), 0.35)


def wolf_whimper(path):
    """Lobo levando dano = ganido/choro de cachorro (usuário 14/12): agudo que sobe rápido e cai
    com vibrato, voz nasal (triângulo + seno), duas "puxadas" curtas."""
    out = [0.0] * n(0.5)
    for t0, f0, f1, dur, g in ((0.0, 820, 1150, 0.12, 0.8), (0.12, 1180, 640, 0.32, 1.0)):
        v = mix((tone(dur, f0, f1, "tri", a=0.01, curve=1.6, vib=0.03, vibf=17), 0.7),
                (tone(dur, f0 * 2, f1 * 2, "sin", a=0.01, curve=2.0, vib=0.03, vibf=17), 0.25))
        at(out, v, t0, g)
    save(path, lowpass(out, 0.4), 0.32)


def sword_sounds(d):
    """Espada do Jon (usuário 14/12: "falta o som da espada batendo e o som da chama na espada").
    sword_hit: aço batendo (tinido metálico curto, parciais inarmônicas) + corte de ar.
    sword_fire_hit: o mesmo golpe com um "fwoosh" de chama por cima.
    sword_ignite: espada pegando fogo ao ativar o poder (sopro que cresce + crepitar)."""
    p = lambda x: os.path.join(d, x + ".wav")
    ring = mix((tone(0.35, 1240, kind="sin", a=0.001, curve=3.5), 1),
               (tone(0.28, 1870, kind="sin", a=0.001, curve=4.0), 0.6),
               (tone(0.22, 2960, kind="sin", a=0.001, curve=4.5), 0.35))
    s = noise(0.12, a=0.004, curve=2.5, seed=401); lo = lowpass(s, 0.08)
    swish = [x - y for x, y in zip(s, lo)]
    hit = [0.0] * n(0.4)
    at(hit, swish, 0.0, 0.5)
    at(hit, lowpass(noise(0.03, a=0.0005, curve=4, seed=402), 0.5), 0.05, 0.6)
    at(hit, ring, 0.05, 0.5)
    save(p("sword_hit"), lowpass(hit, 0.6), 0.32)
    fl = lowpass(noise(0.45, a=0.05, curve=1.8, seed=403), 0.09)
    fire = hit[:] + [0.0] * (len(fl) - len(hit)) if len(fl) > len(hit) else hit[:]
    at(fire, fl, 0.0, 1.4)
    save(p("sword_fire_hit"), fire, 0.34)
    ig = lowpass(noise(1.0, a=0.35, curve=1.3, seed=404), 0.1)
    r = random.Random(405)
    for _ in range(35):
        at(ig, lowpass(noise(0.01, a=0.0005, curve=4, seed=r.randint(0, 9999)), 0.5), 0.15 + 0.8 * r.random(), r.uniform(0.2, 0.5))
    save(p("sword_ignite"), ig, 0.35)


def bandpass(s, lo, hi):
    a = lowpass(s, hi); b = lowpass(a, lo)
    return [x - y for x, y in zip(a, b)]


def dragon_v2(d):
    """Dragão refeito (usuário 14/12: "som do dragão tá horrível"). Sem serra/onda quadrada:
    rugido = ruído filtrado em duas bandas ("garganta" grave + "rosnado" médio) com tremor
    áspero de 28–40 Hz e envelope que cresce e cai; sopro = vento gelado macio; gelo = tilintar."""
    os.makedirs(d, exist_ok=True); p = lambda x: os.path.join(d, x + ".wav")
    def roar(sec, seed, low, mid, trem0, trem1, att):
        N = n(sec)
        base = noise(sec, a=0.0, curve=0.0, seed=seed)
        g = bandpass(base, low[0], low[1]); m = bandpass(base, mid[0], mid[1])
        out = []
        for i in range(N):
            t = i / N
            e = min(1.0, t / att) * (1 - t) ** 1.3
            tr = 0.65 + 0.35 * math.sin(TAU * (trem0 + (trem1 - trem0) * t) * i / SR)
            out.append((g[i] * 1.0 + m[i] * 0.55) * e * tr)
        return lowpass(out, 0.3)
    save(p("rugido_A_grave"), roar(1.8, 501, (0.004, 0.03), (0.02, 0.08), 32, 24, 0.18), 0.5)
    save(p("rugido_B_rosnado"), roar(1.5, 502, (0.006, 0.04), (0.03, 0.12), 40, 30, 0.12), 0.45)
    save(p("rugido_C_distante"), lowpass(roar(2.2, 503, (0.003, 0.025), (0.015, 0.06), 26, 20, 0.3), 0.15), 0.4)
    # sopro: vento gelado macio que sobe e some (sem chiado agudo)
    br = bandpass(noise(1.3, a=0.3, curve=1.4, seed=504), 0.03, 0.18)
    save(p("sopro_gelo"), br, 0.28)
    # gelo quebrando: baque abafado + tilintar de cristais (senos agudos curtos, poucos)
    ic = [0.0] * n(0.7); r = random.Random(505)
    at(ic, lowpass(noise(0.18, a=0.002, curve=3, seed=506), 0.08), 0.0, 1.0)
    for _ in range(14):
        t0 = 0.02 + 0.45 * r.random()
        at(ic, tone(0.12, r.uniform(1500, 3200), None, "sin", a=0.001, curve=3), t0, r.uniform(0.15, 0.35))
    save(p("gelo_quebrando"), lowpass(ic, 0.5), 0.3)
