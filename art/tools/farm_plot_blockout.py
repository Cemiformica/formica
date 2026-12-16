# Parcela de cultivo (sesión 32, César: como en Solarpunk). 1×1: un bancal bajo donde se plantan bellotas, piñas y
# semillas de esparto para hacer granjas en cualquier sitio construible: cuatro troncos tumbados en el suelo, que se
# cruzan en las esquinas como en una cabaña de troncos, y dentro la tierra removida en caballones (César: a ras de suelo,
# como si pusieras los troncos y movieras la tierra de dentro). Las vetas de los troncos imitan la corteza de los árboles
# (surcos oscuros a ras, ondulados y a trozos, y algún nudo), sin relieve.
# Convenciones: norte = +Y, este = +X, origen en el centro de la casilla a ras de suelo, todo dentro de x, y ∈ [−0,5, 0,5].
# Sin puertos. Lo plantado se apoya en la tierra, a SOIL_TOP (lo mismo que `BuildingData.plant_height` en Godot).
#
# Unión con las parcelas vecinas (sesión 32, César; la misma mecánica servirá para paredes, muros, ventanas, escaleras y
# tejados): ocupa la casilla entera. La tierra y los caballones van siempre de borde a borde, así que dos parcelas juntas
# forman un bancal continuo. Lo que cambia según los vecinos va bajo vacíos con nombre fijo, que Godot enseña u oculta:
#   - join_side_n / _e / _s / _w: el tronco de ese lado, entre las diagonales de sus dos esquinas, con los extremos
#     cortados a inglete (45°); solo si el lado está cerrado (no hay parcela al lado). En una esquina de fuera, los dos
#     troncos encajan por el corte, como un marco (César: que no se atraviesen, como las esquinas de las cintas).
#   - join_stub_<esquina><lado> (p. ej. join_stub_nee: esquina ne, tronco del lado e): el trozo de ese tronco que va de la
#     diagonal de la esquina hasta el borde de la casilla, con el corte contrario. Se ve si el tronco sigue hacia la
#     parcela de al lado (su lado cerrado y el otro lado de la esquina abierto) o en una esquina de dentro (los dos lados
#     abiertos y sin parcela en la diagonal: ahí se encuentran, a inglete, los troncos de las dos vecinas).
#   - join_open_n / _e / _s / _w: la franja de tierra entre el tronco y el borde; solo si el lado está abierto (si no, el
#     tronco la taparía a medias y asomaría por fuera).
#   - join_fill_ne / _se / _sw / _nw: la esquinita de tierra; solo si sus dos lados están abiertos.
# El centro de la tierra (hasta el eje de los troncos) se ve siempre.
#
# Uso: con art/buildings/farm_plot.blend abierto, Editor de texto → abrir → Alt+P. Borra y rehace «farm_plot».
# Exportar: export_hierarchy("farm_plot", "//../../assets/models/buildings/farm_plot.glb") (export_glb.py).
# Dónde tocar: las medidas de arriba; cada pieza dice su color como (fila, columna).

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

# Colores (fila, columna) de palette.png, los mismos que la barandilla.
BARK, BARK_DARK, PLANK_GRAIN = (0, 5), (0, 6), (0, 4)
CLAY = (4, 2)
KNOT_RING = (0, 3)
SOIL_RIDGE, SOIL_RIDGE_DARK, SOIL_FURROW = (4, 7), (4, 6), (0, 7)   # tierra labrada: caballón y surco, más oscuros que la madera

ROOT = "farm_plot"
LOG_RADIUS = 0.09      # radio (al vértice) de los troncos, hexagonales (César: más gruesos y la parcela más alta)
STAKE_AT = 0.5 - LOG_RADIUS * 0.866   # eje de los troncos: su cara de fuera, justo en el borde de la casilla; también
                                      # donde se corta la tierra
