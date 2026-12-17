# Carbonera (B3.7). 3×3. Horno de colmena tradicional: zócalo octogonal de piedra (v2: base y gargantas en
# una sola pieza, con caras planas para los puertos) y cúpula de arcilla con hiladas marcadas, un
# respiradero hueco arriba y tres pequeños alrededor (conductos con el fondo oscuro) (de cada uno sale humo blanco grisáceo, como en
# las carboneras reales), rendijas de brasa anchas al sur y al norte, sillares desiguales y una pila de
# troncos ordenados en el suelo al noroeste. Estilo rudimentario de Isla Alba (piedra, arcilla y madera; nada del Nexo).
# Puertos centrados (César): entrada de madera al oeste y salida de carbón al este, en las casillas
# centrales, pegados a las caras planas del zócalo (x = ±1,25). Los puertos los pone Godot; aquí solo
# hay copias de referencia (colección «ref_ports», no se exporta).
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella a ras de suelo, x, y ∈ [−1,5, 1,5].
#
# Nodos para Godot: ember_window_south_0…2 / north_0…2 (brasas, cada grupo a su ritmo), smoke_origin_top / smoke_origin_vent_0…2 (humo),
# cable_insulator / cable_insulator_b, cable_anchor(_b) y cable_socket(_b) (dos tomas, sur y norte, como el horno; sesión 57)
# y fan_pivot (aspas del ventilador eléctrico, giran mientras trabaja).
# Sesión 57 (César): carbonera eléctrica. Cantos suavizados (D-443), cúpula de 16 lados, tomas a los dos lados y un
# ventilador de cobre en la cara sureste que empuja el aire (por eso gasta 1 de energía).
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Si ya existe «charcoal_kiln», lo borra y lo rehace.
# Dónde tocar: las medidas están en build(); cada pieza dice su color como (fila, columna).

import bpy
import bmesh
import importlib
import math
import random
import os
import sys
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # toma de cable común (Puertos-de-cable.md)
importlib.reload(cable_socket)

PALETTE = 128
SWATCH = 8
ROOT = "charcoal_kiln"
BEVEL = 0.02


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_materials():
    base = bpy.data.materials.get("palette")
    if base is None:
        img = bpy.data.images.load("//../../assets/textures/palette.png", check_existing=True)
        base = bpy.data.materials.new("palette")
        base.use_nodes = True
        nt = base.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
        bsdf_new = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf_new.location = (0, 0)
        tex_new = nt.nodes.new("ShaderNodeTexImage"); tex_new.location = (-350, 0)
        tex_new.image = img
        tex_new.interpolation = "Closest"
        bsdf_new.inputs["Roughness"].default_value = 0.8
        nt.links.new(tex_new.outputs["Color"], bsdf_new.inputs["Base Color"])
        nt.links.new(bsdf_new.outputs["BSDF"], out.inputs["Surface"])
    glow = bpy.data.materials.get("palette_emissive")
    if glow is None:
        glow = base.copy()
        glow.name = "palette_emissive"
        nt = glow.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    # Intensidad del brillo: se fija siempre, para que cambiarla aquí afecte también al material ya creado.
    glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.5
    return base, glow


def finish(name: str, bm: bmesh.types.BMesh, color: tuple, parent, material, bevel: float = BEVEL,
           segments: int = 2, painted: bool = False):
    # Bisel primero, color después (regla de la guía). Los biseles pequeños (≤ 1,2 cm) llevan un solo
    # segmento: no se nota la diferencia y ahorra muchos triángulos (presupuesto, guía de arte §4).
    if bevel <= 0.012:
        segments = 1
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, affect="EDGES",
                        profile=0.5, clamp_overlap=True)
    if not painted:
        uv = bm.loops.layers.uv.new("UVMap")
        target = swatch_uv(*color)
        for f in bm.faces:
            for loop in f.loops:
                loop[uv].uv = target
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


