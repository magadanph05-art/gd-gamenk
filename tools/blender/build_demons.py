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

DEBUG_FLESH = os.environ.get("DEBUG_FLESH") == "1"
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "demons")

MATERIALS = {
    # nombre: (color sRGB hex, metallic, roughness, emisión)
    "Skin_Red": ("8A1A12", 0.0, 0.65, None),
    "Skin_Dark": ("7E2216", 0.0, 0.7, None),
    "Skin_Black": ("3A1E26", 0.1, 0.5, None),
    "Horn": ("1A1311", 0.1, 0.45, None),
    "Claw": ("D9CDB8", 0.0, 0.4, None),
    "Eye": ("FF8A1F", 0.0, 0.3, 6.0),
    "Vein": ("FF3A1A", 0.0, 0.4, 3.0),
    "Wing": ("3A0B0E", 0.0, 0.8, None),
}
MAT_ORDER = list(MATERIALS.keys())
# Al exportar, todo se reduce a dos materiales para dibujar cada demonio en pocas llamadas:
# "Demon" (piel, cuernos, garras y alas: el color va en los vértices) y "Glow" (ojos y venas).
GLOW_MATS = {"Eye", "Vein"}
EXPORT_MATS = {"Demon": ("FFFFFF", 0.0, 0.6, None), "Glow": ("FF7A26", 0.0, 0.3, 6.0)}


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_material(name, hexcol, metallic, roughness, emission):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if name == "Demon":  # el color base sale del atributo de color de los vértices
        nodes = mat.node_tree.nodes
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Color"
        mat.node_tree.links.new(attr.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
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

    def ellipsoid(self, center, radii, mat, segs=8, rings=6, rot=None):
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

    def horn(self, points, r0, mat, root=False):
        """Cuerno curvo: cadena de troncos que se afila hasta la punta. `root`: rodete de piel y hueso
        en la base (el cuerno nace del cráneo, no está pegado encima) y anillos de desgaste."""
        n = len(points) - 1
        if root:
            self.ellipsoid(points[0], (r0 * 1.7, r0 * 1.7, r0 * 0.9), "Skin_Dark")
            for k in (1, 2):  # anillos de desgaste
                q = Vector(points[min(k, n - 1)]).lerp(Vector(points[min(k, n - 1) + 1]), 0.5)
                self.ellipsoid(q, (r0 * (1.05 - 0.25 * k),) * 3, mat, segs=6, rings=4)
        for i in range(n):
            ra = r0 * (1.0 - i / n) + 0.002
            rb = r0 * (1.0 - (i + 1) / n) + 0.002
            self.limb(points[i], points[i + 1], ra, rb, mat, segs=5)

    def claws(self, base, forward, spread, length, r, mat, count=3):
        f = Vector(forward).normalized()
        side = f.cross(Vector((0, 0, 1))).normalized()
        for k in range(count):
            off = (k - (count - 1) / 2) * spread
            b = Vector(base) + side * off
            self.horn([b, b + f * length * 0.6, b + f * length + Vector((0, 0, -length * 0.35))], r, mat)

    def flesh(self, nodes, edges, mat, subdiv=1, bumps=0.01):
        """Carne orgánica continua: un "esqueleto" de nudos (posición, radio o (rx, ry)) unidos por
        `edges`, vestido con el modificador Skin, suavizado con subdivisión y con un relieve leve de
        músculo. Sustituye a esferas y cilindros sueltos."""
        me = bpy.data.meshes.new("tmp_flesh")
        me.from_pydata([tuple(n[0]) for n in nodes], edges, [])
        obj = bpy.data.objects.new("tmp_flesh", me)
        bpy.context.collection.objects.link(obj)
        skin = obj.modifiers.new("Skin", "SKIN")
        skin.branch_smoothing = 0.6
        skin.use_smooth_shade = True
        for i, n in enumerate(nodes):
            r = n[1] if isinstance(n[1], tuple) else (n[1], n[1])
            me.skin_vertices[0].data[i].radius = r
        # una raíz por cada trozo suelto de carne (si no, Skin no lo genera)
        comp = list(range(len(nodes)))

        def find(i):
            while comp[i] != i:
                comp[i] = comp[comp[i]]
                i = comp[i]
            return i
        for a, b in edges:
            comp[find(a)] = find(b)
        seen = set()
        for i in range(len(nodes)):
            if find(i) not in seen:
                seen.add(find(i))
                me.skin_vertices[0].data[i].use_root = True
        sub = obj.modifiers.new("Sub", "SUBSURF")
        sub.levels = subdiv
        sub.render_levels = subdiv
        if bumps > 0:
            tex = bpy.data.textures.get("Musculo") or bpy.data.textures.new("Musculo", "CLOUDS")
            tex.noise_scale = 0.12
            disp = obj.modifiers.new("Relieve", "DISPLACE")
            disp.texture = tex
            disp.strength = bumps
            disp.mid_level = 0.5
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        baked = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
        if DEBUG_FLESH:
            print("carne", len(me.vertices), "->", len(baked.vertices), "vértices")
        start = len(self.bm.faces)
        self.bm.from_mesh(baked)
        self.bm.faces.ensure_lookup_table()
        mi = MAT_ORDER.index(mat)
        for f in self.bm.faces[start:]:
            f.material_index = mi
            f.smooth = True
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(me)
        bpy.data.meshes.remove(baked)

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
        # el color de cada material pasa a los vértices y las caras quedan en "Demon" o "Glow"
        col = self.bm.loops.layers.color.new("Color")
        for f in self.bm.faces:
            name = MAT_ORDER[f.material_index]
            hexcol = MATERIALS[name][0]
            c = tuple(int(hexcol[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (1.0,)
            for loop in f.loops:
                loop[col] = c
            f.material_index = 1 if name in GLOW_MATS else 0
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for name in EXPORT_MATS:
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
    elif kind == "piromante":  # lanzallamas: encorvado, grietas de lava y bola de fuego en la mano
        skin, dark = "Skin_Dark", "Skin_Black"
        hip_z, hip_w = 0.76, 0.12
        chest = dict(center=(0, 0.14, 1.16), radii=(0.22, 0.17, 0.22))
        belly = dict(center=(0, 0.07, 0.93), radii=(0.17, 0.14, 0.17))
        shoulder = (0.25, 0.14, 1.25)
        neck = (0, 0.26, 1.32)
        head = dict(center=(0, 0.34, 1.38), radii=(0.12, 0.14, 0.12))
        arm_r, leg_r = 0.065, 0.08
        horns = "small"
    elif kind == "brujo":  # invocador: alto y delgado, túnica, cuernos largos y bastón
        skin, dark = "Skin_Dark", "Skin_Black"
        hip_z, hip_w = 0.9, 0.12
        chest = dict(center=(0, 0.04, 1.32), radii=(0.24, 0.16, 0.24))
        belly = dict(center=(0, 0.02, 1.06), radii=(0.17, 0.13, 0.18))
        shoulder = (0.27, 0.04, 1.44)
        neck = (0, 0.08, 1.52)
        head = dict(center=(0, 0.14, 1.6), radii=(0.11, 0.13, 0.13))
        arm_r, leg_r = 0.06, 0.075
        horns = "long"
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
    hips.flesh([((-hip_w, 0, hip_z + 0.02), 0.11 * (1.3 if kind == "bruto" else 1)), ((0, 0, hip_z + 0.04), (hip_w + 0.04, 0.13)),
                ((hip_w, 0, hip_z + 0.02), 0.11 * (1.3 if kind == "bruto" else 1))], [(0, 1), (1, 2)], dark)
    body = Part("Body", (0, 0, hip_z + 0.08), hips)
    # tronco: pelvis → vientre → pecho → cuello, con ramas hacia los hombros (trapecios)
    ch, be = Vector(chest["center"]), Vector(belly["center"])
    # Anatomía: pelvis ancha, cintura estrecha, vientre, costillas, pecho, clavículas y cuello, con
    # los hombros (deltoides) colgando de las clavículas como trapecios.
    bx, by = belly["radii"][0], belly["radii"][1]
    cx, cy, cz = chest["radii"]
    sc = cx / 0.24  # escala de los detalles musculares
    nk = 0.085 * (1.45 if kind == "bruto" else 1)
    torso = [((0, 0.0, hip_z + 0.06), (bx * 0.9, by * 0.8)),
             ((0, be.y * 0.5, hip_z + (be.z - hip_z) * 0.55), (bx * 0.72, by * 0.75)),  # cintura
             (tuple(be), (bx * 0.85, by)),
             ((0, (be.y + ch.y) / 2, (be.z + ch.z) / 2), (cx * 0.82, cy * 0.92)),  # costillas
             (tuple(ch), (cx * 0.95, cy)),
             ((0, ch.y + 0.01, ch.z + cz * 0.5), (cx * 0.72, cy * 0.7)),  # clavículas
             ((0, ch.y + 0.04, neck[2] - 0.06), nk * 1.15),
             (tuple(Vector(neck) + Vector((0, 0.01, 0.02))), nk),
             (tuple(mirror_x(shoulder, -1)), arm_r * 1.75), (tuple(mirror_x(shoulder, 1)), arm_r * 1.75)]
    body.flesh(torso, [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 7), (5, 8), (5, 9)], skin, bumps=0.012)
    for sd in (-1, 1):
        # pectorales
        body.flesh([((0.03 * sd * sc, ch.y + cy * 0.72, ch.z + 0.03), (0.06 * sc, 0.05 * sc)),
                    ((cx * 0.62 * sd, ch.y + cy * 0.5, ch.z + 0.06), (0.07 * sc, 0.05 * sc))], [(0, 1)], skin, bumps=0.0)
        # abdominales (tres filas)
        for k in range(3):
            body.ellipsoid((0.04 * sd * sc, be.y + by * 0.9, be.z + 0.1 - k * 0.075 * sc), (0.036 * sc, 0.022 * sc, 0.03 * sc), skin,
                           segs=6, rings=4)
    for k in range(5):  # vértebras marcadas en la espalda
        z = ch.z + 0.08 - k * 0.09
        body.ellipsoid((0, ch.y - cy * 0.95, z), (0.025 * sc, 0.02 * sc, 0.025 * sc), dark, segs=6, rings=4)
    # espinas en la espalda
    for k in range(4 if kind != "senor" else 0):
        z = chest["center"][2] + 0.1 - k * 0.12
        y = chest["center"][1] - chest["radii"][1] + 0.02
        body.limb((0, y + 0.04, z), (0, y - 0.12, z + 0.06), 0.04, 0.0, "Horn", segs=4)
    if kind == "bruto":  # púas en los hombros
        for s in (-1, 1):
            for k in range(3):
                b = mirror_x((0.42 + k * 0.04, 0.08 + k * 0.05, 1.45 - k * 0.03), s)
                body.limb(b, b + Vector((0.05 * s, -0.02, 0.17)), 0.045, 0.0, "Horn", segs=4)
    if kind == "senor":  # venas encendidas y hombreras de hueso
        for s in (-1, 1):
            body.limb(mirror_x((0.06, 0.24, 1.38), s), mirror_x((0.16, 0.2, 1.12), s), 0.012, 0.01, "Vein", segs=5)
            body.limb(mirror_x((0.16, 0.2, 1.12), s), mirror_x((0.08, 0.17, 0.95), s), 0.01, 0.008, "Vein", segs=5)
            body.ellipsoid(mirror_x((0.34, 0.06, 1.47), s), (0.13, 0.12, 0.08), "Horn")
            for k in range(3):
                b = mirror_x((0.36 + k * 0.03, 0.02 + k * 0.05, 1.53), s)
                body.limb(b, b + Vector((0.08 * s, -0.03, 0.16)), 0.03, 0.0, "Horn", segs=4)

    hd = Part("Head", neck, body)
    hc0, hr = Vector(head["center"]), head["radii"]
    hd.flesh([(tuple(Vector(neck) + Vector((0, 0.02, 0.02))), hr[0] * 0.6),
              (tuple(hc0), (hr[0], hr[2])),
              (tuple(hc0 + Vector((0, hr[1] * 0.75, -0.035))), (hr[0] * 0.62, hr[2] * 0.55))],
             [(0, 1), (1, 2)], skin, bumps=0.006)
    # cara: mandíbula del color de la piel, boca en ranura con colmillos, ceño en V y nariz
    chin = hc0 + Vector((0, hr[1] * 0.6, -hr[2] * 0.72))
    hd.flesh([(tuple(Vector(neck) + Vector((0, 0.03, 0.0))), hr[0] * 0.5), (tuple(chin), (hr[0] * 0.45, hr[2] * 0.3))],
             [(0, 1)], skin, subdiv=0, bumps=0.0)
    mouth = hc0 + Vector((0, hr[1] * 0.98, -hr[2] * 0.48))
    hd.ellipsoid(mouth, (hr[0] * 0.5, 0.03, 0.016), dark)
    for s in (-1, 1):
        # colmillos que asoman de la boca
        t = mouth + Vector((0.032 * s, 0.012, 0.004))
        hd.limb(t, t + Vector((0.004 * s, 0.006, -0.05)), 0.011, 0.0, "Claw", segs=4)
        # ceño en V (inclinado hacia el centro: mirada de enfado)
        brow = hc0 + Vector((0.05 * s, hr[1] * 0.86, hr[2] * 0.42))
        hd.ellipsoid(brow, (0.05, 0.03, 0.02), dark, rot=Matrix.Rotation(0.45 * s, 4, "Y"))
        # ojos bajo el ceño
        e = hc0 + Vector((0.048 * s, hr[1] * 0.93, hr[2] * 0.2))
        hd.ellipsoid(e, (0.026, 0.014, 0.016), "Eye")
        # orejas puntiagudas hacia atrás y fuera
        ear = hc0 + Vector((hr[0] * 0.92 * s, -0.01, 0.03))
        hd.limb(ear, ear + Vector((0.11 * s, -0.09, 0.07)), 0.04, 0.0, "Skin_Dark", segs=4)
        # pómulos marcados
        hd.ellipsoid(hc0 + Vector((hr[0] * 0.62 * s, hr[1] * 0.62, -0.01)), (0.035, 0.035, 0.026), skin)
        # dientes entre los colmillos
        for k in (0.012, 0.022):
            t = mouth + Vector((k * s, 0.014, 0.004))
            hd.limb(t, t + Vector((0, 0.004, -0.022)), 0.006, 0.0, "Claw", segs=4)
        # orificios nasales en la punta del hocico
        hd.ellipsoid(hc0 + Vector((0.016 * s, hr[1] * 1.25, -hr[2] * 0.2)), (0.008, 0.006, 0.006), dark)
    hc = Vector(head["center"])
    for s in (-1, 1):
        if horns == "long":  # cuernos largos hacia atrás y arriba
            b = hc + Vector((0.06 * s, -0.01, 0.1))
            hd.horn([b, b + Vector((0.05 * s, -0.08, 0.14)), b + Vector((0.08 * s, -0.22, 0.26)),
                     b + Vector((0.07 * s, -0.36, 0.42))], 0.035, "Horn")
        elif horns == "small":
            b = hc + Vector((0.07 * s, -0.02, 0.09))
            hd.horn([b, b + Vector((0.05 * s, -0.04, 0.1)), b + Vector((0.07 * s, -0.12, 0.16))], 0.035, "Horn", root=True)
        elif horns == "ram":
            b = hc + Vector((0.1 * s, 0.0, 0.08))
            pts = [b]
            for k in range(1, 7):  # espiral hacia fuera y abajo
                a = k * 0.5
                pts.append(b + Vector((s * (0.1 + 0.06 * k), -0.12 * math.sin(a), 0.16 * math.cos(a) - 0.02 * k)))
            hd.horn(pts, 0.065, "Horn", root=True)
        else:  # corona de cuernos
            for k in range(3):
                b = hc + Vector((s * (0.04 + 0.04 * k), 0.02 - 0.04 * k, 0.1))
                hd.horn([b, b + Vector((s * 0.05 * k, -0.04, 0.16 + 0.05 * (2 - k))),
                         b + Vector((s * 0.08 * k, -0.12, 0.3 + 0.06 * (2 - k)))], 0.03, "Horn")
    if horns == "crown":
        b = hc + Vector((0, 0.03, 0.12))
        hd.horn([b, b + Vector((0, -0.02, 0.22)), b + Vector((0, -0.08, 0.38))], 0.035, "Horn", root=True)

    parts = [hips, body, hd]
    for s, name in ((-1, "L"), (1, "R")):
        sh = mirror_x(shoulder, s)
        arm = Part("Arm_" + name, sh, body)
        elbow = sh + Vector((0.07 * s, 0.08, -0.3 * (1.2 if kind == "bruto" else 1)))
        hand = elbow + Vector((-0.02 * s, 0.12, -0.27 * (1.2 if kind == "bruto" else 1)))
        # brazo continuo con bíceps y antebrazo, mano y dedos
        # mano: palma plana, cuatro dedos de dos falanges y pulgar, todos con garra
        palm = hand + Vector((0, arm_r * 0.5, -arm_r * 0.5))
        knuckles = [palm + Vector(((k - 1.5) * arm_r * 0.42 * s, arm_r * 0.75, -arm_r * 0.55)) for k in range(4)]
        tips = [kn + Vector(((k - 1.5) * arm_r * 0.12 * s, arm_r * 0.55, -arm_r * 1.0)) for k, kn in enumerate(knuckles)]
        thumb = palm + Vector((-arm_r * 0.9 * s, arm_r * 0.9, -arm_r * 0.2))
        bicep = sh.lerp(elbow, 0.4) + Vector((0, 0.015, 0))
        forearm = elbow.lerp(hand, 0.3)
        wrist = elbow.lerp(hand, 0.85)
        nodes = [(tuple(sh), arm_r * 1.5), (tuple(bicep), arm_r * 1.35), (tuple(elbow), arm_r * 0.85),
                 (tuple(forearm), arm_r * 1.12), (tuple(wrist), arm_r * 0.68), (tuple(palm), (arm_r * 0.85, arm_r * 0.5))]
        edges = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5)]
        arm.flesh(nodes, edges, skin)
        # dedos aparte y sin suavizar (son pequeños: así cuestan mucho menos)
        fnodes, fedges = [], []
        for kn, tp in zip(knuckles, tips):
            base = palm.lerp(kn, 0.4)
            fnodes += [(tuple(base), arm_r * 0.24), (tuple(kn), arm_r * 0.24), (tuple(tp), arm_r * 0.18)]
            fedges += [(len(fnodes) - 3, len(fnodes) - 2), (len(fnodes) - 2, len(fnodes) - 1)]
        fnodes += [(tuple(palm), arm_r * 0.24), (tuple(thumb), arm_r * 0.22)]
        fedges.append((len(fnodes) - 2, len(fnodes) - 1))
        arm.flesh(fnodes, fedges, skin, subdiv=0, bumps=0.0)
        for tp in tips + [thumb]:  # garras
            arm.limb(tp, tp + Vector((0, arm_r * 0.2, -arm_r * 0.7)), arm_r * 0.16, 0.0, "Claw", segs=4)
        parts.append(arm)
        hip = Vector((hip_w * s, 0, hip_z))
        leg = Part("Leg_" + name, hip, hips)
        knee = hip + Vector((0.02 * s, 0.12, -hip_z * 0.42))
        ankle = Vector((hip[0] + 0.02 * s, -0.06, 0.12))
        toe = Vector((ankle[0], 0.16, 0.03))
        # pierna de demonio (rodilla adelantada, tobillo alto) continua hasta los dedos
        thigh = hip.lerp(knee, 0.45) + Vector((0, 0.03, 0))  # cuádriceps adelantado
        calf = knee.lerp(ankle, 0.28) + Vector((0, -0.035, 0))  # gemelo detrás
        shin = knee.lerp(ankle, 0.72)
        foot = ankle + Vector((0, 0.08, -0.07))
        toes = [foot + Vector(((k - 1) * leg_r * 0.45 * s, leg_r * 1.3, -0.035)) for k in range(3)]
        nodes = [(tuple(hip), leg_r * 1.45), (tuple(thigh), leg_r * 1.4), (tuple(knee), leg_r * 0.92),
                 (tuple(calf), leg_r * 1.02), (tuple(shin), leg_r * 0.62), (tuple(ankle), leg_r * 0.6),
                 (tuple(foot), (leg_r * 0.62, leg_r * 0.45))]
        edges = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6)]
        for t in toes:
            nodes.append((tuple(t), leg_r * 0.28))
            edges.append((6, len(nodes) - 1))
        leg.flesh(nodes, edges, skin)
        for t in toes:  # garras de los dedos
            leg.limb(t, t + Vector((0, leg_r * 0.7, -leg_r * 0.4)), leg_r * 0.16, 0.0, "Claw", segs=4)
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
                wing.limb(mid, fpt, 0.015, 0.004, "Horn", segs=4)
            wing.membrane([root, tip, mid + (tip - mid) * 0.2, fingers[0], fingers[1], fingers[2], root + Vector((0.05 * s, -0.05, -0.55))], "Wing")
            parts.append(wing)
    by_name = {p.name: p for p in parts}
    if kind == "piromante":
        for k in range(5):  # grietas de lava en el pecho y los brazos
            a = Vector((0.05 * (k - 2), 0.27, 1.24 - 0.06 * k))
            body.limb(a, a + Vector((0.04, 0.0, -0.12)), 0.012, 0.008, "Vein", segs=5)
        hand_r = mirror_x(shoulder, 1) + Vector((0.05, 0.2, -0.57))
        by_name["Arm_R"].ellipsoid(hand_r + Vector((0, 0.08, 0.03)), (0.075, 0.075, 0.075), "Eye")  # bola de fuego
    if kind == "brujo":
        # túnica: faldón cónico desde la cintura (tela)
        hips.limb((0, 0.0, hip_z + 0.05), (0, 0.0, 0.08), 0.2, 0.34, "Wing", segs=18)
        # bastón en la mano izquierda, con gema encendida arriba
        hand_l = mirror_x(shoulder, -1) + Vector((-0.05, 0.2, -0.57))
        staff = by_name["Arm_L"]
        staff.limb(hand_l + Vector((0, 0.04, -0.7)), hand_l + Vector((0, 0.04, 0.75)), 0.022, 0.018, "Horn", segs=8)
        staff.ellipsoid(hand_l + Vector((0, 0.04, 0.82)), (0.06, 0.06, 0.08), "Eye")
        for k in range(3):  # garras del remate
            a = 2 * math.pi * k / 3
            b = hand_l + Vector((math.cos(a) * 0.05, 0.04 + math.sin(a) * 0.05, 0.76))
            staff.limb(b, b + Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, 0.15)), 0.012, 0.0, "Horn", segs=5)
    tail = Part("Tail", (0, -0.12, hip_z), hips)
    pts = [Vector((0, -0.12, hip_z)), Vector((0, -0.4, hip_z - 0.12)), Vector((0, -0.62, hip_z - 0.38)),
           Vector((0, -0.7, hip_z - 0.6))]
    tr = 0.05 if kind != "bruto" else 0.08
    tail.flesh([(tuple(p), tr * (1.0 - 0.7 * i / (len(pts) - 1))) for i, p in enumerate(pts)],
               [(i, i + 1) for i in range(len(pts) - 1)], skin, subdiv=0, bumps=0.0)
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
    hips.flesh([((0, -0.5, hip_z + 0.02), 0.13), ((0, -0.36, hip_z + 0.04), (0.17, 0.16))], [(0, 1)], skin)
    body = Part("Body", (0, -0.25, hip_z + 0.05), hips)
    # lomo continuo: grupa → costillas (cintura estrecha) → pecho → cuello
    body.flesh([((0, -0.3, hip_z + 0.06), (0.15, 0.14)), ((0, -0.05, hip_z + 0.1), (0.14, 0.15)),
                ((0, 0.25, hip_z + 0.15), (0.2, 0.2)), ((0, 0.4, hip_z + 0.25), 0.11),
                ((0, 0.5, hip_z + 0.32), 0.09)], [(0, 1), (1, 2), (2, 3), (3, 4)], skin, bumps=0.012)
    for k in range(6):  # cresta de púas
        y = 0.3 - k * 0.13
        body.limb((0, y, hip_z + 0.32 - k * 0.012), (0, y - 0.1, hip_z + 0.48 - k * 0.02), 0.035, 0.0, "Horn", segs=4)
    head = Part("Head", (0, 0.5, hip_z + 0.32), body)
    head.flesh([((0, 0.52, hip_z + 0.33), 0.085), ((0, 0.6, hip_z + 0.35), (0.11, 0.1)),
                ((0, 0.74, hip_z + 0.31), (0.075, 0.065)), ((0, 0.87, hip_z + 0.27), 0.045)],
               [(0, 1), (1, 2), (2, 3)], skin, bumps=0.006)  # cráneo y hocico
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
        leg.flesh([(tuple(top), 0.085), (tuple(top.lerp(knee, 0.5)), 0.07), (tuple(knee), 0.05),
                   (tuple(paw), 0.04)], [(0, 1), (1, 2), (2, 3)], skin)
        leg.ellipsoid(paw + Vector((0, 0.04, -0.01)), (0.05, 0.07, 0.035), dark)
        leg.claws(paw + Vector((0, 0.09, -0.01)), (0, 1, -0.4), 0.025, 0.05, 0.01, "Claw")
        parts.append(leg)
    tail = Part("Tail", (0, -0.55, hip_z + 0.05), hips)
    tail.flesh([((0, -0.55, hip_z + 0.05), 0.045), ((0, -0.8, hip_z + 0.15), 0.03), ((0, -1.0, hip_z + 0.05), 0.012)],
               [(0, 1), (1, 2)], skin, subdiv=0, bumps=0.0)
    parts.append(tail)
    return parts