LOG_Z = LOG_RADIUS * 0.8   # eje de los troncos: apoyados en el suelo, algo hundidos (lo alto, a 0,162 m)
GROOVES = 7            # surcos por metro de tronco (cada uno, varios trozos que ondulan)
GROOVE_WIDTH = 0.0035   # medio ancho: líneas finas, como los surcos de los árboles
KNOTS = 1              # nudos por tronco
SOIL_HALF = 0.5        # la tierra, de borde a borde (bajo los troncos)
SOIL_TOP = 0.14        # donde se apoya lo plantado (lo alto de los caballones; `plant_height` en Godot)
FURROW_Z = 0.075       # fondo de los surcos
FURROWS = 4
# Reborde de tierra apoyado en cada tronco (sesión 53, César: «la tierra parece que se mete en los troncos»): perfil desde
# dentro del tronco hasta el surco, (distancia al eje del tronco, fracción de la altura), y cuántos cortes a lo largo.
BANK_PROFILE = [(0.03, 1.1), (0.095, 1.0), (0.13, 0.82), (0.16, 0.5), (0.185, 0.18), (0.2, 0.0)]
BANK_STEPS = 24
BANK_END = 0.08        # en los troncos del este y el oeste, el reborde baja al surco en sus últimos BANK_END m (esquinas
BANK_END_LEVEL = 0.2   # interiores: la parcela de al lado puede no tener tronco ahí); alto que le queda justo en el borde
BANK_LOW, BANK_HIGH = 0.74, 1.04  # alto del reborde entre surcos y sobre un caballón (fracción de lo que sube el caballón)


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


def finish(name, bm, color, parent, material, bevel: float = 0.0, smooth: bool = True):
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


