# Hoguera (sesión 57, César): 1 × 1 casilla, sin energía. Sale del fogón de los nómadas del refugio
# (`shelter_blockout.py`, `build_hearth`): anillo de piedras sobre la ceniza, troncos cruzados, brasas y llamas.
# El fogón del refugio es esta misma hoguera con el fuego abierto y sin olla (`shelter_blockout.py`, `build_hearth`).
#
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella a ras de suelo, todo dentro de x, y ∈ [−0,5, 0,5].
#
# Piezas que Godot enseña u oculta según lo que se cocina (cada vacío se une en una malla «<vacío>_mesh» al exportar):
#   - «cook_fire»: fuego abierto (troncos cruzados). Con él, «hearth_embers» y las llamas «hearth_flame_N» (aparte).
#   - «cook_charcoal»: pila de troncos en cabaña. «charcoal_wood» (aparte): Godot la oscurece hasta el negro del carbón
#     según avanza la receta. «charcoal_glow» (aparte): brasas al pie de la pila.
#   - «cook_grill»: parrilla de hierro de asar, sobre cuatro patas cortas.
#   - «cook_kettle»: trébede con un cazo de cobre con tapa, para hervir agua. «steam_origin»: de donde sale el vapor.
# Vacíos sueltos: «hearth_light» (la luz), «smoke_origin» (el humo).
#
# Uso: con art/buildings/campfire.blend abierto → Alt+P. Borra y rehace «campfire».

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

# Cuadritos de la paleta (fila, columna); los mismos que el fogón del refugio.
PLANK, WOOD_END, BARK_DARK = (0, 2), (0, 1), (0, 6)
BARK, WOOD_RING = (0, 5), (0, 3)   # los del ítem de madera (`items_blockout.py`, `wood`): corteza, corte claro y anillo
STONE, STONE_LIGHT, STONE_DARK = (1, 4), (1, 3), (1, 6)
FLAME = (6, 2)
COPPER = (3, 1)
IRON, IRON_DARK = (5, 2), (5, 4)
POT_IRON = (5, 7)

ROOT = "campfire"
RING_R = 0.355         # radio del anillo de piedras (antes del escalado)
SCALE = 1.1            # toda la hoguera algo más grande: casi toda su casilla (César), con el anillo a unos 0,49 m del centro
STONE_GROW = 1.2       # piedras más grandes (César)
STONE_COUNT = 16   # con las piedras más grandes y el anillo más ancho, 14 dejaban huecos
TRIVET_Z = 0.30
GRILL_Z = 0.24


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load(SURFACE, check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-450, 150)
    tex.image = img
    tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage"); stex.location = (-450, -150)
    stex.image = surface
    stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor"); sep.location = (-200, -150)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def paint(bm, color, faces=None):
    # Pone el cuadrito `color` a las caras (todas, o las de `faces`) en la capa «UVMap» (la crea si no existe).
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f in (bm.faces if faces is None else faces):
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    return bm


def log(p0, p1, r):
    # Tronco como el ítem de madera (sesión 57, César): hexagonal, corteza por los lados, corte claro en los extremos con su
    # anillo. Devuelve la bmesh ya con sus UV.
    p0, p1 = Vector(p0), Vector(p1)
    axis = (p1 - p0).normalized()
    bm = rod(p0, p1, r, 6)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r * 0.12, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    bm.normal_update()
    ends = [f for f in bm.faces if abs(f.normal.dot(axis)) > 0.95]
    paint(bm, BARK)
    paint(bm, WOOD_END, ends)
    rot = axis.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for at, sign in ((p0, -1.0), (p1, 1.0)):
        ring = prism(6, r * 0.42, r * 0.42, 0.0, 0.004)
        place(ring, at, rot @ (Matrix.Rotation(math.pi, 4, "X") if sign < 0 else Matrix.Identity(4)))
        paint(ring, WOOD_RING)
        mesh = bpy.data.meshes.new("_tmp")
        ring.to_mesh(mesh)
        ring.free()
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    return bm


