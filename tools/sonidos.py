"""Sintetiza música y efectos originales en assets/audio. No usa grabaciones ni muestras de terceros.
Uso: python3 tools/sonidos.py   (requiere numpy y ffmpeg)"""
import subprocess, wave, pathlib
import numpy as np

HZ = 32000
SAL = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


def t(d): return np.arange(int(d * HZ)) / HZ
def env(x, d, a=0.004, k=5.0): return np.minimum(x / a, 1) * np.exp(-k * x / d)
def barrido(f0, f1, d, k=1.0):
    x = t(d); f = f0 + (f1 - f0) * (x / d) ** k
    return np.sin(2 * np.pi * np.cumsum(f) / HZ)
def ruido(d): return rng.uniform(-1, 1, int(d * HZ))
def grave(s, a): # filtro pasa bajos de un polo
    y = np.empty_like(s); v = 0.0
    for i, q in enumerate(s): v += a * (q - v); y[i] = v
    return y


def guardar(nombre, s, vol=0.8, ogg=False):
    s = s / max(1e-6, np.abs(s).max()) * vol
    f = SAL / (nombre + ".wav")
    with wave.open(str(f), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(HZ)
        w.writeframes((s * 32767).astype("<i2").tobytes())
    if ogg:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(f), "-c:a", "libvorbis", "-q:a", "3", str(SAL / (nombre + ".ogg"))], check=True)
        f.unlink()


def acorde(d, notas, paso=0.07, caida=7):
    x = t(d)
    return sum(np.where(x >= i * paso, np.sin(2 * np.pi * f * x) * np.exp(-caida * np.maximum(x - i * paso, 0)), 0) for i, f in enumerate(notas))


def efectos():
    x = t(.07); guardar("tijera", (grave(ruido(.07), .7) + .4 * np.sin(2 * np.pi * 3100 * x)) * env(x, .07, .002, 5), .3)
    x = t(.10); guardar("boton", barrido(480, 720, .10) * env(x, .10, k=5), .4)
    x = t(.5); guardar("coser", sum(np.where((x >= i * .06), grave(ruido(.5), .5) * np.exp(-70 * np.maximum(x - i * .06, 0)), 0) for i in range(8)), .45)
    guardar("bien", acorde(.6, [659, 831, 988, 1319], .06, 6), .45)
    guardar("mal", acorde(.5, [311, 262], .14, 7), .45)
    x = t(.16); guardar("tela", grave(ruido(.16), .25) * env(x, .16, .03, 3), .4)
    guardar("jurado", acorde(.4, [784, 1175], .08, 8), .45)
    guardar("ganar", acorde(1.6, [523, 659, 784, 1047, 784, 1047, 1319], .11, 3), .55)
    x = t(1.8); s = np.zeros_like(x)
    for q in rng.uniform(0, 1.5, 170): s += np.where(x >= q, np.exp(-90 * np.maximum(x - q, 0)), 0) * ruido(1.8) * rng.uniform(.3, 1)
    guardar("aplauso", grave(s, .55) * np.minimum((1.8 - x) / .6, 1), .5)