def prism(sides, r0, r1, z0, z1, angle=0.0):
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        bottom.append(bm.verts.new((r0 * math.cos(a), r0 * math.sin(a), z0)))
        top.append(bm.verts.new((r1 * math.cos(a), r1 * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def empty(name, parent, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.2
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


# --- Piezas ---

SIDES = {"s": 0, "e": 1, "n": 2, "w": 3}                       # giro de 90° en Z (antihorario) desde el lado sur
CORNERS = {"ne": (1, 1), "se": (1, -1), "sw": (-1, -1), "nw": (-1, 1)}


def clip(bm, keep_point, plane_co, plane_no):
    # Corta la malla por el plano y se queda con el lado de `keep_point`; tapa el corte.
    side = (Vector(keep_point) - Vector(plane_co)).dot(Vector(plane_no))
    result = bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=plane_co,
                                    plane_no=plane_no, clear_outer=side < 0, clear_inner=side > 0)
    cut = [e for e in result["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    if cut:
        bmesh.ops.holes_fill(bm, edges=cut)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def log_mesh(x0: float, x1: float):
    # Tronco hexagonal tumbado a lo largo de X, de x0 a x1, en el lado sur (y = −STAKE_AT), apoyado en el suelo.
    bm = prism(6, LOG_RADIUS, LOG_RADIUS, x0, x1, 0.0)
    # Bisel solo en las aristas a lo largo (las de los extremos se cortan después): así los cortes a inglete quedan
    # planos y las uniones entre trozos no se notan.
    long_edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 0.01]
    bmesh.ops.bevel(bm, geom=long_edges, offset=0.008, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.0, -STAKE_AT, LOG_Z)) @ Matrix.Rotation(math.radians(90), 4, "Y"),
                        verts=bm.verts)
    return bm


def grain(x0: float, x1: float, rng):
    # Vetas del tronco del lado sur entre x0 y x1: surcos a ras en las caras de arriba y de fuera, ondulados y a trozos,
    # y algún nudo. Devuelve (surcos, aros de los nudos).
    place = Matrix.Translation((0.0, -STAKE_AT, LOG_Z)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    apothem = LOG_RADIUS * math.cos(math.radians(30)) + 0.0006   # un pelo por fuera de la cara: se ve, sin relieve
    side = LOG_RADIUS * 0.5
    marks, rings = bmesh.new(), bmesh.new()
    length = x1 - x0
    for g in range(max(1, round(GROOVES * length))):
        face_angle = math.radians(30 + 60 * rng.choice((2, 3, 4)))   # caras de arriba (150°, 210°) y la de fuera (270°)
        along = x0 + rng.uniform(0.0, length * 0.3)
        lateral = rng.uniform(-side * 0.5, side * 0.5)
        while along < x1 - 0.06:
            piece = min(rng.uniform(0.08, 0.2), x1 - along)
            drift = rng.uniform(-side * 0.25, side * 0.25)
            lateral = max(-side * 0.7, min(side * 0.7, lateral + drift))
            quad = [marks.verts.new(Matrix.Rotation(face_angle, 3, "Z") @ Vector(p)) for p in (
                (apothem, lateral - GROOVE_WIDTH, along), (apothem, lateral + GROOVE_WIDTH, along),
                (apothem, lateral + drift + GROOVE_WIDTH, along + piece), (apothem, lateral + drift - GROOVE_WIDTH, along + piece))]
            marks.faces.new(quad)
            along += piece + rng.uniform(0.03, 0.09)
    for k in range(KNOTS if length > 0.5 else 0):
        face_angle = math.radians(30 + 60 * rng.choice((2, 3, 4)))
        along = rng.uniform(x0 + 0.15, x1 - 0.15)
        for radius, target, lift in ((0.028, rings, 0.0), (0.019, marks, 0.0003)):   # aro claro y, encima, centro oscuro
            disc = [target.verts.new(Matrix.Rotation(face_angle, 3, "Z") @ Vector(
                (apothem + lift, radius * math.cos(t) * 0.8, along + radius * math.sin(t))))
                for t in [math.tau * i / 7 for i in range(7)]]
            target.faces.new(disc)
    for bm in (marks, rings):
        bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
    return marks, rings


def turned(bm, turn: int):
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(90 * turn), 4, "Z"), verts=bm.verts)
    return bm


CCW_CORNERS = ["se", "ne", "nw", "sw"]   # las esquinas en el orden en que gira el lado sur (sur → este → norte → oeste)


def ridge_factor(y: float) -> float:
    # Lo alto del caballón (0 en el surco, 1 en la cresta) a esa coordenada, con la sección de `soil` (cresta a 0,3 de 1).
    step = SOIL_HALF * 2.0 / FURROWS
    t = ((y + SOIL_HALF) / step) % 1.0 - 0.5   # -0,5 … 0,5 dentro del caballón
    return max(0.0, math.cos(math.pi * t)) ** 1.5


def bank_mesh(across_ridges: bool):
    # Reborde a lo largo de X junto al tronco del sur (se gira como los troncos). Si los caballones llegan de frente
    # (`across_ridges`, troncos del este y el oeste), su alto sube y baja con ellos; si no, es parejo.
    rise = SOIL_TOP - FURROW_Z
    bm = bmesh.new()
    rows = []
    for k in range(BANK_STEPS + 1):
        x = -SOIL_HALF + SOIL_HALF * 2.0 * k / BANK_STEPS
        level = BANK_LOW + (BANK_HIGH - BANK_LOW) * ridge_factor(x) if across_ridges else 0.8
        if across_ridges:
            t = min(1.0, (SOIL_HALF - abs(x)) / BANK_END)
            level *= BANK_END_LEVEL + (1.0 - BANK_END_LEVEL) * t * t * (3.0 - 2.0 * t)
        rows.append([bm.verts.new((x, -STAKE_AT + d, FURROW_Z - 0.002 + f * level * rise)) for d, f in BANK_PROFILE])
    for a, b in zip(rows, rows[1:]):
        for i in range(len(BANK_PROFILE) - 1):
            bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
    bm.normal_update()
    for f in bm.faces:   # que miren hacia arriba
        if f.normal.z < 0:
            f.normal_flip()
    # Tapas en los dos extremos (se ven en una esquina interior), mirando hacia fuera.
    for ring, outward in ((rows[0], -1.0), (rows[-1], 1.0)):
        bottom = bm.verts.new((ring[0].co.x, ring[0].co.y, FURROW_Z - 0.002))
        cap = bm.faces.new(ring + [bottom])
        cap.normal_update()
        if cap.normal.x * outward < 0:
            cap.normal_flip()
    return bm


def logs(root, mat):
    # El tronco de cada lado se modela en el lado sur y se gira. Sus esquinas: la del este (se) y la del oeste (sw); las
    # diagonales que las cortan pasan por el centro de la casilla y por el cruce de los ejes (±STAKE_AT, −STAKE_AT).
    rng = random.Random(11)
    a = STAKE_AT
    for name, turn in SIDES.items():
        color, groove = (BARK, BARK_DARK) if turn % 2 == 0 else (PLANK_GRAIN, BARK)
        east_corner = CCW_CORNERS[turn % 4]
        west_corner = CCW_CORNERS[(turn + 3) % 4]
        # Tronco del lado, a inglete: se queda con lo que hay entre las dos diagonales (x + y ≤ 0 y x − y ≥ 0).
        pivot = empty("join_side_" + name, root)
        middle = log_mesh(-0.6, 0.6)
        clip(middle, (0.0, -a, LOG_Z), (0.0, 0.0, 0.0), (1.0, 1.0, 0.0))
        clip(middle, (0.0, -a, LOG_Z), (0.0, 0.0, 0.0), (1.0, -1.0, 0.0))
        finish("plot_log_" + name, turned(middle, turn), color, pivot, mat)
        # Los caballones van a lo largo de X: llegan de frente a los troncos del este y el oeste (giro impar).
        finish("plot_bank_" + name, turned(bank_mesh(turn % 2 == 1), turn), SOIL_RIDGE, pivot, mat, smooth=True)
        marks, rings = grain(-a + LOG_RADIUS, a - LOG_RADIUS, rng)
        finish("plot_grain_" + name, turned(marks, turn), groove, pivot, mat, smooth=False)
        if rings.faces:
            finish("plot_knot_" + name, turned(rings, turn), KNOT_RING, pivot, mat, smooth=False)
        else:
            rings.free()
        # Trozos de esquina: de la diagonal al borde de la casilla, con el corte contrario.
        for corner, sign in ((east_corner, 1.0), (west_corner, -1.0)):
            stub_pivot = empty("join_stub_%s%s" % (corner, name), root)
            stub = log_mesh(-0.5, 0.5)
            clip(stub, (sign * 0.5, -a, LOG_Z), (0.0, 0.0, 0.0), (1.0, sign, 0.0))
            finish("plot_stub_%s%s" % (corner, name), turned(stub, turn), color, stub_pivot, mat)


def region_of(x: float, y: float) -> str:
    # Trozo de la tierra donde cae un punto: "" el centro, "n"/"e"/"s"/"w" una franja de borde y "ne"… una esquinita.
    ry = "n" if y > STAKE_AT else ("s" if y < -STAKE_AT else "")
    rx = "e" if x > STAKE_AT else ("w" if x < -STAKE_AT else "")
    return ry + rx


def split(bm) -> dict:
    # Corta la malla por los ejes de los troncos (x, y = ±STAKE_AT) y la reparte en sus 9 trozos.
    for co, no in (((STAKE_AT, 0, 0), (1, 0, 0)), ((-STAKE_AT, 0, 0), (1, 0, 0)), ((0, STAKE_AT, 0), (0, 1, 0)),
                   ((0, -STAKE_AT, 0), (0, 1, 0))):
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=no)
    parts = {}
    for key in {region_of(f.calc_center_median().x, f.calc_center_median().y) for f in bm.faces}:
        part = bm.copy()
        bmesh.ops.delete(part, geom=[f for f in part.faces if region_of(f.calc_center_median().x, f.calc_center_median().y) != key],
                         context="FACES")
        parts[key] = part
    bm.free()
    return parts


