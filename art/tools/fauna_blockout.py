# Fauna de tierra (sesión 38): de momento, las mariposas. Decorado: no se recogen ni chocan.
#   - butterfly: mariposa de juguete de ~9 cm de punta a punta. Cuerpo de prisma hexagonal a lo largo de X (mira a +X),
#     dos pares de alas planas de UNA cara a los lados (±Y en Blender), las de delante con la punta oscura. Godot las hace
#     batir girándolas sobre el eje del cuerpo (`butterfly.gdshader`): las alas tienen que salir justo del eje (y = 0).
#     Una sola pieza para todos los colores (sesión 38, César: grupos de colores mezclados y una especial): las alas
#     están en tres zonas pintadas con casillas «llave» (WING_KEYS) que el shader cambia por el color de cada mariposa.
# Convenciones (como `seabed_blockout.py`): origen en el centro del cuerpo; cada pieza bajo su vacío; paleta compartida.
#
# Uso: con art/props/fauna.blend abierto, Editor de texto → abrir → Alt+P (o exec). Borra y rehace todas las piezas.
# Exportar: export_hierarchy("fauna", "//../../assets/models/props/fauna.glb") (export_glb.py).
# Dónde tocar: `butterfly` (forma de las alas). Los colores de cada mariposa, en `butterfly.gdshader`.

import bpy
import bmesh
import math
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

BODY = (5, 6)          # gris muy oscuro del Nexo
WING_TIP = (14, 7)     # azul noche (esmaltes)
# Casillas «llave» de las tres zonas de las alas (las lee `butterfly.gdshader`; si se cambian aquí, cambiarlas allí):
# alas de delante por dentro, alas de delante por fuera y alas de atrás.
WING_KEYS = {"fore_in": (14, 1), "fore_out": (14, 2), "hind": (14, 4)}

ROOT = "fauna"
SPACING = 0.3

PIECES = ["butterfly"]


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


def finish(name, bm, parent, material, color, smooth=False):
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
    return obj


def empty(name, parent=None, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.05
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def flat(bm, points):
    # Polígono plano de una cara (hacia arriba), en z = 0.
    verts = [bm.verts.new(Vector((x, y, 0.0))) for x, y in points]
    face = bm.faces.new(verts)
    if face.normal.z < 0:
        face.normal_flip()


def butterfly(name, root, mat):
    # Alas: (x, y) en metros, para el lado +Y; el otro lado es su reflejo. Salen del eje (y = 0) para girar sobre él.
    fore_in = [(0.006, 0.0), (0.024, 0.024), (0.006, 0.034), (-0.006, 0.0)]
    fore_out = [(0.024, 0.024), (0.03, 0.03), (0.034, 0.046), (0.012, 0.05), (0.006, 0.034)]
    fore_tip = [(0.03, 0.03), (0.04, 0.042), (0.034, 0.046)]
    hind = [(-0.004, 0.0), (0.0, 0.034), (-0.02, 0.04), (-0.03, 0.022), (-0.018, 0.0)]
    zones = {"fore_in": bmesh.new(), "fore_out": bmesh.new(), "hind": bmesh.new()}
    tips = bmesh.new()
    for sign in (1, -1):
        for shape, bm in ((fore_in, zones["fore_in"]), (fore_out, zones["fore_out"]), (hind, zones["hind"]),
                          (fore_tip, tips)):
            flat(bm, [(x, y * sign) for x, y in shape])
    body = bmesh.new()
    bmesh.ops.create_cone(body, cap_ends=True, segments=6, radius1=0.0035, radius2=0.0025, depth=0.04)
    bmesh.ops.rotate(body, verts=body.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"))
    bmesh.ops.recalc_face_normals(body, faces=body.faces)
    for zone, bm in zones.items():
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        finish(name + "_" + zone, bm, root, mat, WING_KEYS[zone])
    finish(name + "_tips", tips, root, mat, WING_TIP)
    finish(name + "_body", body, root, mat, BODY)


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
    for index, name in enumerate(PIECES):
        pivot = empty(name, root, (index * SPACING, 0.0, 0.0))
        butterfly(name, pivot, mat)
    for name in PIECES:
        pivot = bpy.data.objects[name]
        tris = sum(len(p.vertices) - 2 for c in pivot.children_recursive if c.type == "MESH" for p in c.data.polygons)
        print(name, tris, "triángulos")


if __name__ == "__main__":
    build()
