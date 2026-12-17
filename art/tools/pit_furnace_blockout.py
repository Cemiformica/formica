# Horno de pozo (sesión 57, César): 1 × 1 casilla, sin energía. Funde cobre a mano: Mira aviva las brasas con la
# sopladora. Como los hornos de cobre de la Edad del Bronce: una cubeta de arcilla metida en un anillo de piedras, con la
# boca abierta arriba y una tobera (el tubo por donde entraba el aire) abajo, al sur.
#
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella a ras de suelo, todo dentro de x, y ∈ [−0,5, 0,5].
#
# Nodos para Godot:
#   - «pit_embers»: brasas de la boca de arriba (una malla). Godot les da su color según el calor del horno
#     (`PlacedBuilding.heat`): rojo oscuro en frío, naranja tibio, amarillo claro en su punto.
#   - «smoke_origin»: el humo, sobre la boca.
#   - «tuyere_mouth»: la boca de la tobera (adonde se sopla; también de donde salen las chispas).
#
# Uso: con art/buildings/pit_furnace.blend abierto → Alt+P. Borra y rehace «pit_furnace». Las piezas comunes (finish,
# prism, lathe, rod…) salen de campfire_blockout.py.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

_path = bpy.path.abspath("//../tools/campfire_blockout.py")
_cf = {"__name__": "campfire_for_pit"}
exec(compile(open(_path, encoding="utf8").read(), _path, "exec"), _cf)
finish, prism, lathe, rod, merged, empty, place, get_material = (_cf[n] for n in (
    "finish", "prism", "lathe", "rod", "merged", "empty", "place", "get_material"))

ROOT = "pit_furnace"
STONE, STONE_LIGHT, STONE_DARK = (1, 4), (1, 3), (1, 6)
CLAY, CLAY_DARK, CLAY_DEEP = (4, 2), (4, 3), (4, 4)
MOUTH = (5, 6)          # fondo oscuro de los huecos
CHARCOAL = (5, 7)       # carbón: el gris más oscuro
EMBER = (6, 3)          # brasa (Godot le cambia el color)

SHELL_H = 0.54          # alto de la cubeta de arcilla (más achaparrada, César)
TUYERE_Z = 0.15         # altura del eje de la tobera
COIL = 0.08             # alto de cada rodete de arcilla (relieve suave de alfarería hecha a mano; la carbonera, igual)
RIDGE = 0.006           # cuánto sobresale el lomo de cada rodete
WIDE = 1.24             # sesión 57 (César): más ancha, que ocupe casi toda su casilla, como la hoguera
SOOT = (4, 7)           # arcilla ahumada (manchas, la boca y la tobera)


