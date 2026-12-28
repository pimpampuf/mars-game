"""Berechnet alle Klänge und die Musik des Spiels und schreibt sie als WAV nach sounds/.

Aufruf: python3.13 tools/audio/make_sounds.py <Projektordner> [Namen ...]
Ohne Namen entstehen alle Dateien, sonst nur die genannten. Braucht numpy und scipy.

Es gibt keine fertigen Aufnahmen, alles entsteht aus Rauschen, Schwingungen und Nachhall.
Schleifen werden im Kreis gerechnet: Rauschen und Filter über die Fouriertransformation, Hall und
Einzelklänge laufen über das Ende hinaus vorne wieder hinein. Deshalb haben sie keine Naht.
Gerechnet wird mit 32000 Hz, dumpfe Klänge und Musik werden danach kleiner gespeichert.
Unten in SOUNDS stehen Länge, Abtastrate, Schleife und Lautheit jeder Datei.
"""
import os
import sys
import wave
import zlib

import numpy as np
from scipy import signal
from scipy.fft import irfft, rfft
from scipy.ndimage import minimum_filter1d, uniform_filter1d

SR = 32000
CEILING = 10 ** (-1.2 / 20)  # Spitzen bleiben sicher unter -1 dBFS
TAU = 2 * np.pi
rng = np.random.default_rng(1)


# --- Bausteine -----------------------------------------------------------------------------

def db(value):
    return 10 ** (value / 20)


def count(seconds):
    return int(round(seconds * SR))


def time(seconds):
    return np.arange(count(seconds)) / SR


def curve(freqs, points):
    """Frequenzgang aus Punkten (Hz, dB), dazwischen gerade in logarithmischer Darstellung."""
    f, d = np.array(points, float).T
    return db(np.interp(np.log2(np.maximum(freqs, 1.0)), np.log2(f), d))


def shape(x, points):
    """Filtert im Kreis. Einzelklänge brauchen am Ende etwas Stille."""
    n = x.shape[-1]
    return irfft(rfft(x) * curve(np.fft.rfftfreq(n, 1 / SR), points), n)


def noise(n, points):
    """Rauschen mit gewünschtem Klang, Lautstärke 1, ohne Naht."""
    x = shape(rng.standard_normal(n), points)
    return x / x.std()


def band(n, center, octaves=0.5, slope=30):
    """Schmales Rauschen um eine Frequenz."""
    o = octaves / 2
    return noise(n, [(center * 2 ** (-o - 2), -2 * slope), (center * 2 ** -o, 0), (center * 2 ** o, 0), (center * 2 ** (o + 2), -2 * slope)])


def drift(n, rate, low=0.0, high=1.0):
    """Langsames, zufälliges Schwanken zwischen low und high, ohne Naht. rate in Hz."""
    f = np.fft.rfftfreq(n, 1 / SR)
    x = irfft(rfft(rng.standard_normal(n)) * np.exp(-(f / rate) ** 2) * (f > 0), n)
    return low + (high - low) * (0.5 + 0.5 * np.tanh(x / x.std() * 0.9))


def env(n, points):
    """Hüllkurve aus Punkten (Sekunde, Wert) mit weichen Übergängen."""
    t = np.arange(n) / SR
    p = np.array(points, float)
    i = np.clip(np.searchsorted(p[:, 0], t, side="right") - 1, 0, len(p) - 2)
    u = np.clip((t - p[i, 0]) / np.maximum(p[i + 1, 0] - p[i, 0], 1e-9), 0, 1)
    u = u * u * (3 - 2 * u)
    return p[i, 1] + (p[i + 1, 1] - p[i, 1]) * u


def decay(n, start, length, attack=0.001):
    """Schlagartiger Beginn, danach klingt es aus. length = Zeit bis -60 dB."""
    t = np.arange(n) / SR - start
    return np.where(t < 0, 0, np.clip(t / attack, 0, 1) * np.exp(-6.9 * np.maximum(t, 0) / length))


def turn(freq, loop=False):
    """Phase zu einem Frequenzverlauf. In Schleifen geht sie am Ende genau auf."""
    c = np.cumsum(freq) / SR
    if loop:
        c *= max(1, round(c[-1])) / c[-1]
    return TAU * (c - c[0])


def tones(phase, amps):
    """Grundton mit Obertönen, amps ab dem Grundton."""
    out = np.zeros_like(phase)
    for k, a in enumerate(amps, 1):
        if a:
            out += a * np.sin(k * phase + k * k * 0.7)
    return out


def add(target, x, at, gain=1.0, loop=False):
    """Legt x ab Sekunde at in target. In Schleifen läuft der Überhang vorne weiter."""
    i, n = count(at), target.shape[-1]
    if loop:
        while x.shape[-1]:
            i %= n
            part = x[..., :n - i]
            target[..., i:i + part.shape[-1]] += gain * part
            x = x[..., n - i:]
            i = 0
    elif i < n:
        part = x[..., :n - i]
        target[..., i:i + part.shape[-1]] += gain * part


def convolve(x, impulse, loop=False):
    n = x.shape[-1]
    if not loop:
        return signal.fftconvolve(x, impulse, axes=-1)[..., :n]
    wrapped = np.zeros(impulse.shape[:-1] + (n,))
    add(wrapped, impulse, 0, 1, True)
    return irfft(rfft(x) * rfft(wrapped), n)


def modes(seconds, freqs, lengths, amps):
    """Ausschwingender Körper: mehrere Eigentöne mit eigener Dauer."""
    t = time(seconds)
    out = np.zeros_like(t)
    for f, l, a in zip(freqs, lengths, amps):
        out += a * np.sin(TAU * f * t + rng.uniform(0, 0.6)) * np.exp(-6.9 * t / l)
    return out


HULL = ([87, 141, 213, 322, 457, 611, 838, 1127, 1489, 2050, 2760, 3630],
        [0.7, 0.8, 0.75, 0.7, 0.6, 0.5, 0.42, 0.35, 0.28, 0.2, 0.15, 0.1],
        [1, 0.9, 0.9, 0.7, 0.6, 0.55, 0.4, 0.35, 0.28, 0.2, 0.14, 0.1])


def hull(scale=1.0, length=1.0, bright=1.0):
    """Klang der Blechhülle. bright < 1 macht den Schlag dumpfer."""
    f, l, a = (np.array(v, float) for v in HULL)
    f = f * scale * rng.uniform(0.98, 1.02, len(f))
    a = a * bright ** np.arange(len(a))
    return modes(0.9 * length, f, l * length, a)


def thud(seconds, high, low, length, soft=0.002):
    """Dumpfer Stoß: ein Ton, der schnell nach unten fällt."""
    n = count(seconds)
    t = np.arange(n) / SR
    p = turn(low + (high - low) * np.exp(-t * 35))
    x = (np.sin(p) + 0.45 * np.sin(2 * p) + 0.25 * np.sin(3 * p)) * decay(n, 0, length, soft)
    return np.tanh(1.9 * x)  # die Verzerrung macht ihn auch auf kleinen Lautsprechern hörbar


def burst(seconds, points, length, attack=0.001):
    """Kurzer Rauschstoß."""
    n = count(seconds)
    return noise(n, points) * decay(n, 0, length, attack)


def grains(n, times, low, high, length, fade=None):
    """Viele winzige Körner: Kies, Klett, Funken. fade = späte Körner werden leiser (Sekunden)."""
    out = np.zeros(n)
    for at in times:
        l = length * rng.uniform(0.5, 1.6)
        t = np.arange(count(l * 1.2)) / SR
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        g = np.sin(TAU * f * t + rng.uniform(0, TAU)) * np.exp(-6.9 * t / l)
        g += 0.7 * rng.standard_normal(len(t)) * np.exp(-9 * t / l)
        add(out, g, at, (1 if fade is None else np.exp(-at / fade)) * rng.lognormal(0, 0.45))
    return out


def poisson(start, end, rate):
    k = rng.poisson((end - start) * rate)
    return np.sort(rng.uniform(start, end, k))


ROOM = {}


def room(seconds, dark, early=0.02, stereo=False, metal=0.0):
    """Nachhall eines Raums. dark = Frequenz, über der er schneller verklingt."""
    key = (seconds, dark, early, stereo, metal)
    if key in ROOM:
        return ROOM[key]
    n = count(seconds * 1.15)
    t = np.arange(n) / SR
    out = np.zeros((2 if stereo else 1, n))
    for channel in out:
        edges = [90, 250, 600, 1400, 3200, 7000, 15500]
        for low, high in zip(edges, edges[1:]):
            length = seconds / (1 + (low * 1.4 / dark) ** 1.2)
            b = noise(n, [(low * 0.5, -40), (low, 0), (high, 0), (min(high * 2, 15900), -40)])
            channel += b * np.exp(-6.9 * t / length) * np.sqrt(high - low) / 100 / (1 + (low / dark) ** 0.8)
        channel *= np.clip(t / early, 0, 1) ** 0.7
        channel *= np.sqrt((1 - metal) / (channel ** 2).sum())
        first = np.zeros(n)  # erste Rückwürfe der Wände
        for _ in range(9):
            first[count(rng.uniform(0.002, early * 1.6))] += rng.choice([-1, 1]) * rng.uniform(1, 2.5)
        channel += first * np.sqrt(0.3 * min(1, 0.02 / early) / (first ** 2).sum())
        if metal:  # Blech klingt mit vielen dichten Eigentönen nach
            f = np.exp(rng.uniform(np.log(180), np.log(4200), 45))
            m = modes(seconds, f, seconds / (1 + f / dark) ** 0.7, rng.uniform(0.4, 1, 45))
            m *= np.clip(time(seconds) / 0.006, 0, 1)
            channel[:len(m)] += m * np.sqrt(metal / (m ** 2).sum())
        channel /= np.sqrt((channel ** 2).sum())
    ROOM[key] = out if stereo else out[0]
    return ROOM[key]


