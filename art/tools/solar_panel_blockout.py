# Placa solar del Nexo (B3.7). La placa portátil del laboratorio de Mira: la única pieza «del futuro» en
# la isla. Estilo del Nexo (guía de arte §2): grises desaturados, cristal y el ámbar como único acento.
# Forma: un panel de 7 celdas hexagonales en panal (tecnología de hormiga), inclinado 30° hacia el SUR,
# sobre un mástil con rótula. Instalación FIJA (D-089: Mira la monta en la isla con células y hierro del
# Nexo): placa base de hierro atornillada al suelo con 4 pernos y cartelas, mástil, caja de conexiones a
# media altura (toma del cable y luces). Sin tirantes (sesión 58).
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella (2×2) a ras de suelo, todo dentro
# de x, y ∈ [−1, 1]. Sin puertos.
#
# Nodos para Godot: cable_insulator (aro de la toma: se ilumina en verde con cable), cable_anchor y cable_socket
# (cable_socket.py) y
# status_light_south/southeast/north (luces de estado, una cada 120°: encendida si su red funciona, apagada y parpadeando si salta el fusible).
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Si ya existe «solar_panel», lo borra y lo rehace.
# Dónde tocar: las medidas están en build(); cada pieza dice su color como (fila, columna).

import bpy
import bmesh
import math
from mathutils import Matrix, Vector
import importlib
import os
import sys

# Toma de cable: pieza común en art/tools/cable_socket.py (sin dejar __pycache__ en el proyecto).
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # Puertos-de-cable.md
importlib.reload(cable_socket)

PALETTE = 128
SWATCH = 8
ROOT = "solar_panel"
TEXTURE = "//../../assets/textures/palette.png"

# Colores (fila, columna) de palette.png
METAL_LIGHT, METAL, METAL_DARK, METAL_DEEP = (5, 2), (5, 3), (5, 4), (5, 5)
PANEL_BLACK = (5, 7)                 # placa bajo las celdas: negra, la que mejor absorbe el calor (César)
CELL, CELL_EDGE = (7, 4), (7, 7)
CELL_GLINT = (7, 1)                  # brillos pintados sobre el cristal (sesión 58)     # cristal azul oscuro de las celdas; gris azulado del marco de cada celda
AMBER = (6, 2)                       # la luz de estado (único acento)
INSULATOR = (7, 6)                   # aislante del borne, como el del horno

TILT = math.radians(30)              # inclinación del panel hacia el sur
PANEL_CENTER = Vector((0.0, -0.05, 1.05))
CELL_R = 0.24                        # radio de cada celda hexagonal (de vértice a centro)


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_materials():
    # Paleta con su mapa de superficie (D-105), como en Godot (sesión 58): así se ve el reflejo de las células.
    base = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load("//../../assets/textures/palette_surface.png", check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    base.use_nodes = True
    nt = base.node_tree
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
    glow = bpy.data.materials.get("palette_emissive")
    if glow is None:
        glow = base.copy()
        glow.name = "palette_emissive"
        nt = glow.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return base, glow


def finish(name: str, bm: bmesh.types.BMesh, color: tuple, parent, material, bevel: float = 0.02,
           segments: int = 2, transform: Matrix = None):
    # Bisel primero, color después (guía). Sesión 58 (D-443): 2 segmentos; los de menos de 9 mm, 1. Solo las aristas
    # que doblan (las diagonales de caras planas no se tocan).
    if bevel < 0.009:
        segments = 1
    if bevel > 0.0:
        edges = [e for e in bm.edges if not e.is_manifold or e.calc_face_angle(0.0) > 0.05]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, affect="EDGES",
                        profile=0.5, clamp_overlap=True)
    if transform is not None:
        bmesh.ops.transform(bm, matrix=transform, verts=bm.verts)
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


def box(size, center) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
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
    # Aro de n lados: radio interior y exterior.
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


