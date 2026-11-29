"""Genera los demonios (enemigos) con Blender 4.0 y los exporta a assets/models/demons/<tipo>.glb.

Uso: blender -b -P tools/blender/build_demons.py

Cada demonio está hecho de piezas rígidas (sin esqueleto) cuyo origen es su articulación, para
animarlas por código en Godot (scripts/enemies/demon_visual.gd):
  humanoides: Hips → Body → Head, Arm_L, Arm_R (y Wing_L, Wing_R en el jefe); Hips → Leg_L, Leg_R, Tail
  sabueso:    Hips → Body → Head; Hips → Leg_FL, Leg_FR, Leg_BL, Leg_BR, Tail
Coordenadas de Blender: Z arriba y el demonio mira hacia +Y (en Godot, hacia −Z). Altura de
referencia 1,7 m (el juego escala cada tipo con su tamaño).
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "demons")

MATERIALS = {
    # nombre: (color sRGB hex, metallic, roughness, emisión)
    "Skin_Red": ("8A1A12", 0.0, 0.65, None),
    "Skin_Dark": ("4A0E0B", 0.0, 0.7, None),
    "Skin_Black": ("1E1218", 0.1, 0.5, None),
    "Horn": ("1A1311", 0.1, 0.45, None),
    "Claw": ("D9CDB8", 0.0, 0.4, None),
    "Eye": ("FF8A1F", 0.0, 0.3, 6.0),
    "Vein": ("FF3A1A", 0.0, 0.4, 3.0),
    "Wing": ("3A0B0E", 0.0, 0.8, None),
}
MAT_ORDER = list(MATERIALS.keys())


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_material(name, hexcol, metallic, roughness, emission):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = name != "Wing"
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    col = tuple(srgb_to_linear(int(hexcol[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (1.0,)
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


class Part:
    """Una pieza: geometría en coordenadas del mundo; al terminar, su origen queda en `joint`."""

    def __init__(self, name, joint, parent=None):
        self.name = name
        self.joint = Vector(joint)
        self.parent = parent
        self.bm = bmesh.new()

    def _paint(self, geom, mat, smooth=True):
        mi = MAT_ORDER.index(mat)
        faces = {f for v in geom if isinstance(v, bmesh.types.BMVert) for f in v.link_faces}
        for f in faces:
            f.material_index = mi
            f.smooth = smooth

    def ellipsoid(self, center, radii, mat, segs=14, rings=9, rot=None):
        r = bmesh.ops.create_uvsphere(self.bm, u_segments=segs, v_segments=rings, radius=1.0)
        m = Matrix.Translation(Vector(center))
        if rot is not None:
            m = m @ rot
        m = m @ Matrix.Diagonal(Vector(radii)).to_4x4()
        bmesh.ops.transform(self.bm, matrix=m, verts=r["verts"])
        self._paint(r["verts"], mat)
        return r["verts"]

    def limb(self, p0, p1, r0, r1, mat, segs=10, smooth=True):
        """Tronco de cono de p0 (radio r0) a p1 (radio r1)."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segs,
                                  radius1=r0, radius2=max(r1, 0.0005), depth=d.length)
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        bmesh.ops.transform(self.bm, matrix=Matrix.Translation((p0 + p1) / 2) @ rot, verts=r["verts"])
        self._paint(r["verts"], mat, smooth)
        return r["verts"]

    def horn(self, points, r0, mat):
        """Cuerno curvo: cadena de troncos que se afila hasta la punta."""
        n = len(points) - 1
        for i in range(n):
            ra = r0 * (1.0 - i / n) + 0.002
            rb = r0 * (1.0 - (i + 1) / n) + 0.002
            self.limb(points[i], points[i + 1], ra, rb, mat, segs=8)

    def claws(self, base, forward, spread, length, r, mat, count=3):
        f = Vector(forward).normalized()
        side = f.cross(Vector((0, 0, 1))).normalized()
        for k in range(count):
            off = (k - (count - 1) / 2) * spread
            b = Vector(base) + side * off
            self.horn([b, b + f * length * 0.6, b + f * length + Vector((0, 0, -length * 0.35))], r, mat)

    def membrane(self, points, mat):
        """Ala: abanico de triángulos desde points[0]."""
        verts = [self.bm.verts.new(p) for p in points]
        for i in range(1, len(verts) - 1):
            f = self.bm.faces.new((verts[0], verts[i], verts[i + 1]))
            f.material_index = MAT_ORDER.index(mat)
            f.smooth = False

    def finish(self, objects):
        bmesh.ops.translate(self.bm, vec=-self.joint, verts=self.bm.verts)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.normal_update()
        box_uv(self.bm)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for name in MAT_ORDER:
            mesh.materials.append(bpy.data.materials[name])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        if self.parent is not None:
            obj.parent = objects[self.parent.name]
            obj.location = self.joint - self.parent.joint
        else:
            obj.location = self.joint
        objects[self.name] = obj
        return obj


