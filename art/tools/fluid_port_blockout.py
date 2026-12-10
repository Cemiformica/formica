# Puerto de fluidos (sesión 51, v2, César): una boca hexagonal grande, como la primera boquilla del pozo pero que
# destaque como los puertos de las cintas: sin marco cuadrado; franja azul estrecha pegada al borde de la boca (sesión 52,
# César: más espacio gris entre ella y el borde ámbar; el hueco no cambia), borde ámbar por fuera y tres flechas ámbar incrustadas arriba en
# el collar, hacia fuera. Sesión 52 (César): el collar lleva el mismo gris oscuro (`FRAME`) que el marco de los puertos de cinta.
# Convenciones: como port_blockout.py: modelado en el lado NORTE (+Y) de una casilla de 1 m, origen en el centro de la
# casilla a ras de suelo; la cara de fuera queda en el borde (y = 0,5). Centrado a la altura de la tubería (0,3 m).
# Uso: con art/buildings/port_fluid.blend abierto → Alt+P. Rehace «port_fluid».
# Exportar: export_hierarchy("port_fluid", "//../../assets/models/buildings/port_fluid.glb") (export_glb.py).

import os
import sys
import bpy
import bmesh
import math
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

COPPER = (3, 1)
BRASS, BRASS_DARK = (10, 2), (10, 4)
AMBER = (6, 2)           # el ámbar de los puertos de salida
BLUE = (14, 3)           # esmalte azul: fluidos
HOLE = (5, 6)
NEXUS, NEXUS_DARK, NEXUS_DEEP = (5, 2), (5, 4), (5, 5)
FRAME = (5, 3)           # gris del marco de los puertos de cinta (`port_blockout.py`)
CONCRETE = [(1, 3), (1, 4), (1, 3), (1, 2)]   # tonos de los paneles de encofrado
SEAM, TIE = (1, 5), (1, 6)
GLASS = (7, 0)
WATER = (7, 3)

PIPE_Z = 0.3
TUBE_R = 0.17
ROUND = 0.2
ROUND_POINTS = 3
TURNS = {"e": 0, "n": 1, "w": 2, "s": 3}


ROOT = "port_fluid"
FACE_Y = 0.5
MOUTH_R = 0.192         # hueco: justo la tubería (0,19), sin ranura (César)
BLUE_R = 0.222          # franja azul: radio de fuera (3 cm de ancho, desde el borde de la boca)
BAND_Y = 0.03           # lo que entra la franja en el collar (de FACE_Y − BAND_Y a FACE_Y)
BODY_R = 0.31           # cuerpo de la boca
AMBER_R = 0.345         # borde ámbar
PLATE_R, PLATE_Y = 0.085, 0.345   # placa de las flechas: radio y centro (en lo que se ve del collar)
COLLAR_Y0 = 0.22        # el collar gris va de una pieza desde dentro de la máquina hasta la cara (sin cuello, César)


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


def finish(name, bm, color, parent, material, bevel: float = 0.0, smooth: bool = True, highlight=None, sharp: float = 30.0):
    # `highlight` (sesión 51): color de los biseles y de los chaflanes marcados en la capa «hl» (brillo fijo en los
    # cantos, para que el metal se lea como metal).
    lit = set()
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    tag = bm.faces.layers.int.get("hl")
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        use = highlight if highlight is not None and (f in lit or (tag is not None and f[tag] == 1)) else color
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*use)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.set_sharp_from_angle(angle=math.radians(sharp))
    return obj