def wet(x, amount, impulse, loop=False):
    return x + amount * convolve(x, impulse, loop)


CABIN = (0.55, 2200, 0.012)  # die Kapsel: klein, hart, blechern


def cabin(x, amount=0.35, loop=False):
    return wet(x, amount, room(*CABIN, metal=0.25), loop)


def helmet(x, amount=0.5, loop=False):
    """Klang im Helm: sehr kurze Reflexionen und betonte Mitten."""
    impulse = np.zeros(count(0.03))
    for ms, a in [(0, 1), (0.9, 0.5), (1.7, -0.35), (2.6, 0.3), (4.1, 0.2), (6.3, -0.15), (9, 0.1)]:
        impulse[count(ms / 1000)] += a if ms == 0 else a * amount
    return convolve(x, impulse, loop)


# --- Startszene ----------------------------------------------------------------------------

def alarm(n):
    out = np.zeros(n)
    for at, pitch in [(0.0, 262.0), (0.56, 208.0)]:
        m = count(0.5)
        t = np.arange(m) / SR
        glide = pitch * (1 - 0.16 * np.exp(-t * 45)) * (1 - 0.05 * np.clip((t - 0.38) / 0.1, 0, 1))
        amps = [k ** -0.75 * (1.25 if k % 2 else 0.8) for k in range(1, 26)]
        x = tones(turn(glide), amps) + 0.75 * tones(turn(glide * 1.021), amps) + 0.5 * tones(turn(glide * 0.5), amps[:12])
        x *= 1 + 0.45 * np.sign(np.sin(TAU * 31 * t)) * np.clip(t * 20, 0, 1)  # schnarrende Membran
        x = np.tanh(0.55 * x) + 0.05 * noise(m, [(300, -20), (1500, 0), (6000, -10)])
        x *= env(m, [(0, 0), (0.012, 1), (0.1, 0.85), (0.41, 0.9), (0.47, 0), (0.5, 0)])
        add(out, x, at, 1, True)
        add(out, burst(0.05, [(200, -10), (1500, 0), (7000, -15)], 0.03), at, 0.25, True)
    # Trichter des Horns, danach der Blechraum
    out = shape(out, [(90, -26), (190, -5), (300, -2), (620, 5), (950, 2), (1500, 11), (2100, 4), (2800, 9), (4200, -6), (9000, -30)])
    return wet(out, 0.5, room(0.9, 1800, 0.015, metal=0.5), True)


def hiss(n):
    body = noise(n, [(500, -34), (1500, -16), (2600, -3), (4200, 0), (7000, -1), (9500, -8), (15000, -22)])
    body *= drift(n, 14, 0.72, 1.12) * drift(n, 1.3, 0.85, 1.1)
    whistle = np.zeros(n)
    for f, a in [(2870, 0.35), (4310, 0.42), (6640, 0.25)]:
        wobble = f * (1 + 0.03 * (drift(n, 2.2, -1, 1)) + 0.006 * drift(n, 17, -1, 1))
        rough = drift(n, 60, 0.2, 1.0)
        whistle += a * np.sin(turn(wobble, True)) * rough * drift(n, 1.1, 0.15, 1)
    # die ausgerissene Kante flattert und blubbert tief
    flap = noise(n, [(120, -20), (300, 0), (700, -2), (1500, -18)]) * drift(n, 24, 0, 1) ** 3
    grit = noise(n, [(2000, -30), (5000, 0), (12000, -4)]) * drift(n, 45, 0, 1) ** 4
    return cabin(body + 0.55 * whistle + 0.5 * flap + 0.6 * grit, 0.25, True)


def rush(n):
    t = np.arange(n) / SR
    low = noise(n, [(30, -10), (55, 0), (130, -1), (300, -9), (900, -30)]) * drift(n, 1.2, 0.6, 1.15)
    mid = sum(band(n, f, 0.35) * drift(n, 0.9, 0, 1) ** 1.5 for f in (190, 270, 390, 560, 820))
    high = noise(n, [(500, -24), (1300, 0), (2600, -6), (5000, -26)]) * drift(n, 2.5, 0.1, 1)
    howl = np.sin(turn(236 * (1 + 0.05 * drift(n, 0.8, -1, 1)), True)) * drift(n, 1.5, 0, 1) ** 2
    shake = 1 + 0.16 * np.sin(TAU * 7 * t + 2 * np.sin(TAU * t / 6 * 2))
    return cabin((low + 0.55 * mid + 0.28 * high + 0.18 * howl) * shake, 0.4, True)


def emergency(n):
    t = np.arange(n) / SR
    pulse = 0.5 - 0.5 * np.cos(TAU * t * 4 / 3)
    speed = 1 + 0.035 * (pulse - 0.5) + 0.006 * drift(n, 5, -1, 1)
    motor = tones(turn(58 * speed, True), [0.7, 1, 0.55, 0.7, 0.3, 0.42, 0.2, 0.25, 0.1, 0.16, 0.08, 0.1])
    motor = np.tanh(0.7 * motor) * (0.55 + 0.45 * pulse)
    gear = turn(913 * speed, True)
    whirr = np.sin(gear + 1.4 * np.sin(turn(58 * speed, True))) + 0.4 * np.sin(2 * gear + 0.4) + 0.25 * np.sin(3 * gear)
    whirr *= 0.35 + 0.65 * pulse
    beat = np.sin(turn(np.full(n, 174.0), True)) + np.sin(turn(np.full(n, 184.67), True))  # unruhige Reibung
    air = noise(n, [(200, -12), (700, 0), (1800, -4), (6000, -22)]) * (0.5 + 0.5 * pulse)
    clatter = band(n, 2300, 0.8) * (0.5 + 0.5 * np.sin(turn(29 * speed, True))) ** 6
    motor = shape(motor, [(50, -9), (120, -6), (240, 0), (3000, 0)])
    return cabin(0.8 * motor + 0.3 * whirr + 0.2 * beat + 0.4 * air + 0.26 * clatter, 0.4, True)


def creak(n, seconds, start, end, deep):
    """Blech gibt ruckweise nach: unregelmäßige kleine Rucke bringen die Hülle zum Klingen."""
    t = np.arange(n) / SR
    out, at = np.zeros(n), 0.03
    swell = env(n, [(0, 0.1), (0.25 * seconds, 1), (0.45 * seconds, 0.5), (0.7 * seconds, 0.9), (0.86 * seconds, 0.12), (seconds, 0)])
    while at < seconds * 0.85:
        u = at / seconds
        rate = start * (end / start) ** u * (1 + 0.35 * np.sin(u * 9 + deep))
        out[count(at)] += swell[count(at)] * rng.lognormal(0, 0.35)
        at += rng.normal(1, 0.10) / rate
    f, l, a = (np.array(v, float) for v in HULL)
    body = modes(0.4, f * deep, l * 0.32, np.array([0.15, 0.25, 0.45, 0.8, 1, 1, 0.95, 0.85, 0.7, 0.55, 0.4, 0.25]))
    scrape = convolve(out, body)
    pitch = start * 1.6 * deep * (end / start) ** (t / seconds) * (1 + 0.04 * drift(n, 3, -1, 1))
    groan = tones(turn(pitch), [1, 0.8, 0.7, 0.4, 0.5, 0.25, 0.3, 0.15]) * swell * drift(n, 9, 0.35, 1)
    groan = shape(groan, [(80, -14), (200, -4), (420, 5), (700, 0), (1100, 6), (2200, 0), (4000, -18)])
    x = scrape / np.abs(scrape).max() + 0.35 * groan / np.abs(groan).max()
    return wet(x, 0.8, room(1.1, 900, 0.03, metal=0.4))


def creak1(n):
    x = creak(n, 1.7, 52, 88, 1.0)
    add(x, hull(0.9, 0.9, 0.7), 1.42, 0.22)
    return x


def creak2(n):
    x = creak(n, 2.4, 96, 38, 0.72)
    add(x, hull(0.6, 1.0, 0.65), 0.05, 0.25)
    add(x, hull(0.7, 0.8, 0.6), 1.95, 0.2)
    return x


def spark(n, groups):
    out = np.zeros(n)
    for at, length, power in groups:
        times = at + (rng.random(int(length * 260)) ** 1.8) * length
        out += power * 0.5 * grains(n, times, 2200, 9500, 0.004)
        arc = noise(n, [(400, -18), (1800, -3), (4000, 0), (12000, -6)])
        m = np.arange(n) / SR
        chop = (np.abs(np.sin(TAU * 50 * m)) ** 5) * drift(n, 70, 0, 1) ** 2  # Lichtbogen im Takt des Stroms
        out += power * 1.3 * arc * chop * env(n, [(0, 0), (at, 0), (at + 0.004, 1), (at + length, 0), (at + length + 0.01, 0)])
        add(out, burst(0.03, [(150, -8), (900, 0), (5000, -2), (12000, -8)], 0.014, 0.0003), at, 2.6 * power)
        add(out, thud(0.06, 260, 110, 0.05, 0.0006), at, 0.35 * power)
    return cabin(out, 0.3)


