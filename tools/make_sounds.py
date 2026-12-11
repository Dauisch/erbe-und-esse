"""Erzeugt die Geräusche der Stadtansicht selbst (keine fremden Dateien, frei nutzbar).
Start: python3 tools/make_sounds.py  -> assets/sounds/*.wav (22050 Hz, mono, 16 Bit)"""
import numpy as np, wave, os

SR = 22050
rng = np.random.default_rng(1836)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")


def env(n, attack=0.01, release=0.2):
    e = np.ones(n)
    a = int(attack * SR); r = int(release * SR)
    e[:a] = np.linspace(0, 1, a)
    e[-r:] = np.linspace(1, 0, r)
    return e


def lowpass(x, k):
    return np.convolve(x, np.ones(k) / k, mode="same")


def save(name, x):
    x = x / max(1e-9, np.max(np.abs(x))) * 0.8
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(data.tobytes())


def saw():
    # Säge: Rauschen, das im Takt der Züge lauter und leiser wird, mit rauem Ton
    t = np.arange(int(1.6 * SR)) / SR
    stroke = 0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 1.6 * t))
    noise = rng.standard_normal(t.size)
    band = noise - lowpass(noise, 6)
    tone = np.sign(np.sin(2 * np.pi * (180 + 60 * np.sin(2 * np.pi * 1.6 * t)) * t)) * 0.15
    return (band * 0.6 + tone) * stroke * env(t.size, 0.05, 0.3)


def hammer():
    # Hammer auf Amboss: drei Schläge mit metallischem Nachklang
    n = int(1.4 * SR)
    x = np.zeros(n)
    for k, start in enumerate([0.0, 0.45, 0.9]):
        i = int(start * SR)
        m = n - i
        t = np.arange(m) / SR
        ring = sum(np.sin(2 * np.pi * f * t) * a for f, a in [(820, 1.0), (1370, 0.6), (2290, 0.35)])
        click = rng.standard_normal(m) * np.exp(-t * 90)
        x[i:] += (ring * np.exp(-t * 9) + click) * (1.0 - 0.15 * k)
    return x


def bell():
    # Kirchenglocke: Grundton mit typischen Teiltönen, lang ausklingend
    t = np.arange(int(3.0 * SR)) / SR
    f0 = 220
    parts = [(0.5, 0.6), (1.0, 1.0), (1.2, 0.7), (1.5, 0.4), (2.0, 0.5), (2.5, 0.2), (3.0, 0.15)]
    x = sum(np.sin(2 * np.pi * f0 * r * t) * a * np.exp(-t * (1.0 + r)) for r, a in parts)
    return x * env(t.size, 0.005, 0.5)


def water():
    # Brunnen: gefiltertes Rauschen mit kleinen Tropfen
    t = np.arange(int(1.8 * SR)) / SR
    x = lowpass(rng.standard_normal(t.size), 14) * 0.5
    for _ in range(14):
        i = rng.integers(0, t.size - 3000)
        tt = np.arange(3000) / SR
        x[i:i + 3000] += np.sin(2 * np.pi * (900 + rng.integers(0, 700)) * tt * (1 + tt * 4)) * np.exp(-tt * 60) * 0.6
    return x * env(t.size, 0.2, 0.5)


def whistle():
    # Dampfpfeife: zwei Töne mit Zischen
    t = np.arange(int(1.5 * SR)) / SR
    x = np.sin(2 * np.pi * 523 * t) + 0.7 * np.sin(2 * np.pi * 659 * t) + 0.4 * np.sin(2 * np.pi * 1046 * t)
    hiss = (rng.standard_normal(t.size) - lowpass(rng.standard_normal(t.size), 3)) * 0.3
    return (x * 0.5 + hiss) * env(t.size, 0.08, 0.4)


def door():
    # Haustür: kurzes Knarren und ein dumpfer Schlag
    t = np.arange(int(0.7 * SR)) / SR
    creak = np.sin(2 * np.pi * (300 + 200 * t) * t) * (rng.standard_normal(t.size) * 0.3 + 1) * np.exp(-t * 4) * 0.3
    thud = np.zeros(t.size)
    i = int(0.45 * SR)
    tt = t[: t.size - i]
    thud[i:] = np.sin(2 * np.pi * 90 * tt) * np.exp(-tt * 25)
    return creak * (t < 0.45) + thud


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in [("saege", saw), ("hammer", hammer), ("glocke", bell), ("wasser", water), ("pfeife", whistle), ("tuer", door)]:
        save(name, fn())
        print("ok", name)