def cut_recess(obj, size, center, color) -> None:
    # Hunde una caja en `obj`.
    cut_with(obj, box(size, center), color)


def cut_with(obj, bm: bmesh.types.BMesh, color) -> None:
    # Resta la malla `bm` de `obj` (booleana aplicada). Las caras nuevas del hueco salen del cortador,
    # así que heredan su color de la paleta.
    uv = bm.loops.layers.uv.new("UVMap")
    target = swatch_uv(*color)
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = target
    cutter_mesh = bpy.data.meshes.new("recess_cutter")
    bm.to_mesh(cutter_mesh)
    bm.free()
    cutter = bpy.data.objects.new("recess_cutter", cutter_mesh)
    bpy.context.collection.objects.link(cutter)
    mod = obj.modifiers.new("recess", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    deps = bpy.context.evaluated_depsgraph_get()
    new_mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    obj.modifiers.clear()
    old_mesh = obj.data
    obj.data = new_mesh
    bpy.data.meshes.remove(old_mesh)
    new_mesh.name = obj.name
    bpy.data.objects.remove(cutter, do_unlink=True)
    bpy.data.meshes.remove(cutter_mesh)
    for p in new_mesh.polygons:
        p.use_smooth = True
    new_mesh.set_sharp_from_angle(angle=math.radians(30))


def hex_rivet(center, normal, r: float = 0.017, depth: float = 0.02, bm=None):
    # Remache o tornillo HEXAGONAL (guía de arte: nada de cubitos): prisma de 6 lados con el eje en
    # `normal`, medio hundido en la superficie. Con `bm`, se añade a esa malla y devuelve sus caras.
    target = bm if bm is not None else bmesh.new()
    n = Vector(normal).normalized()
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(n).to_matrix()
    c = Vector(center)
    low, high = [], []
    for i in range(6):
        a = 2.0 * math.pi * i / 6
        p = Vector((r * math.cos(a), r * math.sin(a), 0.0))
        low.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, -depth / 2)))))
        high.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, depth / 2)))))
    faces = [target.faces.new(list(reversed(low))), target.faces.new(high)]
    for i in range(6):
        j = (i + 1) % 6
        faces.append(target.faces.new((low[i], low[j], high[j], high[i])))
    bmesh.ops.recalc_face_normals(target, faces=faces)
    return faces if bm is not None else target


def box(size, center) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def coal_group(pieces, seed: int) -> bmesh.types.BMesh:
    # Brasas de juguete (César: la ventana entera brillando parecía una pantalla o lava): piedrecitas
    # facetadas, como el humo y el carbón, juntas en una malla que Godot enciende a su ritmo.
    import random
    rng = random.Random(seed)
    bm = bmesh.new()
    for center, radius in pieces:
        verts = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)["verts"]
        for v in verts:
            v.co *= 1.0 + rng.uniform(-0.18, 0.18)
            v.co.z *= 0.8
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
        bmesh.ops.translate(bm, vec=Vector(center), verts=verts)
    return bm