def strut(p0, p1, thick: float) -> bmesh.types.BMesh:
    # Barra redonda (8 lados, sesión 58: antes cuadrada) de p0 a p1.
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = prism(8, thick / 2, thick / 2, 0.0, d.length, angle=math.pi / 8)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def clear_previous() -> None:
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def empty(name: str, location, parent, kind: str = "SPHERE", size: float = 0.03):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = kind
    obj.empty_display_size = size
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def build() -> None:
    clear_previous()
    mat, glow = get_materials()
    root = empty(ROOT, (0, 0, 0), None, "PLAIN_AXES", 0.3)

    # --- Anclaje fijo (D-089): placa base de hierro atornillada al suelo con 4 pernos y cartelas ---
    finish("base_plate", box((0.56, 0.56, 0.04), (0.0, 0.0, 0.02)), METAL_DARK, root, mat, 0.01)
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        finish("anchor_bolt_%d" % i, prism(6, 0.03, 0.03, 0.04, 0.075, x=sx * 0.21, y=sy * 0.21), METAL_DEEP, root, mat, 0.0)
    # Cartelas: triángulos de refuerzo entre la placa y el mástil, en los cuatro lados.
    for i, (dx, dy) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1))):
        bm = bmesh.new()
        prof = [(0.06, 0.04), (0.24, 0.04), (0.06, 0.26)]
        half = 0.012
        verts = []
        for side in (-half, half):
            for (r, z) in prof:
                # r a lo largo de (dx, dy); side, en perpendicular
                verts.append(bm.verts.new((dx * r - dy * side, dy * r + dx * side, z)))
        bm.faces.new(verts[0:3]); bm.faces.new(verts[3:6])
        for a in range(3):
            b = (a + 1) % 3
            bm.faces.new((verts[a], verts[b], verts[b + 3], verts[a + 3]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        finish("gusset_%d" % i, bm, METAL, root, mat, 0.006)

    # Mástil de hierro desde la placa base hasta la caja de conexiones.
    finish("post", prism(12, 0.065, 0.06, 0.04, 0.335), METAL, root, mat, 0.006)   # 5 mm dentro de la caja (sesión 58)

    # Caja de conexiones (con el borne y las luces) a media altura, atornillada al mástil.
    finish("base_module", prism(6, 0.24, 0.22, 0.34, 0.6), METAL, root, mat, 0.02)
    finish("base_bottom", prism(6, 0.2, 0.24, 0.3, 0.34), METAL_DARK, root, mat, 0.01)
    finish("base_cap", prism(6, 0.18, 0.16, 0.6, 0.66), METAL_DARK, root, mat, 0.01)
    finish("base_band", ring(6, 0.228, 0.25, 0.46, 0.49), METAL_DEEP, root, mat, 0.005)

    # Sin tirantes (sesión 58, César: las barras en diagonal con sus estacas verticales no encajaban con la placa y se
    # veían torcidas). La placa base atornillada y las cartelas ya la sujetan.

    # Mástil y rótula hasta la parte de atrás del panel.
    finish("mast", prism(12, 0.06, 0.05, 0.66, 0.98), METAL_LIGHT, root, mat, 0.006)
    knuckle = prism(16, 0.07, 0.07, -0.09, 0.09)
    bmesh.ops.rotate(knuckle, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"), verts=knuckle.verts)
    bmesh.ops.translate(knuckle, vec=(0.0, 0.0, 0.99), verts=knuckle.verts)
    finish("knuckle", knuckle, METAL_DEEP, root, mat, 0.01)

    # --- Panel: se construye plano (normal +Z) y se inclina 30° hacia el sur ---
    to_panel = Matrix.Translation(PANEL_CENTER) @ Matrix.Rotation(TILT, 4, "X")
    spacing = math.sqrt(3.0) * CELL_R
    centers = [(0.0, 0.0)] + [(spacing * math.cos(math.radians(30 + 60 * k)),
                                spacing * math.sin(math.radians(30 + 60 * k))) for k in range(6)]
    frame_r = 3.0 * CELL_R * 1.03
    # Placa de fondo hexagonal (gris metálica, como la carcasa), una lámina negra encima bajo las celdas
    # y el marco elevado.
    finish("panel_back", prism(6, frame_r, frame_r, -0.05, 0.0), METAL, root, mat, 0.015, transform=to_panel)
    finish("panel_black", prism(6, frame_r - 0.04, frame_r - 0.04, 0.0, 0.006), PANEL_BLACK, root, mat, 0.0,
           transform=to_panel)
    finish("panel_rim", ring(6, frame_r - 0.05, frame_r, 0.0, 0.035), METAL_DARK, root, mat, 0.008, transform=to_panel)
    # Celdas: marco gris azulado y cristal azul oscuro un poco hundido dentro. Los aros finos van sin
    # bisel: con él, cada uno pasaba de 48 a 192 triángulos y no se nota a la distancia de juego.
    for i, (cx, cy) in enumerate(centers):
        finish("cell_frame_%d" % i, ring(6, CELL_R * 0.80, CELL_R * 0.94, 0.0, 0.03), CELL_EDGE, root, mat, 0.0,
               transform=to_panel @ Matrix.Translation((cx, cy, 0.0)))
        # Cristal pulido con algo de metal (palette_surface, fila 7 col. 4: sesión 58, César: «que parezca de cristal, con
        # bastante reflejo»), con un canto de 4 mm que coge brillos. Su radio, 1 mm menos que el hueco del marco.
        finish("cell_glass_%d" % i, prism(6, CELL_R * 0.80 - 0.001, CELL_R * 0.80 - 0.001, 0.001, 0.02), CELL, root, mat, 0.004,
               transform=to_panel @ Matrix.Translation((cx, cy, 0.0)))
    # Brillos pintados (sesión 58, César: que se lea como cristal desde cualquier luz): dos franjas finas en diagonal de azul
    # claro sobre cada celda, como el reflejo de una ventana; medio milímetro sobre el cristal y dentro de su hueco.
    glint_dir = Vector((1.0, 1.0, 0.0)).normalized()
    glint_off = Vector((-1.0, 1.0, 0.0)).normalized()
    for i, (cx, cy) in enumerate(centers):
        for k, (d, half, w) in enumerate(((0.05, 0.12, 0.024), (0.1, 0.085, 0.011))):
            mid = Vector((cx, cy, 0.0206)) + glint_off * d
            bm = box((half * 2, w, 0.001), (0.0, 0.0, 0.0))
            rot = Matrix.Rotation(math.atan2(glint_dir.y, glint_dir.x), 4, "Z")
            bmesh.ops.transform(bm, matrix=Matrix.Translation(mid) @ rot, verts=bm.verts)
            finish("cell_glint_%d_%d" % (i, k), bm, CELL_GLINT, root, mat, 0.0, transform=to_panel)
    # Trasera del panel (sesión 58, César): costillas de refuerzo en panal. Seis radios de la rótula a las esquinas, un aro
    # hexagonal a media distancia y una placa de registro remachada entre dos radios (arriba, la que se ve desde el norte).
    # Todo hundido 1 mm en la chapa de atrás (z = −0,05) para que no queden caras a ras.
    rib_z0, rib_z1 = -0.074, -0.049
    for k in range(6):
        ang = math.radians(60 * k)
        r0, r1 = 0.09, frame_r - 0.07
        mid = ((r0 + r1) / 2 * math.cos(ang), (r0 + r1) / 2 * math.sin(ang), (rib_z0 + rib_z1) / 2)
        bm = box((r1 - r0, 0.03, rib_z1 - rib_z0), (0.0, 0.0, 0.0))
        bmesh.ops.transform(bm, matrix=Matrix.Translation(mid) @ Matrix.Rotation(ang, 4, "Z"), verts=bm.verts)
        finish("back_rib_%d" % k, bm, METAL_DARK, root, mat, 0.006, transform=to_panel)
    finish("back_ring", ring(6, 0.355, 0.385, rib_z0 + 0.002, rib_z1), METAL_DARK, root, mat, 0.005, transform=to_panel)
    plate_c = (0.5 * math.cos(math.radians(90)), 0.5 * math.sin(math.radians(90)))
    finish("back_plate", prism(6, 0.1, 0.1, -0.058, -0.049, x=plate_c[0], y=plate_c[1], angle=math.radians(30)), METAL_DEEP, root,
           mat, 0.004, transform=to_panel)
    for k in range(6):
        a2 = math.radians(30 + 60 * k)
        finish("back_plate_rivet_%d" % k, prism(6, 0.011, 0.011, -0.066, -0.056, x=plate_c[0] + 0.075 * math.cos(a2),
                                                  y=plate_c[1] + 0.075 * math.sin(a2)), METAL_LIGHT, root, mat, 0.0, transform=to_panel)
    # Hexágono ámbar pintado en el centro de la placa: la marca del Nexo (único acento de color, guía de arte §2).
    finish("back_mark", prism(6, 0.035, 0.035, -0.0595, -0.057, x=plate_c[0], y=plate_c[1], angle=math.radians(30)), AMBER, root, mat,
           0.0, transform=to_panel)
    # Soporte del panel: une la rótula con la placa de fondo.
    finish("panel_mount", box((0.16, 0.12, 0.07), (0.0, 0.0, -0.085)), METAL_DEEP, root, mat, 0.01, transform=to_panel)

    # --- Toma del cable (sesión 36, Puertos-de-cable.md): centrada en la cara sur del módulo, la que mira
    # al jugador con el panel. Sustituye al borne del saliente este; la luz de estado del sur pasa a la cara suroeste.
    apothem_m = 0.235 * math.cos(math.radians(30))
    cable_socket.add_socket(finish, root, mat, (0.0, -apothem_m, 0.47), (0.0, -1.0, 0.0))

    # --- Luces de estado: en las caras sur y norte del módulo, bajo el panel (César: las dos) ---
    # Godot enciende todo lo que empiece por «status_light_» (los marcos se llaman «status_frame_»).
    apothem = 0.235 * math.cos(math.radians(30))
    # Tres luces repartidas cada 120° para ver el estado desde cualquier lado (sesión 36, César): suroeste y
    # sureste, a los dos lados de la toma del cable (que ocupa la cara sur), y norte.
    for side, turn in (("south", -60.0), ("southeast", 60.0), ("north", 180.0)):
        rot = Matrix.Rotation(math.radians(turn), 4, "Z")
        frame = box((0.16, 0.03, 0.1), (0.0, -(apothem + 0.005), 0.4))
        bmesh.ops.transform(frame, matrix=rot, verts=frame.verts)
        light = box((0.11, 0.02, 0.055), (0.0, -(apothem + 0.02), 0.4))
        bmesh.ops.transform(light, matrix=rot, verts=light.verts)
        finish("status_frame_" + side, frame, METAL_DEEP, root, mat, 0.006)
        finish("status_light_" + side, light, AMBER, root, glow, 0.005)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("piezas:", len(root.children), "triángulos:", tris)


build()