def finish(name, bm, color, parent, material, bevel: float = 0.0):
    # Cantos suavizados siempre que quede bien (D-443): bisel de un segmento y sombreado suave.
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    if color is not None:
        paint(bm, color)   # sin color: la bmesh ya trae sus UV (los troncos, con corteza y cortes)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(40))
    return obj


def prism(sides, r0, r1, z0, z1, angle=0.0, bottom_face=True):
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        bottom.append(bm.verts.new((r0 * math.cos(a), r0 * math.sin(a), z0)))
        top.append(bm.verts.new((r1 * math.cos(a), r1 * math.sin(a), z1)))
    if bottom_face:
        bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def place(bm, location=(0, 0, 0), rotation=None):
    m = Matrix.Translation(Vector(location))
    if rotation is not None:
        m = m @ rotation
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def rod(p0, p1, r, sides=8):
    # Barra redonda de p0 a p1 (troncos, hierros): cilindro de `sides` lados.
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = prism(sides, r, r, 0.0, d.length)
    rot = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    return place(bm, p0, rot)


def merged(parts):
    bm = bmesh.new()
    for part in parts:
        mesh = bpy.data.meshes.new("_tmp")
        part.to_mesh(mesh)
        part.free()
        bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    return bm


def lathe(profile, sides, bottom=True):
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides), z)) for k in range(sides)])
    if bottom:
        bm.faces.new(list(reversed(rings[0])))
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((a[k], a[j], b[j], b[k]))
    if profile[-1][0] > 0.0005:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def empty(name, parent, location):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.15
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


def clear():
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for o in [old] + list(old.children_recursive):
            bpy.data.objects.remove(o, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


# --- Base común: ceniza y anillo de piedras ---

def build_base(root, mat, rng):
    finish("ash", prism(12, RING_R - 0.03, RING_R - 0.05, 0.0, 0.016), STONE_DARK, root, mat)
    colors = (STONE, STONE_LIGHT, STONE_DARK, STONE)
    sizes = [STONE_GROW * (0.085 if k % 3 == 0 else (0.065 if k % 3 == 1 else 0.075)) for k in range(STONE_COUNT)]
    parts_by_color = {}
    for k in range(STONE_COUNT):
        a = 2 * math.pi * k / STONE_COUNT + rng.uniform(-0.05, 0.05)
        r = sizes[k] * rng.uniform(0.92, 1.08)
        h = r * rng.uniform(1.0, 1.3)
        stone = prism(6, r, r * 0.7, 0.0, h, rng.uniform(0, math.pi))
        bmesh.ops.scale(stone, vec=(rng.uniform(0.7, 0.8), rng.uniform(1.05, 1.2), 1.0), verts=stone.verts)
        place(stone, (math.cos(a) * RING_R, math.sin(a) * RING_R, -0.012), Matrix.Rotation(a, 4, "Z"))
        bmesh.ops.bevel(stone, geom=list(stone.edges), offset=0.014, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
        parts_by_color.setdefault(colors[k % 4], []).append(stone)
    for i, (color, parts) in enumerate(parts_by_color.items()):
        finish("stones_%d" % i, merged(parts), color, root, mat)


# --- Fuego abierto ---

def build_fire(root, mat, rng):
    pivot = empty("cook_fire", root, (0.0, 0.0, 0.0))
    # Seis troncos en estrella (César: tres eran pocos) con las puntas quemadas hacia el centro, sin tocarse entre ellos ni con
    # las patas de la parrilla y del trébede (medido: entre troncos queda 1,5 cm y con las patas, más de 6 cm). Los ángulos
    # evitan los de las patas (parrilla a ±36° y ±144°; trébede a 30°, 150° y 270°).
    for k in range(6):
        a = math.radians(60 * k)
        out = Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.034))
        inner = Vector((math.cos(a) * 0.085, math.sin(a) * 0.085, 0.09))
        mid = inner.lerp(out, 0.45)
        finish("fire_log_%d" % k, log(out, mid, 0.034), None, pivot, mat)
        finish("fire_log_end_%d" % k, rod(mid, inner, 0.03, 6), BARK_DARK, pivot, mat, 0.004)
    parts = []
    for k in range(9):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0.02, 0.14)
        r = rng.uniform(0.022, 0.036)
        parts.append(place(prism(5, r, r * 0.6, 0.0, rng.uniform(0.014, 0.028), rng.uniform(0, 3)), (math.cos(a) * d, math.sin(a) * d, 0.012)))
    finish("hearth_embers", merged(parts), BARK_DARK, root, mat)
    for k, (dx, dy, r, h) in enumerate(((0.0, 0.0, 0.05, 0.24), (0.055, 0.03, 0.04, 0.17), (-0.045, 0.035, 0.038, 0.15),
                                       (0.01, -0.055, 0.036, 0.14))):
        flame = prism(6, r, 0.0, 0.0, h, k * 0.5)
        bmesh.ops.remove_doubles(flame, verts=flame.verts, dist=0.0005)
        obj = finish("hearth_flame_%d" % k, flame, FLAME, root, mat)
        obj.location = (dx, dy, 0.07)


