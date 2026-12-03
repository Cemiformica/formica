# Toma de cable al estilo de Solarpunk (sesión 36, claude/Puertos-de-cable.md): pieza común de todas las
# construcciones con energía (panel solar, rueda hidráulica, horno, extractor, talador y poste), en lugar del
# borne de poste y aislante. Placa hexagonal gris del Nexo atornillada, aro de luz (se ilumina en verde con
# cable), collar de cobre y hueco oscuro. Sin tapa (César). Va lo más centrada posible en una cara de la
# máquina, abajo, para que los cables salgan casi a ras de suelo.
#
# Nodos para Godot:
#   - cable_insulator: el aro de luz. Con ese nombre, export_glb.py lo deja aparte y BuildingView lo
#     enciende en verde con cable, como el aislante de antes.
#   - cable_anchor: dónde se engancha hoy el cable, en la boca del hueco (la clavija llegará después).
#   - cable_socket: la boca del hueco, girada para que en Godot su −Z apunte hacia fuera (dirección del cable).
#
# Uso, desde un script de modelo (que ya tiene su propia función finish()):
#   import cable_socket
#   cable_socket.add_socket(finish, root, mat, location=(0, -0.92, 0.4), facing=(0, -1, 0))
#   cable_socket.add_socket(finish, root, mat, location=(0, 0.92, 0.4), facing=(0, 1, 0), index=1)   # segunda toma
# `location` es el centro de la toma SOBRE la superficie donde se monta; `facing`, hacia dónde mira.
# Todas iguales (SCALE): 0,23 m de alto y 0,2 m de ancho; sobresale 5,4 cm. Una segunda toma, con index=1.

import bpy
import bmesh
import math
from mathutils import Matrix, Vector

PLATE = (5, 3)       # gris del Nexo
PLATE_DARK = (5, 4)  # tornillos
COPPER = (3, 1)      # collar
HOLE = (5, 6)        # fondo del hueco
LIGHT = (7, 6)       # aro de luz apagado (como el aislante de antes)

PLATE_R = 0.19       # radio de la placa (al vértice)
PLATE_DEPTH = 0.035
LIGHT_R = (0.135, 0.155)   # aro de luz: radio de dentro y de fuera
LIGHT_DEPTH = 0.012
COLLAR_R = (0.092, 0.125)  # collar de cobre
COLLAR_DEPTH = 0.055
HOLE_R = 0.092
HOLE_INSET = 0.025         # cuánto se hunde el fondo del hueco desde la boca del collar
BOLT_R = 0.016
# Todas las tomas del mismo tamaño (César): 0,23 m de ancho, lo que cabe en el módulo del panel solar.
SCALE = 0.6


def _prism(r0: float, r1: float, y0: float, y1: float, sides: int = 6, angle: float = math.radians(30)):
    # Prisma de `sides` lados a lo largo de −Y (de y0 a y1, con y1 < y0 hacia fuera).
    bm = bmesh.new()
    back, front = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        back.append(bm.verts.new((r0 * math.cos(a), y0, r0 * math.sin(a))))
        front.append(bm.verts.new((r1 * math.cos(a), y1, r1 * math.sin(a))))
    bm.faces.new(back)
    bm.faces.new(list(reversed(front)))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((back[i], back[j], front[j], front[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def _ring(r_in: float, r_out: float, y0: float, y1: float, angle: float = math.radians(30)):
    # Aro hexagonal (marco con hueco) a lo largo de −Y.
    bm = bmesh.new()
    rings = []
    for y in (y0, y1):
        outer = [bm.verts.new((r_out * math.cos(angle + math.pi * i / 3), y, r_out * math.sin(angle + math.pi * i / 3))) for i in range(6)]
        inner = [bm.verts.new((r_in * math.cos(angle + math.pi * i / 3), y, r_in * math.sin(angle + math.pi * i / 3))) for i in range(6)]
        rings.append((outer, inner))
    (ob, ib), (of, inf) = rings
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((ob[i], ob[j], ib[j], ib[i]))
        bm.faces.new((of[j], of[i], inf[i], inf[j]))
        bm.faces.new((ob[j], ob[i], of[i], of[j]))
        bm.faces.new((ib[i], ib[j], inf[j], inf[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def add_socket(finish, root, mat, location, facing, index: int = 0) -> None:
    # index 0: la toma de siempre; 1: una segunda toma (el horno tiene una a cada lado). Sus nodos llevan «_b».
    scale = SCALE
    suffix = "" if index == 0 else "_" + "abcdefgh"[index]
    prefix = "socket" + suffix
    location = Vector(location)
    facing = Vector(facing).normalized()
    # Las piezas se hacen mirando a −Y y se llevan a su sitio: −Y → `facing`, con Z hacia arriba si se puede.
    up = Vector((0.0, 0.0, 1.0))
    if abs(facing.dot(up)) > 0.99:
        up = Vector((0.0, 1.0, 0.0))
    up = (up - facing * up.dot(facing)).normalized()
    x_axis = (-facing).cross(up).normalized()
    rot = Matrix((x_axis, -facing, up)).transposed().to_4x4()
    place = Matrix.Translation(location) @ rot @ Matrix.Scale(scale, 4)

    def put(name, bm, color, bevel):
        bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
        return finish(name, bm, color, root, mat, bevel)

    # La placa se mete 1 cm en la pared, para que no quede rendija si la superficie no es del todo plana.
    put(prefix + "_plate", _prism(PLATE_R, PLATE_R - 0.012, 0.01, -PLATE_DEPTH), PLATE, 0.008)
    for i in range(6):
        a = math.radians(30) + math.pi * i / 3
        r = PLATE_R - 0.034
        bolt = _prism(BOLT_R, BOLT_R * 0.85, -PLATE_DEPTH + 0.004, -PLATE_DEPTH - 0.008, angle=0.0)
        bmesh.ops.translate(bolt, vec=Vector((r * math.cos(a), 0.0, r * math.sin(a))), verts=bolt.verts)
        put("%s_bolt_%d" % (prefix, i), bolt, PLATE_DARK, 0.0)
    put("cable_insulator" + suffix, _ring(LIGHT_R[0], LIGHT_R[1], -PLATE_DEPTH + 0.004, -PLATE_DEPTH - LIGHT_DEPTH), LIGHT, 0.0)
    front = -PLATE_DEPTH - COLLAR_DEPTH
    put(prefix + "_collar", _ring(COLLAR_R[0], COLLAR_R[1], -PLATE_DEPTH + 0.004, front), COPPER, 0.006)
    put(prefix + "_hole", _prism(HOLE_R + 0.002, HOLE_R + 0.002, -PLATE_DEPTH + 0.004, front + HOLE_INSET), HOLE, 0.0)

    # Vacíos para Godot, en la boca del collar.
    mouth = location + facing * (-front * scale)
    for name in ("cable_anchor" + suffix, "cable_socket" + suffix):
        node = bpy.data.objects.new(name, None)
        node.empty_display_type = "SINGLE_ARROW" if name.startswith("cable_socket") else "SPHERE"
        node.empty_display_size = 0.05
        node.location = mouth
        if name.startswith("cable_socket"):
            # Su +Y local hacia fuera: al pasar a glTF, +Y de Blender es −Z de Godot.
            node.rotation_euler = Vector((0.0, 1.0, 0.0)).rotation_difference(facing).to_euler()
        node.parent = root
        bpy.context.collection.objects.link(node)
