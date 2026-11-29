"""Piezas del escenario (castillo en ruinas) hechas con Blender 4.0 y exportadas a
assets/models/props/<pieza>.glb.

Uso: blender -b -P tools/blender/build_props.py

Cada pieza: sillares/bloques biselados con un poco de variación (nada de cajas perfectas), normales
ponderadas y UV en metros para las texturas que se repiten. Coordenadas de Blender: Z arriba; el
origen de cada pieza está en el centro de su base. Materiales (Godot les pone la textura por nombre):
Stone, Stone_Dark (juntas), Roof, Gold, Wood.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "props")

MATERIALS = {
    "Stone": ("8A8580", 0.0, 0.9),
    "Stone_Dark": ("3A3636", 0.0, 0.95),
    "Roof": ("3A2E33", 0.0, 0.75),
    "Gold": ("D4A72C", 1.0, 0.3),
    "Wood": ("6B4226", 0.0, 0.8),
    "Window": ("FF7A26", 0.0, 0.5),  # ventanas encendidas (emisivas)
}
MAT_ORDER = list(MATERIALS.keys())


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, (hexcol, metallic, roughness) in MATERIALS.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = tuple(
            srgb_to_linear(int(hexcol[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (1.0,)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if name == "Window":
            bsdf.inputs["Emission Color"].default_value = bsdf.inputs["Base Color"].default_value
            bsdf.inputs["Emission Strength"].default_value = 4.0


class Piece:
    def __init__(self, seed=1):
        self.bm = bmesh.new()
        self.rng = random.Random(seed)

    def _paint(self, verts, mat, smooth=False):
        mi = MAT_ORDER.index(mat)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = mi
            f.smooth = smooth

    def box(self, center, size, mat, rot=None):
        m = Matrix.Translation(Vector(center))
        if rot is not None:
            m = m @ rot
        m = m @ Matrix.Diagonal(Vector(size)).to_4x4()
        v = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)["verts"]
        self._paint(v, mat)
        return v

    def stone(self, center, size, mat="Stone", jitter=0.03):
        """Sillar: caja con medidas y giro ligeramente al azar."""
        r = self.rng
        s = [d * r.uniform(0.94, 1.0) for d in size]
        rot = Matrix.Rotation(r.uniform(-jitter, jitter), 4, "Z") @ Matrix.Rotation(r.uniform(-jitter, jitter) * 0.5, 4, "X")
        return self.box(center, s, mat, rot)

    def cyl(self, p0, p1, r0, r1, mat, segs=24, smooth=True):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        v = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0,
                                  radius2=r1, depth=d.length, matrix=Matrix.Translation((p0 + p1) / 2) @ rot)["verts"]
        self._paint(v, mat, smooth)
        return v

    def rock(self, center, radius, mat="Stone", seed=0):
        """Roca irregular: icoesfera deformada con ruido."""
        r = random.Random(seed)
        v = bmesh.ops.create_icosphere(self.bm, subdivisions=2, radius=radius, matrix=Matrix.Translation(Vector(center)))["verts"]
        bumps = [(Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))).normalized(), r.uniform(-0.25, 0.25)) for _ in range(7)]
        for vert in v:
            d = (vert.co - Vector(center)).normalized()
            k = 1.0 + sum(a * max(0.0, d.dot(n)) ** 3 for n, a in bumps)
            k *= 0.85 if d.z < -0.3 else 1.0  # base algo plana
            vert.co = Vector(center) + (vert.co - Vector(center)) * k
        self._paint(v, mat, smooth=False)
        return v

    def export(self, name, bevel=0.03, segments=1):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        self.bm.normal_update()
        uv = self.bm.loops.layers.uv.verify()
        for f in self.bm.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            a, b = [(1, 2), (0, 2), (0, 1)][ax]
            for loop in f.loops:
                loop[uv].uv = (loop.vert.co[a], loop.vert.co[b])
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in MAT_ORDER:
            mesh.materials.append(bpy.data.materials[m])
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.use_auto_smooth = True
        mesh.auto_smooth_angle = math.radians(40)
        if bevel > 0:
            bv = obj.modifiers.new("Bisel", "BEVEL")
            bv.width = bevel
            bv.segments = segments
            bv.limit_method = "ANGLE"
            bv.angle_limit = math.radians(35)
            bv.harden_normals = True
        wn = obj.modifiers.new("Normales", "WEIGHTED_NORMAL")
        wn.keep_sharp = True
        os.makedirs(OUT_DIR, exist_ok=True)
        for o in bpy.context.collection.objects:
            o.select_set(o == obj)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, name + ".glb"), export_format="GLB",
                                  export_yup=True, export_apply=True, use_selection=True,
                                  export_materials="EXPORT")
        print("pieza", name, len(obj.data.vertices), "vértices base")


# --- Piezas -----------------------------------------------------------------------------

def wall(name, length=8.5, height=7.0, thick=2.0, ruined=False, seed=3):
    """Tramo de muralla de sillares con juntas, almenas arriba (o borde derruido)."""
    reset()
    p = Piece(seed)
    r = p.rng
    top = height
    p.box((0, 0, height / 2), (length, thick * 0.94, height), "Stone_Dark")  # núcleo / juntas
    course_h = 0.85
    z = 0.0
    row = 0
    while z < height - 0.05:
        h = min(course_h * r.uniform(0.85, 1.1), height - z)
        x = -length / 2 + (0.0 if row % 2 == 0 else -0.5)
        while x < length / 2:
            w = r.uniform(1.4, 2.2)
            x0, x1 = max(x, -length / 2), min(x + w, length / 2)
            if x1 - x0 > 0.12:
                broken = ruined and z + h > height - 1.6 and r.random() < 0.45
                if not broken:
                    p.stone(((x0 + x1) / 2, 0, z + h / 2), (x1 - x0 - 0.05, thick, h - 0.05))
            x += w
        z += h
        row += 1
    if not ruined:  # almenas: merlones de dos sillares, con huecos entre ellos
        x = -length / 2 + 0.55
        while x < length / 2 - 0.4:
            for k in range(2):
                p.stone((x, 0, top + 0.27 + k * 0.53), (0.95, thick * 0.98, 0.5))
            p.box((x, 0, top + 1.1), (1.02, thick * 1.02, 0.08), "Stone_Dark")  # albardilla
            x += 2.0
    p.export(name, bevel=0.035)


def tower(name="torre", radius=4.6, height=13.0, seed=5):
    """Torre redonda de sillares con cornisa, tejado cónico de tejas en hileras y remate dorado."""
    reset()
    p = Piece(seed)
    r = p.rng
    p.cyl((0, 0, 0), (0, 0, height), radius - 0.12, radius - 0.12, "Stone_Dark", segs=32)
    z = 0.0
    row = 0
    while z < height - 0.05:
        h = min(0.9 * r.uniform(0.9, 1.1), height - z)
        n = 16
        for i in range(n):
            a = 2 * math.pi * (i + (0.5 if row % 2 else 0.0)) / n
            c = Vector((math.cos(a) * radius, math.sin(a) * radius, z + h / 2))
            rot = Matrix.Rotation(a + math.pi / 2, 4, "Z")
            w = 2 * math.pi * radius / n - 0.06
            s = [w * r.uniform(0.94, 1.0), 0.45, h - 0.05]
            v = p.box(c, s, "Stone", rot)
        z += h
        row += 1
    # cornisa y saeteras
    p.cyl((0, 0, height), (0, 0, height + 0.4), radius + 0.35, radius + 0.35, "Stone", segs=32)
    for i in range(6):
        a = 2 * math.pi * i / 6
        p.box((math.cos(a) * (radius + 0.02), math.sin(a) * (radius + 0.02), height * 0.6), (0.25, 0.25, 1.1), "Stone_Dark",
              Matrix.Rotation(a, 4, "Z"))
    # tejado de tejas: anillos escalonados
    roof_h = 7.5
    rings = 9
    for k in range(rings):
        t0, t1 = k / rings, (k + 1) / rings
        r0 = (radius + 0.55) * (1 - t0)
        r1 = (radius + 0.55) * (1 - t1)
        z0 = height + 0.4 + roof_h * t0
        z1 = height + 0.4 + roof_h * t1
        p.cyl((0, 0, z0 - 0.12), (0, 0, z1), r0 + 0.08, max(r1, 0.05), "Roof", segs=32, smooth=False)
    p.cyl((0, 0, height + 0.4 + roof_h - 0.2), (0, 0, height + 0.4 + roof_h + 1.2), 0.12, 0.02, "Gold", segs=12)
    p.export(name, bevel=0.03)


def column_parts():
    """Columna por partes (Godot las apila a la altura que toque): basa, fuste acanalado de 1 m,
    capitel y remate roto."""
    # basa: plinto cuadrado + toro
    reset()
    p = Piece(7)
    p.box((0, 0, 0.18), (1.6, 1.6, 0.36), "Stone")
    p.cyl((0, 0, 0.36), (0, 0, 0.56), 0.74, 0.66, "Stone", segs=32)
    p.export("columna_basa", bevel=0.04)
    # fuste acanalado (16 estrías), 1 m de alto
    reset()
    p = Piece(8)
    segs = 32
    ring0, ring1 = [], []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        rr = 0.58 if i % 2 == 0 else 0.53
        ring0.append(p.bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, 0.0)))
        ring1.append(p.bm.verts.new((math.cos(a) * rr * 0.97, math.sin(a) * rr * 0.97, 1.0)))
    for i in range(segs):
        j = (i + 1) % segs
        f = p.bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i]))
        f.smooth = True
    p.bm.faces.new(list(reversed(ring0)))
    p.bm.faces.new(ring1)
    p.export("columna_fuste", bevel=0.0)
    # capitel: equino + ábaco
    reset()
    p = Piece(9)
    p.cyl((0, 0, 0), (0, 0, 0.3), 0.56, 0.78, "Stone", segs=32)
    p.box((0, 0, 0.42), (1.6, 1.6, 0.24), "Stone")
    p.export("columna_capitel", bevel=0.04)
    # remate roto: trozo de fuste con el borde superior irregular
    reset()
    p = Piece(10)
    r = p.rng
    ring0, ring1 = [], []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        rr = 0.58 if i % 2 == 0 else 0.53
        ring0.append(p.bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, 0.0)))
        top = 0.25 + 0.35 * abs(math.sin(a * 1.5 + 0.7)) + r.uniform(-0.06, 0.06)
        ring1.append(p.bm.verts.new((math.cos(a) * rr * 0.95, math.sin(a) * rr * 0.95, top)))
    for i in range(segs):
        j = (i + 1) % segs
        p.bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i]))
    p.bm.faces.new(list(reversed(ring0)))
    p.bm.faces.new(ring1)
    p.export("columna_rota", bevel=0.0)


def arch(name="arco", seed=11):
    """Arco gótico apuntado: dos pilares de sillares y dovelas en cuña, con clave."""
    reset()
    p = Piece(seed)
    for sx in (-2.1, 2.1):
        z = 0.0
        k = 0
        while z < 5.0:
            h = 0.55
            p.stone((sx, 0, z + h / 2), (1.2 if k % 2 == 0 else 1.1, 1.2, h - 0.05))
            z += h
            k += 1
        p.box((sx, 0, 5.05), (1.35, 1.35, 0.2), "Stone")  # imposta
    # dovelas: arco apuntado = dos arcos de círculo de radio R con el centro desplazado `e` hacia el
    # lado contrario; se cruzan en la clave (x = 0)
    spring, R, half = 5.15, 3.0, 2.1
    e = R - half
    apex = math.acos(-e / R)  # ángulo donde la mitad izquierda llega a x = 0
    n = 7
    for side in (-1, 1):
        for i in range(n):
            a0 = math.pi + (apex - math.pi) * i / n
            a1 = math.pi + (apex - math.pi) * (i + 1) / n
            am = (a0 + a1) / 2
            x = e + R * math.cos(am)
            z = spring + R * math.sin(am)
            tx, tz = -math.sin(am), math.cos(am)  # tangente (mitad izquierda)
            if side > 0:
                x, tx = -x, -tx
            phi = math.atan2(-tz, tx)
            length = R * abs(a1 - a0) - 0.05
            p.box((x, 0, z), (length, 1.2, 0.75), "Stone", Matrix.Rotation(phi, 4, "Y"))
    p.box((0, 0, spring + R * math.sin(apex) + 0.05), (0.55, 1.25, 0.95), "Stone")  # clave
    p.export(name, bevel=0.035)


def low_wall(name="muro_bajo", length=6.0, seed=13):
    """Muro bajo derruido (para escalar en X): dos o tres hiladas con sillares caídos."""
    reset()
    p = Piece(seed)
    r = p.rng
    p.box((0, 0, 0.6), (length, 0.9, 1.2), "Stone_Dark")
    for row in range(3):
        z = row * 0.55
        x = -length / 2 + (0.3 if row % 2 else 0.0)
        while x < length / 2 - 0.2:
            w = r.uniform(0.8, 1.3)
            if row < 2 or r.random() < 0.55:
                p.stone((min(x + w / 2, length / 2 - 0.3), 0, z + 0.27), (w - 0.05, 1.0, 0.5))
            x += w
    p.export(name, bevel=0.035)


def rocks():
    for i in range(4):
        reset()
        p = Piece(20 + i)
        p.rock((0, 0, 0.45), 0.6, "Stone", seed=40 + i)
        p.export("roca_%d" % i, bevel=0.0)


def brazier(name="brasero"):
    """Brasero: trípode de hierro dorado y cuenco de piedra con ribete."""
    reset()
    p = Piece(30)
    for i in range(3):
        a = 2 * math.pi * i / 3
        foot = Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.0))
        top = Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, 1.05))
        p.cyl(foot, top, 0.045, 0.035, "Gold", segs=10)
        p.cyl(foot, foot + Vector((0, 0, 0.05)), 0.09, 0.07, "Gold", segs=12)
    p.cyl((0, 0, 0.55), (0, 0, 0.6), 0.36, 0.36, "Gold", segs=24)  # aro de refuerzo
    p.cyl((0, 0, 0.98), (0, 0, 1.3), 0.32, 0.62, "Stone_Dark", segs=32)  # cuenco
    p.cyl((0, 0, 1.27), (0, 0, 1.33), 0.65, 0.65, "Gold", segs=32)  # ribete
    p.export(name, bevel=0.012)


def floor_tile(name="suelo", size=8.0, seed=50):
    """Baldosa de 8×8 m de losas irregulares (hiladas de alto variable, losas de ancho variable),
    con juntas de 5 cm y alturas/giros mínimos distintos. La parte de arriba queda a +1 cm."""
    reset()
    p = Piece(seed)
    r = p.rng
    y = -size / 2
    while y < size / 2 - 0.05:
        h = min(r.uniform(0.6, 1.15), size / 2 - y)
        x = -size / 2
        while x < size / 2 - 0.05:
            w = min(r.uniform(0.6, 1.4), size / 2 - x)
            if w > 0.15 and h > 0.15:
                top = 0.01 + r.uniform(-0.008, 0.008)
                rot = Matrix.Rotation(r.uniform(-0.01, 0.01), 4, "X") @ Matrix.Rotation(r.uniform(-0.01, 0.01), 4, "Y")
                p.box((x + w / 2, y + h / 2, top - 0.035), (w - 0.05, h - 0.05, 0.07), "Stone", rot)
            x += w
        y += h
    p.export(name, bevel=0.0)  # losas sin biselar: el relieve lo da la textura (son 169 baldosas)


def gothic_window(p, center, w, h, facing, mat="Window"):
    """Ventana gótica (rectángulo + arco apuntado) que sobresale un poco de la fachada `facing` (−Y o ±X)."""
    c = Vector(center)
    f = Vector(facing)
    rot = Matrix.Rotation(math.atan2(f.x, -f.y), 4, "Z")
    p.box(c, (w, 0.3, h), mat, rot)
    p.box(c + Vector((0, 0, h / 2 + w * 0.3)), (w * 0.72, 0.3, w * 0.72), mat, rot @ Matrix.Rotation(math.radians(45), 4, "Y"))
    p.box(c + rot @ Vector((0, -0.05, -h / 2 - 0.12)), (w + 0.4, 0.5, 0.2), "Stone", rot)  # alféizar


def keep(name, width, depth, height, seed):
    """Torreón del castillo del fondo: cuerpo con contrafuertes, cornisas, almenas, torrecillas en
    las esquinas y filas de ventanas góticas encendidas en la fachada (−Y mira al patio)."""
    reset()
    p = Piece(seed)
    r = p.rng
    p.box((0, 0, height / 2), (width, depth, height), "Stone_Dark")
    for z in (height * 0.33, height * 0.66, height):  # cornisas
        p.box((0, 0, z), (width + 0.8, depth + 0.8, 0.6), "Stone")
    n_butt = max(2, int(width / 7))
    for i in range(n_butt + 1):  # contrafuertes en la fachada
        x = -width / 2 + width * i / n_butt
        p.box((x, -depth / 2 - 0.6, height * 0.4), (1.4, 1.2, height * 0.8), "Stone")
        p.box((x, -depth / 2 - 0.3, height * 0.8 + 1.0), (1.2, 0.8, 2.0), "Stone", Matrix.Rotation(0.5, 4, "X"))
    x = -width / 2 + 0.8
    while x < width / 2 - 0.5:  # almenas
        p.box((x, -depth / 2 + 0.4, height + 0.9), (1.2, 0.8, 1.2), "Stone")
        p.box((x, depth / 2 - 0.4, height + 0.9), (1.2, 0.8, 1.2), "Stone")
        x += 2.4
    for sx in (-1, 1):  # torrecillas de las esquinas
        for sy in (-1, 1):
            c = Vector((sx * width / 2, sy * depth / 2, height))
            p.cyl(c - Vector((0, 0, 4)), c + Vector((0, 0, 3)), 1.4, 1.4, "Stone_Dark", segs=16)
            p.cyl(c + Vector((0, 0, 3)), c + Vector((0, 0, 3.4)), 1.7, 1.7, "Stone", segs=16)
            p.cyl(c + Vector((0, 0, 3.4)), c + Vector((0, 0, 8.0)), 1.8, 0.05, "Roof", segs=16, smooth=False)
    rows = max(2, int(height / 7))
    cols = max(2, int(width / 4.5))
    for j in range(rows):
        for i in range(cols):
            if r.random() < 0.35:
                continue  # no todas las ventanas están encendidas
            x = -width / 2 + width * (i + 0.5) / cols
            z = height * (j + 0.6) / (rows + 0.4)
            gothic_window(p, (x, -depth / 2 - 0.05, z), 1.2, 2.6, (0, -1, 0))
    p.export(name, bevel=0.06)


def spire(name, height, radius=3.0, seed=60):
    """Aguja del castillo: torre esbelta con molduras, ventanas, matacanes y chapitel con nervios."""
    reset()
    p = Piece(seed)
    p.cyl((0, 0, 0), (0, 0, height), radius, radius * 0.9, "Stone_Dark", segs=20)
    for k in range(1, 4):  # molduras
        z = height * k / 4
        rr = radius - (radius * 0.1) * k / 4
        p.cyl((0, 0, z - 0.3), (0, 0, z + 0.3), rr + 0.35, rr + 0.35, "Stone", segs=20)
    for k in range(12):  # matacanes
        a = 2 * math.pi * k / 12
        rr = radius * 0.9 + 0.5
        p.box((math.cos(a) * rr, math.sin(a) * rr, height - 0.6), (0.8, 0.7, 1.2), "Stone", Matrix.Rotation(a, 4, "Z"))
    p.cyl((0, 0, height), (0, 0, height + 0.6), radius * 0.9 + 0.8, radius * 0.9 + 0.8, "Stone", segs=20)
    for lvl in (0.3, 0.55, 0.8):  # ventanas a la vista (−Y) y a los lados
        for a in (-math.pi / 2, -math.pi / 2 - 0.7, -math.pi / 2 + 0.7):
            rr = radius * (1 - 0.1 * lvl) + 0.02
            gothic_window(p, (math.cos(a) * rr, math.sin(a) * rr, height * lvl), 0.8, 1.8, (math.cos(a), math.sin(a), 0))
    top = height + 0.6
    p.cyl((0, 0, top), (0, 0, top + 13.0), radius * 0.9 + 0.6, 0.06, "Roof", segs=20, smooth=False)
    for k in range(4):  # nervios del chapitel
        a = 2 * math.pi * k / 4 + 0.4
        b = Vector((math.cos(a) * (radius * 0.9 + 0.6), math.sin(a) * (radius * 0.9 + 0.6), top))
        t = Vector((0, 0, top + 13.0))
        d = t - b
        p.box((b + t) / 2, (0.25, 0.25, d.length), "Stone", Matrix.Translation((0, 0, 0)) @
              Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4())
    p.cyl((0, 0, top + 12.5), (0, 0, top + 15.0), 0.18, 0.02, "Gold", segs=8)
    p.export(name, bevel=0.05)


def main():
    keep("torreon_grande", 30, 18, 26, 70)
    keep("torreon_izq", 14, 14, 18, 71)
    keep("torreon_der", 16, 14, 20, 72)
    for h in (30, 38, 46):
        spire("aguja_%d" % h, h, seed=60 + h)
    floor_tile()
    wall("muro")
    wall("muro_roto", height=3.5, ruined=True, seed=4)
    tower()
    column_parts()
    arch()
    low_wall()
    rocks()
    brazier()


if __name__ == "__main__":
    main()