def clear():
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for o in [old] + list(old.children_recursive):
            bpy.data.objects.remove(o, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


SHELL_PROFILE = [(0.33, 0.0), (0.34, 0.12), (0.32, 0.3), (0.27, 0.48), (0.22, 0.58), (0.215, 0.62)]


def shell_radius(zz):
    # Radio de fuera de la cubeta (sin rodetes ni abolladuras) a la altura zz.
    k = SHELL_H / 0.62
    pts = [(r * WIDE, z * k) for r, z in SHELL_PROFILE]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if z0 <= zz <= z1:
            return r0 + (r1 - r0) * (zz - z0) / (z1 - z0)
    return pts[-1][0]


def shell(rng):
    # Cubeta de arcilla hueca, hecha de rodetes (César: la arcilla lisa parecía plástico): por fuera se estrecha hacia
    # arriba con un relieve suave en cada rodete; arriba, un reborde vuelto; por dentro, el pozo. Los colores van por caras:
    # arcilla con manchas más oscuras y ahumada cerca de la boca y alrededor de la tobera.
    k = SHELL_H / 0.62
    base = [(0.33 * WIDE, 0.0), (0.34 * WIDE, 0.12), (0.32 * WIDE, 0.3), (0.27 * WIDE, 0.48), (0.22 * WIDE, 0.58), (0.215 * WIDE, 0.62)]
    outer = []
    z = 0.0
    radius_at = shell_radius
    while z < SHELL_H - 1e-6:
        outer.append((radius_at(z), z))
        mid = min(z + COIL * 0.5, SHELL_H)
        outer.append((radius_at(mid) + RIDGE, mid))   # el lomo del rodete
        z = min(z + COIL, SHELL_H)
    outer.append((radius_at(SHELL_H), SHELL_H))
    lip = [(0.235 * WIDE, SHELL_H + 0.015), (0.22 * WIDE, SHELL_H + 0.04), (0.17 * WIDE, SHELL_H + 0.035)]
    inner = [(0.16 * WIDE, SHELL_H - 0.01), (0.18 * WIDE, SHELL_H - 0.12), (0.19 * WIDE, SHELL_H - 0.22), (0.12 * WIDE, SHELL_H - 0.26)]
    profile = outer + lip + inner
    bm = bmesh.new()
    sides = 20
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), zz)) for i in range(sides)]
             for r, zz in profile]
    faces_by_ring = []
    bm.faces.new(list(reversed(rings[0])))
    for a, b in zip(rings, rings[1:]):
        row = []
        for i in range(sides):
            j = (i + 1) % sides
            row.append(bm.faces.new((a[i], a[j], b[j], b[i])))
        faces_by_ring.append(row)
    bm.faces.new(rings[-1])   # fondo del pozo
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:   # abolladuras suaves, a mano
        ang = math.atan2(v.co.y, v.co.x)
        f = 1.0 + 0.025 * math.sin(ang * 3 + 0.7) + 0.015 * math.sin(ang * 5 + v.co.z * 11)
        v.co.x *= f
        v.co.y *= f
    uv = bm.loops.layers.uv.new("UVMap")
    tuyere_dir = -math.pi / 2
    for face in bm.faces:
        c = face.calc_center_median()
        ang = math.atan2(c.y, c.x)
        color = CLAY
        top = (c.z - SHELL_H * 0.55) / (SHELL_H * 0.45)   # 0 a media altura, 1 en la boca
        near_tuyere = abs(math.atan2(math.sin(ang - tuyere_dir), math.cos(ang - tuyere_dir))) < 0.6 and c.z < SHELL_H * 0.5
        # Hollín: la boca y los dos últimos rodetes (con el borde irregular), y una mancha alrededor de la tobera.
        wobble = 0.5 * math.sin(ang * 5 + 1.1) + 0.3 * math.sin(ang * 9)
        if c.z > SHELL_H - 0.005 or top > 0.62 + 0.12 * wobble:
            color = SOOT
        elif top > 0.38 + 0.12 * wobble or (near_tuyere and c.z > TUYERE_Z - 0.05 and c.z < TUYERE_Z + 0.09):
            color = CLAY_DARK
        for loop in face.loops:
            loop[uv].uv = _cf["swatch_uv"](*color)
    return bm