def prism(sides: int, r_bottom: float, r_top: float, z0: float, z1: float, x=0.0, y=0.0,
          angle: float = 0.0) -> bmesh.types.BMesh:
    # Prisma o tronco de n lados entre z0 y z1. Con angle = 0, un vértice apunta a +X.
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        bottom.append(bm.verts.new((x + r_bottom * math.cos(a), y + r_bottom * math.sin(a), z0)))
        top.append(bm.verts.new((x + r_top * math.cos(a), y + r_top * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def ring(sides: int, r_in: float, r_out: float, z0: float, z1: float, angle: float = 0.0) -> bmesh.types.BMesh:
    # Aro de n lados (cerrado, para booleanas y para los flejes): radio interior y exterior.
    bm = bmesh.new()
    rings = []
    for (r, z) in ((r_out, z0), (r_out, z1), (r_in, z1), (r_in, z0)):
        rings.append([bm.verts.new((r * math.cos(angle + 2 * math.pi * i / sides),
                                    r * math.sin(angle + 2 * math.pi * i / sides), z)) for i in range(sides)])
    for k in range(4):
        a_ring, b_ring = rings[k], rings[(k + 1) % 4]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a_ring[i], a_ring[j], b_ring[j], b_ring[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def sloped_slab(x0, x1, y_half, y, z_start, z_end, thickness) -> bmesh.types.BMesh:
    # Losa inclinada a lo largo de X (canales y rampas): baja de z_start (en x0) a z_end (en x1).
    bm = bmesh.new()
    pts = []
    for (x, z) in ((x0, z_start), (x1, z_end)):
        for dy in (-y_half, y_half):
            pts.append((x, y + dy, z))
    v = [bm.verts.new((p[0], p[1], p[2] - thickness)) for p in pts] + [bm.verts.new(p) for p in pts]
    for f in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)):
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def wedge(x, y_back, y_front, z_mid, half_open, half_closed, width) -> bmesh.types.BMesh:
    # Fuelle: cuña centrada en `x`, abierta atrás (y_back) y cerrada delante (y_front), de `width` de ancho.
    bm = bmesh.new()
    hx = width / 2
    back = [(-hx, y_back, z_mid - half_open), (hx, y_back, z_mid - half_open),
            (hx, y_back, z_mid + half_open), (-hx, y_back, z_mid + half_open)]
    front = [(-hx, y_front, z_mid - half_closed), (hx, y_front, z_mid - half_closed),
             (hx, y_front, z_mid + half_closed), (-hx, y_front, z_mid + half_closed)]
    v = [bm.verts.new((p[0] + x, p[1], p[2])) for p in back + front]
    for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)):
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


PORT_BLEND = "//port.blend"
# Puertos de la carbonera (centrados, regla de César: 1 entrada y 1 salida → ancho impar): madera por la
# casilla central oeste y carbón por la central este. (objeto, centro de la casilla, giro en Z).
PORTS = [
    ("port_input", (-1.0, 0.0), 90.0),
    ("port_output", (1.0, 0.0), -90.0),
]


def clear_previous() -> None:
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for child in list(old.children_recursive):
            bpy.data.objects.remove(child, do_unlink=True)
        bpy.data.objects.remove(old, do_unlink=True)
    refs = bpy.data.collections.get("ref_ports")
    if refs is not None:
        for obj in list(refs.objects):
            bpy.data.objects.remove(obj, do_unlink=True)


def place_reference_ports() -> None:
    # Copias de referencia de los puertos de port.blend (malla enlazada: si cambia el puerto, cambia aquí).
    refs = bpy.data.collections.get("ref_ports")
    if refs is None:
        refs = bpy.data.collections.new("ref_ports")
        bpy.context.scene.collection.children.link(refs)
    # Se enlazan los OBJETOS por su nombre y se usa su malla (el nombre de la malla puede variar).
    linked = {}
    for name in ("port_input", "port_output"):
        found = next((o for o in bpy.data.objects if o.name == name and o.library is not None), None)
        if found is not None:
            linked[name] = found
    missing = [n for n in ("port_input", "port_output") if n not in linked]
    if missing:
        with bpy.data.libraries.load(PORT_BLEND, link=True) as (src, dst):
            dst.objects = missing
        for obj in dst.objects:
            linked[obj.name] = obj
    for i, (port_name, (x, y), angle) in enumerate(PORTS):
        obj = bpy.data.objects.new("ref_%s_%d" % (port_name, i), linked[port_name].data)
        obj.location = (x, y, 0.0)
        obj.rotation_euler = (0.0, 0.0, math.radians(angle))
        refs.objects.link(obj)


