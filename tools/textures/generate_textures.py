"""Genera las texturas procedurales del juego en assets/textures/.

Uso: python3 tools/textures/generate_textures.py   (necesita numpy y Pillow)

Cada textura es tileable (se repite sin costuras) y en escala de grises: el material de Godot le
pone el color (TextureLibrary). Por cada tipo se guardan tres mapas:
  <tipo>_albedo.png  detalle de color (gris, media ~0,85)
  <tipo>_normal.png  relieve (mapa de normales, convención OpenGL: verde hacia arriba)
  <tipo>_rough.png   rugosidad (blanco = mate)
"""
import os

import numpy as np
from PIL import Image

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures")

YY, XX = np.mgrid[0:SIZE, 0:SIZE] / SIZE  # coordenadas 0..1 (fila, columna)


# --- Ruido tileable ---------------------------------------------------------------

def fractal(seed, beta=1.8, stretch=(1.0, 1.0)):
    """Ruido fractal tileable (filtrado 1/f^beta en frecuencia). `stretch` alarga el grano."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((SIZE, SIZE)))
    ky = np.fft.fftfreq(SIZE)[:, None] * stretch[0]
    kx = np.fft.fftfreq(SIZE)[None, :] * stretch[1]
    k = np.sqrt(kx * kx + ky * ky)
    k[0, 0] = 1.0
    f /= k ** beta
    f[0, 0] = 0.0
    n = np.real(np.fft.ifft2(f))
    return (n - n.min()) / (n.max() - n.min())


def voronoi(seed, count):
    """Celdas de Voronoi tileables: F1, F2 (distancias) e índice de celda."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2))
    f1 = np.full((SIZE, SIZE), 9.0)
    f2 = np.full((SIZE, SIZE), 9.0)
    cell = np.zeros((SIZE, SIZE), dtype=np.int32)
    for i, (py, px) in enumerate(pts):
        dy = np.abs(YY - py)
        dx = np.abs(XX - px)
        dy = np.minimum(dy, 1.0 - dy)
        dx = np.minimum(dx, 1.0 - dx)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        cell = np.where(closer, i, cell)
        f1 = np.where(closer, d, f1)
    return f1, f2, cell


def cell_random(cell, seed):
    rng = np.random.default_rng(seed)
    return rng.random(cell.max() + 1)[cell]


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# --- Salida -----------------------------------------------------------------------

