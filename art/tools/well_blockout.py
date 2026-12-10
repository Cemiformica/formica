# Pozo (sesión 51, v3; `Fluidos.md` §5; César: «una veta de agua portátil»). 2×2: saca agua del subsuelo en cualquier
# sitio construible. Cada salida con tubería da 8 L/min y gasta 1 de energía.
# v3 (César): base de hormigón con textura (paneles de encofrado de tonos algo distintos, juntas y agujeros de tirantes) y
# una bomba de balancín que ocupa casi toda la base y se lee como bomba: motor con polea y correa, manivela con
# contrapeso, balancín con su cabeza sobre la boca del pozo y el vástago que baja.
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella a ras de suelo, todo dentro de x, y ∈ [−1, 1].
#
# Para Godot:
#   - 4 salidas (dos al norte y dos al sur); los puertos (`port_fluid.glb`) los pone Godot, como los de las cintas;
#   - pump_beam_pivot: el balancín (gira alrededor del eje del caballete); pump_crank_pivot: la manivela y su
#     contrapeso; pump_pitman_pivot: la biela (varilla de largo fijo entre el botón de la manivela y el balancín);
#     pump_rod_pivot: el vástago que entra en el pozo (sube y baja con la cabeza del balancín, solo crece o encoge a lo
#     largo); pump_motor_pivot: la polea del motor. Los mueve `BuildingView` mientras bombea (sesión 52): la manivela da
#     vueltas, el balancín sigue a la biela (cuatro barras exactas) y el resto va con ellos. Las medidas que repite el
#     código de Godot (PIN_R, BEAM_ARM, ROD_REST_LEN, HEAD_REL) están en las constantes de abajo;
#   - glass_pane: la mirilla de cristal del cabezal del pozo, con el agua dentro;
#   - la toma de cable común, en la cara este del motor.
#
# Uso: con art/buildings/well.blend abierto → Alt+P. Borra y rehace «well».
# Exportar: export_hierarchy("well", "//../../assets/models/buildings/well.glb") (export_glb.py).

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
CONCRETE = [(1, 3), (1, 4), (1, 3), (1, 2)]   # tonos de los paneles de encofrado
SEAM, TIE = (1, 5), (1, 6)
GLASS = (7, 0)
WATER = (7, 3)

PIPE_Z = 0.3
TUBE_R = 0.17
ROUND = 0.2
ROUND_POINTS = 3
TURNS = {"e": 0, "n": 1, "w": 2, "s": 3}


sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # toma de cable común (Puertos-de-cable.md)

ROOT = "well"
PLINTH_H = 0.07
BODY_HX, BODY_HY, BODY_Z1 = 0.9, 0.75, 0.62  # caras norte y sur donde empiezan los puertos; alto: tapa el cuello de las bocas
PANELS_X, PANELS_Y = 3, 3                     # paneles de encofrado por cara (largo y corto)
SEAM_W = 0.012
BEAM_Z = 1.52            # eje del balancín
BEAM_X0, BEAM_X1 = -0.72, 0.5
HEAD_X = -0.68           # boca del pozo bajo la cabeza del balancín
CRANK_X, CRANK_Z, CRANK_R = 0.48, 1.04, 0.26
# Mecanismo animado (sesión 52). Con el botón a 0,085 m del eje la manivela da vueltas enteras (cuatro barras: manivela de
# 0,085, biela de ~0,40, balancín de 0,44 y base de 0,68) y el balancín oscila unos 24°. NO subir PIN_R sin comprobarlo.
PIN_R = 0.085            # distancia del botón de la manivela a su eje
BEAM_ARM = BEAM_X1 - 0.06   # del eje del balancín a su perno (donde se une la biela)
HEAD_REL = (HEAD_X, -0.14)  # donde cuelga el vástago de la cabeza, respecto al eje del balancín (x, z)
ROD_BASE_Z = BODY_Z1 + 0.38  # base del vástago, dentro del cabezal (invisible)
ROD_REST_LEN = BEAM_Z + HEAD_REL[1] - ROD_BASE_Z   # largo en reposo; Godot lo estira según suba la cabeza
PITMAN_Y = -0.10         # plano de la biela: entre la rueda de la manivela (y ≤ −0,12) y la chapa del balancín (y ≥ −0,08)
MOTOR_X = 0.72
BELT_Y = 0.27              # plano de la correa (por fuera del motor)
MOTOR_PULLEY_R, CRANK_PULLEY_R = 0.06, 0.13   # radio de la ranura de cada polea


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