def spark1(n):
    return spark(n, [(0.004, 0.09, 1.0), (0.13, 0.04, 0.4)])


def spark2(n):
    return spark(n, [(0.004, 0.05, 0.6), (0.09, 0.16, 1.0), (0.33, 0.05, 0.7), (0.45, 0.03, 0.25)])


def breath(length, inward, effort):
    """Ein Atemzug. effort 0 = ruhig, 1 = Panik."""
    n = count(length + 0.05)
    t = np.arange(n) / SR
    if inward:
        e = env(n, [(0, 0), (length * 0.35, 0.7), (length * 0.75, 1), (length * 0.95, 0.15), (length, 0)])
        points = [(150, -30), (400, -12), (620, -5), (900, -12), (1500, -2), (1900, -6), (2700, 0), (3600, -8), (5200, -5), (9000, -20)]
    else:
        e = env(n, [(0, 0), (length * 0.14, 1), (length * 0.45, 0.55), (length * 0.95, 0.05), (length, 0)])
        points = [(120, -24), (300, -6), (520, 0), (800, -9), (1150, -3), (1600, -12), (2300, -8), (3200, -16), (8000, -30)]
    x = noise(n, points) * e * drift(n, 18, 0.85 - 0.25 * effort, 1.1)
    # offener werdender Mund: helle Anteile kommen und gehen
    x += 0.5 * noise(n, [(900, -30), (2200, -4), (3400, 0), (6500, -12)]) * e ** 2.5 * (0.5 if inward else 0.35 + 0.4 * effort)
    if effort > 0.3:  # Stimme zittert mit
        f = (245 if inward else 150) * (1 + 0.25 * e * (1 if inward else 0.5)) * (1 + 0.05 * drift(n, 14, -1, 1))
        voice = shape(tones(turn(f), [1, 0.7, 0.5, 0.4, 0.3, 0.2, 0.15, 0.1]), [(100, -10), (350, 0), (650, 2), (1100, -4), (2600, -10), (6000, -40)])
        x += 0.38 * effort * voice * e ** 3 * drift(n, 26, 0, 1) ** 1.5
    return x


def breath_loop(n, parts, effort):
    out = np.zeros(n)
    for at, length, inward, gain in parts:
        add(out, breath(length, inward, effort), at, gain, True)
        # Ventil am Helm schnappt beim Wechsel leise
        add(out, burst(0.04, [(300, -10), (900, 0), (2500, -4), (7000, -26)], 0.018), at - 0.03, 0.22 * gain, True)
    out += 0.012 * noise(n, [(100, -6), (300, 0), (1500, -12), (6000, -30)])
    out = helmet(out, 1.0, True)
    return shape(out, [(100, -14), (250, 0), (3000, 0), (5000, -5), (10000, -20)])


def breath_calm(n):
    return breath_loop(n, [(0.15, 1.25, True, 0.75), (1.62, 1.55, False, 0.9), (3.72, 1.15, True, 0.65), (5.08, 1.6, False, 0.82)], 0.0)


def breath_heavy(n):
    parts = [(0.05, 0.5, True, 0.95), (0.58, 0.62, False, 1.0), (1.37, 0.46, True, 1.05), (1.86, 0.66, False, 0.9), (2.68, 0.55, True, 1.1), (3.26, 0.68, False, 1.05)]
    return breath_loop(n, parts, 1.0)


def heartbeat(n):
    out = np.zeros(n)
    for at, high, low, gain in [(0.04, 95, 48, 1.0), (0.335, 120, 62, 0.62)]:
        add(out, thud(0.3, high, low, 0.26, 0.012), at, gain, True)
        add(out, burst(0.2, [(60, -12), (150, 0), (300, -1), (650, -20)], 0.12, 0.008), at, 0.6 * gain, True)
        add(out, burst(0.12, [(60, -20), (330, 0), (520, -8), (900, -30)], 0.05, 0.006), at + 0.008, 0.3 * gain, True)
    return wet(out, 0.35, room(0.3, 400, 0.02), True)