NOTA = {n: i for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
def hz(n): return 440 * 2 ** ((NOTA[n[:-1]] + 12 * (int(n[-1]) + 1) - 69) / 12)


def musica(nombre, bpm, acordes, bajo, melodia, compases):
    """Ritmo tropical: güiro en corcheas, campana a contratiempo, bajo sincopado y silbato melódico."""
    n = 60 / bpm; largo = compases * 4 * n
    s = np.zeros(int(largo * HZ) + HZ)
    def pon(ini, q, v):
        i = int(ini * HZ); fin = min(len(s), i + len(q)); s[i:fin] += q[:fin - i] * v
    x = t(.16); bombo = barrido(150, 48, .16, .4) * env(x, .16, k=4)
    x = t(.13); caja = (grave(ruido(.13), .6) + .5 * np.sin(2 * np.pi * 210 * x)) * env(x, .13, k=5)
    x = t(.07); guiro = ruido(.07) * (np.sin(2 * np.pi * 70 * x) > 0) * env(x, .07, .01, 3)
    x = t(.18); campana = (np.sin(2 * np.pi * 845 * x) + .6 * np.sin(2 * np.pi * 1267 * x)) * env(x, .18, k=6)
    for c in range(compases):
        z = c * 4 * n
        for b in range(4):
            pon(z + b * n, bombo, .9)
            pon(z + (b + .5) * n, campana, .16)
        for b in (1, 3): pon(z + b * n, caja, .42)
        if c % 4 == 3:
            for k in range(4): pon(z + (3 + k * .25) * n, caja, .25 + .08 * k)
        for k in range(8): pon(z + k * n / 2, guiro, .16 if k % 2 else .28)
        ac = acordes[c % len(acordes)]
        for k in (1, 3, 5, 7):
            d = n * .32; x = t(d)
            pon(z + k * n / 2, sum(grave(np.sign(np.sin(2 * np.pi * hz(q) * x)), .22) for q in ac) * env(x, d, k=3), .1)
        for ini, q, dur in bajo[c % len(bajo)]:
            x = t(dur * n); pon(z + ini * n, (np.sin(2 * np.pi * hz(q) * x) + .35 * np.sin(4 * np.pi * hz(q) * x)) * env(x, dur * n, .008, 2.2), .5)
        for ini, q, dur in melodia[c % len(melodia)]:
            x = t(dur * n * 1.1); f = hz(q)
            y = np.sin(2 * np.pi * f * x + .12 * np.sin(2 * np.pi * 6 * x)) + .28 * np.sin(4 * np.pi * f * x) + .14 * np.sin(6 * np.pi * f * x)
            pon(z + ini * n, y * env(x, dur * n, .012, 2.0), .26)
    fin = int(largo * HZ); s[:len(s) - fin] += s[fin:]  # la cola vuelve al inicio: bucle sin corte
    guardar(nombre, np.tanh(s[:fin] * .9), .75, True)


def b(raiz, quinta): return [(0, raiz, .9), (1.5, quinta, .5), (2, raiz, .9), (3, quinta, .5), (3.5, raiz, .5)]


if __name__ == "__main__":
    SAL.mkdir(parents=True, exist_ok=True)
    efectos()
    F, Dm, Bb, C7 = ["A3", "C4", "F4"], ["A3", "D4", "F4"], ["A#3", "D4", "F4"], ["A#3", "C4", "E4"]
    Am, Gm = ["A3", "C4", "E4"], ["G3", "A#3", "D4"]
    # Taller: tranquila, para pensar.
    musica("taller", 92, [F, Dm, Bb, C7], [b("F2", "C3"), b("D3", "A2"), b("A#2", "F2"), b("C3", "G2")],
           [[(0, "A4", .75), (1, "C5", .5), (2, "F5", 1.5)], [(0, "E5", .5), (1, "D5", .5), (2, "A4", 1.5)], [(.5, "D5", .5), (1, "F5", .5), (2, "D5", 1), (3, "C5", .5)], [(0, "G4", 1), (1.5, "A#4", .5), (2, "E5", 1.5)]], 8)
    # Pasarela: paso firme, en re menor.
    musica("pasarela", 118, [Dm, Dm, Bb, Am, Gm, Dm, C7, Am], [b("D3", "A2"), b("D3", "A2"), b("A#2", "F2"), b("A2", "E2"), b("G2", "D3"), b("D3", "A2"), b("C3", "G2"), b("A2", "E2")],
           [[(0, "D5", .5), (.75, "D5", .25), (1.5, "F5", .5), (2.5, "A5", 1)], [(0, "G5", .5), (1, "F5", .5), (2, "D5", 1)], [(0, "F5", .5), (.75, "F5", .25), (1.5, "D5", .5), (2.5, "A#4", 1)], [(0, "C5", .5), (1, "E5", .5), (2, "A4", 1.5)],
            [(0, "A#4", .5), (1, "D5", .5), (1.5, "G5", 1)], [(0, "F5", .5), (1, "A5", .5), (2, "D5", 1.5)], [(0, "E5", .5), (.75, "E5", .25), (1.5, "G5", .5), (2.5, "C5", 1)], [(0, "C5", .5), (1, "B4", .5), (2, "A4", 1.5)]], 8)
    print("Listo:", len(list(SAL.glob("*.*"))), "archivos")