def hub_prism(half, cut, z0, z1, half_y=None):
    # Octógono de caras desiguales: anchas hacia los cuatro lados y chaflanes pequeños; `half_y` para hacerlo rectangular.
    hx, hy = half, half if half_y is None else half_y
    pts = [(hx, -hy + cut), (hx, hy - cut), (hx - cut, hy), (-hx + cut, hy), (-hx, hy - cut),
           (-hx, -hy + cut), (-hx + cut, -hy), (hx - cut, -hy)]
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


def tube_3d(p0, p1, r, sides=6, caps=True):
    # Tubo recto de sección poligonal perpendicular a su dirección (para piezas inclinadas: patas, biela, correas).
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    a = Vector((0.0, 1.0, 0.0)) if abs(d.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = d.cross(a).normalized()
    v = d.cross(u).normalized()
    bm = bmesh.new()
    rings = [[bm.verts.new(p + u * (r * math.cos(2 * math.pi * k / sides)) + v * (r * math.sin(2 * math.pi * k / sides)))
              for k in range(sides)] for p in (p0, p1)]
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    if caps:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def lathe(profile, sides=16):
    # Pieza de revolución alrededor del eje Z: `profile` = [(radio, z)] de abajo arriba, del borde de la base al de la tapa.
    bm = bmesh.new()
    rings = []
    for rad, zz in profile:
        rings.append([bm.verts.new((rad * math.cos(2 * math.pi * k / sides), rad * math.sin(2 * math.pi * k / sides), zz)) for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def round_cyl(r, z0, z1, sides=16, b=0.01):
    # Cilindro de cantos redondeados (un cuarto de círculo de radio `b` en cada borde), sin biseles de bmesh.
    s45 = math.sqrt(0.5)
    return lathe([(r - b, z0), (r - b + b * s45, z0 + b - b * s45), (r, z0 + b),
                  (r, z1 - b), (r - b + b * s45, z1 - b + b * s45), (r - b, z1)], sides)


def disc_y(r, y0, y1, cx, cz, sides=16):
    # Cilindro redondo a lo largo de Y (poleas).
    bm = bmesh.new()
    rings = [[bm.verts.new((cx + r * math.cos(2 * math.pi * k / sides), y, cz + r * math.sin(2 * math.pi * k / sides)))
              for k in range(sides)] for y in (y0, y1)]
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def pulley(name, parent, mat, cx, cz, groove_r, y_mid, color):
    # Polea redonda: dos pestañas y la ranura entre ellas, donde va la correa.
    finish(name + "_groove", disc_y(groove_r, y_mid - 0.022, y_mid + 0.022, cx, cz), color, parent, mat, smooth=True, sharp=35.0)
    for k, y in enumerate((y_mid - 0.03, y_mid + 0.022)):
        finish("%s_lip_%d" % (name, k), disc_y(groove_r + 0.022, y, y + 0.008, cx, cz), color, parent, mat, smooth=True, sharp=35.0)
    finish(name + "_hub", disc_y(groove_r * 0.35, y_mid - 0.04, y_mid + 0.04, cx, cz, 6), BRASS_DARK, parent, mat, smooth=False)


def belt_loop(c1, r1, c2, r2, y_mid, width=0.036, thick=0.012, arc_steps=14):
    # Correa cerrada que rodea las dos poleas (plano XZ): arco por fuera de cada una y las dos tangentes exteriores.
    rc1, rc2 = r1 + thick * 0.5, r2 + thick * 0.5
    dx, dz = c2[0] - c1[0], c2[1] - c1[1]
    theta = math.atan2(dz, dx)
    alpha = math.acos((rc1 - rc2) / math.hypot(dx, dz))
    a_hi, a_lo = theta + alpha, theta - alpha
    path = []
    for k in range(arc_steps + 1):            # polea 2: de a_hi a a_lo pasando por θ (su lado de fuera)
        a = a_hi + (a_lo - a_hi) * k / arc_steps
        path.append((c2[0] + rc2 * math.cos(a), c2[1] + rc2 * math.sin(a)))
    big = arc_steps * 2
    for k in range(big + 1):                  # polea 1: de a_lo a a_hi − 2π (la vuelta larga)
        a = a_lo + (a_hi - 2 * math.pi - a_lo) * k / big
        path.append((c1[0] + rc1 * math.cos(a), c1[1] + rc1 * math.sin(a)))
    bm = bmesh.new()
    n = len(path)
    rings = []
    for i in range(n):
        x0, z0 = path[i - 1]
        x2, z2 = path[(i + 1) % n]
        tx, tz = x2 - x0, z2 - z0
        length = math.hypot(tx, tz) or 1.0
        nx, nz = tz / length, -tx / length     # normal en el plano XZ
        x, z = path[i]
        rings.append([bm.verts.new((x + nx * sn * thick * 0.5, y_mid + sw * width * 0.5, z + nz * sn * thick * 0.5))
                      for sn, sw in ((1, 1), (1, -1), (-1, -1), (-1, 1))])
    for i in range(n):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def belt_tangents(c1, r1, c2, r2):
    # Tangentes exteriores (en el plano XZ) entre dos poleas: [(punto en 1, punto en 2), (…)].
    dx, dz = c2[0] - c1[0], c2[1] - c1[1]
    length = math.hypot(dx, dz)
    theta = math.atan2(dz, dx)
    alpha = math.acos((r1 - r2) / length)
    result = []
    for sign in (1, -1):
        a = theta + sign * alpha
        result.append(((c1[0] + r1 * math.cos(a), c1[1] + r1 * math.sin(a)), (c2[0] + r2 * math.cos(a), c2[1] + r2 * math.sin(a))))
    return result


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


def concrete(root, mat):
    finish("well_plinth", hub_prism(0.98, 0.1, 0.0, PLINTH_H, BODY_HY - 0.005), SEAM, root, mat, bevel=0.01, smooth=True, sharp=50.0)   # a ras del cuerpo en los lados de las bocas
    # Cuerpo: un bloque por panel, cada uno con su tono, y una junta oscura entre ellos.
    k = 0
    for ix in range(PANELS_X):
        for iy in range(PANELS_Y):
            x0 = -BODY_HX + 2 * BODY_HX * ix / PANELS_X
            x1 = -BODY_HX + 2 * BODY_HX * (ix + 1) / PANELS_X
            y0 = -BODY_HY + 2 * BODY_HY * iy / PANELS_Y
            y1 = -BODY_HY + 2 * BODY_HY * (iy + 1) / PANELS_Y
            panel = box((x0 + x1) / 2, (y0 + y1) / 2, (PLINTH_H + BODY_Z1) / 2, x1 - x0 - SEAM_W, y1 - y0 - SEAM_W, BODY_Z1 - PLINTH_H)
            finish("well_panel_%d" % k, panel, CONCRETE[(ix * 2 + iy) % len(CONCRETE)], root, mat, bevel=0.008, smooth=True, sharp=50.0)
            k += 1
    core = box(0, 0, (PLINTH_H + BODY_Z1) / 2 - 0.005, 2 * BODY_HX - 0.02, 2 * BODY_HY - 0.02, BODY_Z1 - PLINTH_H - 0.02)
    finish("well_seams", core, SEAM, root, mat, smooth=False)
    # Agujeros de los tirantes del encofrado: dos filas en cada cara, entre las bocas.
    tie = 0
    for side, sign in (("e", 1), ("w", -1)):
        for y in (-0.45, 0.0, 0.45):
            for z in (0.24, 0.46):
                t = tube_3d((sign * (BODY_HX - 0.006), y, z), (sign * (BODY_HX + 0.003), y, z), 0.022)
                finish("well_tie_%d" % tie, t, TIE, root, mat, smooth=False); tie += 1
    for side, sign in (("n", 1), ("s", -1)):
        for x in (0.0,):   # entre las dos bocas de cada lado
            for z in (0.24, 0.46):
                t = tube_3d((x, sign * (BODY_HY - 0.006), z), (x, sign * (BODY_HY + 0.003), z), 0.022)
                finish("well_tie_%d" % tie, t, TIE, root, mat, smooth=False); tie += 1


def pump(root, mat):
    # Boca del pozo: cabezal de cobre con mirilla de cristal (el agua dentro) y prensaestopas de latón.
    z = BODY_Z1
    # Cabezal (sesión 52, César: «demasiado recto»): cilindros de cantos redondeados en lugar de prismas hexagonales, con dos
    # collares de latón que sujetan la mirilla de cristal y una tuerca del prensaestopas encima.
    SIDES = 16
    parts = [("well_casing_flange", round_cyl(0.17, z, z + 0.05, SIDES, 0.014), BRASS_DARK),
             ("well_casing_low", round_cyl(0.11, z + 0.05, z + 0.1, SIDES, 0.008), COPPER),
             ("well_casing_ring_low", round_cyl(0.13, z + 0.075, z + 0.1, SIDES, 0.009), BRASS),
             ("well_water", lathe([(0.085, z + 0.1), (0.085, z + 0.26), (0.075, z + 0.262)], SIDES), WATER),
             ("glass_pane", round_cyl(0.118, z + 0.1, z + 0.3, SIDES, 0.012), GLASS),
             ("well_casing_ring_high", round_cyl(0.13, z + 0.3, z + 0.325, SIDES, 0.009), BRASS),
             ("well_casing_high", round_cyl(0.11, z + 0.3, z + 0.4, SIDES, 0.01), COPPER),
             ("well_stuffing_box", round_cyl(0.085, z + 0.4, z + 0.46, SIDES, 0.014), BRASS),
             ("well_gland_nut", round_cyl(0.058, z + 0.46, z + 0.495, 8, 0.01), BRASS_DARK)]
    for name, bm, color in parts:
        bmesh.ops.translate(bm, vec=(HEAD_X, 0, 0), verts=bm.verts)
        finish(name, bm, color, root, mat, smooth=True, sharp=35.0)
    # Caballete: dos patas en «A» a cada lado (y = ±0,3) hasta el eje del balancín.
    for sy in (-1, 1):
        for sx in (-1, 1):
            # Sesión 52 (César: las patas se pixelan): más lados y algo más gruesas, terminan en el eje (no en un punto
            # intermedio) y un manguito de latón tapa la unión donde se cruzan, sin cantos que parpadeen.
            leg = tube_3d((sx * 0.32, sy * 0.3, BODY_Z1 + 0.08), (0.0, sy * 0.3, BEAM_Z), 0.06, sides=12)
            finish("well_leg_%d_%d" % (sx, sy), leg, NEXUS, root, mat, smooth=True, sharp=35.0)
        finish("well_leg_sleeve_%d" % sy, tube_y(0.075, sy * 0.3 - 0.07, sy * 0.3 + 0.07, BEAM_Z), BRASS_DARK, root, mat, smooth=True, sharp=35.0)
        finish("well_leg_foot_%d" % sy, box(0, sy * 0.3, BODY_Z1 + 0.045, 0.82, 0.16, 0.09), NEXUS_DEEP, root, mat, bevel=0.01, smooth=True, sharp=50.0)
    finish("well_beam_axle", tube_y(0.045, -0.36, 0.36, BEAM_Z), BRASS, root, mat, smooth=True, sharp=35.0)
    # Balancín (bajo su pivote, en el eje): viga de dos chapas, cabeza de latón sobre la boca y el vástago que baja.
    beam = empty("pump_beam_pivot", root, (0.0, 0.0, BEAM_Z))
    for sy in (-1, 1):
        finish("pump_beam_plate_%d" % sy, box((BEAM_X0 + BEAM_X1) / 2 + 0.05, sy * 0.06, 0.0, BEAM_X1 - BEAM_X0 - 0.1, 0.04, 0.12), NEXUS, beam, mat, bevel=0.012, smooth=True, sharp=50.0)
    finish("pump_beam_head", box(HEAD_X, 0.0, -0.14, 0.12, 0.16, 0.34), BRASS, beam, mat, bevel=0.03, smooth=True, sharp=50.0)
    for sy in (-1, 1):
        finish("pump_beam_head_rim_%d" % sy, box(HEAD_X, sy * 0.085, -0.14, 0.13, 0.012, 0.35), BRASS_DARK, beam, mat, smooth=False)
    # Vástago (sesión 52): aparte del balancín, para que suba y baje en vertical (el balancín gira, el vástago no).
    rod_pivot = empty("pump_rod_pivot", root, (HEAD_X, 0.0, ROD_BASE_Z))
    finish("pump_rod", prism_z(0.018, 0.0, ROD_REST_LEN, 10, 0.0), COPPER, rod_pivot, mat, smooth=True, sharp=35.0)
    finish("pump_beam_pin", tube_y(0.035, -0.12, 0.12, 0.0, BEAM_X1 - 0.06), BRASS, beam, mat, smooth=True, sharp=35.0)
    # Manivela con contrapeso (bajo su pivote) en un poste; polea en el otro extremo de su eje.
    finish("well_crank_post", box(CRANK_X, -0.24, (BODY_Z1 + CRANK_Z) / 2, 0.1, 0.08, CRANK_Z - BODY_Z1), NEXUS_DARK, root, mat, bevel=0.012, smooth=True, sharp=50.0)
    crank = empty("pump_crank_pivot", root, (CRANK_X, 0.0, CRANK_Z))
    finish("pump_crank_wheel", hex_annulus(CRANK_R * 0.72, CRANK_R, -0.17, -0.12, 0.0), BRASS, crank, mat, smooth=True, sharp=35.0)
    finish("pump_crank_spoke", box(0, -0.145, 0, CRANK_R * 1.5, 0.03, 0.05), BRASS_DARK, crank, mat, smooth=False)
    finish("pump_crank_weight", box(0, -0.15, -CRANK_R * 0.55, CRANK_R * 0.9, 0.05, CRANK_R * 0.45), NEXUS_DEEP, crank, mat, bevel=0.012, smooth=True, sharp=50.0)   # fino: la biela pasa por delante
    finish("pump_crank_axle", tube_y(0.03, -0.29, BELT_Y + 0.03, 0.0), BRASS, crank, mat, smooth=True, sharp=35.0)   # acaba DENTRO del buje (su cara está en BELT_Y + 0,04): coplanares parpadeaban (sesión 52)
    finish("pump_crank_hub", tube_y(0.06, -0.2, -0.125, 0.0), BRASS_DARK, crank, mat, smooth=True, sharp=35.0)
    pulley("pump_crank_pulley", crank, mat, 0.0, 0.0, CRANK_PULLEY_R, BELT_Y, COPPER)
    # Botón de la manivela y biela (sesión 52): la biela es una varilla de largo fijo con su propio pivote, que Godot pone en el
    # botón y gira hacia el perno del balancín. Aquí se deja en reposo (botón arriba, balancín en su extremo).
    finish("pump_crank_pin", tube_y(0.025, -0.17, PITMAN_Y + 0.02, PIN_R), BRASS, crank, mat, smooth=True, sharp=35.0)
    pin_rest = Vector((CRANK_X, PITMAN_Y, CRANK_Z + PIN_R))
    beam_rest = Vector((BEAM_ARM, PITMAN_Y, BEAM_Z))
    pitman_len = (beam_rest - pin_rest).length
    pitman = empty("pump_pitman_pivot", root, pin_rest)
    pitman.rotation_euler = (0.0, -math.atan2(beam_rest.z - pin_rest.z, beam_rest.x - pin_rest.x), 0.0)
    finish("pump_pitman", tube_3d((0.0, 0.0, 0.0), (pitman_len, 0.0, 0.0), 0.02), NEXUS, pitman, mat, smooth=True, sharp=35.0)
    # Motor eléctrico, su polea por fuera (y = 0,24) y la correa hasta la polea de la manivela.
    motor_z = BODY_Z1 + 0.16
    finish("well_motor", box(MOTOR_X, 0.06, motor_z, 0.26, 0.34, 0.3), NEXUS, root, mat, bevel=0.03, smooth=True, sharp=50.0)
    for k in range(3):
        finish("well_motor_fin_%d" % k, box(MOTOR_X, -0.04 + 0.1 * k, motor_z + 0.155, 0.22, 0.02, 0.03), NEXUS_DARK, root, mat, smooth=False)
    motor_pivot = empty("pump_motor_pivot", root, (MOTOR_X, 0.0, motor_z))   # la polea del motor gira (sesión 52)
    pulley("pump_motor_pulley", motor_pivot, mat, 0.0, 0.0, MOTOR_PULLEY_R, BELT_Y, COPPER)
    # Correa cerrada que rodea las dos poleas, metida en sus ranuras.
    finish("well_belt", belt_loop((MOTOR_X, motor_z), MOTOR_PULLEY_R, (CRANK_X, CRANK_Z), CRANK_PULLEY_R, BELT_Y), HOLE, root, mat, smooth=True, sharp=50.0)
    cable_socket.add_socket(finish, root, mat, (MOTOR_X + 0.13, 0.06, motor_z), (1.0, 0.0, 0.0))


def build():
    clear_previous()
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)
    concrete(root, mat)
    pump(root, mat)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children_recursive if o.type == "MESH")
    print(ROOT, tris, "triángulos")


build()
