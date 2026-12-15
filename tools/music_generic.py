"""Música genérica de fantasia medieval para o menu E a partida (usuário 14/12: "a música do
wall defense tá muito ruim pra ser de início e de jogo, pegue uma genérica pros 2").
Ré menor, 80 bpm, 16 compassos em loop sem emenda: harpa dedilhada (Karplus-Strong),
colchão de cordas, flauta com vibrato, baixo macio, tambor baixinho e reverb.
Uso: python3 -I tools/music_generic.py <saida.wav>"""
import math, random, sys, os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import SR, save, n, note_hz

TAU = 2 * math.pi
BPM = 80
BEAT = 60.0 / BPM
BAR = 4 * BEAT

# acordes por compasso: (voicing do colchão, baixo)
CH = {
    "Dm": ([57, 62, 65], 38), "Bb": ([58, 62, 65], 34), "F": ([57, 60, 65], 41),
    "C": ([55, 60, 64], 36), "Gm": ([55, 58, 62], 43), "A": ([57, 61, 64], 45),
}
PROG = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A"] * 2
# melodia: (nota midi ou None, duração em tempos), 4 tempos por compasso
MEL = [
    (74, 2), (69, 1), (65, 1),
    (74, 1.5), (72, .5), (70, 1), (69, 1),
    (72, 2), (69, 1), (65, 1),
    (67, 1.5), (69, .5), (64, 2),
    (65, 1), (69, 1), (74, 1), (76, 1),
    (77, 2), (76, 1), (74, 1),
    (74, 1.5), (72, .5), (70, 1), (67, 1),
    (69, 3), (None, 1),
    (69, 1), (74, 1), (77, 2),
    (77, 1), (76, .5), (74, .5), (74, 2),
    (72, 1), (74, .5), (72, .5), (69, 2),
    (67, 1), (69, 1), (72, 1), (76, 1),
    (74, 2), (77, 1), (76, 1),
    (74, 1.5), (72, .5), (70, 2),
    (67, 1), (70, 1), (69, 1), (67, 1),
    (69, 2), (None, 2),
]
TOTAL = len(PROG) * BAR


def add(buf, part, t, g):
    i0 = n(t)
    L = len(buf)
    for i, x in enumerate(part):
        buf[(i0 + i) % L] += x * g     # % L: a cauda volta para o começo → loop sem emenda


def pluck(f, sec, seed):
    r = random.Random(seed)
    P = max(2, int(SR / f))
    buf = [r.uniform(-1, 1) for _ in range(P)]
    out = []
    for i in range(n(sec)):
        j = i % P
        x = buf[j]
        buf[j] = 0.996 * 0.5 * (x + buf[(j + 1) % P])
        out.append(x)
    y = 0.0; o = []
    for x in out:                      # tira o agudo áspero da corda
        y += 0.35 * (x - y); o.append(y)
    return o


def pad(fs, sec):
    out = [0.0] * n(sec + 0.8)
    A, R = 0.5, 0.8
    for f in fs:
        for det in (-0.004, 0.0, 0.004):
            ff = f * (1 + det); ph = random.random()
            for i in range(len(out)):
                t = i / SR
                e = min(1.0, t / A) if t < sec else max(0.0, 1 - (t - sec) / R)
                ph += ff / SR
                out[i] += (2 * (ph % 1.0) - 1) * e
    for _ in range(2):                 # duas passadas de passa-baixa: corda macia, sem chiado
        y = 0.0
        for i, x in enumerate(out):
            y += 0.06 * (x - y); out[i] = y
    return out


def flute(f, sec):
    out = []; ph = 0.0
    N = n(sec)
    for i in range(N):
        t = i / SR
        vib = 1 + 0.006 * math.sin(TAU * 5.2 * t) * min(1.0, t / 0.35)
        ph += f * vib / SR
        e = min(1.0, t / 0.07) * (1.0 if t < sec - 0.12 else max(0.0, (sec - t) / 0.12))
        out.append((math.sin(TAU * ph) + 0.18 * math.sin(2 * TAU * ph)) * e)
    return out


def soft_bass(f, sec):
    out = []
    for i in range(n(sec)):
        t = i / SR
        e = min(1.0, t / 0.03) * math.exp(-t * 1.2)
        out.append(math.sin(TAU * f * t) * e)
    return out


def drum(sec=0.5):
    out = []
    for i in range(n(sec)):
        t = i / SR
        f = 90 * math.exp(-t * 6) + 45
        out.append(math.sin(TAU * f * t) * math.exp(-t * 9))
    return out


def reverb(s):
    out = s[:]
    L = len(s)
    for d, g in ((0.0297, 0.72), (0.0371, 0.70), (0.0411, 0.68), (0.0437, 0.66)):
        D = n(d); comb = [0.0] * L
        for i in range(L):
            comb[i] = s[i] + g * comb[(i - D) % L] if i >= D else s[i]
        for _ in range(1):             # segunda volta: o eco do fim entra no começo (loop)
            for i in range(D):
                comb[i] = s[i] + g * comb[(i - D) % L]
        for i in range(L):
            out[i] += comb[i] * 0.07
    return out


def main(path):
    random.seed(11)
    L = n(TOTAL)
    harp, strings, lead, bass, drums = ([0.0] * L for _ in range(5))
    pat = [0, 1, 2, 3, 4, 3, 2, 1]
    for b, name in enumerate(PROG):
        v, root = CH[name]
        t0 = b * BAR
        add(strings, pad([note_hz(m) for m in v], BAR), t0, 1.0)
        add(bass, soft_bass(note_hz(root), BAR), t0, 1.0)
        add(drums, drum(), t0, 1.0)
        add(drums, drum(), t0 + 2 * BEAT, 0.55)
        tones = [root + 12, v[0], v[1], v[2], v[0] + 12]
        for k, idx in enumerate(pat):
            add(harp, pluck(note_hz(tones[idx]), 1.4, b * 8 + k), t0 + k * BEAT / 2, 1.0)
    t = 0.0
    for m, d in MEL:
        if m is not None:
            add(lead, flute(note_hz(m), d * BEAT * 0.97), t, 1.0)
        t += d * BEAT

    def norm(s):
        p = max(1e-9, max(abs(x) for x in s)); return [x / p for x in s]
    harp, strings, lead, bass, drums = map(norm, (harp, strings, lead, bass, drums))
    mixd = [h * 0.42 + s * 0.30 + l * 0.38 + ba * 0.30 + dr * 0.16
            for h, s, l, ba, dr in zip(harp, strings, lead, bass, drums)]
    save(path, reverb(mixd), 0.8)


if __name__ == "__main__":
    main(sys.argv[1])