def box_uv(bm, scale=1.0):
    """UV por proyección de caja en metros (para texturas que se repiten)."""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        a, b = [(1, 2), (0, 2), (0, 1)][ax]
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co[a] * scale, co[b] * scale)


def mirror_x(p, s):
    return Vector((p[0] * s, p[1], p[2]))


# ---------------------------------------------------------------------------
# Humanoides: diablillo, bruto y Señor de las Sombras
# ---------------------------------------------------------------------------

def build_humanoid(kind):
    if kind == "diablillo":
        skin, dark = "Skin_Red", "Skin_Dark"
        hip_z, hip_w = 0.78, 0.13
        chest = dict(center=(0, 0.1, 1.2), radii=(0.24, 0.18, 0.24))
        belly = dict(center=(0, 0.06, 0.95), radii=(0.19, 0.16, 0.18))
        shoulder = (0.27, 0.12, 1.3)
        neck = (0, 0.22, 1.38)
        head = dict(center=(0, 0.3, 1.45), radii=(0.13, 0.15, 0.13))
        arm_r, leg_r = 0.07, 0.085
        horns = "small"
    elif kind == "bruto":
        skin, dark = "Skin_Dark", "Skin_Red"
        hip_z, hip_w = 0.72, 0.2
        chest = dict(center=(0, 0.12, 1.22), radii=(0.42, 0.3, 0.3))
        belly = dict(center=(0, 0.08, 0.92), radii=(0.3, 0.26, 0.24))
        shoulder = (0.46, 0.12, 1.36)
        neck = (0, 0.24, 1.38)
        head = dict(center=(0, 0.34, 1.42), radii=(0.16, 0.17, 0.15))
        arm_r, leg_r = 0.13, 0.13
        horns = "ram"
    else:  # senor
        skin, dark = "Skin_Black", "Skin_Dark"
        hip_z, hip_w = 0.86, 0.14
        chest = dict(center=(0, 0.06, 1.28), radii=(0.3, 0.2, 0.26))
        belly = dict(center=(0, 0.03, 1.0), radii=(0.2, 0.15, 0.2))
        shoulder = (0.33, 0.06, 1.42)
        neck = (0, 0.12, 1.5)
        head = dict(center=(0, 0.18, 1.58), radii=(0.12, 0.14, 0.14))
        arm_r, leg_r = 0.075, 0.09
        horns = "crown"

    objects = {}
    hips = Part("Hips", (0, 0, hip_z))
    hips.ellipsoid((0, 0, hip_z + 0.03), (hip_w + 0.08, 0.15, 0.12), dark)
    body = Part("Body", (0, 0, hip_z + 0.08), hips)
    body.ellipsoid(belly["center"], belly["radii"], skin)
    body.ellipsoid(chest["center"], chest["radii"], skin)
    body.limb((0, 0.18, neck[2] - 0.12), neck, 0.09 * (1.4 if kind == "bruto" else 1), 0.08, skin)
    # espinas en la espalda
    for k in range(4 if kind != "senor" else 0):
        z = chest["center"][2] + 0.1 - k * 0.12
        y = chest["center"][1] - chest["radii"][1] + 0.02
        body.limb((0, y + 0.04, z), (0, y - 0.12, z + 0.06), 0.04, 0.0, "Horn", segs=6)
    if kind == "bruto":  # púas en los hombros
        for s in (-1, 1):
            for k in range(3):
                b = mirror_x((0.42 + k * 0.04, 0.08 + k * 0.05, 1.45 - k * 0.03), s)
                body.limb(b, b + Vector((0.05 * s, -0.02, 0.17)), 0.045, 0.0, "Horn", segs=6)
    if kind == "senor":  # venas encendidas y hombreras de hueso
        for s in (-1, 1):
            body.limb(mirror_x((0.06, 0.24, 1.38), s), mirror_x((0.16, 0.2, 1.12), s), 0.012, 0.01, "Vein", segs=5)
            body.limb(mirror_x((0.16, 0.2, 1.12), s), mirror_x((0.08, 0.17, 0.95), s), 0.01, 0.008, "Vein", segs=5)
            body.ellipsoid(mirror_x((0.34, 0.06, 1.47), s), (0.13, 0.12, 0.08), "Horn")
            for k in range(3):
                b = mirror_x((0.36 + k * 0.03, 0.02 + k * 0.05, 1.53), s)
                body.limb(b, b + Vector((0.08 * s, -0.03, 0.16)), 0.03, 0.0, "Horn", segs=6)

    hd = Part("Head", neck, body)
    hd.ellipsoid(head["center"], head["radii"], skin)
    jaw_c = Vector(head["center"]) + Vector((0, 0.06, -0.08))
    hd.ellipsoid(jaw_c, (head["radii"][0] * 0.8, head["radii"][1] * 0.75, head["radii"][2] * 0.5), dark)
    for s in (-1, 1):  # ojos y colmillos
        e = Vector(head["center"]) + Vector((0.055 * s, head["radii"][1] * 0.88, 0.03))
        hd.ellipsoid(e, (0.028, 0.018, 0.018), "Eye")
        t = jaw_c + Vector((0.045 * s, head["radii"][1] * 0.65, 0.0))
        hd.limb(t, t + Vector((0, 0.01, 0.06)), 0.012, 0.0, "Claw", segs=5)
    hc = Vector(head["center"])
    for s in (-1, 1):
        if horns == "small":
            b = hc + Vector((0.07 * s, -0.02, 0.09))
            hd.horn([b, b + Vector((0.05 * s, -0.04, 0.1)), b + Vector((0.07 * s, -0.12, 0.16))], 0.035, "Horn")
        elif horns == "ram":
            b = hc + Vector((0.1 * s, 0.0, 0.08))
            pts = [b]
            for k in range(1, 7):  # espiral hacia fuera y abajo
                a = k * 0.5
                pts.append(b + Vector((s * (0.1 + 0.06 * k), -0.12 * math.sin(a), 0.16 * math.cos(a) - 0.02 * k)))
            hd.horn(pts, 0.065, "Horn")
        else:  # corona de cuernos
            for k in range(3):
                b = hc + Vector((s * (0.04 + 0.04 * k), 0.02 - 0.04 * k, 0.1))
                hd.horn([b, b + Vector((s * 0.05 * k, -0.04, 0.16 + 0.05 * (2 - k))),
                         b + Vector((s * 0.08 * k, -0.12, 0.3 + 0.06 * (2 - k)))], 0.03, "Horn")
    if horns == "crown":
        b = hc + Vector((0, 0.03, 0.12))
        hd.horn([b, b + Vector((0, -0.02, 0.22)), b + Vector((0, -0.08, 0.38))], 0.035, "Horn")

    parts = [hips, body, hd]
    for s, name in ((-1, "L"), (1, "R")):
        sh = mirror_x(shoulder, s)
        arm = Part("Arm_" + name, sh, body)
        elbow = sh + Vector((0.07 * s, 0.08, -0.3 * (1.2 if kind == "bruto" else 1)))
        hand = elbow + Vector((-0.02 * s, 0.12, -0.27 * (1.2 if kind == "bruto" else 1)))
        arm.ellipsoid(sh, (arm_r * 1.4,) * 3, skin)
        arm.limb(sh, elbow, arm_r * 1.2, arm_r, skin)
        arm.limb(elbow, hand, arm_r, arm_r * 0.8, skin)
        arm.ellipsoid(hand, (arm_r * 1.0, arm_r * 1.1, arm_r * 0.9), dark)
        arm.claws(hand + Vector((0, arm_r * 0.6, -arm_r * 0.3)), (0, 1, -0.6), arm_r * 0.6, arm_r * 1.6, arm_r * 0.28, "Claw")
        parts.append(arm)
        hip = Vector((hip_w * s, 0, hip_z))
        leg = Part("Leg_" + name, hip, hips)
        knee = hip + Vector((0.02 * s, 0.12, -hip_z * 0.42))
        ankle = Vector((hip[0] + 0.02 * s, -0.06, 0.12))
        toe = Vector((ankle[0], 0.16, 0.03))
        leg.limb(hip, knee, leg_r * 1.3, leg_r, skin)
        leg.limb(knee, ankle, leg_r, leg_r * 0.7, skin)
        leg.limb(ankle, toe, leg_r * 0.7, leg_r * 0.55, dark)
        leg.claws(toe, (0, 1, -0.3), leg_r * 0.5, leg_r * 1.0, leg_r * 0.25, "Claw")
        parts.append(leg)
        if kind == "senor":  # alas
            root = Vector((0.08 * s, -0.12, 1.42))
            wing = Part("Wing_" + name, root, body)
            tip = root + Vector((0.9 * s, -0.35, 0.55))
            mid = root + Vector((0.55 * s, -0.3, 0.25))
            wing.limb(root, mid, 0.035, 0.025, "Horn")
            wing.limb(mid, tip, 0.025, 0.006, "Horn")
            fingers = [root + Vector((s * x, -0.3, z)) for x, z in ((0.85, -0.25), (0.62, -0.6), (0.35, -0.75))]
            for fpt in fingers:
                wing.limb(mid, fpt, 0.015, 0.004, "Horn", segs=6)
            wing.membrane([root, tip, mid + (tip - mid) * 0.2, fingers[0], fingers[1], fingers[2], root + Vector((0.05 * s, -0.05, -0.55))], "Wing")
            parts.append(wing)
    tail = Part("Tail", (0, -0.12, hip_z), hips)
    pts = [Vector((0, -0.12, hip_z)), Vector((0, -0.4, hip_z - 0.12)), Vector((0, -0.62, hip_z - 0.38)),
           Vector((0, -0.7, hip_z - 0.6))]
    tail.horn(pts, 0.05 if kind != "bruto" else 0.08, skin)
    tip = pts[-1]
    tail.limb(tip + Vector((0, 0.02, 0.06)), tip + Vector((0, -0.08, -0.08)), 0.07, 0.0, "Horn", segs=4)
    parts.append(tail)
    return parts