def soil_piece(name, bm, color, root, pivots, mat, smooth):
    # Cada trozo bajo su vacío: el centro bajo la raíz; las franjas bajo join_open_*; las esquinitas bajo join_fill_*.
    for key, part in split(bm).items():
        parent = root if key == "" else pivots[key]
        finish("%s_%s" % (name, key or "mid"), part, color, parent, mat, smooth=smooth)


def soil(root, mat):
    # Tierra de borde a borde: fondo de surco oscuro y, encima, caballones redondeados a lo largo de X (sección de 5
    # puntos), algo irregulares por dentro y rectos en los bordes, para que sigan en la parcela de al lado.
    pivots = {}
    for side in SIDES:
        pivots[side] = empty("join_open_" + side, root)
    for corner in CORNERS:
        pivots[corner] = empty("join_fill_" + corner, root)
    bed = bmesh.new()
    bmesh.ops.create_cube(bed, size=1.0)
    bmesh.ops.scale(bed, vec=(SOIL_HALF * 2.0, SOIL_HALF * 2.0, FURROW_Z), verts=bed.verts)
    bmesh.ops.translate(bed, vec=(0.0, 0.0, FURROW_Z * 0.5), verts=bed.verts)
    soil_piece("plot_soil", bed, SOIL_FURROW, root, pivots, mat, False)
    rng = random.Random(7)
    step = SOIL_HALF * 2.0 / FURROWS
    rise = SOIL_TOP - FURROW_Z
    section = [(-0.5, 0.0), (-0.3, 0.7), (0.0, 1.0), (0.3, 0.7), (0.5, 0.0)]   # (ancho, alto) del caballón
    for k in range(FURROWS):
        y = -SOIL_HALF + step * (k + 0.5)
        ridge = bmesh.new()
        rows = []
        for x in (-SOIL_HALF, -0.25, 0.0, 0.25, SOIL_HALF):
            inside = abs(x) < SOIL_HALF * 0.9
            lift = rise + (rng.uniform(-0.006, 0.006) if inside else 0.0)
            wobble = rng.uniform(-0.012, 0.012) if inside else 0.0
            rows.append([ridge.verts.new((x, y + wobble + w * step * 0.96, FURROW_Z - 0.002 + h * lift)) for w, h in section])
        for a, b in zip(rows, rows[1:]):
            for i in range(len(section) - 1):
                ridge.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        bmesh.ops.recalc_face_normals(ridge, faces=ridge.faces)
        soil_piece("plot_ridge_%d" % k, ridge, SOIL_RIDGE if k % 2 == 0 else SOIL_RIDGE_DARK, root, pivots, mat, True)
    # Unas piedrecitas sobre la tierra (en el centro), de lo que se quitó al labrar.
    for k in range(4):
        pebble = bmesh.new()
        bmesh.ops.create_icosphere(pebble, subdivisions=1, radius=rng.uniform(0.015, 0.022))
        bmesh.ops.scale(pebble, vec=(1.0, 0.8, 0.55), verts=pebble.verts)
        row = rng.randrange(FURROWS)
        bmesh.ops.translate(pebble, vec=(rng.uniform(-0.3, 0.3), -SOIL_HALF + step * (row + 0.5), SOIL_TOP - 0.01),
                            verts=pebble.verts)
        finish("plot_pebble_%d" % k, pebble, (1, 4), root, mat, smooth=False)


# --- Construir ---

def clear_previous():
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def build():
    clear_previous()
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)
    logs(root, mat)
    soil(root, mat)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children_recursive if o.type == "MESH")
    print(ROOT, tris, "triángulos")


build()