# --- Carbón: pila de troncos que se va oscureciendo (sesión 57, César: sin tapar con tierra, que no se entendía) ---
# Troncos en cabaña (de pie, apoyados en el centro) sobre dos troncos tumbados. Toda la madera es «charcoal_wood» (aparte):
# Godot la oscurece hasta el negro del carbón según avanza la receta. «charcoal_glow» (aparte): brasas al pie de la pila.

def build_charcoal(root, mat, rng):
    pivot = empty("cook_charcoal", root, (0.0, 0.0, 0.0))
    parts = []
    # Dos troncos cortos tumbados en paralelo, dentro de la cabaña (cruzados, el de arriba atravesaba los de pie; medido
    # para que ningún tronco toque a otro por abajo).
    d = Vector((math.cos(0.3), math.sin(0.3), 0.0))
    n = Vector((-d.y, d.x, 0.0))
    for side in (-1, 1):
        c = n * 0.06 * side + Vector((0.0, 0.0, 0.05))
        parts.append(log(c - d * 0.08, c + d * 0.08, 0.05))
    # Cabaña: troncos de pie apoyados en lo alto.
    count = 6
    for k in range(count):
        a = 2 * math.pi * k / count + rng.uniform(-0.12, 0.12)
        foot = Vector((math.cos(a) * 0.24, math.sin(a) * 0.24, 0.0))
        top = Vector((math.cos(a + 0.5) * 0.045, math.sin(a + 0.5) * 0.045, rng.uniform(0.32, 0.38)))
        parts.append(log(foot, top, rng.uniform(0.042, 0.05)))
    finish("charcoal_wood", merged(parts), None, pivot, mat)
    # Brasas al pie, entre los troncos.
    glow = []
    for k in range(6):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0.03, 0.13)
        r = rng.uniform(0.022, 0.034)
        glow.append(place(prism(5, r, r * 0.6, 0.0, rng.uniform(0.014, 0.026), rng.uniform(0, 3)), (math.cos(a) * d, math.sin(a) * d, 0.012)))
    finish("charcoal_glow", merged(glow), BARK_DARK, root, mat)


# --- Parrilla de asar ---

def build_grill(root, mat):
    pivot = empty("cook_grill", root, (0.0, 0.0, 0.0))
    parts = []
    hx, hy = 0.22, 0.16
    # Marco y barras.
    corners = [Vector((-hx, -hy, GRILL_Z)), Vector((hx, -hy, GRILL_Z)), Vector((hx, hy, GRILL_Z)), Vector((-hx, hy, GRILL_Z))]
    for k in range(4):
        parts.append(rod(corners[k], corners[(k + 1) % 4], 0.012, 8))
    for k in range(1, 7):
        x = -hx + 2 * hx * k / 7
        parts.append(rod((x, -hy, GRILL_Z), (x, hy, GRILL_Z), 0.007, 6))
    # Patas abiertas que se apoyan fuera del fuego, sobre la ceniza.
    for c in corners:
        foot = Vector((c.x * 1.25, c.y * 1.3, 0.0))
        parts.append(rod(foot, c, 0.011, 8))
    # Asa a cada lado.
    for s in (-1, 1):
        a0 = Vector((s * hx, -0.05, GRILL_Z))
        a1 = Vector((s * (hx + 0.06), -0.04, GRILL_Z + 0.03))
        a2 = Vector((s * (hx + 0.06), 0.04, GRILL_Z + 0.03))
        a3 = Vector((s * hx, 0.05, GRILL_Z))
        parts += [rod(a0, a1, 0.008, 6), rod(a1, a2, 0.008, 6), rod(a2, a3, 0.008, 6)]
    finish("grill_iron", merged(parts), IRON_DARK, pivot, mat)
    empty("grill_food", pivot, (0.0, 0.0, GRILL_Z + 0.01))   # donde Godot pondrá lo que se asa