def empty(name, parent, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.2
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


def clear_previous():
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def hex_ring(center, axis_angle, r):
    # Hexágono perpendicular al eje horizontal de ángulo `axis_angle` (0 = +X), con caras planas arriba y abajo.
    tangent = Vector((math.cos(axis_angle), math.sin(axis_angle), 0.0))
    side = Vector((-tangent.y, tangent.x, 0.0))
    up = Vector((0.0, 0.0, 1.0))
    corners = [center + side * (r * math.cos(math.radians(60 * i))) + up * (r * math.sin(math.radians(60 * i))) for i in range(6)]
    # Esquinas redondeadas (sesión 51, César: sin franjas pintadas): curva de Bézier entre los dos lados de cada esquina.
    ring = []
    for i in range(6):
        c, prev, nxt = corners[i], corners[i - 1], corners[(i + 1) % 6]
        a, b = c + (prev - c) * ROUND, c + (nxt - c) * ROUND
        for k in range(ROUND_POINTS):
            t = k / (ROUND_POINTS - 1)
            ring.append(a * (1 - t) ** 2 + c * 2 * t * (1 - t) + b * t ** 2)
    return ring


def loft(rings, caps=False):
    # Une anillos seguidos (de `hex_ring`) en un tubo; marca los chaflanes en la capa «hl».
    bm = bmesh.new()
    tag = bm.faces.layers.int.new("hl")
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            face = bm.faces.new((a[i], a[j], b[j], b[i]))
            face[tag] = 0   # sin franjas pintadas: el brillo lo da la luz
    if caps:
        bm.faces.new(list(reversed(vs[0])))
        bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def tube_x(r, x0, x1, caps=False):
    return loft([hex_ring(Vector((x0, 0, PIPE_Z)), 0.0, r), hex_ring(Vector((x1, 0, PIPE_Z)), 0.0, r)], caps)


def turned(bm, turn):
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(turn * math.pi / 2, 3, "Z"))
    return bm


