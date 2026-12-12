#!/usr/bin/env python3
"""Efectos de sonido del juego, sintetizados (ruido filtrado, tonos con envolventes y barridos).

Uso: python3 tools/audio/generate_sfx.py  → assets/audio/sfx/*.wav (mono, 44,1 kHz, 16 bits).
Solo necesita numpy. Son sonidos propios: no hace falta acreditarlos.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "sfx")
rng = np.random.default_rng(7)


# --- Piezas básicas -------------------------------------------------------------------------

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.uniform(-1.0, 1.0, int(dur * SR))


def env(dur, attack=0.005, decay=None, curve=4.0):
    """Envolvente: subida lineal y caída exponencial hasta el final."""
    t = t_axis(dur)
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    rest = np.clip((t - attack) / max(dur - attack, 1e-4), 0.0, 1.0)
    d = np.exp(-curve * rest) if decay is None else np.exp(-(t - attack).clip(0) / decay)
    fade = np.clip((dur - t) / 0.01, 0.0, 1.0)  # sin chasquido al final
    return a * d * fade


def bell(dur, peak=0.3):
    """Envolvente que sube hasta `peak` (fracción) y baja (para barridos de aire)."""
    t = t_axis(dur) / dur
    up = np.clip(t / peak, 0, 1)
    down = np.clip((1 - t) / (1 - peak), 0, 1)
    return np.sin(np.minimum(up, down) * np.pi / 2) ** 2


def sweep(f0, f1, dur, shape="exp"):
    """Frecuencia instantánea de f0 a f1."""
    x = t_axis(dur) / dur
    return f0 * (f1 / f0) ** x if shape == "exp" else f0 + (f1 - f0) * x


def osc(freq, dur, kind="sine"):
    f = np.broadcast_to(freq, (int(dur * SR),)) if np.ndim(freq) == 0 else freq
    ph = 2 * np.pi * np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    if kind == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    raise ValueError(kind)


def svf(x, cutoff, q=0.7, mode="bp"):
    """Filtro de variables de estado (cutoff puede variar en el tiempo)."""
    cut = np.broadcast_to(cutoff, x.shape).astype(float)
    f = 2 * np.sin(np.pi * np.clip(cut, 20, SR / 6) / SR)
    damp = 1.0 / q
    low = band = 0.0
    out = np.empty_like(x)
    for i in range(len(x)):
        high = x[i] - low - damp * band
        band += f[i] * high
        low += f[i] * band
        out[i] = band if mode == "bp" else (low if mode == "lp" else high)
    return out


def lowpass(x, cutoff):
    return svf(x, cutoff, 0.707, "lp")


def highpass(x, cutoff):
    return svf(x, cutoff, 0.707, "hp")


def pad(x, dur):
    n = int(dur * SR)
    return np.pad(x, (0, max(0, n - len(x))))[:n] if len(x) < n else x[:n]


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def delay(x, seconds, start=0.0):
    return np.concatenate([np.zeros(int((seconds + start) * SR)), x])


def reverb(x, amount=0.25, length=0.6):
    """Reverberación sencilla: ecos difusos que se apagan."""
    out = np.concatenate([x, np.zeros(int(length * SR))])
    for d, g in ((0.031, 0.6), (0.047, 0.5), (0.071, 0.42), (0.113, 0.33), (0.167, 0.25), (0.241, 0.17)):
        k = int(d * SR)
        out[k:k + len(x)] += x * g * amount
    return lowpass(out, 6000)


def chime(freq, dur, bright=1.0):
    """Campanita (parciales inarmónicos con caída rápida de los agudos)."""
    out = np.zeros(int(dur * SR))
    for ratio, amp, dec in ((1.0, 1.0, 0.5), (2.01, 0.45 * bright, 0.25), (3.0, 0.25 * bright, 0.15), (4.2, 0.12 * bright, 0.09)):
        out += amp * osc(freq * ratio, dur) * env(dur, 0.002, dec * dur)
    return out


def normalize(x, peak=0.8):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def save(name, x, peak=0.8):
    x = normalize(x, peak)
    x = np.tanh(x * 1.1) / np.tanh(1.1)  # saturación suave: sin recortes
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("%-18s %.2f s" % (name, len(x) / SR))


# --- Sonidos del juego ----------------------------------------------------------------------

def whoosh(dur, f0, f1, q=1.2, peak=0.35):
    return svf(noise(dur), sweep(f0, f1, dur), q) * bell(dur, peak)


def tajo():  # tajo de la espada: aire cortado con un brillo metálico
    d = 0.32
    air = lowpass(whoosh(d, 700, 2800, 1.8, 0.3), 4500)
    shine = osc(sweep(2400, 3100, d), d) * env(d, 0.03, 0.06) * 0.12
    return reverb(mix(air, shine), 0.15, 0.25)


def remate():  # golpe final del combo: más grave y con cuerpo
    d = 0.45
    air = lowpass(whoosh(d, 400, 2000, 1.5, 0.35), 4000)
    body = osc(sweep(140, 60, d), d) * env(d, 0.01, 0.12) * 0.6
    return reverb(mix(air, body), 0.2, 0.3)


def golpe():  # impacto en un demonio: golpe sordo + crujido corto
    d = 0.16
    thump = osc(sweep(170, 55, d), d) * env(d, 0.001, 0.045)
    crunch = lowpass(noise(d), sweep(5000, 800, d)) * env(d, 0.001, 0.02) * 0.7
    return mix(thump, crunch)


def critico():  # crítico: golpe + campanita aguda
    return mix(golpe() * 1.1, delay(chime(1760, 0.35, 0.6) * 0.35, 0.005))


def muerte_demonio():  # gruñido que cae y se deshace en brasas
    d = 0.6
    f = sweep(150, 45, d)
    growl = osc(f, d, "saw") * (0.6 + 0.4 * osc(np.full(int(d * SR), 31.0), d))
    growl = lowpass(growl, sweep(1400, 300, d)) * env(d, 0.01, 0.2)
    embers = svf(crackles(d, 18), 2200, 1.5) * env(d, 0.05, 0.25) * 0.5
    return reverb(mix(growl, lowpass(noise(d), 600) * env(d, 0.001, 0.05) * 0.5, embers), 0.25, 0.4)


def muerte_grande():  # bruto o jefe: más grave y largo
    d = 1.1
    growl = lowpass(osc(sweep(110, 32, d), d, "saw"), sweep(900, 150, d)) * env(d, 0.02, 0.4)
    boom = lowpass(noise(d), sweep(1200, 80, d)) * env(d, 0.001, 0.25)
    return reverb(mix(growl, boom * 0.9), 0.3, 0.7)


def onda_luz():  # onda de luz sagrada: barrido brillante con acorde
    d = 0.9
    air = whoosh(d, 600, 5000, 2.0, 0.25) * 0.8
    chord = sum(osc(f * sweep(0.97, 1.0, d), d, "tri") * a for f, a in ((523.25, 0.4), (659.25, 0.3), (783.99, 0.25), (1046.5, 0.15)))
    chord = chord * env(d, 0.04, 0.3)
    return reverb(mix(air, chord * 0.5), 0.35, 0.6)


def lanza():  # lanza de luz: silbido rápido
    d = 0.22
    return mix(lowpass(whoosh(d, 1300, 3800, 3.0, 0.2), 5000) * 0.7, osc(sweep(1500, 2600, d), d) * env(d, 0.005, 0.05) * 0.2)


def rayo():  # rayo encadenado: chisporroteo eléctrico
    d = 0.32
    n = noise(d)
    gate = (rng.random(int(d * SR) // 300 + 1) > 0.45).repeat(300)[: int(d * SR)]
    gate = lowpass(gate.astype(float), 400)  # bordes suaves: chisporroteo sin chasquidos duros
    crackle = lowpass(svf(n * gate, 2400, 2.0), 5000) * env(d, 0.001, 0.1)
    buzz = osc(np.full(int(d * SR), 110.0), d, "saw") * env(d, 0.001, 0.08) * 0.5
    return mix(crackle, lowpass(buzz, 1800))


def acometida():  # acometida divina: ráfaga que sube y destello
    d = 0.38
    air = lowpass(whoosh(d, 500, 3000, 1.6, 0.25), 4500)
    sparkle = chime(1318.5, 0.4, 0.8) * 0.18
    return reverb(mix(air, delay(sparkle, 0.05)), 0.2, 0.3)


def salto():  # salto: roce de armadura
    d = 0.18
    return mix(lowpass(whoosh(d, 300, 1100, 1.2, 0.3), 2500) * 0.6, metal_tick(0.12) * 0.2)


def crackles(dur, per_second):
    """Chasquidos sueltos (brasas, fuego): impulsos al azar, cada uno una gotita de ruido."""
    out = np.zeros(int(dur * SR))
    for _ in range(int(dur * per_second)):
        i = rng.integers(0, max(1, len(out) - 400))
        out[i:i + 400] += rng.uniform(-1, 1, 400) * np.exp(-np.arange(400) / 60.0) * rng.uniform(0.3, 1.0)
    return out


def metal_tick(d):
    return svf(noise(d), 3200, 6.0) * env(d, 0.001, 0.02)


def aleteo():  # doble salto: dos golpes de ala de luz y un brillo
    d = 0.5
    flap = lambda: lowpass(noise(0.14), 1400) * bell(0.14, 0.2)
    return reverb(mix(flap(), delay(flap() * 0.7, 0.11), delay(chime(987.77, 0.35, 0.5) * 0.15, 0.06)), 0.25, 0.3)


def aterrizaje():  # aterrizaje pesado: golpe sordo y armadura
    d = 0.3
    thud = osc(sweep(90, 40, d), d) * env(d, 0.001, 0.06)
    clank = mix(metal_tick(0.2), delay(metal_tick(0.15) * 0.6, 0.04))
    return mix(thud, clank * 0.45, lowpass(noise(d), 500) * env(d, 0.001, 0.04) * 0.5)


def herido():  # el caballero recibe un golpe: chapa golpeada
    d = 0.45
    ring = sum(osc(f, d) * env(d, 0.001, dec) * a for f, a, dec in ((523, 0.5, 0.12), (1187, 0.35, 0.07), (1873, 0.25, 0.05), (2711, 0.15, 0.03)))
    thump = osc(sweep(160, 70, d), d) * env(d, 0.001, 0.05)
    return reverb(mix(ring * 0.6, thump, lowpass(noise(d), 2500) * env(d, 0.001, 0.015) * 0.6), 0.2, 0.3)


def alma():  # recoger un alma: campanita clara
    return reverb(mix(chime(1567.98, 0.3, 0.7), delay(chime(2349.3, 0.25, 0.5) * 0.4, 0.045)), 0.3, 0.35)


def gema():  # recoger experiencia: gota suave
    d = 0.12
    return osc(sweep(900, 1500, d), d) * env(d, 0.002, 0.03)


def subir_nivel():  # arpegio mayor ascendente con brillo
    notes = (523.25, 659.25, 783.99, 1046.5)
    parts = [delay(chime(f, 0.9, 0.6) * (0.6 + 0.1 * i), 0.08 * i) for i, f in enumerate(notes)]
    shimmer = whoosh(1.1, 2000, 7000, 2.0, 0.4) * 0.12
    return reverb(mix(*parts, shimmer), 0.45, 0.8)


def cofre():  # cofre: chirrido de madera y destello dorado
    d = 0.35
    creak = svf(osc(sweep(180, 260, d), d, "saw") * (0.5 + 0.5 * osc(np.full(int(d * SR), 23.0), d)), 900, 4.0) * bell(d, 0.5)
    gold = mix(*[delay(chime(f, 0.7, 0.8) * 0.4, 0.3 + 0.06 * i) for i, f in enumerate((1046.5, 1318.5, 1568.0, 2093.0))])
    return reverb(mix(creak * 0.5, gold), 0.35, 0.6)


def santuario():  # santuario/curación: acorde coral suave
    d = 1.4
    chord = np.zeros(int(d * SR))
    for f in (261.63, 329.63, 392.0, 523.25):
        vib = 1 + 0.004 * osc(np.full(int(d * SR), 5.2), d)
        chord += sum(osc(f * h * vib, d) * a for h, a in ((1, 1.0), (2, 0.3), (3, 0.12)))
    return reverb(lowpass(chord, 3000) * bell(d, 0.3), 0.4, 0.8)


def bola_fuego():  # lanzamiento de una bola de fuego: rugido corto
    d = 0.45
    roar = lowpass(noise(d), sweep(600, 2200, d)) * bell(d, 0.25)
    crackle = svf(crackles(d, 25), 1800, 1.5) * env(d, 0.01, 0.2) * 0.7
    return mix(roar, crackle)


def explosion():  # impacto de la bola de fuego
    d = 0.7
    boom = lowpass(noise(d), sweep(2500, 120, d)) * env(d, 0.001, 0.15)
    low = osc(sweep(80, 35, d), d) * env(d, 0.001, 0.12)
    return reverb(mix(boom, low * 0.8), 0.25, 0.4)


def invocar():  # el invocador llama a sus esbirros: zumbido oscuro que sube
    d = 0.9
    drone = lowpass(osc(sweep(55, 110, d), d, "saw") + osc(sweep(55.6, 111, d), d, "saw"), 800) * bell(d, 0.6)
    whisper = svf(noise(d), sweep(400, 1600, d), 3.0) * bell(d, 0.6) * 0.5
    return reverb(mix(drone * 0.6, whisper), 0.3, 0.5)


def oleada():  # empieza una oleada: cuerno grave
    d = 1.3
    f = 110 * (1 + 0.01 * osc(np.full(int(d * SR), 4.5), d))
    horn = lowpass(osc(f, d, "saw") * 0.7 + osc(f * 1.5, d, "saw") * 0.3, sweep(400, 1300, d)) * bell(d, 0.35)
    return reverb(horn, 0.4, 0.8)


def jefe_aparece():  # aparece el Señor de las Sombras: estruendo muy grave
    d = 2.0
    boom = lowpass(noise(d), sweep(900, 60, d)) * env(d, 0.002, 0.5)
    drone = lowpass(osc(sweep(65, 41, d), d, "saw"), 500) * bell(d, 0.15)
    return reverb(mix(boom, drone * 0.8), 0.4, 1.0)


def ui_clic():
    d = 0.05
    return svf(noise(d), 2500, 3.0) * env(d, 0.001, 0.01)


def ui_elegir():  # elegir una mejora o una bendición
    return reverb(mix(chime(1046.5, 0.4, 0.6) * 0.6, delay(chime(1568.0, 0.4, 0.6) * 0.5, 0.06)), 0.3, 0.4)


SOUNDS = {
    "tajo": tajo, "remate": remate, "golpe": golpe, "critico": critico,
    "muerte_demonio": muerte_demonio, "muerte_grande": muerte_grande,
    "onda_luz": onda_luz, "lanza": lanza, "rayo": rayo,
    "acometida": acometida, "salto": salto, "aleteo": aleteo, "aterrizaje": aterrizaje,
    "herido": herido, "alma": alma, "gema": gema, "subir_nivel": subir_nivel,
    "cofre": cofre, "santuario": santuario, "bola_fuego": bola_fuego, "explosion": explosion,
    "invocar": invocar, "oleada": oleada, "jefe_aparece": jefe_aparece,
    "ui_clic": ui_clic, "ui_elegir": ui_elegir,
}

if __name__ == "__main__":
    for name, fn in SOUNDS.items():
        save(name, fn())
