# Veta de piedra (C5.7, sesión 58, D-508). 3×3, inagotable, como la de malaquita (`malachite_vein_blockout.py`): las 8
# casillas del borde admiten la CABEZA de un extractor (1×2), así que ahí todo es bajo (≤ 0,13 m); la central lleva un
# afloramiento de roca en capas que se reconoce de lejos y es lo que se pica a mano con la barrena.
# Forma: losa redondeada con el contorno irregular a 0 m (hierba y un anillo de tierra en el borde, para fundirse con el
# suelo), gravilla gris en manchas y lajas casi a ras; en el centro, tres montones de losas apiladas con los cantos
# redondeados (D-443), cada losa de un gris, que se leen como estratos, y unas piedras sueltas entre ellos. Grises de la
# paleta, más claros que los acantilados (rojizos), para que no se confunda con una roca cualquiera.
# Regla (sesión 58, César): en las 8 casillas del borde va la cabeza del extractor (patas cerca de las esquinas de su
# casilla y la broca en el centro), así que allí nada sobresale más de 2 cm de la gravilla; los montones y las piedras
# sueltas, dentro de la casilla central (|x|, |y| ≤ 0,5).
# Convenciones: origen en el centro de la veta a ras de suelo; ocupa x, y ∈ [−1,5, 1,5].
#
# Uso: con art/buildings/stone_vein.blend abierto, exec del script. Si ya existe «stone_vein», lo borra y lo rehace.
# Exportar (en otra llamada): export_hierarchy("stone_vein", "//../../assets/models/buildings/stone_vein.glb").
# Dónde tocar: las medidas y los colores (fila, columna) están en las constantes.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
ROOT = "stone_vein"
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

RADIUS = 1.42            # radio de la losa (dentro de las 3×3 casillas)
SECTORS = 24             # sectores de la malla radial
RINGS = [0.0, 0.2, 0.42, 0.64, 0.86, 1.06, 1.24, 1.42]
SLAB_HEIGHT = 0.12       # lo que sube la losa en el centro
STONE_LIGHT, STONE, STONE_DARK, CRACK = (1, 3), (1, 4), (1, 5), (1, 6)
EDGE = [(2, 3), (2, 4)]                 # contorno: verdes de hierba
SOIL = (11, 5)                          # tierra entre la hierba y las lajas
STRATA = [(1, 5), (1, 4), (1, 3), (1, 4)]   # bandas de los estratos del afloramiento (se repiten)
SEED = 58


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    # Paleta con su mapa de superficie (brillo por familia de color, D-105), como los demás modelos.
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load(SURFACE, check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage"); stex.image = surface; stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def to_object(name, bm, parent, material, color=None):
    uv = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
    if color is not None:
        for f in bm.faces:
            for loop in f.loops:
                loop[uv].uv = swatch_uv(*color)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(35))
    return obj


def height_at(r: float) -> float:
    # Baja y suave: sube un poco hacia el centro y llega a 0 en el contorno.
    t = min(r / RADIUS, 1.0)
    return SLAB_HEIGHT * (1.0 - t * t) ** 1.5


def build_slab(parent, mat, rng):
    # Suelo de gravilla gris (dos tonos en manchas grandes), anillo de tierra continuo y borde de hierba.
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    angles = [math.tau * k / SECTORS for k in range(SECTORS)]
    contour = [1.0 + 0.06 * math.sin(3 * a + 0.4) + 0.04 * math.sin(5 * a + 1.3) for a in angles]
    grid = []
    for ri, r in enumerate(RINGS):
        if ri == 0:
            grid.append([bm.verts.new((0.0, 0.0, height_at(0.0)))])
            continue
        grid.append([bm.verts.new((r * contour[k] * math.cos(a), r * contour[k] * math.sin(a), height_at(r * contour[k])))
                     for k, a in enumerate(angles)])
    for ri in range(1, len(RINGS)):
        for k in range(SECTORS):
            k2 = (k + 1) % SECTORS
            if ri == 1:
                f = bm.faces.new((grid[0][0], grid[1][k], grid[1][k2]))
            else:
                f = bm.faces.new((grid[ri - 1][k], grid[ri][k], grid[ri][k2], grid[ri - 1][k2]))
            c = f.calc_center_median()
            if ri == len(RINGS) - 1:
                color = EDGE[0] if (k // 3) % 2 == 0 else EDGE[1]
            elif ri == len(RINGS) - 2:
                color = SOIL
            else:
                patch = math.sin(c.x * 2.3 + 0.7) + math.sin(c.y * 1.9 - c.x * 0.8 + 2.0)
                color = STONE_DARK if patch > 0.3 else CRACK if patch < -1.2 else STONE
            for loop in f.loops:
                loop[uv].uv = swatch_uv(*color)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return to_object("vein_slab", bm, parent, mat)


def rounded_slab(center, rx, ry, z0, z1, rng, taper=0.82, bevel=0.06, segments=2, sides=None, flat=False):
    # Losa con los cantos redondeados: polígono irregular abajo y otro algo más pequeño arriba, casco convexo y bisel.
    sides = sides or rng.randint(7, 9)
    start = rng.uniform(0, math.tau)
    tilt = (0.0, 0.0) if flat else (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))
    bm = bmesh.new()
    for i in range(sides):
        a = start + math.tau * i / sides + rng.uniform(-0.2, 0.2)
        k = rng.uniform(0.9, 1.0) if flat else rng.uniform(0.85, 1.06)
        x, y = math.cos(a) * rx * k, math.sin(a) * ry * k
        bm.verts.new((center[0] + x, center[1] + y, z0))
        kt = taper * (1.0 if flat else rng.uniform(0.9, 1.04))
        bm.verts.new((center[0] + x * kt, center[1] + y * kt, z1 + x * tilt[0] + y * tilt[1]))
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


