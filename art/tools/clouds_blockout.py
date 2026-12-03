# Nubes de juguete (sesión 39, parte 2 de `Cielo.md`). Decorado: no se recogen ni chocan; solo se ven y dan sombra.
#   - cloud_a … cloud_g: siete siluetas de nube hechas con elipsoides facetados (icosferas aplastadas y un poco
#     deformadas) que se solapan, con la base plana. Medidas reales en metros (de 22 a 120 m de largo, de 8 a 30 m de alto; f y g son las grandes):
#     Godot las coloca en el cielo a 90–140 m con un `MultiMesh` (cielo: `sky_clouds.gd`, todavía por hacer).
#     Cada cara se pinta según hacia dónde mira: arriba, lados o abajo (casillas TOP, SIDE y BOTTOM de la paleta B).
# Convenciones (como `fauna_blockout.py`): origen en el centro de la base de cada nube (z = 0 es el suelo plano de la
# nube); cada pieza bajo su vacío; paleta compartida; un único material.
#
# Uso: con art/props/clouds.blend abierto, Editor de texto → abrir → Alt+P (o exec). Borra y rehace todas las piezas.
# Exportar: export_hierarchy("clouds", "//../../assets/models/props/clouds.glb") (export_glb.py).
# Dónde tocar: `SHAPES` (los elipsoides de cada nube: x, y, z del centro y radios en x, y, z), `JITTER` (cuánto se
# deforman, 0 = elipsoides lisos), `SUBDIVISIONS` (más = más redondas y más triángulos) y las casillas de colores.

import bpy
import bmesh
import random
from mathutils import Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

# Casillas de la paleta B (fila, columna): blanco cálido arriba, crema en los lados y gris azulado abajo. Se eligen en la
# mitad de acabado mate (rugosidad 0,6–0,8) para que no brillen.
TOP = (14, 8)          # blanco cálido f7f3e8
SIDE = (1, 0)          # crema f3ead6
BOTTOM = (7, 13)       # gris azulado claro b8c8d4

SUBDIVISIONS = 2       # icosferas de 80 triángulos
JITTER = 0.10          # fracción del radio que se mueve cada vértice, al azar (con semilla fija)
TOP_NORMAL = 0.35      # caras con normal z por encima de esto: arriba
BOTTOM_NORMAL = -0.45  # caras con normal z por debajo de esto: abajo

ROOT = "clouds"
SPACING = 140.0

# (x, y, z del centro, radio x, y, z) de cada elipsoide. Cada nube mira a +X (su lado largo).
SHAPES = {
    "cloud_a": [(0, 0, 6, 14, 10, 8), (-14, 2, 4, 10, 8, 6), (13, -1, 3.5, 11, 8, 5.5), (-4, -3, 12, 9, 7, 6),
                (5, 3, 10, 8, 6, 5)],
    "cloud_b": [(0, 0, 5, 10, 8, 6), (-9, 1, 3, 7, 6, 4), (9, -1, 3.5, 8, 6, 4.5), (1, 1, 10, 6, 5, 4)],
    "cloud_c": [(0, 0, 4, 8, 6, 5), (-7, 0, 2.5, 5, 4.5, 3.2), (6, 1, 2.5, 6, 4.5, 3.5)],
    "cloud_d": [(0, 0, 3, 12, 7, 4), (-16, 0, 2.5, 9, 6, 3.2), (15, 1, 2.5, 10, 6, 3.4), (-6, 0, 7, 7, 5, 3.5),
                (8, -1, 6, 6, 5, 3)],
    "cloud_e": [(0, 0, 7, 9, 8, 8), (-8, 1, 3, 6, 5, 4), (7, 0, 3, 6, 5, 4), (0, 1, 15, 6, 5, 5)],
    # Las grandes (sesión 39, César: «modelos más grandes»): un cúmulo de unos 85 m y un banco largo de unos 120 m.
    "cloud_f": [(0, 0, 9, 22, 15, 12), (-24, 3, 6, 16, 12, 8), (22, -2, 5, 18, 13, 8), (-8, -6, 16, 14, 10, 9),
                (10, 5, 15, 13, 10, 8), (-34, -1, 3, 10, 8, 4.5), (36, 1, 3, 11, 8, 5)],
    "cloud_g": [(0, 0, 5, 20, 11, 6.5), (-26, 0, 4, 16, 10, 5.5), (26, 1, 4.5, 17, 10, 6), (-50, -1, 2.5, 11, 8, 3.5),
                (50, 0, 2.5, 12, 8, 3.8), (-12, 0, 10, 13, 8, 6), (14, -1, 9, 12, 8, 5.5)],
}


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_palette():
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load(SURFACE, check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage")
    stex.image = surface
    stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def empty(name, parent=None, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 1.0
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def cloud(name, root, mat, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    for cx, cy, cz, rx, ry, rz in SHAPES[name]:
        blob = bmesh.ops.create_icosphere(bm, subdivisions=SUBDIVISIONS, radius=1.0)
        for v in blob["verts"]:
            wobble = 1.0 + rng.uniform(-JITTER, JITTER)
            v.co = Vector((cx + v.co.x * rx * wobble, cy + v.co.y * ry * wobble, cz + v.co.z * rz * wobble))
            v.co.z = max(v.co.z, 0.0)   # base plana
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        f.normal_update()
        if f.normal.z > TOP_NORMAL:
            color = TOP
        elif f.normal.z < BOTTOM_NORMAL:
            color = BOTTOM
        else:
            color = SIDE
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name + "_shape")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name + "_shape", mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    for p in mesh.polygons:
        p.use_smooth = False
    return obj


def clear_previous():
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for obj in [old] + list(old.children_recursive):
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in [m for m in bpy.data.meshes if m.users == 0]:
        bpy.data.meshes.remove(mesh)


def build():
    clear_previous()
    mat = get_palette()
    root = empty(ROOT)
    for index, name in enumerate(SHAPES):
        pivot = empty(name, root, (index * SPACING, 0.0, 0.0))
        cloud(name, pivot, mat, 100 + index)
    for name in SHAPES:
        pivot = bpy.data.objects[name]
        tris = sum(len(p.vertices) - 2 for c in pivot.children_recursive if c.type == "MESH" for p in c.data.polygons)
        print(name, tris, "triángulos")


if __name__ == "__main__":
    build()