def normal_map(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * SIZE / 64.0
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * SIZE / 64.0
    n = np.stack([-dx * strength, dy * strength, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height, rough, strength):
    os.makedirs(OUT, exist_ok=True)
    gray = (np.clip(albedo, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.stack([gray] * 3, axis=-1)).save(os.path.join(OUT, name + "_albedo.png"))
    Image.fromarray(normal_map(height, strength)).save(os.path.join(OUT, name + "_normal.png"))
    r = (np.clip(rough, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.stack([r] * 3, axis=-1)).save(os.path.join(OUT, name + "_rough.png"))
    print("textura", name)


# --- Tipos ------------------------------------------------------------------------

def stone_bricks():
    rows, cols = 8, 4
    r = np.floor(YY * rows)
    shift = (r % 2) * 0.5
    c = np.floor(XX * cols + shift)
    fy = YY * rows - r
    fx = XX * cols + shift - c
    edge = np.minimum(np.minimum(fy, 1 - fy) * 2.0, np.minimum(fx, 1 - fx) * 4.0)  # 0 en la junta
    brick = smooth(edge, 0.05, 0.25)
    tone = cell_random((r * cols + c % cols).astype(np.int32), 11)
    n = fractal(1)
    fine = fractal(2, beta=1.0)
    height = brick * (0.75 + 0.25 * n) + fine * 0.08
    albedo = 0.55 + brick * (0.3 + 0.15 * tone) + (n - 0.5) * 0.25 + (fine - 0.5) * 0.1
    rough = 0.8 + 0.2 * (1 - brick)
    save("stone_bricks", albedo, height, rough, 3.0)


def flagstones():
    f1, f2, cell = voronoi(3, 26)
    gap = f2 - f1
    slab = smooth(gap, 0.004, 0.03)
    tone = cell_random(cell, 4)
    n = fractal(5)
    fine = fractal(6, beta=1.0)
    height = slab * (0.8 + 0.2 * n) + fine * 0.06
    albedo = 0.5 + slab * (0.3 + 0.2 * tone) + (n - 0.5) * 0.3 + (fine - 0.5) * 0.1
    rough = 0.75 + 0.25 * (1 - slab)
    save("flagstones", albedo, height, rough, 3.0)


def rock():
    n = fractal(7, beta=1.9)
    fine = fractal(8, beta=1.1)
    f1, f2, _ = voronoi(9, 14)
    cracks = 1 - smooth(f2 - f1, 0.0, 0.012) * 0.0 - (1 - smooth(f2 - f1, 0.0, 0.01))
    height = n * 0.7 + fine * 0.2 + cracks * 0.15
    albedo = 0.6 + (n - 0.5) * 0.45 + (fine - 0.5) * 0.15 - (1 - cracks) * 0.3
    save("rock", albedo, height, 0.85 + 0.15 * fine, 2.5)


def roof_tiles():
    rows, cols = 8, 8
    r = np.floor(YY * rows)
    shift = (r % 2) * 0.5
    c = np.floor(XX * cols + shift)
    fy = YY * rows - r
    fx = XX * cols + shift - c
    rounded = np.sqrt(np.clip(1 - (2 * fx - 1) ** 2, 0, 1))  # borde inferior redondeado
    inside = fy < 0.35 + 0.65 * rounded
    height = np.where(inside, fy * 0.8 + 0.2, 0.0)
    tone = cell_random((r * cols + c % cols).astype(np.int32), 12)
    n = fractal(13)
    albedo = 0.45 + inside * (0.35 + 0.15 * tone) + (n - 0.5) * 0.2
    save("roof_tiles", albedo, height, 0.7 + 0.2 * n, 3.0)


def wood_planks():
    planks = 4
    p = np.floor(XX * planks)
    fx = XX * planks - p
    grain_noise = fractal(14, beta=1.6, stretch=(0.08, 1.0))
    grain = 0.5 + 0.5 * np.sin((fx * 6 + grain_noise * 8 + p * 1.7) * np.pi * 2)
    gap = smooth(np.minimum(fx, 1 - fx), 0.0, 0.04)
    tone = cell_random(p.astype(np.int32), 15)
    height = gap * (0.85 + 0.15 * grain)
    albedo = 0.45 + gap * (0.3 + 0.15 * tone + 0.2 * grain)
    save("wood_planks", albedo, height, 0.75 + 0.15 * grain, 2.5)


def metal():
    brushed = fractal(16, beta=1.2, stretch=(1.0, 0.05))
    rng = np.random.default_rng(17)
    scratches = np.zeros((SIZE, SIZE))
    for _ in range(70):  # arañazos finos
        y0, x0 = rng.random(2)
        ang = rng.random() * np.pi
        length = rng.uniform(0.03, 0.12)
        t = np.linspace(0, length, 200)
        ys = ((y0 + np.sin(ang) * t) % 1 * SIZE).astype(int)
        xs = ((x0 + np.cos(ang) * t) % 1 * SIZE).astype(int)
        scratches[ys, xs] = 1.0
    blot = fractal(18, beta=2.2)
    albedo = 0.9 + (brushed - 0.5) * 0.08 - scratches * 0.12 - smooth(blot, 0.7, 1.0) * 0.1
    height = brushed * 0.05 - scratches * 0.15
    rough = 0.3 + (brushed - 0.5) * 0.1 + scratches * 0.35 + smooth(blot, 0.6, 1.0) * 0.25
    save("metal", albedo, height, rough, 2.0)


def gold():
    f1, _, _ = voronoi(19, 90)
    dimple = smooth(f1, 0.0, 0.05)
    n = fractal(20, beta=2.0)
    albedo = 0.88 + (dimple - 0.5) * 0.1 + (n - 0.5) * 0.08
    height = dimple * 0.3 + n * 0.1
    save("gold", albedo, height, 0.2 + 0.15 * n, 1.5)


def leather():
    f1, f2, _ = voronoi(21, 220)
    wrinkle = smooth(f2 - f1, 0.0, 0.02)
    n = fractal(22)
    albedo = 0.75 + wrinkle * 0.15 + (n - 0.5) * 0.2
    save("leather", albedo, wrinkle * 0.5 + n * 0.3, 0.7 + 0.2 * (1 - wrinkle), 2.0)


def cloth():
    threads = 96
    wx = 0.5 + 0.5 * np.sin(XX * threads * np.pi * 2)
    wy = 0.5 + 0.5 * np.sin(YY * threads * np.pi * 2)
    checker = (np.floor(XX * threads) + np.floor(YY * threads)) % 2
    weave = np.where(checker > 0, wx, wy)
    n = fractal(23, beta=2.0)
    albedo = 0.82 + (weave - 0.5) * 0.12 + (n - 0.5) * 0.12
    save("cloth", albedo, weave * 0.4 + n * 0.2, 0.85 + 0.1 * weave, 1.2)


def demon_skin():
    f1, f2, cell = voronoi(24, 160)
    scale = smooth(f2 - f1, 0.0, 0.025)
    bump = 1 - smooth(f1, 0.0, 0.06)
    tone = cell_random(cell, 25)
    n = fractal(26)
    height = scale * (0.6 + 0.4 * bump) + n * 0.15
    albedo = 0.45 + scale * (0.4 + 0.15 * tone) + (n - 0.5) * 0.25
    save("demon_skin", albedo, height, 0.55 + 0.3 * (1 - scale), 3.0)


def horn():
    n = fractal(27, beta=1.5, stretch=(1.0, 0.1))
    ridges = 0.5 + 0.5 * np.sin((YY * 24 + n * 3) * np.pi * 2)
    albedo = 0.65 + ridges * 0.25 + (n - 0.5) * 0.2
    save("horn", albedo, ridges * 0.6 + n * 0.2, 0.45 + 0.2 * ridges, 2.5)


if __name__ == "__main__":
    for fn in (stone_bricks, flagstones, rock, roof_tiles, wood_planks, metal, gold, leather, cloth,
               demon_skin, horn):
        fn()