def build_flagstones(parent, mat, rng):
    # Lajas casi a ras de la gravilla (2 cm), alrededor del afloramiento: están en las casillas del borde, donde el extractor
    # apoya las patas y baja la broca, así que no sobresalen (las patas se apoyan encima).
    for i in range(8):
        a = math.tau * i / 8 + rng.uniform(-0.3, 0.3)
        d = rng.uniform(0.78, 1.08)
        cx, cy = math.cos(a) * d, math.sin(a) * d
        base = height_at(d)
        bm = rounded_slab((cx, cy), rng.uniform(0.16, 0.24), rng.uniform(0.11, 0.17), base - 0.03, base + 0.02, rng,
                          taper=0.9, bevel=0.0)   # con 2 cm, el bisel no se ve
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(cx, cy, base), matrix=Matrix.Rotation(a, 3, "Z"))
        to_object("vein_flag_%d" % i, bm, parent, mat, rng.choice((STONE_LIGHT, STONE)))


# Montones del centro: (centro, radios de la losa de abajo, alto de cada losa, inclinación del montón en grados x e y).
# El grande en medio y dos pequeños apoyados en su base (solo se tocan abajo). Todo dentro de la casilla central.
PILES = [
    ((0.02, 0.03), (0.32, 0.26), (0.3, 0.26, 0.22), (4.0, -5.0)),
    ((0.29, -0.26), (0.16, 0.14), (0.2, 0.15), (-8.0, 7.0)),
    ((-0.29, 0.25), (0.16, 0.13), (0.18, 0.14), (7.0, 8.0)),
]


def build_outcrop(parent, mat, rng):
    # Montones de losas redondeadas (como los peñascos de `rocks_blockout.py`, D-257), cada losa de un gris: estratos.
    # Sesión 58 (César: algunas se atravesaban o parecían volar): cada losa tiene la cara de arriba plana y la siguiente
    # es más pequeña que esa cara y se apoya en ella, metida 3 cm; el montón entero se inclina de una vez, así las losas
    # siguen apoyadas. Devuelve las huellas (centro, radio) para no poner piedras sueltas encima.
    footprints = []
    for pi, (c, radii, heights, tilt) in enumerate(PILES):
        rot = Matrix.Rotation(math.radians(tilt[0]), 4, "X") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y")
        place = Matrix.Translation(Vector((c[0], c[1], height_at(0.0)))) @ rot
        z = -0.1   # hundida en la losa: no se ve la costura
        rx, ry = radii
        off = Vector((0.0, 0.0))
        start = rng.randint(0, len(STRATA) - 1)
        for li, h in enumerate(heights):
            taper = rng.uniform(0.84, 0.9)
            bm = rounded_slab((off.x, off.y), rx, ry, z, z + h, rng, taper=taper, bevel=0.04, sides=7, flat=True)
            bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
            to_object("vein_outcrop_%d_%d" % (pi, li), bm, parent, mat, STRATA[(start + li) % len(STRATA)])
            top_rx, top_ry = rx * taper * 0.9, ry * taper * 0.9   # cara de arriba (menos el bisel, con margen)
            nrx, nry = top_rx * rng.uniform(0.82, 0.92), top_ry * rng.uniform(0.82, 0.92)
            slack = min(top_rx - nrx, top_ry - nry) * 0.5   # cuánto se puede correr sin pasarse del borde
            off += Vector((rng.uniform(-slack, slack), rng.uniform(-slack, slack)))
            z += h - 0.03
            rx, ry = nrx, nry
        footprints.append((Vector((c[0], c[1])), max(radii) * 1.05))
    return footprints


def pebble(center, radius, rng):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    for v in bm.verts:
        v.co *= rng.uniform(0.85, 1.1)
    bmesh.ops.scale(bm, vec=(rng.uniform(1.0, 1.35), rng.uniform(0.8, 1.0), rng.uniform(0.45, 0.65)), verts=bm.verts)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def build_pebbles(parent, mat, rng, footprints):
    # Piedras sueltas, solo en la casilla central y fuera de los montones (sesión 58: alguna se metía en la roca); apoyadas,
    # con un tercio hundido.
    placed = []
    tries = 0
    while len(placed) < 4 and tries < 400:
        tries += 1
        x, y = rng.uniform(-0.44, 0.44), rng.uniform(-0.44, 0.44)
        r = rng.uniform(0.045, 0.065)
        q = Vector((x, y))
        if any((q - c).length < fr + r + 0.03 for c, fr in footprints) or any((q - o).length < r + orr + 0.05 for o, orr in placed):
            continue
        if max(abs(x), abs(y)) + r * 1.4 > 0.48:
            continue
        placed.append((q, r))
        z = height_at(q.length) + r * 0.2
        to_object("vein_pebble_%d" % (len(placed) - 1), pebble((x, y, z), r, rng), parent, mat,
                  rng.choice((STONE_LIGHT, STONE, STONE_DARK)))


def clear_previous() -> None:
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def build() -> None:
    clear_previous()
    mat = get_material()
    rng = random.Random(SEED)
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    root.empty_display_size = 0.5
    bpy.context.collection.objects.link(root)
    build_slab(root, mat, rng)
    build_flagstones(root, mat, rng)
    footprints = build_outcrop(root, mat, rng)
    build_pebbles(root, mat, rng, footprints)
    tris = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children if c.type == "MESH")
    print("veta de piedra: triángulos:", tris)


build()