def tube(p0, p1, r_out, r_in, sides, outer_color, inner_color):
    # Tubo hueco de p0 (cerrado, dentro de la cubeta) a p1 (abierto): pared de fuera, canto de la boca y pared de dentro.
    p0, p1 = Vector(p0), Vector(p1)
    axis = (p1 - p0)
    length = axis.length
    bm = bmesh.new()
    rows = []
    for r, z in ((r_out, 0.0), (r_out, length), (r_in, length), (r_in, 0.02)):
        rows.append([bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z)) for i in range(sides)])
    uv = bm.loops.layers.uv.new("UVMap")
    def face(verts, color):
        f = bm.faces.new(verts)
        for loop in f.loops:
            loop[uv].uv = _cf["swatch_uv"](*color)
    face(list(reversed(rows[0])), outer_color)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(sides):
            j = (i + 1) % sides
            face((a[i], a[j], b[j], b[i]), outer_color if k < 2 else inner_color)
    face(rows[-1], inner_color)   # fondo del tubo
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rot = axis.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def snout(p0, p1, sides, rng):
    # Tobera como morro de arcilla (sesión 57, César: el tubo parecía una tubería). Nace ancha de la pared de la cubeta y
    # se estrecha hacia la punta, con la sección algo ovalada, un rodete suave a media altura, abolladuras a mano y la
    # boca con el borde vuelto y engrosado. Por fuera: arcilla, más oscura hacia la punta y ahumada en la boca; dentro, hueco
    # oscuro hasta el fondo.
    p0, p1 = Vector(p0), Vector(p1)
    axis = p1 - p0
    length = axis.length
    outer = []
    for t in (0.0, 0.25, 0.45, 0.6, 0.75, 0.88):
        r = 0.105 + (0.05 - 0.105) * (t ** 0.6)   # muy ancha en la raíz: se funde con la pared
        if abs(t - 0.6) < 0.01:
            r += 0.006   # lomo del rodete
        outer.append((r, t * length))
    rim = [(0.057, 0.95 * length), (0.053, length), (0.036, length + 0.006)]
    inner = [(0.026, length - 0.006), (0.026, length - 0.035)]   # hueco corto con el fondo negro, como la carbonera
    profile = outer + rim + inner
    bm = bmesh.new()
    rows = []
    for r, z in profile:
        row = []
        for i in range(sides):
            ang = 2 * math.pi * i / sides
            f = 1.0 + 0.05 * math.sin(ang * 3 + z * 20) + rng.uniform(-0.02, 0.02) * (1 if r > 0.05 else 0)
            # Boca torcida, a mano: el borde de abajo sale algo más que el de arriba, como un pico.
            lean = 0.012 * math.sin(ang) if z > 0.9 * length else 0.0
            row.append(bm.verts.new((r * f * 1.15 * math.cos(ang), r * f * 0.9 * math.sin(ang), z - lean)))
        rows.append(row)
    uv = bm.loops.layers.uv.new("UVMap")
    n_out = len(outer)
    def face(verts, color):
        f = bm.faces.new(verts)
        for loop in f.loops:
            loop[uv].uv = _cf["swatch_uv"](*color)
    face(list(reversed(rows[0])), CLAY)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        z_mid = (profile[k][1] + profile[k + 1][1]) * 0.5 / length
        if k >= n_out + 2:
            color = MOUTH
        elif z_mid > 0.8 or k >= n_out - 1:
            color = SOOT
        elif z_mid > 0.4:
            color = CLAY_DARK
        else:
            color = CLAY
        for i in range(sides):
            j = (i + 1) % sides
            face((a[i], a[j], b[j], b[i]), color)
    face(rows[-1], MOUTH)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # El eje local Y del morro apunta hacia arriba, para que el óvalo quede ancho y achatado.
    rot = axis.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def charcoal_bed(rng):
    # Lecho de carbón que llena la boca de arriba (César: el fondo liso se veía entre las brasas). Un disco abombado y
    # lleno de bultos, del color del carbón, que se arrima a la pared de dentro.
    bm = bmesh.new()
    rings, sides, radius = 4, 18, 0.215
    center = bm.verts.new((0.0, 0.0, SHELL_H - 0.02))
    rows = []
    for k in range(1, rings + 1):
        rr = radius * k / rings
        z = SHELL_H - 0.02 - 0.045 * (k / rings) ** 2
        rows.append([bm.verts.new((rr * math.cos(2 * math.pi * i / sides), rr * math.sin(2 * math.pi * i / sides),
                                   z + (rng.uniform(-0.012, 0.012) if k < rings else -0.01))) for i in range(sides)])
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((center, rows[0][i], rows[0][j]))
    for a, b in zip(rows, rows[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return bm


def build():
    clear()
    rng = random.Random(57)
    mat = get_material()
    root = empty(ROOT, None, (0.0, 0.0, 0.0))
    root.empty_display_size = 0.5
    # Cubeta de arcilla.
    finish("clay_shell", shell(rng), None, root, mat)
    # Anillo de piedras redondeadas en dos hiladas, apoyadas contra la cubeta (la de abajo, más grande). Al sur se deja hueco
    # para la tobera.
    # Revestimiento de piedra (sesión 57, César: que la parte de abajo quede forrada con dos hiladas, una sobre otra, sin
    # piedras flotando ni clavadas). Cada hilada tiene un alto fijo: la de abajo apoya en el suelo y la de arriba, justo en
    # su cara de arriba; las piedras de una hilada se tocan de lado y la de arriba va desplazada media piedra, como un muro.
    # Por dentro se arriman a la cubeta (1 cm metidas en la arcilla). Al sur dejan el hueco de la tobera.
    colors = (STONE, STONE_LIGHT, STONE_DARK, STONE)
    parts_by_color = {}
    DEPTH = 0.075
    for course, (count, z0, h) in enumerate(((14, 0.0, 0.13), (13, 0.13, 0.11))):
        r_in = shell_radius(z0 + h * 0.5) - 0.02
        r_mid = r_in + DEPTH * 0.5
        step = 2 * math.pi / count
        for k in range(count):
            a = step * (k + 0.5 * course) - math.pi / 2 + step * 0.5
            gap = abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2)))
            if gap < step * 0.5 + 0.12:
                continue   # hueco de la tobera, al sur
            width = 2 * r_mid * math.sin(step / 2) * 0.99
            stone = bmesh.new()
            bmesh.ops.create_cube(stone, size=1.0)
            bmesh.ops.scale(stone, vec=(DEPTH, width, h), verts=stone.verts)
            bmesh.ops.translate(stone, vec=(r_mid, 0.0, z0 + h * 0.5), verts=stone.verts)
            # La cara de fuera, un poco abombada y más estrecha arriba, para que parezca piedra y no ladrillo.
            for v in stone.verts:
                if v.co.x > r_mid:
                    v.co.x += rng.uniform(0.0, 0.012)
                    if v.co.z > z0 + h * 0.5:
                        v.co.x -= 0.012
            bmesh.ops.bevel(stone, geom=list(stone.edges), offset=0.018, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
            bmesh.ops.rotate(stone, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"), verts=stone.verts)
            parts_by_color.setdefault(colors[(k * 3 + course) % 4], []).append(stone)
    for i, (color, parts) in enumerate(parts_by_color.items()):
        finish("stones_%d" % i, merged(parts), color, root, mat)
    # Tobera de arcilla al sur: un morro que sale de la cubeta, algo inclinado hacia dentro, hueco con el fondo negro.
    tip = Vector((0.0, -0.5, TUYERE_Z + 0.025))
    root_pt = Vector((0.0, -0.3, TUYERE_Z - 0.01))
    finish("tuyere", snout(root_pt, tip, 16, rng), None, root, mat)
    mouth = empty("tuyere_mouth", root, tuple(tip))
    # Brasas de la boca de arriba, sobre el lecho de carbón, en una malla para Godot.
    glow = []
    finish("charcoal_bed", charcoal_bed(rng), CHARCOAL, root, mat)
    for k in range(34):
        a = rng.uniform(0, 2 * math.pi)
        d = 0.19 * math.sqrt(rng.uniform(0.0, 1.0))   # repartidas por toda la boca
        r = rng.uniform(0.024, 0.036)
        piece = bmesh.new()
        verts = bmesh.ops.create_icosphere(piece, subdivisions=1, radius=r)["verts"]
        for v in verts:
            v.co *= 1.0 + rng.uniform(-0.18, 0.18)
            v.co.z *= 0.75
        # Boca llena de brasas sobre el lecho de carbón, más altas en el centro: se ve desde los ojos de Mira (César).
        place(piece, (math.cos(a) * d, math.sin(a) * d, SHELL_H - 0.055 + 0.045 * (1.0 - (d / 0.19) ** 2) + rng.uniform(-0.008, 0.008)))
        glow.append(piece)
    finish("pit_embers", merged(glow), EMBER, root, mat)
    # Trozos de carbón entre las brasas (oscuros, facetados).
    coal = []
    for k in range(14):
        a = rng.uniform(0, 2 * math.pi)
        d = rng.uniform(0.03, 0.19)
        piece = prism(5, rng.uniform(0.025, 0.035), rng.uniform(0.015, 0.025), 0.0, rng.uniform(0.03, 0.05), rng.uniform(0, 3))
        place(piece, (math.cos(a) * d, math.sin(a) * d, SHELL_H - 0.06 + 0.04 * (1.0 - (d / 0.19) ** 2)), Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X"))
        coal.append(piece)
    finish("charcoal_bits", merged(coal), CHARCOAL, root, mat)
    empty("smoke_origin", root, (0.0, 0.0, SHELL_H + 0.08))
    n = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children_recursive if c.type == "MESH")
    print("horno de pozo: %d triángulos" % n)


if __name__ == "__main__":
    build()