def main():
    for kind in ("diablillo", "bruto", "senor", "piromante", "brujo"):
        # read_factory_settings borra las mallas: hay que construir después de reiniciar
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name, (hexcol, metallic, roughness, emission) in list(MATERIALS.items()) + list(EXPORT_MATS.items()):
            make_material(name, hexcol, metallic, roughness, emission)
        parts = build_humanoid(kind)
        _export_built(kind, parts)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, (hexcol, metallic, roughness, emission) in list(MATERIALS.items()) + list(EXPORT_MATS.items()):
        make_material(name, hexcol, metallic, roughness, emission)
    _export_built("sabueso", build_hound())


def _export_built(kind, parts):
    """Exporta el demonio como UNA malla con esqueleto (un hueso por pieza, peso 1): se anima igual
    que con piezas sueltas, pero se dibuja en ~6 llamadas en vez de ~20 (importante con 90 a la vez)."""
    objects = {}
    for p in parts:
        p.finish(objects)
    # esqueleto: un hueso por pieza, en su articulación, apuntando hacia arriba (+Z)
    arm_data = bpy.data.armatures.new("DemonRig")
    rig = bpy.data.objects.new("Demon", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for p in parts:
        eb = arm_data.edit_bones.new(p.name)
        eb.head = p.joint
        eb.tail = p.joint + Vector((0, 0, 0.1))
        eb.roll = 0.0
        if p.parent is not None:
            eb.parent = arm_data.edit_bones[p.parent.name]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    # mallas a coordenadas del mundo, cada una con su grupo de vértices, y unidas en una sola
    meshes = []
    for p in parts:
        obj = objects[p.name]
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.data.transform(world)
        obj.matrix_world = Matrix.Identity(4)
        vg = obj.vertex_groups.new(name=p.name)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        meshes.append(obj)
    for o in bpy.context.view_layer.objects:
        o.select_set(o in meshes)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    body = meshes[0]
    body.name = "DemonMesh"
    # el exportador solo incluye el color de los vértices si es el atributo de color activo/de render
    attrs = body.data.color_attributes
    if "Color" in attrs:
        attrs.active_color = attrs["Color"]
        attrs.render_color_index = list(attrs.keys()).index("Color")
    body.parent = rig
    mod = body.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, kind + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
                              export_skins=True, export_animations=False, export_materials="EXPORT",
                              export_colors=True)
    print("Demonio exportado a", path)


if __name__ == "__main__":
    main()