def empty(name: str, location, parent, size: float = 0.05):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "SPHERE"
    obj.empty_display_size = size
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def log_bm(length: float, r: float, center, bark, bark_dark, sapwood, ring_color, heart) -> bmesh.types.BMesh:
    # Tronco tumbado a lo largo de X: corteza de 8 caras en dos tonos (vetas pintadas) y, en cada corte,
    # tres anillos concéntricos (albura clara, anillo y corazón).
    bm = prism(8, r, r, -length / 2, length / 2, angle=math.radians(11))
    uv = bm.loops.layers.uv.new("UVMap")
    caps = [f for f in bm.faces if len(f.verts) == 8]
    sides = [f for f in bm.faces if f not in caps]
    for i, f in enumerate(sides):
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*(bark if i % 3 else bark_dark))
    for cap in caps:
        for loop in cap.loops:
            loop[uv].uv = swatch_uv(*sapwood)
        ring_faces = bmesh.ops.inset_individual(bm, faces=[cap], thickness=r * 0.22, depth=-0.004)["faces"]
        for f in ring_faces:
            for loop in f.loops:
                loop[uv].uv = swatch_uv(*sapwood)
        inner = bmesh.ops.inset_individual(bm, faces=[cap], thickness=r * 0.3, depth=-0.003)["faces"]
        for f in inner:
            for loop in f.loops:
                loop[uv].uv = swatch_uv(*ring_color)
        for loop in cap.loops:
            loop[uv].uv = swatch_uv(*heart)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def coiled_dome(profile, sides, coil, ridge, light, mid, soot):
    # Cúpula de rodetes (sesión 57, la misma textura que el horno de pozo): sólido de revolución por `profile` (radio, z)
    # con un lomo de `ridge` en el centro de cada rodete de `coil` de alto, abierta abajo y cerrada arriba. Los colores
    # van por caras: `light` abajo, `mid` a media altura y `soot` arriba, con el borde de cada zona irregular.
    z_bottom, z_top = profile[0][1], profile[-1][1]
    def radius_at(z):
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            if z0 <= z <= z1:
                return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
        return profile[-1][0]
    points = []
    z = z_bottom
    while z < z_top - 1e-6:
        points.append((radius_at(z), z))
        mid_z = min(z + coil * 0.5, z_top)
        points.append((radius_at(mid_z) + ridge, mid_z))
        z = min(z + coil, z_top)
    points.append((radius_at(z_top), z_top))
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), zz)) for i in range(sides)]
             for r, zz in points]
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        c = face.calc_center_median()
        ang = math.atan2(c.y, c.x)
        t = (c.z - z_bottom) / (z_top - z_bottom)
        wobble = 0.5 * math.sin(ang * 5 + 1.1) + 0.3 * math.sin(ang * 9)
        color = light
        if t > 0.72 + 0.06 * wobble:
            color = soot
        elif t > 0.4 + 0.06 * wobble:
            color = mid
        for loop in face.loops:
            loop[uv].uv = swatch_uv(*color)
    return bm