def prism_z(r, z0, z1, sides, angle):
    bm = bmesh.new()
    bottom = [bm.verts.new((r * math.cos(angle + 2 * math.pi * i / sides), r * math.sin(angle + 2 * math.pi * i / sides), z0)) for i in range(sides)]
    top = [bm.verts.new((v.co.x, v.co.y, z1)) for v in bottom]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def hub_prism(half, cut, z0, z1):
    # Octógono de caras desiguales: anchas hacia los cuatro lados (ahí apoyan los aros enteros) y chaflanes pequeños.
    pts = [(half, -half + cut), (half, half - cut), (half - cut, half), (-half + cut, half), (-half, half - cut),
           (-half, -half + cut), (-half + cut, -half), (half - cut, -half)]
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, z0)) for x, y in pts]
    top = [bm.verts.new((x, y, z1)) for x, y in pts]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def hex_annulus(r_in, r_out, y0, y1, z, cx=0.0):
    # Aro hexagonal (redondeado) a lo largo de +Y, centrado en (cx, z): caras de delante, detrás, fuera y dentro.
    bm = bmesh.new()
    rings = []
    for y in (y0, y1):
        for r in (r_out, r_in):
            rings.append([bm.verts.new(p) for p in hex_ring(Vector((cx, y, z)), math.pi * 0.5, r)])
    out0, in0, out1, in1 = rings
    n = len(out0)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((out0[i], out0[j], out1[j], out1[i]))
        bm.faces.new((in0[j], in0[i], in1[i], in1[j]))
        bm.faces.new((out1[i], out1[j], in1[j], in1[i]))
        bm.faces.new((out0[j], out0[i], in0[i], in0[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def tube_y(r, y0, y1, z, cx=0.0, caps=True):
    return loft([hex_ring(Vector((cx, y0, z)), math.pi * 0.5, r), hex_ring(Vector((cx, y1, z)), math.pi * 0.5, r)], caps)


def tube_axis(p0, p1, r, caps=True):
    # Tubo hexagonal horizontal entre dos puntos.
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    angle = math.atan2(d.y, d.x)
    return loft([hex_ring(p0, angle, r), hex_ring(p1, angle, r)], caps)


def box(cx, cy, cz, sx, sy, sz):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(cx, cy, cz), verts=bm.verts)
    return bm


def chevron(y_tip, z, cx=0.0, width=0.16, depth=0.07, thick=0.03, height=0.02):
    # Flecha en «V» tumbada que apunta a +Y, sobre la cota z.
    pts = [(-width / 2, -depth), (0.0, 0.0), (width / 2, -depth), (width / 2 - thick, -depth),
           (0.0, -thick * 1.4), (-width / 2 + thick, -depth)]
    bm = bmesh.new()
    low = [bm.verts.new((cx + x, y_tip + y, z)) for x, y in pts]
    high = [bm.verts.new((cx + x, y_tip + y, z + height)) for x, y in pts]
    bm.faces.new(list(reversed(low)))
    bm.faces.new(high)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((low[i], low[j], high[j], high[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build():
    clear_previous()
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)
    # Cuello hasta la máquina y collar gris de la boca, largo: sus flechas van incrustadas arriba, a ras (César: que no
    # parezcan sobrepuestas). Delante, el borde ámbar y la franja azul alrededor del hueco.
    # El collar va en dos tramos para que su pared interior no coincida con la de la franja (z-fighting): el de atrás llega
    # hasta donde empieza la franja y el de delante, que rodea la franja, empieza en su radio de fuera.
    finish("port_fluid_body", hex_annulus(MOUTH_R, BODY_R, COLLAR_Y0, FACE_Y - BAND_Y, PIPE_Z), FRAME, root, mat, smooth=True, sharp=35.0)
    finish("port_fluid_body_front", hex_annulus(BLUE_R, BODY_R, FACE_Y - BAND_Y, FACE_Y - 0.012, PIPE_Z), FRAME, root, mat, smooth=True, sharp=35.0)
    finish("port_fluid_amber", hex_annulus(BODY_R - 0.01, AMBER_R, FACE_Y - 0.06, FACE_Y - 0.018, PIPE_Z), AMBER, root, mat, smooth=True, sharp=35.0)
    finish("port_fluid_blue", hex_annulus(MOUTH_R, BLUE_R, FACE_Y - BAND_Y, FACE_Y, PIPE_Z), BLUE, root, mat, smooth=True, sharp=35.0)
    finish("port_fluid_hole", tube_y(MOUTH_R + 0.005, COLLAR_Y0 + 0.01, COLLAR_Y0 + 0.02, PIPE_Z), HOLE, root, mat, smooth=False)
    for k in range(6):
        a = math.radians(60 * k + 30)
        r = (BLUE_R + BODY_R) * 0.5
        bolt = tube_y(0.016, FACE_Y - 0.03, FACE_Y - 0.005, PIPE_Z + r * math.sin(a), r * math.cos(a))
        finish("port_fluid_bolt_%d" % k, bolt, BRASS, root, mat, smooth=True, sharp=35.0)
    # Placa de las flechas (César: como la de los puertos de cinta, con relieve): hexágono gris oscuro asentado en un
    # rebaje de la cara de arriba del collar (un marco más oscuro alrededor), dos tornillos y tres flechas ámbar en relieve.
    top = PIPE_Z + BODY_R * math.sin(math.radians(60))
    plate_y = PLATE_Y
    seat = prism_z(PLATE_R + 0.012, top - 0.01, top + 0.003, 6, 0.0)
    bmesh.ops.translate(seat, vec=(0, plate_y, 0), verts=seat.verts)
    finish("port_fluid_plate_seat", seat, NEXUS_DEEP, root, mat, smooth=False)
    plate = prism_z(PLATE_R, top - 0.005, top + 0.016, 6, 0.0)
    bmesh.ops.translate(plate, vec=(0, plate_y, 0), verts=plate.verts)
    finish("port_fluid_plate", plate, NEXUS_DARK, root, mat, bevel=0.005, smooth=True, sharp=50.0)
    for k, x in enumerate((-PLATE_R * 0.72, PLATE_R * 0.72)):
        bolt = prism_z(0.011, top + 0.016, top + 0.024, 6, 0.0)
        bmesh.ops.translate(bolt, vec=(x, plate_y, 0), verts=bolt.verts)
        finish("port_fluid_plate_bolt_%d" % k, bolt, BRASS, root, mat, smooth=False)
    for k in range(3):
        y_tip = plate_y - 0.025 + 0.03 * k
        finish("port_fluid_arrow_%d" % k, chevron(y_tip, top + 0.016, width=0.075, depth=0.026, thick=0.012, height=0.008), AMBER, root, mat, smooth=False)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children_recursive if o.type == "MESH")
    print(ROOT, tris, "triángulos")


build()