# ---------------------------------------------------------------------------
# Sabueso infernal (corredor)
# ---------------------------------------------------------------------------

def build_hound():
    skin, dark = "Skin_Red", "Skin_Dark"
    hip_z = 0.62
    hips = Part("Hips", (0, -0.35, hip_z))
    hips.ellipsoid((0, -0.38, hip_z + 0.02), (0.17, 0.2, 0.17), skin)
    body = Part("Body", (0, -0.25, hip_z + 0.05), hips)
    body.ellipsoid((0, 0.0, hip_z + 0.1), (0.2, 0.42, 0.2), skin)
    body.ellipsoid((0, 0.28, hip_z + 0.16), (0.22, 0.2, 0.22), skin)
    for k in range(6):  # cresta de púas
        y = 0.3 - k * 0.13
        body.limb((0, y, hip_z + 0.32 - k * 0.012), (0, y - 0.1, hip_z + 0.48 - k * 0.02), 0.035, 0.0, "Horn", segs=6)
    body.limb((0, 0.38, hip_z + 0.25), (0, 0.5, hip_z + 0.32), 0.1, 0.09, skin)  # cuello
    head = Part("Head", (0, 0.5, hip_z + 0.32), body)
    head.ellipsoid((0, 0.6, hip_z + 0.34), (0.12, 0.15, 0.11), skin)
    head.limb((0, 0.66, hip_z + 0.32), (0, 0.86, hip_z + 0.27), 0.08, 0.05, skin)  # hocico
    head.limb((0, 0.64, hip_z + 0.24), (0, 0.82, hip_z + 0.2), 0.06, 0.035, dark)  # mandíbula
    for s in (-1, 1):
        head.ellipsoid((0.065 * s, 0.7, hip_z + 0.38), (0.025, 0.018, 0.016), "Eye")
        b = Vector((0.06 * s, 0.56, hip_z + 0.43))
        head.horn([b, b + Vector((0.04 * s, -0.1, 0.04)), b + Vector((0.06 * s, -0.24, 0.02))], 0.03, "Horn")
        for k in range(2):
            t = Vector((0.03 * s, 0.78 - k * 0.05, hip_z + 0.24))
            head.limb(t, t + Vector((0, 0, 0.05)), 0.008, 0.0, "Claw", segs=4)
    parts = [hips, body, head]
    for name, y, z, front in (("FL", 0.3, hip_z + 0.05, True), ("FR", 0.3, hip_z + 0.05, True),
                              ("BL", -0.4, hip_z, False), ("BR", -0.4, hip_z, False)):
        s = -1 if name.endswith("L") else 1
        top = Vector((0.13 * s, y, z))
        leg = Part("Leg_" + name, top, hips if not front else body)
        if front:
            knee = top + Vector((0, 0.04, -0.3))
        else:
            knee = top + Vector((0, 0.12, -0.26))
        paw = Vector((top[0], y + 0.04, 0.05))
        leg.limb(top, knee, 0.075, 0.05, skin)
        leg.limb(knee, paw, 0.05, 0.04, skin)
        leg.ellipsoid(paw + Vector((0, 0.04, -0.01)), (0.05, 0.07, 0.035), dark)
        leg.claws(paw + Vector((0, 0.09, -0.01)), (0, 1, -0.4), 0.025, 0.05, 0.01, "Claw")
        parts.append(leg)
    tail = Part("Tail", (0, -0.55, hip_z + 0.05), hips)
    tail.horn([Vector((0, -0.55, hip_z + 0.05)), Vector((0, -0.8, hip_z + 0.15)), Vector((0, -1.0, hip_z + 0.05))], 0.04, skin)
    parts.append(tail)
    return parts


def main():
    for kind in ("diablillo", "bruto", "senor"):
        # read_factory_settings borra las mallas: hay que construir después de reiniciar
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name, (hexcol, metallic, roughness, emission) in MATERIALS.items():
            make_material(name, hexcol, metallic, roughness, emission)
        parts = build_humanoid(kind)
        _export_built(kind, parts)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, (hexcol, metallic, roughness, emission) in MATERIALS.items():
        make_material(name, hexcol, metallic, roughness, emission)
    _export_built("sabueso", build_hound())


def _export_built(kind, parts):
    objects = {}
    for p in parts:
        p.finish(objects)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, kind + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
                              export_animations=False, export_materials="EXPORT")
    print("Demonio exportado a", path)


if __name__ == "__main__":
    main()