def clay_spout(r_root, r_tip, z_root, length, r_hole, depth, sides, body, soot, mouth, seed):
    # Tobera de arcilla redondeada (sesión 57, César: como la tobera del horno de pozo, sin aristas rectas). Eje +Z: una
    # raíz maciza de z_root a 0 (metida en la cúpula), el cuerpo que se estrecha hasta la boca con el borde vuelto y un
    # hueco corto con el fondo negro. Colores: `body` abajo, `soot` (el marrón ahumado) en la parte de arriba y la boca.
    rng = random.Random(seed)
    L = length
    outer = [(r_root, z_root), (r_root, 0.0)]
    for t in (0.3, 0.55, 0.8):
        outer.append((r_root + (r_tip - r_root) * (t ** 0.7) + (0.004 if t == 0.55 else 0.0), t * L))
    rim = [(r_tip + 0.006, 0.93 * L), (r_tip, L), (r_hole + 0.007, L + 0.006)]
    inner = [(r_hole, L - 0.004), (r_hole, L - depth)]
    profile = outer + rim + inner
    bm = bmesh.new()
    rows = []
    for r, z in profile:
        row = []
        for i in range(sides):
            ang = 2 * math.pi * i / sides
            f = 1.0 + (0.03 * math.sin(ang * 3 + z * 17) + rng.uniform(-0.012, 0.012) if r > r_hole + 0.01 else 0.0)
            row.append(bm.verts.new((r * f * math.cos(ang), r * f * math.sin(ang), z)))
        rows.append(row)
    uv = bm.loops.layers.uv.new("UVMap")
    def face(verts, color):
        f = bm.faces.new(verts)
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    face(list(reversed(rows[0])), body)
    n_out = len(outer)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        z_mid = (profile[k][1] + profile[k + 1][1]) * 0.5
        if k >= n_out + 2:
            color = mouth   # solo el hueco; el canto de la boca, ahumado
        elif z_mid > 0.5 * L:
            color = soot
        else:
            color = body
        for i in range(sides):
            j = (i + 1) % sides
            face((a[i], a[j], b[j], b[i]), color)
    face(rows[-1], mouth)   # el fondo negro
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def place_y(bm):
    # Prisma modelado a lo largo de Z → a lo largo de Y (el eje del ventilador en su pivote).
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"), verts=bm.verts)
    return bm