# --- Trébede con cazo de cobre para hervir agua ---

def build_kettle(root, mat):
    pivot = empty("cook_kettle", root, (0.0, 0.0, 0.0))
    parts = []
    ring = [Vector((math.cos(2 * math.pi * k / 8) * 0.14, math.sin(2 * math.pi * k / 8) * 0.14, TRIVET_Z)) for k in range(8)]
    for k in range(8):
        a, b = ring[k], ring[(k + 1) % 8]
        d = (b - a).normalized()
        parts.append(rod(a - d * 0.01, b + d * 0.01, 0.011, 6))
    for k in range(3):
        a = 2 * math.pi * k / 3 + math.pi / 6
        top = Vector((math.cos(a) * 0.14, math.sin(a) * 0.14, TRIVET_Z))
        foot = Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.0))
        parts.append(rod(foot, top, 0.012, 8))
    finish("kettle_trivet", merged(parts), POT_IRON, pivot, mat)
    # Cazo de cobre: barriga redonda, cuello y borde vuelto, tapa con pomo y un pitorro.
    z = TRIVET_Z - 0.03
    body = lathe([(0.06, z), (0.11, z + 0.02), (0.135, z + 0.07), (0.13, z + 0.12), (0.1, z + 0.16), (0.105, z + 0.175)], 16)
    finish("kettle_body", body, COPPER, pivot, mat)
    lid = lathe([(0.1, z + 0.175), (0.085, z + 0.2), (0.03, z + 0.215), (0.018, z + 0.22), (0.022, z + 0.245), (0.0, z + 0.25)], 16)
    finish("kettle_lid", lid, COPPER, pivot, mat)
    spout = rod((0.11, 0.0, z + 0.08), (0.2, 0.0, z + 0.15), 0.018, 8)
    bmesh.ops.scale(spout, vec=(1.0, 1.0, 1.0), verts=spout.verts)
    finish("kettle_spout", spout, COPPER, pivot, mat, 0.004)
    # Asa de alambre por encima.
    handle = []
    steps = 8
    pts = [Vector((0.0, math.cos(math.pi * i / steps) * 0.11, z + 0.17 + math.sin(math.pi * i / steps) * 0.1)) for i in range(steps + 1)]
    for a, b in zip(pts, pts[1:]):
        handle.append(rod(a, b, 0.006, 6))
    finish("kettle_handle", merged(handle), IRON_DARK, pivot, mat)
    empty("steam_origin", pivot, (0.2, 0.0, z + 0.16))


def build():
    clear()
    rng = random.Random(57)
    mat = get_material()
    root = empty(ROOT, None, (0.0, 0.0, 0.0))
    root.empty_display_size = 0.5
    root.scale = (SCALE, SCALE, SCALE)
    build_base(root, mat, rng)
    build_fire(root, mat, rng)
    build_charcoal(root, mat, rng)
    build_grill(root, mat)
    build_kettle(root, mat)
    empty("hearth_light", root, (0.0, 0.0, 0.25))
    empty("smoke_origin", root, (0.0, 0.0, 0.4))
    n = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children_recursive if c.type == "MESH")
    print("hoguera: %d triángulos en total (todas las variantes)" % n)
    for name in ("cook_fire", "cook_charcoal", "cook_grill", "cook_kettle"):
        piv = bpy.data.objects[name]
        m = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in piv.children_recursive if c.type == "MESH")
        print("  %s: %d" % (name, m))


# Desde Blender (Alt+P) se construye; el refugio carga este archivo con otro nombre solo para usar sus piezas.
if __name__ == "__main__":
    build()
