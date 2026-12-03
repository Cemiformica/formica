# Clavija del cable (sesión 36, claude/Puertos-de-cable.md). Entra en la toma de cable_socket.py (hueco de
# 5,5 cm de radio) y de ella salen todos los cables de esa construcción. Gruesa y clara, con un anillo de
# cobre, como en la referencia de Solarpunk de César, en el lenguaje hexagonal del Nexo.
# Convenciones: origen en la boca de la toma; la clavija sale hacia +Y de Blender (−Z en Godot, como la
# toma). Mide 10,5 cm desde la boca (PLUG_LENGTH en BuildingView) y se mete 3 cm dentro del hueco.
# Uso: se ejecuta en art/props/cable_plug.blend (rehacer_clavija.py lo crea, exporta y guarda).

import bpy
import bmesh
import math
from mathutils import Vector

PALETTE = 128
SWATCH = 8
ROOT = "cable_plug"
TEXTURE = "//../../assets/textures/palette.png"

BODY = (5, 0)      # blanco gastado
CAP = (5, 1)
COPPER = (3, 1)
COLLAR = (5, 4)    # salida del cable, gris oscuro

LENGTH = 0.105     # de la boca a la punta (PLUG_LENGTH en BuildingView)


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    mat = bpy.data.materials.get("palette")
    if mat is None:
        img = bpy.data.images.load(TEXTURE, check_existing=True)
        mat = bpy.data.materials.new("palette")
        mat.use_nodes = True
        nt = mat.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def hex_along_y(r0: float, r1: float, y0: float, y1: float) -> bmesh.types.BMesh:
    bm = bmesh.new()
    a, b = [], []
    for i in range(6):
        t = math.radians(30) + math.pi * i / 3
        a.append(bm.verts.new((r0 * math.cos(t), y0, r0 * math.sin(t))))
        b.append(bm.verts.new((r1 * math.cos(t), y1, r1 * math.sin(t))))
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def finish(name, bm, color, parent, mat, bevel=0.0):
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


def build():
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for o in [old] + list(old.children_recursive):
            bpy.data.objects.remove(o, do_unlink=True)
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    bpy.context.collection.objects.link(root)
    finish("plug_body", hex_along_y(0.05, 0.047, -0.03, 0.07), BODY, root, mat, 0.005)
    finish("plug_band", hex_along_y(0.055, 0.055, 0.018, 0.042), COPPER, root, mat, 0.003)
    finish("plug_cap", hex_along_y(0.043, 0.032, 0.07, 0.088), CAP, root, mat, 0.004)
    finish("plug_collar", hex_along_y(0.02, 0.017, 0.085, LENGTH), COLLAR, root, mat, 0.0)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children)
    print("Clavija: %d triángulos" % tris)


build()