def build() -> None:
    clear_previous()
    mat, glow = get_materials()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)

    STONE, STONE_DARK, STONE_DEEP = (1, 2), (1, 4), (1, 5)
    SOOT = (4, 7)           # arcilla ahumada (como el horno de pozo)
    STONE_A, STONE_B = (1, 3), (1, 5)
    CLAY, CLAY_DARK, CLAY_DEEP = (4, 2), (4, 3), (4, 4)
    WOOD, WOOD_DARK, WOOD_END = (0, 3), (0, 5), (0, 2)
    METAL_DARK = (5, 4)
    EMBER = (6, 3)
    SIDES = 16   # sesión 57: más redonda (cantos suavizados, D-443)
    COPPER, COPPER_DARK = (3, 1), (3, 3)
    IRON, IRON_DARK = (5, 2), (5, 4)

    MOUTH = (5, 6)          # interior oscuro de los conductos (como la boca de los puertos)
    BARK, BARK_DARK = (0, 5), (0, 6)
    SAPWOOD, HEART_RING, HEART = (0, 1), (0, 2), (0, 3)
    BASE_H = 0.72           # alto del zócalo: más que los puertos (0,6 m), para darles una cara plana
    APOTHEM = 1.25          # caras planas a x, y = ±1,25: ahí se pega la cara de dentro de cada puerto
    LIFT = 0.3              # la cúpula sube lo que ha crecido el zócalo

    # --- Zócalo de piedra octogonal (base y «gargantas» en una sola pieza, César) ---
    oct_r = APOTHEM / math.cos(math.radians(22.5))
    finish("base", prism(8, oct_r, oct_r, 0.0, BASE_H, angle=math.radians(22.5)), STONE, root, mat, 0.03)
    finish("base_cap", prism(8, oct_r - 0.02, oct_r - 0.06, BASE_H, BASE_H + 0.06, angle=math.radians(22.5)), STONE_DEEP,
           root, mat, 0.012)
    # Sillares que sobresalen, de tamaños, alturas y tonos distintos, para que la base se vea desigual
    # (César). Van en las caras sur, norte y diagonales; las este y oeste llevan los puertos.
    # (ángulo de la cara, desplazamiento a lo largo de la cara, z, ancho, alto, cuánto sobresale)
    stones = [
        (-90, -0.42, 0.16, 0.26, 0.18, 0.03), (-90, 0.4, 0.22, 0.3, 0.2, 0.02),
        (90, -0.38, 0.24, 0.28, 0.22, 0.025), (90, 0.36, 0.14, 0.3, 0.16, 0.03),
        (45, -0.25, 0.18, 0.4, 0.2, 0.03), (45, 0.22, 0.48, 0.3, 0.18, 0.02), (45, 0.3, 0.14, 0.2, 0.14, 0.025),
        (135, 0.2, 0.2, 0.36, 0.22, 0.025), (135, -0.28, 0.5, 0.26, 0.16, 0.03), (135, -0.1, 0.12, 0.16, 0.1, 0.02),
        (225, -0.18, 0.22, 0.38, 0.2, 0.03), (225, 0.26, 0.46, 0.28, 0.2, 0.02), (225, 0.3, 0.16, 0.18, 0.12, 0.025),
    ]
    tones = [STONE_A, STONE_B, STONE_DARK]
    for i, (deg, along, z, w, h, out) in enumerate(stones):
        a = math.radians(deg)
        n = Vector((math.cos(a), math.sin(a), 0.0))
        t = Vector((-math.sin(a), math.cos(a), 0.0))
        block = box((w, 0.04 + out, h), (0.0, 0.0, 0.0))
        bmesh.ops.rotate(block, cent=(0, 0, 0), matrix=Matrix.Rotation(a + math.pi / 2, 3, "Z"), verts=block.verts)
        pos = n * (APOTHEM + out / 2 - 0.01) + t * along
        bmesh.ops.translate(block, vec=(pos.x, pos.y, z), verts=block.verts)
        finish("stone_block_%d" % i, block, tones[i % 3], root, mat, 0.01, 1)

    # --- Cúpula de arcilla: troncos de cono apilados, con hiladas marcadas ---
    profile = [(1.1, 0.48), (1.06, 0.85), (0.94, 1.2), (0.74, 1.5), (0.48, 1.74), (0.24, 1.86)]
    profile = [(r, z + LIFT) for r, z in profile]
    # Sesión 57 (César): la misma textura que el horno de pozo, a su tamaño: rodetes suaves y anchos y tonos por zonas
    # (arcilla clara abajo, una banda más oscura a media altura y la parte alta ahumada, con el borde irregular). Los aros
    # de las hiladas se quedan, más finos.
    finish("dome", coiled_dome(profile, 20, 0.15, 0.01, CLAY, CLAY_DARK, SOOT), None, root, mat, 0.0, painted=True)
    for k in range(len(profile) - 1):
        r1, z1 = profile[k + 1]
        finish("course_%d" % k, ring(20, r1 - 0.005, r1 + 0.026, z1 - 0.012, z1 + 0.012), CLAY_DEEP, root, mat, 0.0)
    # Respiradero de arriba: un conducto hueco con el fondo oscuro (César), como la boca de los puertos.
    top = profile[-1][1]
    spout = clay_spout(0.225, 0.19, -0.05, 0.18, 0.13, 0.04, 20, CLAY_DARK, SOOT, MOUTH, 11)
    bmesh.ops.translate(spout, vec=(0.0, 0.0, top), verts=spout.verts)
    finish("top_vent", spout, None, root, mat, 0.0, painted=True)
    empty("smoke_origin_top", (0.0, 0.0, top + 0.2), root)
    # Tres respiraderos pequeños alrededor: tubitos huecos de arcilla con el fondo oscuro.
    for i, deg in enumerate((60, 180, 300)):
        a = math.radians(deg)
        r, z = 0.84, 1.36 + LIFT
        tilt = Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(40), 4, "Y")
        place = Matrix.Translation((r * math.cos(a), r * math.sin(a), z)) @ tilt
        # Tobera redondeada con su raíz metida en la cúpula y el fondo negro (César: sin esquinas rectas, marrón arriba).
        tube = clay_spout(0.088, 0.07, -0.16, 0.17, 0.042, 0.035, 14, CLAY_DEEP, SOOT, MOUTH, 20 + i)
        bmesh.ops.transform(tube, matrix=place, verts=tube.verts)
        finish("vent_%d" % i, tube, None, root, mat, 0.0, painted=True)
        tip = place @ Vector((0.0, 0.0, 0.2))
        empty("smoke_origin_vent_%d" % i, tuple(tip), root, 0.03)

    # --- Rendijas de brasa anchas y hundidas en las caras sur y norte del zócalo (César) ---
    for side, sy in (("south", -1.0), ("north", 1.0)):
        cut_recess(bpy.data.objects["base"], (0.62, 0.1, 0.09), (0.0, sy * APOTHEM, 0.6), STONE_DEEP)
        # Fondo oscuro, brasas de juguete en tres grupos (cada una a su ritmo en Godot) y barrotes (César).
        finish("ember_back_" + side, box((0.6, 0.01, 0.09), (0.0, sy * (APOTHEM - 0.048), 0.6)), MOUTH, root, mat, 0.0)
        for g in range(3):
            pieces = []
            for k in range(4):  # cuatro brasas por grupo (presupuesto de triángulos)
                x = -0.27 + g * 0.18 + (k % 3) * 0.06 + (0.03 if k >= 3 else 0.0)
                z = 0.572 + (0.022 if k >= 3 else 0.0)
                pieces.append(((x, sy * (APOTHEM - 0.03 - 0.008 * (k % 2)), z), 0.02 + 0.004 * ((k + g) % 3)))
            finish("ember_window_%s_%d" % (side, g), coal_group(pieces, 3 + g + (10 if sy > 0 else 0)), EMBER, root, glow, 0.0)
        for x in (-0.2, -0.1, 0.0, 0.1, 0.2):
            finish("ember_grate_%s_%d" % (side, int((x + 1) * 100)), box((0.014, 0.014, 0.09), (x, sy * (APOTHEM - 0.006), 0.6)), METAL_DARK, root, mat, 0.004)

    # --- Tomas del cable (sesión 57, César: como el horno, una a cada lado): centro de las caras sur y norte del zócalo,
    # por debajo de las rendijas de brasa, para meter el cable por un lado y sacarlo por el otro.
    cable_socket.add_socket(finish, root, mat, (0.0, -APOTHEM, 0.34), (0.0, -1.0, 0.0))
    cable_socket.add_socket(finish, root, mat, (0.0, APOTHEM, 0.34), (0.0, 1.0, 0.0), index=1)

    # --- Ventilador eléctrico en la cara sureste (sesión 57): tambor de cobre atornillado al zócalo, rejilla de hierro y
    # aspas en «fan_pivot» (Godot las hace girar mientras trabaja). Su eje mira hacia fuera, a lo largo del Y local del
    # pivote (en Godot, su Z), y las aspas van en su plano XZ.
    n = Vector((math.cos(math.radians(-45)), math.sin(math.radians(-45)), 0.0))
    yaw = math.atan2(n.y, n.x) - math.pi / 2
    fan_z = 0.38
    face = n * APOTHEM
    drum_rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.radians(-90), 4, "X")   # eje del tambor = +Y local
    def on_face(bm, depth_from, depth_to):
        bmesh.ops.transform(bm, matrix=Matrix.Translation((face.x, face.y, fan_z)) @ drum_rot, verts=bm.verts)
        return bm
    # Brida de montaje (placa de 8 lados), tambor y aro de delante.
    finish("fan_flange", on_face(prism(8, 0.24, 0.24, -0.02, 0.03, angle=math.radians(22.5)), 0, 0), IRON_DARK, root, mat, 0.012)
    finish("fan_drum", on_face(ring(16, 0.17, 0.2, 0.02, 0.17), 0, 0), COPPER, root, mat, 0.008)
    finish("fan_drum_back", on_face(prism(16, 0.18, 0.18, 0.02, 0.05), 0, 0), COPPER_DARK, root, mat, 0.0)
    finish("fan_lip", on_face(ring(16, 0.165, 0.215, 0.15, 0.18), 0, 0), COPPER_DARK, root, mat, 0.0)
    for k in range(4):   # tornillos de la brida
        a = math.radians(45 + 90 * k)
        local = Vector((0.205 * math.cos(a), 0.205 * math.sin(a), 0.04))
        world = Matrix.Translation((face.x, face.y, fan_z)) @ drum_rot @ local
        finish("fan_bolt_%d" % k, hex_rivet(world, n, 0.016, 0.022), METAL_DARK, root, mat, 0.004)
    # Rejilla: cuatro radios y un aro, delante de las aspas.
    grille = bmesh.new()
    for k in range(4):
        spoke = box((0.012, 0.012, 0.33), (0.0, 0.0, 0.0))
        bmesh.ops.rotate(spoke, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(45 * k), 3, "Z") @ Matrix.Rotation(math.radians(90), 3, "X"), verts=spoke.verts)
        bmesh.ops.translate(spoke, vec=(0.0, 0.0, 0.165), verts=spoke.verts)
        m = bpy.data.meshes.new("_tmp"); spoke.to_mesh(m); spoke.free(); grille.from_mesh(m); bpy.data.meshes.remove(m)
    hub_ring = ring(16, 0.075, 0.09, 0.158, 0.172)
    m = bpy.data.meshes.new("_tmp"); hub_ring.to_mesh(m); hub_ring.free(); grille.from_mesh(m); bpy.data.meshes.remove(m)
    finish("fan_grille", on_face(grille, 0, 0), IRON, root, mat, 0.0)
    # Aspas: cinco paletas inclinadas y un buje, en el pivote.
    pivot_pos = face + n * 0.1
    pivot = bpy.data.objects.new("fan_pivot", None)
    pivot.empty_display_type = "PLAIN_AXES"
    pivot.empty_display_size = 0.1
    pivot.location = (pivot_pos.x, pivot_pos.y, fan_z)
    pivot.rotation_euler = (0.0, 0.0, yaw)
    pivot.parent = root
    bpy.context.collection.objects.link(pivot)
    finish("fan_hub", place_y(prism(10, 0.04, 0.035, -0.03, 0.03)), COPPER_DARK, pivot, mat, 0.008)
    for k in range(5):
        blade = box((0.13, 0.008, 0.06), (0.09, 0.0, 0.0))
        bmesh.ops.rotate(blade, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(25), 3, "X"), verts=blade.verts)
        bmesh.ops.rotate(blade, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(72 * k), 3, "Y"), verts=blade.verts)
        finish("fan_blade_%d" % k, blade, COPPER, pivot, mat, 0.004)

    # --- Pila de troncos al noroeste: corteza con vetas pintadas y anillos en los cortes (César) ---
    # Leñero ordenado en el suelo de la esquina noroeste (César), paralelo a la cara diagonal del zócalo:
    # dos capas de troncos bien alineados (3 abajo, 2 arriba), con largos y grosores algo distintos para
    # que no parezcan copias.
    out = Vector((-1.0, 1.0, 0.0)).normalized()     # hacia la esquina
    along = Vector((1.0, 1.0, 0.0)).normalized()    # paralelo a la cara diagonal
    yaw = math.atan2(along.y, along.x)              # los troncos se modelan a lo largo de X
    center = out * 1.55
    # (desplazamiento hacia fuera, capa, largo, radio)
    logs = [(-0.15, 0, 0.56, 0.075), (0.0, 0, 0.52, 0.072), (0.15, 0, 0.55, 0.075),
            (-0.075, 1, 0.5, 0.07), (0.075, 1, 0.54, 0.072)]
    for i, (off, layer, length, r) in enumerate(logs):
        z = 0.075 + layer * 0.13
        pos = center + out * off
        bm = log_bm(length, r, (0.0, 0.0, 0.0), BARK, BARK_DARK, SAPWOOD, HEART_RING, HEART)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(yaw, 3, "Z"), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(pos.x, pos.y, z), verts=bm.verts)
        finish("log_%d" % i, bm, None, root, mat, 0.0, painted=True)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("carbonera: piezas:", len(root.children), "triángulos:", tris)
    place_reference_ports()


build()