def gasp(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    air = noise(n, [(200, -24), (600, -6), (1100, 0), (1700, -8), (2500, 1), (3900, -6), (8000, -16)])
    e = env(n, [(0, 0), (0.12, 0.5), (0.42, 1), (0.52, 0.05), (0.58, 0), (0.68, 0.55), (0.78, 0), (0.86, 0), (0.93, 0.28), (0.99, 0), (1.6, 0)])
    rasp = np.zeros(n)
    at = 0.04
    while at < 1.0:  # Kehlkopf schnarrt unregelmäßig
        rasp[count(at)] = rng.lognormal(0, 0.5)
        at += rng.normal(1, 0.16) / (62 + 110 * at)
    rasp = convolve(rasp, modes(0.03, [420, 780, 1350, 2500], [0.018, 0.02, 0.014, 0.01], [0.7, 1, 0.7, 0.5]))
    out += e * (0.5 * air * drift(n, 30, 0.4, 1.1) + 1.1 * rasp)
    for at in (0.525, 0.785, 0.99):  # die Kehle schließt sich
        add(out, thud(0.07, 280, 130, 0.05, 0.002), at, 0.4)
    out = helmet(out)
    ring = np.sin(TAU * 3620 * t) + 0.6 * np.sin(TAU * 3655 * t + 1) + 0.35 * np.sin(TAU * 5210 * t)
    out += 0.075 * ring * env(n, [(0, 0), (0.4, 0.15), (1.0, 1), (1.6, 0)])
    out += 0.5 * noise(n, [(40, -8), (90, 0), (220, -6), (500, -30)]) * env(n, [(0, 0), (0.5, 0.25), (1.0, 0.8), (1.6, 0)])
    return out


def patch_take(n):
    out = np.zeros(n)
    rate = env(n, [(0, 260), (0.12, 700), (0.24, 1100), (0.3, 0), (0.4, 0)])
    times = np.nonzero(rng.random(n) < rate / SR)[0] / SR
    out += grains(n, times, 1400, 7500, 0.0035)  # Klett reißt auf
    out += 0.5 * noise(n, [(300, -14), (900, 0), (3500, -2), (9000, -14)]) * env(n, [(0, 0), (0.05, 0.4), (0.24, 1), (0.31, 0), (0.4, 0)]) * drift(n, 40, 0.2, 1)
    flap = noise(n, [(100, -8), (260, 0), (900, -6), (3000, -20)]) * (decay(n, 0.27, 0.09, 0.008) + 0.5 * decay(n, 0.02, 0.05, 0.006))
    return cabin(out + 1.4 * flap, 0.2)


def patch_slap(n):
    out = np.zeros(n)
    add(out, burst(0.12, [(120, -6), (500, 0), (2200, 0), (5000, -5), (12000, -14)], 0.045, 0.0006), 0.003, 1.3)
    add(out, thud(0.3, 190, 72, 0.22, 0.001), 0.003, 1.2)
    add(out, hull(0.95, 0.75, 0.8), 0.004, 0.33)
    for at, g in [(0.034, 0.55), (0.058, 0.35), (0.079, 0.2)]:  # die Platte legt sich nach und nach an
        add(out, burst(0.08, [(150, -4), (600, 0), (2500, -5), (7000, -18)], 0.03), at, g)
    out += 0.12 * noise(n, [(400, -12), (1200, 0), (4000, -10)]) * env(n, [(0, 0), (0.08, 0), (0.14, 1), (0.3, 0), (0.6, 0)])
    return cabin(np.tanh(out), 0.5)


def patch_seal(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    # Schaum quillt: Rauschen plus platzende Bläschen
    foam = noise(n, [(200, -18), (700, 0), (1600, -2), (3500, -10), (9000, -24)]) * drift(n, 32, 0.1, 1) ** 1.6
    out += 0.75 * foam * env(n, [(0, 0), (0.08, 1), (0.6, 0.8), (1.1, 0.1), (1.2, 0), (1.8, 0)])
    for at in poisson(0.03, 1.1, 85):
        l = rng.uniform(0.012, 0.04)
        k = np.arange(count(l)) / SR
        f = rng.uniform(320, 1300)
        add(out, np.sin(TAU * (f * k + f * 6 * k * k)) * np.sin(np.pi * k / l) ** 2, at, 0.35 * rng.lognormal(0, 0.5))
    # Zischen wird enger, höher gepfiffen und stirbt
    e = env(n, [(0, 1), (0.35, 0.75), (0.8, 0.3), (1.12, 0.0), (1.8, 0)])
    out += 0.9 * noise(n, [(1200, -28), (3000, 0), (7000, 0), (13000, -14)]) * e * drift(n, 22, 0.5, 1.1)
    out += 0.16 * np.sin(turn(3100 - 1900 * np.clip(t / 1.12, 0, 1) ** 1.6 + 50 * drift(n, 15, -1, 1))) * e ** 0.7 * drift(n, 28, 0.2, 1) * np.clip(t * 12, 0, 1)
    # Sog zieht den Flicken fest
    suck = np.clip((t - 1.02) / 0.17, 0, 1) ** 2 * (t < 1.19)
    out += 1.1 * noise(n, [(120, -6), (350, 0), (900, -8), (2500, -20)]) * suck
    add(out, thud(0.4, 170, 58, 0.34, 0.001), 1.19, 2.6)
    add(out, burst(0.08, [(200, 0), (1200, 0), (4000, -8), (9000, -20)], 0.035, 0.0006), 1.19, 2.6)
    add(out, hull(0.8, 0.85, 0.72), 1.192, 0.8)
    add(out, burst(0.03, [(600, -8), (1800, 0), (5000, -4)], 0.012, 0.0004), 1.262, 1.5)  # Riegel
    return cabin(out, 0.45)


def relay(gain=1.0):
    x = np.zeros(count(0.3))
    add(x, burst(0.04, [(300, -6), (1500, 0), (4500, -3), (10000, -16)], 0.012, 0.0004), 0.0, 0.8)
    add(x, thud(0.15, 230, 95, 0.12, 0.001), 0.0, 0.8)
    add(x, burst(0.03, [(600, -8), (2300, 0), (7000, -10)], 0.008, 0.0004), 0.017, 0.4)
    add(x, hull(1.4, 0.3, 0.7), 0.0, 0.13)
    return gain * x


def power_up(n):
    t = np.arange(n) / SR
    rise = 1 - np.exp(-np.maximum(t - 0.12, 0) * 2.6)
    out = np.zeros(n)
    e = env(n, [(0, 0), (0.12, 0), (0.7, 0.8), (1.3, 1), (1.7, 0.75), (2.5, 0)])
    out += 0.45 * tones(turn(20 + 80 * rise), [1, 0.8, 0.35, 0.4, 0.15, 0.2, 0.08, 0.1]) * e
    out += 0.05 * np.sin(turn(150 + 780 * rise)) * e * (1 - 0.6 * np.clip((t - 1) / 1.2, 0, 1))
    for f, late in [(196, 0.0), (293.66, 0.12), (392, 0.2), (493.88, 0.3)]:  # warmer Klang der Geräte, Dur
        g = env(n, [(0, 0), (0.25 + late, 0), (0.95 + late, 1), (1.5, 0.8), (2.5, 0)])
        out += 0.13 * (np.sin(TAU * f * t) + 0.6 * np.sin(TAU * f * 1.003 * t + 1) + 0.15 * np.sin(TAU * 2 * f * t)) * g
    low = noise(n, [(80, -6), (200, 0), (500, -6), (1500, -24)])
    high = noise(n, [(200, -16), (600, 0), (1700, -5), (5000, -24)])
    out += 0.5 * low * e + 0.42 * high * e * rise ** 3
    for at, g in [(0.01, 1.0), (0.24, 0.6), (0.43, 0.75), (0.58, 0.45)]:  # Lampen gehen nacheinander an
        add(out, relay(), at, 2.2 * g)
    return cabin(out, 0.4)


def power_down(n):
    t = np.arange(n) / SR
    fall = np.exp(-t * 2.4)
    e = env(n, [(0, 0), (0.01, 1), (0.5, 0.75), (1.35, 0), (1.5, 0)])
    out = 0.6 * tones(turn(25 + 95 * fall), [1, 0.9, 0.5, 0.5, 0.25, 0.3, 0.12, 0.15]) * e
    out += 0.12 * np.sin(turn(90 + 900 * fall)) * e ** 1.5
    out += 0.45 * noise(n, [(100, -4), (300, 0), (900, -8), (3000, -26)]) * e
    out += 0.4 * noise(n, [(400, -14), (1200, 0), (3500, -10)]) * e ** 4
    add(out, relay(), 0.004, 1.2)
    add(out, relay(), 0.09, 0.5)
    return cabin(out, 0.5)


def capsule_hum(n):
    air = noise(n, [(60, -10), (140, 0), (320, -3), (800, -11), (2000, -24), (5000, -42)]) * drift(n, 0.6, 0.88, 1.08)
    duct = band(n, 310, 0.25) + 0.6 * band(n, 545, 0.2)
    fan = tones(turn(98 * (1 + 0.004 * drift(n, 1, -1, 1)), True), [0.6, 1, 0.3, 0.45, 0.12, 0.18, 0.05, 0.08])
    whine = np.sin(turn(1172 * (1 + 0.002 * drift(n, 1.5, -1, 1)), True)) * drift(n, 0.8, 0.4, 1)
    return cabin(air + 0.24 * duct + 0.22 * fan + 0.012 * whine, 0.35, True)


def habitat_hum(n):
    air = noise(n, [(50, -8), (110, 0), (240, -4), (520, -15), (1300, -34), (4000, -55)]) * drift(n, 0.35, 0.86, 1.08)
    hum = np.zeros(n)
    for f, a in [(82.5, 1), (123.67, 0.6), (165, 0.7), (247.5, 0.3), (330, 0.18)]:  # weicher Quintklang
        hum += a * np.sin(turn(np.full(n, f), True) + rng.uniform(0, TAU)) * drift(n, 0.4, 0.5, 1)
    fabric = band(n, 700, 0.8) * drift(n, 1.2, 0, 1) ** 4
    return wet(air + 0.3 * hum + 0.03 * fabric, 0.4, room(0.35, 500, 0.02), True)


# --- Draußen und Basis ---------------------------------------------------------------------

def airflow(n, swell, loop):
    """Dünner Wind durch den Helm: dumpfes Rauschen, dessen Tonhöhe der Stärke folgt."""
    out = 0.8 * noise(n, [(40, -14), (110, 0), (240, -5), (600, -20), (1500, -40)]) * (0.35 + 0.65 * swell)
    centers = np.array([170, 240, 330, 450, 610, 830])
    place = 0.4 + swell * 3.4 + drift(n, 0.5, -0.5, 0.5)
    for i, f in enumerate(centers):
        out += band(n, f, 0.3) * np.exp(-((place - i) / 1.1) ** 2) * swell * 0.62 * 0.88 ** i
    # Sand rieselt über das Visier
    sand = noise(n, [(900, -30), (2400, 0), (4500, -6), (8000, -20)]) * drift(n, 35, 0, 1) ** 4 * swell ** 2
    return helmet(out + 0.10 * sand, 0.6, loop)


def wind(n):
    return airflow(n, 0.75 * drift(n, 0.22, 0.12, 1) + 0.25 * drift(n, 0.9, 0, 1), True)


def wind_gust(n):
    swell = env(n, [(0, 0), (0.7, 0.35), (1.5, 1), (1.9, 0.7), (2.3, 0.88), (4, 0)]) * drift(n, 2.5, 0.75, 1.1)
    return airflow(n, swell, False) * env(n, [(0, 0), (0.3, 1), (3.2, 1), (4, 0)])


def step(n, pitch, gravel, toe):
    out = np.zeros(n)
    add(out, thud(0.16, 130 * pitch, 58 * pitch, 0.10, 0.004), 0.003, 0.75)
    add(out, burst(0.12, [(80, -6), (220, 0), (600, -5), (1800, -24)], 0.07, 0.004), 0.003, 1.0)
    crunch = noise(n, [(250, -16), (700, -2), (1700, 0), (3600, -8), (9000, -26)]) * drift(n, 130, 0.12, 1) ** 1.8
    e = env(n, [(0, 0), (0.012, 1), (0.06, 0.35), (toe, 0.3), (toe + 0.02, 0.75), (toe + 0.09, 0.08), (0.24, 0), (0.25, 0)])
    out += 1.2 * gravel * crunch * e
    times = np.concatenate([rng.exponential(0.025, 14), toe + rng.exponential(0.028, 16)])
    out += 0.42 * gravel * grains(n, times, 700, 3400, 0.007)
    return shape(out, [(50, -3), (150, 0), (1200, 0), (3000, -7), (8000, -28)])  # dünne Luft und Anzug dämpfen


def step1(n):
    return step(n, 1.0, 1.0, 0.085)


def step2(n):
    return step(n, 0.92, 1.15, 0.095)


def step3(n):
    return step(n, 1.08, 0.9, 0.078)


def step4(n):
    return step(n, 0.97, 1.05, 0.105)


def step_inside(n, pitch):
    out = np.zeros(n)
    add(out, thud(0.2, 175 * pitch, 82 * pitch, 0.12, 0.002), 0.002, 0.9)
    add(out, burst(0.08, [(150, -4), (450, 0), (1300, -7), (4000, -22)], 0.035, 0.001), 0.002, 0.9)
    add(out, modes(0.25, [168 * pitch, 294 * pitch, 431 * pitch, 690], [0.2, 0.16, 0.12, 0.07], [1, 0.8, 0.5, 0.25]), 0.003, 0.3)  # hohler Boden
    add(out, burst(0.08, [(300, -8), (800, 0), (2400, -8)], 0.04, 0.006), 0.085, 0.3)
    return cabin(out, 0.4)


def step_in1(n):
    return step_inside(n, 1.0)


def step_in2(n):
    return step_inside(n, 1.12)


def rustle(n, points, low=700, high=5200):
    """Stoff des Anzugs reibt."""
    x = noise(n, [(low * 0.4, -22), (low, 0), (high * 0.5, -2), (high, -10), (high * 2, -34)])
    return x * env(n, points) * drift(n, 38, 0.05, 1) ** 1.6


def land(n):
    out = np.zeros(n)
    add(out, thud(0.4, 125, 44, 0.3, 0.003), 0.003, 1.5)
    add(out, burst(0.25, [(60, -5), (170, 0), (500, -5), (1500, -22)], 0.16, 0.003), 0.003, 1.4)
    crunch = noise(n, [(250, -14), (700, 0), (1800, -1), (3500, -9), (9000, -28)]) * drift(n, 120, 0.12, 1) ** 1.6
    out += 1.5 * crunch * env(n, [(0, 0), (0.01, 1), (0.09, 0.45), (0.3, 0.07), (0.5, 0)])
    out += 0.4 * grains(n, rng.exponential(0.07, 50), 600, 3200, 0.008, 0.12)
    out += 0.45 * rustle(n, [(0, 0), (0.05, 0.3), (0.12, 1), (0.3, 0), (0.5, 0)])
    return shape(out, [(40, -4), (120, 0), (1500, 0), (3500, -8), (9000, -28)])


def jump(n):
    out = rustle(n, [(0, 0), (0.05, 1), (0.12, 0.35), (0.18, 0.7), (0.3, 0)])
    out += 0.7 * noise(n, [(90, -10), (240, 0), (700, -8), (2000, -26)]) * env(n, [(0, 0), (0.03, 1), (0.15, 0), (0.3, 0)])
    out += 0.4 * grains(n, 0.02 + rng.exponential(0.03, 18), 700, 3000, 0.007)
    return helmet(out, 0.6)


def hatch(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    # Handrad läuft an und wieder aus, die Rastung klackt mit
    speed = env(n, [(0, 5), (0.35, 22), (0.62, 16), (0.8, 5), (1.8, 5)])
    phase = np.cumsum(speed) / SR
    on = env(n, [(0, 0), (0.04, 1), (0.7, 0.9), (0.82, 0), (1.8, 0)])
    for i in np.nonzero(np.diff(np.floor(phase)) > 0)[0]:
        if on[i] > 0.1:
            add(out, burst(0.03, [(400, -8), (1300, 0), (4200, -3), (9000, -16)], 0.012, 0.0005), i / SR, 0.9 * on[i] * rng.uniform(0.7, 1.1))
            add(out, modes(0.1, [612, 1230, 2140], [0.08, 0.06, 0.04], [1, 0.6, 0.3]), i / SR, 0.22 * on[i])
    out += 0.24 * noise(n, [(150, -8), (420, 0), (1100, -4), (3000, -18)]) * on * (0.6 + 0.4 * np.sin(TAU * phase))
    squeal = np.sin(turn(760 + 9 * speed + 25 * drift(n, 12, -1, 1))) + 0.5 * np.sin(turn(1530 + 18 * speed + 50 * drift(n, 12, -1, 1)))
    out += 0.035 * squeal * on * drift(n, 9, 0, 1) ** 2
    add(out, thud(0.4, 165, 55, 0.32, 0.001), 0.86, 1.6)
    add(out, burst(0.08, [(200, -2), (1100, 0), (4500, -5), (10000, -16)], 0.03, 0.0005), 0.86, 1.2)
    add(out, hull(0.72, 1.0, 0.78), 0.861, 0.42)
    puff = env(n, [(0, 0), (0.9, 0), (0.96, 1), (1.12, 0.55), (1.6, 0.05), (1.8, 0)])
    out += 0.45 * noise(n, [(300, -22), (1200, -5), (3200, 0), (7500, -4), (14000, -18)]) * puff * drift(n, 20, 0.7, 1.1)
    out += 0.2 * noise(n, [(60, -6), (140, 0), (400, -12), (1000, -30)]) * puff
    return cabin(out, 0.5)


def crate_open(n):
    out = np.zeros(n)
    for at, p in [(0.004, 1.0), (0.2, 1.09)]:  # zwei Schnappverschlüsse
        add(out, burst(0.04, [(500, -8), (1800, 0), (5200, -1), (11000, -10)], 0.014, 0.0004), at, 1.2)
        add(out, modes(0.25, np.array([540, 1140, 1930, 3100, 4720]) * p, [0.16, 0.13, 0.1, 0.07, 0.05], [1, 0.8, 0.7, 0.4, 0.25]), at, 0.22)
        add(out, thud(0.15, 210, 105, 0.1, 0.001), at, 0.6)
        add(out, burst(0.03, [(700, -8), (2600, 0), (8000, -8)], 0.01, 0.0004), at + 0.045, 0.5)
    out += 0.42 * noise(n, [(500, -20), (1900, 0), (5500, -4), (12000, -18)]) * env(n, [(0, 0), (0.36, 0), (0.41, 1), (0.52, 0.4), (0.75, 0), (1.2, 0)])
    hinge = np.zeros(n)  # Scharnier knarzt
    at = 0.44
    while at < 0.84:
        hinge[count(at)] = rng.lognormal(0, 0.4) * np.sin(np.pi * (at - 0.42) / 0.44)
        at += rng.normal(1, 0.1) / (95 + 130 * (at - 0.44))
    out += 0.4 * convolve(hinge, modes(0.12, [380, 720, 1240, 2010], [0.06, 0.06, 0.05, 0.03], [0.8, 1, 0.6, 0.35]))
    add(out, thud(0.3, 140, 62, 0.22, 0.002), 0.87, 1.3)
    add(out, burst(0.1, [(120, -4), (450, 0), (1600, -7), (5000, -20)], 0.05, 0.001), 0.87, 1.0)
    add(out, hull(1.25, 0.4, 0.72), 0.872, 0.22)
    return wet(out, 0.25, room(0.3, 1500, 0.01))


def pickup(n):
    out = 0.9 * rustle(n, [(0, 0), (0.03, 1), (0.11, 0.3), (0.2, 0.6), (0.38, 0), (0.4, 0)], 500, 3800)
    add(out, burst(0.06, [(150, -4), (500, 0), (1800, -7), (6000, -22)], 0.03), 0.035, 1.1)
    add(out, thud(0.15, 170, 90, 0.1, 0.002), 0.035, 0.7)
    add(out, modes(0.2, [590, 1010, 1720, 2650], [0.14, 0.11, 0.08, 0.05], [1, 0.7, 0.45, 0.25]), 0.045, 0.22)
    add(out, modes(0.15, [710, 1290, 2210], [0.09, 0.07, 0.04], [1, 0.6, 0.3]), 0.17, 0.14)
    return wet(out, 0.15, room(0.25, 1200, 0.01))


def drop(n):
    out = np.zeros(n)
    add(out, thud(0.4, 135, 46, 0.3, 0.002), 0.003, 1.6)
    add(out, burst(0.2, [(80, -6), (280, 0), (1000, -3), (3000, -18)], 0.12, 0.002), 0.003, 2.2)
    add(out, hull(1.5, 0.35, 0.75), 0.006, 0.26)
    add(out, hull(1.75, 0.25, 0.75), 0.105, 0.28)
    add(out, thud(0.2, 120, 62, 0.12, 0.002), 0.105, 0.5)
    out += 0.4 * grains(n, 0.01 + rng.exponential(0.06, 40), 700, 3400, 0.007, 0.1)
    return wet(out, 0.12, room(0.25, 900, 0.01))


def place(n):
    out = np.zeros(n)
    add(out, thud(0.5, 145, 42, 0.38, 0.002), 0.003, 1.9)
    add(out, burst(0.2, [(80, -6), (300, 0), (1100, -2), (3500, -14)], 0.10, 0.001), 0.003, 2.2)
    add(out, hull(0.85, 0.7, 0.75), 0.005, 0.42)
    add(out, thud(0.25, 130, 60, 0.15, 0.002), 0.12, 0.6)  # zweite Kante setzt auf
    add(out, hull(1.1, 0.4, 0.72), 0.122, 0.15)
    out += 0.3 * grains(n, 0.01 + rng.exponential(0.07, 40), 700, 3200, 0.007, 0.1)
    for at, g in [(0.45, 1.0), (0.492, 0.7)]:  # Verriegelung
        add(out, burst(0.03, [(500, -6), (1700, 0), (4800, -3), (10000, -16)], 0.01, 0.0004), at, 2.0 * g)
        add(out, modes(0.2, [840, 1630, 2870], [0.12, 0.08, 0.05], [1, 0.6, 0.35]), at, 0.42 * g)
        add(out, thud(0.12, 240, 120, 0.08, 0.001), at, 0.6 * g)
    return wet(out, 0.25, room(0.3, 1300, 0.012))


def work(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    run = env(n, [(0, 0), (0.05, 0.9), (0.12, 1), (1.02, 1), (1.12, 0.35), (1.25, 0), (1.5, 0)])
    # Drehzahl steigt, bricht unter Last ein
    rpm = env(n, [(0, 60), (0.13, 205), (0.6, 196), (0.8, 150), (1.02, 138), (1.25, 60), (1.5, 60)]) * (1 + 0.012 * drift(n, 20, -1, 1))
    p = turn(rpm)
    motor = tones(p, [0.8, 0.5, 1, 0.45, 0.3, 0.55, 0.2, 0.2, 0.3, 0.12, 0.1, 0.18])
    out += 0.5 * np.tanh(0.8 * motor) * run
    out += 0.11 * np.sin(7 * p + 0.8 * np.sin(p)) * run + 0.35 * noise(n, [(400, -14), (1600, 0), (4500, -3), (10000, -18)]) * run * (0.6 + 0.4 * np.sin(p))
    for at in np.arange(0.7, 1.05, 0.031):  # Rutschkupplung rattert
        add(out, burst(0.03, [(300, -4), (1200, 0), (4000, -2), (9000, -16)], 0.013, 0.0005), at, 1.2, True)
        add(out, thud(0.05, 240, 140, 0.035, 0.001), at, 0.7, True)
    return wet(out, 0.25, room(0.3, 1800, 0.01, metal=0.2), True)


def connect(n):
    t = np.arange(n) / SR
    out = 0.5 * noise(n, [(300, -14), (1100, 0), (3500, -3), (9000, -18)]) * env(n, [(0, 0), (0.03, 0.5), (0.12, 1), (0.15, 0), (0.8, 0)]) * drift(n, 60, 0.1, 1)
    add(out, burst(0.05, [(250, -4), (1300, 0), (4500, -3), (10000, -14)], 0.018, 0.0005), 0.15, 1.5)
    add(out, thud(0.2, 210, 88, 0.15, 0.001), 0.15, 1.2)
    add(out, modes(0.2, [470, 890, 1610], [0.12, 0.09, 0.06], [1, 0.6, 0.4]), 0.15, 0.22)
    add(out, burst(0.03, [(800, -8), (2800, 0), (9000, -6)], 0.008, 0.0003), 0.215, 0.7)
    out += 0.25 * grains(n, 0.22 + rng.exponential(0.02, 9), 2500, 8000, 0.004)
    rise = np.clip((t - 0.2) / 0.3, 0, 1)
    hum = tones(turn(55 + 45 * rise ** 0.6), [0.8, 1, 0.45, 0.6, 0.25, 0.35, 0.12, 0.2, 0.06, 0.12])
    out += 0.27 * hum * env(n, [(0, 0), (0.2, 0), (0.48, 1), (0.8, 0)])
    return wet(out, 0.3, room(0.3, 1500, 0.012))


def machine(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    motor = tones(turn(49 * (1 + 0.012 * np.sin(TAU * t)), True), [0.5, 1, 0.4, 0.7, 0.2, 0.35, 0.15, 0.2, 0.08, 0.1])
    out += 0.3 * np.tanh(motor) * (0.8 + 0.2 * np.sin(TAU * t))
    out += 0.16 * noise(n, [(100, -8), (300, 0), (900, -8), (3000, -24)])
    for i in range(4):
        g = rng.uniform(0.9, 1.05)
        m = count(0.55)  # Ansaugen, dann Ausstoßen
        draw = noise(m, [(200, -18), (700, 0), (1500, -3), (4500, -18)]) * env(m, [(0, 0), (0.25, 0.8), (0.36, 0), (0.55, 0)])
        push = noise(m, [(200, -8), (480, 0), (1100, -4), (3000, -14), (8000, -28)]) * env(m, [(0, 0), (0.02, 1), (0.12, 0.45), (0.4, 0), (0.55, 0)])
        add(out, draw, i + 0.05 + rng.uniform(-0.006, 0.006), 0.36 * g, True)
        add(out, push, i + 0.5, 0.65 * g, True)
        add(out, thud(0.25, 150, 66, 0.18, 0.003), i + 0.49, 0.75 * g, True)
        add(out, modes(0.2, [330, 640, 1180], [0.12, 0.09, 0.05], [1, 0.6, 0.3]), i + 0.02, 0.14 * g, True)
        add(out, burst(0.03, [(500, -6), (1500, 0), (4000, -8)], 0.012), i + 0.02, 0.3 * g, True)
    for at in rng.uniform(0, 4, 16):  # Wasser blubbert im Gerät
        k = np.arange(count(0.05)) / SR
        f = rng.uniform(380, 820)
        add(out, np.sin(TAU * (f * k + 5 * f * k * k)) * np.sin(np.pi * k / 0.05) ** 2, at, 0.12, True)
    return wet(out, 0.3, room(0.35, 1300, 0.012, metal=0.2), True)


def oven(n):
    out = 0.26 * noise(n, [(45, -8), (95, 0), (220, -4), (550, -16), (1500, -34)]) * drift(n, 5, 0.65, 1.1)
    out += 0.09 * tones(turn(np.full(n, 100.0), True), [0.5, 1, 0.3, 0.4, 0.15, 0.2])
    for _ in range(150):  # zähes Blubbern: jede Blase steigt im Ton und platzt
        size = rng.beta(1.4, 3)
        l = 0.025 + 0.09 * size
        k = np.arange(count(l)) / SR
        f = 720 - 560 * size ** 0.6 + rng.uniform(-30, 30)
        bubble = np.sin(TAU * (f * k + f * 0.9 * k * k / l)) * (k / l) ** 0.6 * np.exp(-3 * k / l) * np.clip((l - k) / 0.004, 0, 1)
        at = rng.uniform(0, 4)
        add(out, bubble, at, (0.4 + 1.1 * size) * rng.lognormal(0, 0.4), True)
        if size > 0.4:
            add(out, burst(0.03, [(300, -8), (900, 0), (3000, -10)], 0.012), at + l, 0.12, True)
    steam = noise(n, [(900, -26), (2500, -3), (5500, 0), (10000, -10)])
    out += steam * (0.07 + 0.22 * drift(n, 1.6, 0, 1) ** 3)
    for at in rng.uniform(0, 4, 14):  # heißes Blech tickt
        add(out, modes(0.08, [1460, 2380, 3900], [0.05, 0.035, 0.02], [1, 0.7, 0.4]), at, 0.12 * rng.uniform(0.4, 1), True)
    return wet(out, 0.3, room(0.3, 1500, 0.01, metal=0.2), True)


def inflate(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    flow = env(n, [(0, 0), (0.2, 0.9), (1.0, 1), (4.5, 0.85), (6.0, 0.45), (6.2, 0), (7, 0)])
    full = np.clip(t / 6.1, 0, 1)
    dull = noise(n, [(80, -8), (200, 0), (500, -4), (1300, -16), (4000, -34)])
    hard = noise(n, [(400, -22), (1200, -4), (2800, 0), (6000, -7), (12000, -24)])
    out += 0.42 * dull * flow * (1 - 0.45 * full) + (0.18 + 0.24 * full) * hard * flow * drift(n, 7, 0.8, 1.1)
    blower = turn(150 + 130 * full ** 1.4 + 3 * drift(n, 3, -1, 1))
    out += 0.12 * tones(blower, [1, 0.6, 0.5, 0.3, 0.25, 0.15, 0.1]) * flow
    for at in np.sort(0.35 + rng.random(26) ** 1.3 * 4.2):  # der Stoff schlägt, erst schlaff, dann straffer
        tight = at / 6
        add(out, burst(0.22, [(70, -6), (170 + 260 * tight, 0), (800 + 900 * tight, -8), (4000, -28)], 0.16 - 0.07 * tight, 0.012 - 0.006 * tight), at, rng.uniform(0.7, 1.9) * (1.2 - 0.6 * tight))
    for at, l, f in [(2.7, 0.35, 55), (3.6, 0.4, 70), (4.4, 0.5, 78), (5.1, 0.45, 100), (5.6, 0.5, 125)]:  # Nähte spannen sich
        pull = np.zeros(count(l + 0.15))
        k = 0.0
        while k < l:
            pull[count(k)] = np.sin(np.pi * k / l) * rng.lognormal(0, 0.4)
            k += rng.normal(1, 0.13) / (f * (1 + 0.6 * k / l))
        add(out, convolve(pull, modes(0.1, [260, 430, 690, 1150, 1900], [0.05, 0.05, 0.04, 0.03, 0.02], [0.7, 1, 0.8, 0.45, 0.25])), at, 0.8)
    add(out, thud(0.7, 128, 47, 0.55, 0.003), 6.15, 2.3)  # prall
    add(out, burst(0.3, [(80, -4), (240, 0), (800, -7), (3000, -24)], 0.2, 0.002), 6.15, 1.9)
    add(out, modes(0.7, [71, 118, 167, 239, 331], [0.6, 0.5, 0.42, 0.3, 0.2], [1, 0.9, 0.7, 0.5, 0.3]), 6.153, 0.45)
    return wet(out, 0.35, room(0.6, 900, 0.02))


def radio(x, loop=False):
    """Klingt wie durch einen kleinen Lautsprecher im Helm."""
    x = shape(x, [(150, -40), (380, -6), (650, 0), (1400, 2), (2600, 0), (3300, -10), (5000, -42)])
    return shape(np.tanh(1.5 * x), [(180, -30), (400, 0), (3000, 0), (4200, -18), (7000, -40)])


def radio_on(n):
    out = np.zeros(n)
    hissing = noise(n, [(300, -4), (900, 0), (3000, 0), (6000, -10)])
    out += 0.75 * hissing * env(n, [(0, 0), (0.035, 0), (0.042, 1), (0.16, 0.8), (0.2, 0.22), (0.5, 0.12), (0.7, 0)]) * drift(n, 70, 0.6, 1.1)
    t = np.arange(n) / SR
    sweep = np.sin(turn(1900 - 1150 * np.clip((t - 0.05) / 0.12, 0, 1))) * env(n, [(0, 0), (0.05, 0), (0.07, 1), (0.17, 0), (0.7, 0)])
    out = radio(out + 0.2 * sweep)
    add(out, burst(0.03, [(300, -4), (1200, 0), (4000, -6), (9000, -20)], 0.012, 0.0004), 0.004, 1.3)
    add(out, thud(0.08, 240, 130, 0.05, 0.001), 0.004, 0.6)
    out += 0.3 * radio(grains(n, 0.2 + rng.random(9) * 0.35, 900, 2600, 0.006))
    return helmet(out, 0.5)


def radio_talk(n):
    out = 0.55 * noise(n, [(300, -4), (900, 0), (2500, -3), (6000, -14)]) * drift(n, 3, 0.55, 1.05) * drift(n, 40, 0.8, 1.1)
    for at in rng.uniform(0, 2, 18):
        add(out, rng.standard_normal(count(0.004)) * np.hanning(count(0.004)), at, rng.uniform(0.6, 2.0), True)
    t = np.arange(n) / SR
    out += 0.05 * np.sin(TAU * 1210 * t + 3 * np.sin(TAU * 1.5 * t)) * drift(n, 2, 0, 1) ** 2  # ferner Träger
    return radio(out, True)


def radio_off(n):
    out = 0.8 * noise(n, [(300, -4), (900, 0), (3000, 0), (6000, -10)]) * env(n, [(0, 0), (0.004, 1), (0.09, 0.85), (0.11, 0), (0.3, 0)])
    out = radio(out)
    add(out, burst(0.03, [(300, -4), (1100, 0), (3800, -6), (9000, -20)], 0.012, 0.0004), 0.115, 1.4)
    add(out, thud(0.08, 220, 110, 0.05, 0.001), 0.115, 0.7)
    return helmet(out, 0.5)


def bell(seconds, freq, length, warmth=1.0):
    """Weicher Klavier- und Glockenton."""
    t = time(seconds)
    out = np.zeros_like(t)
    for k, a, l in [(1, 1, 1), (2, 0.42, 0.62), (3, 0.16, 0.42), (4, 0.10, 0.3), (5.02, 0.045, 0.2), (6.8, 0.03, 0.12)]:
        f = freq * k * np.sqrt(1 + 0.0004 * k * k)
        if f < 7000:
            for d in (-0.0007, 0.0006):  # zwei Saiten schweben leicht
                out += 0.5 * a / warmth ** (k - 1) * np.sin(TAU * f * (1 + d) * t + rng.uniform(0, 1)) * np.exp(-6.9 * t / (length * l))
    return out * np.clip(t / 0.006, 0, 1) * np.clip((seconds - t) / 0.05, 0, 1)


def goal(n):
    out = np.zeros(n)
    for at, f, g in [(0.0, 293.66, 0.8), (0.13, 440.0, 0.75), (0.28, 587.33, 0.85), (0.28, 369.99, 0.4)]:
        add(out, bell(1.55, f, 2.0, 1.35), at, g)
    t = np.arange(n) / SR
    out += 0.16 * (np.sin(TAU * 146.83 * t) + 0.7 * np.sin(TAU * 220 * t)) * env(n, [(0, 0), (0.35, 1), (1.6, 0)])
    return wet(out, 0.55, room(1.4, 1500, 0.03))


def ui(n):
    out = np.zeros(n)
    add(out, burst(0.03, [(400, -8), (1300, 0), (3200, -5), (8000, -22)], 0.014, 0.0008), 0.002, 0.7)
    add(out, modes(0.07, [520, 980, 1650], [0.045, 0.03, 0.02], [1, 0.5, 0.25]) * np.clip(time(0.07) / 0.001, 0, 1), 0.002, 0.7)
    return out


def air_low(n):
    out = np.zeros(n)
    for at in (0.005, 0.2):
        m = count(0.15)
        t = np.arange(m) / SR
        x = tones(turn(np.full(m, 784.0) * (1 - 0.02 * np.exp(-t * 60))), [1, 0.35, 0.28, 0.1, 0.08]) + 0.4 * np.sin(TAU * 1046.5 * t)
        x *= 1 + 0.2 * np.sin(TAU * 49 * t)
        add(out, np.tanh(0.8 * x) * env(m, [(0, 0), (0.008, 1), (0.09, 0.8), (0.145, 0), (0.15, 0)]), at)
    return wet(helmet(out, 1.0), 0.3, room(0.25, 1800, 0.008))


def faint(n):
    t = np.arange(n) / SR
    out = np.zeros(n)
    x = noise(n, [(60, -4), (200, 0), (900, -4), (3000, -8), (9000, -20)])
    # die Welt wird dumpf: helle Bänder gehen zuerst aus
    for low, high, end in [(60, 220, 2.3), (220, 600, 1.7), (600, 1500, 1.05), (1500, 5000, 0.6)]:
        part = shape(x, [(low * 0.5, -40), (low, 0), (high, 0), (high * 2, -40)])
        out += part * env(n, [(0, 0), (0.12, 0.8), (end * 0.45, 0.6), (end, 0), (2.5, 0)])
    out += 0.5 * np.sin(turn(150 * np.exp(-t * 0.55) + 30)) * env(n, [(0, 0), (0.4, 1), (1.4, 0.6), (2.5, 0)])
    out += 0.07 * (np.sin(TAU * 2960 * t) + 0.7 * np.sin(TAU * 2992 * t)) * env(n, [(0, 0), (0.7, 0.9), (1.2, 1), (2.45, 0), (2.5, 0)])
    for at, g in [(0.25, 1.0), (0.5, 0.6), (1.15, 0.8), (1.43, 0.45), (2.02, 0.3)]:  # Herz wird langsamer
        add(out, thud(0.35, 105, 46, 0.3, 0.012), at, 1.4 * g)
    return wet(out, 0.4, room(0.9, 500, 0.03))


def air_fill(n):
    t = np.arange(n) / SR
    full = np.clip((t - 0.1) / 1.55, 0, 1)
    e = env(n, [(0, 0), (0.09, 0), (0.13, 1), (0.9, 0.85), (1.6, 0.5), (1.68, 0), (2, 0)])
    out = 0.5 * noise(n, [(500, -22), (1800, -4), (4000, 0), (8000, -4), (14000, -18)]) * e * drift(n, 25, 0.75, 1.1)
    out += 0.25 * noise(n, [(100, -10), (260, 0), (700, -10), (2000, -28)]) * e * (1 - 0.6 * full)
    tank = 260 + 420 * full ** 1.3  # der Hohlraum wird kleiner, der Ton steigt
    out += e * drift(n, 40, 0.4, 1) * (0.36 * np.sin(turn(tank + 6 * drift(n, 30, -1, 1))) + 0.14 * np.sin(turn(2.37 * tank + 14 * drift(n, 30, -1, 1))))
    add(out, relay(), 0.05, 1.3)
    add(out, relay(), 1.68, 2.0)
    out += 0.4 * noise(n, [(900, -20), (3000, 0), (8000, -5)]) * env(n, [(0, 0), (1.7, 0), (1.715, 1), (1.85, 0), (2, 0)])
    return cabin(out, 0.25)


# --- Musik ---------------------------------------------------------------------------------

def midi(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def pad(seconds, note, rise, fall):
    """Weiche Fläche: viele leicht verstimmte Stimmen, links und rechts verschieden."""
    n = count(seconds + fall)
    t = np.arange(n) / SR
    e = env(n, [(0, 0), (rise, 1), (seconds, 0.85), (seconds + fall, 0)])
    out = np.zeros((2, n))
    f = midi(note)
    for channel in out:
        for detune in (-5.5, 0.8, 6.0):
            g = f * 2 ** ((detune + rng.uniform(-1.5, 1.5)) / 1200)
            wow = 0.0016 * g / 0.13 * np.sin(TAU * 0.13 * t + rng.uniform(0, TAU)) / TAU
            p = TAU * (g * t + wow) + rng.uniform(0, TAU)
            for k in range(1, 8):
                if g * k < 3800:
                    # Obertöne kommen später und gehen früher, wie ein sich öffnender Filter
                    channel += k ** -1.25 * (0.55 if k % 2 == 0 else 1) * np.sin(k * p + k) * e ** (1 + 0.5 * (k - 1)) / 3
    return out


def pan(x, side):
    a = (side + 1) * np.pi / 4
    late = count(0.0004 * abs(side))  # das fernere Ohr hört minimal später
    far = np.concatenate([np.zeros(late), x])[:len(x)]
    return np.stack([(far if side > 0 else x) * np.cos(a), (far if side < 0 else x) * np.sin(a)]) * 1.3


def compose(n, chords, melody, loop, rise, fall):
    pads, bells = np.zeros((2, n)), np.zeros((2, n))
    for at, length, notes in chords:
        for i, note in enumerate(notes):
            gain = 0.42 if i == 0 else 0.5 * 0.97 ** (note - 50)
            add(pads, pad(length, note, rise, fall), at, gain, loop)
    for at, note, gain in melody:
        side = 0.55 * np.sin(at * 1.7 + note)
        length = 7.5 if note < 74 else 5.5
        add(bells, pan(bell(length, midi(note), length, 1.0), side), at, gain * 0.65, loop)
        hammer = burst(0.08, [(100, -6), (300, 0), (900, -8), (3000, -28)], 0.04, 0.003)
        add(bells, pan(hammer, side), at, gain * 0.05, loop)
    air = np.stack([noise(n, [(300, -30), (900, -4), (1800, 0), (3500, -8), (7000, -30)]) * drift(n, 0.15, 0.1, 1) ** 2 for _ in range(2)])
    hall = room(5.5, 1300, 0.09, stereo=True)
    pads = shape(pads, [(40, -14), (90, -5), (200, -1), (700, 0), (2500, 0), (6000, -12)])
    return pads * 0.55 + bells + 0.02 * air + convolve(0.42 * pads + 0.95 * bells, hall, loop)


def music_mars(n):
    # h-Moll nach D-Dur: Bm9, Gmaj7, D/Fis, Asus, Em9, Gmaj9
    chords = [(0, 8, [35, 54, 57, 61, 62]), (8, 8, [43, 50, 54, 59, 62]), (16, 8, [42, 50, 57, 62, 64]),
              (24, 8, [45, 52, 57, 59, 62]), (32, 8, [40, 55, 59, 62, 66]), (40, 8, [43, 50, 57, 59, 66])]
    melody = [(1.0, 78, 0.8), (3.0, 73, 0.6), (4.5, 74, 0.75), (9.0, 71, 0.7), (11.5, 69, 0.55), (13.0, 66, 0.6),
              (17.0, 69, 0.75), (18.5, 74, 0.7), (20.5, 76, 0.85), (25.0, 74, 0.65), (26.0, 71, 0.55), (28.0, 69, 0.7),
              (33.0, 67, 0.65), (34.5, 71, 0.65), (36.0, 78, 0.8), (38.0, 76, 0.6), (41.0, 74, 0.8), (43.5, 69, 0.6), (45.0, 71, 0.5),
              (0.0, 47, 0.6), (8.0, 55, 0.5), (16.0, 54, 0.55), (24.0, 57, 0.5), (32.0, 52, 0.55), (40.0, 55, 0.5)]
    return compose(n, chords, melody, True, 3.2, 4.0)


def music_home(n):
    # D, G, Bm, A, G, D: kommt nach Hause
    chords = [(0, 6, [38, 50, 57, 62, 66]), (6, 6, [43, 50, 55, 59, 66]), (12, 5, [47, 54, 59, 62, 66]),
              (17, 5, [45, 52, 57, 61, 64]), (22, 5.5, [43, 55, 59, 62, 69]), (27.5, 7.5, [38, 50, 57, 62, 66, 69])]
    melody = [(1.2, 69, 0.7), (2.4, 74, 0.75), (3.9, 78, 0.85), (7.0, 76, 0.7), (8.0, 74, 0.65), (9.5, 71, 0.7),
              (12.8, 74, 0.7), (14.0, 78, 0.8), (15.4, 81, 0.75), (17.8, 76, 0.75), (19.2, 73, 0.6), (20.4, 69, 0.6),
              (22.8, 71, 0.7), (23.9, 74, 0.75), (25.2, 78, 0.8), (26.4, 76, 0.65), (28.2, 74, 0.95), (30.4, 69, 0.6), (32.2, 66, 0.5), (33.8, 62, 0.45),
              (0.0, 50, 0.6), (6.0, 55, 0.5), (12.0, 47, 0.55), (17.0, 45, 0.55), (22.0, 55, 0.5), (27.5, 50, 0.65), (27.6, 38, 0.5)]
    return compose(n, chords, melody, False, 2.0, 3.5) * env(n, [(0, 1), (32, 1), (39.8, 0), (40, 0)])


# --- Ausgabe -------------------------------------------------------------------------------

# Name: (Sekunden, Abtastrate, Schleife, Ziel-Lautheit in dB)
# Die Lautheit ist nach dem Gehör gewichtet: bei Schleifen der Durchschnitt, sonst die lauteste halbe Sekunde.
SOUNDS = {
    "alarm": (2.4, 22050, True, -17), "hiss": (4, 32000, True, -20), "rush": (6, 11025, True, -20),
    "emergency": (3, 22050, True, -20), "creak1": (2.0, 22050, False, -18), "creak2": (2.5, 22050, False, -18),
    "spark1": (0.35, 32000, False, -19), "spark2": (0.7, 32000, False, -19),
    "breath_calm": (7, 16000, True, -23), "breath_heavy": (4, 16000, True, -20), "heartbeat": (1, 11025, True, -20),
    "gasp": (1.6, 22050, False, -18), "patch_take": (0.4, 32000, False, -20), "patch_slap": (0.6, 32000, False, -17),
    "patch_seal": (1.8, 32000, False, -17), "power_up": (2.5, 22050, False, -18), "power_down": (1.5, 22050, False, -18),
    "capsule_hum": (6, 11025, True, -23), "habitat_hum": (6, 11025, True, -23),
    "wind": (10, 11025, True, -22), "wind_gust": (4, 11025, False, -19),
    "step1": (0.25, 22050, False, -21), "step2": (0.25, 22050, False, -21), "step3": (0.25, 22050, False, -21),
    "step4": (0.25, 22050, False, -21), "step_in1": (0.25, 22050, False, -21), "step_in2": (0.25, 22050, False, -21),
    "land": (0.5, 22050, False, -18), "jump": (0.3, 22050, False, -22),
    "hatch": (1.8, 32000, False, -17), "crate_open": (1.2, 32000, False, -18), "pickup": (0.4, 22050, False, -20),
    "drop": (0.5, 22050, False, -18), "place": (0.8, 22050, False, -17), "work": (1.5, 22050, True, -20),
    "connect": (0.8, 32000, False, -18), "machine": (4, 16000, True, -21), "oven": (4, 22050, True, -21),
    "inflate": (7, 22050, False, -17), "radio_on": (0.7, 16000, False, -20), "radio_talk": (2, 11025, True, -30),
    "radio_off": (0.3, 16000, False, -20), "goal": (1.6, 22050, False, -19), "ui": (0.08, 22050, False, -26),
    "air_low": (0.5, 22050, False, -19), "faint": (2.5, 16000, False, -18), "air_fill": (2, 32000, False, -19),
    "music_mars": (48, 14700, True, -21), "music_home": (40, 14700, False, -20),
}


def loudness(x, rate, loop):
    """Lautheit nach Gehör: Bässe zählen weniger, Höhen etwas mehr."""
    n = x.shape[-1]
    f = np.fft.rfftfreq(n, 1 / rate)
    w = irfft(rfft(x) * curve(f, [(20, -30), (60, -10), (120, -4), (250, 0), (1200, 0), (2500, 4), (9000, 4)]), n)
    power = np.atleast_2d(w ** 2).mean(axis=0)
    if not loop:
        size = min(count(0.4) * rate // SR, n)
        power = np.convolve(power, np.ones(size) / count(0.4) * SR / rate, "valid").max() if n < 4 * size else uniform_filter1d(power, size).max()
    return 10 * np.log10(np.mean(power) + 1e-20)


def limit(x, rate, loop):
    """Fängt einzelne Spitzen weich ab, ohne zu verzerren."""
    peak = np.abs(np.atleast_2d(x)).max(axis=0)
    if peak.max() <= CEILING:
        return x
    size = max(3, int(rate * 0.006) | 1)
    mode = "wrap" if loop else "nearest"
    gain = minimum_filter1d(np.minimum(1, CEILING / np.maximum(peak, 1e-9)), size, mode=mode)
    return x * uniform_filter1d(gain, size, mode=mode)


def resample(x, rate, seconds, loop):
    n, m = x.shape[-1], int(round(seconds * rate))
    extra = 0 if loop else SR // 2  # Stille dahinter, damit nichts im Kreis läuft
    if extra:
        x = np.concatenate([x, np.zeros(x.shape[:-1] + (extra,))], axis=-1)
    total = x.shape[-1] * rate // SR
    X = rfft(x)
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    # Gleichanteil und Unhörbares weg, oben sanft auslaufen lassen
    X *= np.clip((f - 12) / 18, 0, 1) * np.clip((rate / 2 - f) / (rate * 0.05), 0, 1)
    keep = total // 2 + 1
    Y = np.zeros(X.shape[:-1] + (keep,), complex)
    k = min(keep, X.shape[-1])
    Y[..., :k] = X[..., :k]
    return irfft(Y, total)[..., :m] * total / x.shape[-1]


def render(name):
    global rng
    seconds, rate, loop, target = SOUNDS[name]
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    ROOM.clear()
    x = resample(globals()[name](count(seconds)), rate, seconds, loop)
    n = x.shape[-1]
    if not loop:
        start, end = int(0.0015 * rate), int(min(0.12 * seconds, 0.25) * rate)
        x[..., :start] *= np.sin(np.linspace(0, np.pi / 2, start)) ** 2
        x[..., n - end:] *= np.cos(np.linspace(0, np.pi / 2, end)) ** 2
    x = x * db(target - loudness(x, rate, loop))
    # höchstens 5 dB Spitzen abfangen, sonst lieber leiser
    over = np.abs(x).max() / (CEILING * db(5))
    x = limit(x / max(1, over), rate, loop)
    return x, rate


def save(path, x, rate):
    data = np.atleast_2d(x).T
    data = np.round(data * 32767 + (np.random.default_rng(0).random(data.shape) - 0.5) * 0.98).clip(-32768, 32767)
    if x.shape[-1] and np.abs(x[..., 0]).max() == 0:
        data[0] = 0
    if np.abs(x[..., -1]).max() < 1e-6:
        data[-1] = 0
    with wave.open(path, "wb") as w:
        w.setnchannels(data.shape[1])
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(data.astype("<i2").tobytes())


def main():
    folder = os.path.join(sys.argv[1], "sounds")
    names = sys.argv[2:] or list(SOUNDS)
    os.makedirs(folder, exist_ok=True)
    print(f"{'Datei':14}{'Sek.':>6}{'Hz':>7}  Schleife  RMS dB  Lautheit  Spitze dB")
    for name in names:
        x, rate = render(name)
        save(os.path.join(folder, name + ".wav"), x, rate)
        loop = SOUNDS[name][2]
        rms = 10 * np.log10(np.mean(x ** 2))
        print(f"{name:14}{SOUNDS[name][0]:6}{rate:7}  {'ja' if loop else 'nein':8}{rms:8.1f}{loudness(x, rate, loop):10.1f}{20 * np.log10(np.abs(x).max()):11.1f}")
    total = sum(os.path.getsize(os.path.join(folder, f)) for f in os.listdir(folder) if f.endswith(".wav"))
    print(f"Zusammen {total / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
