# Puerto estándar de cinta (B3, D-079; v4 en la sesión 51: marco hexagonal alargado y redondeado, franja de color
# alrededor de la boca, tornillos de latón y placa de flechas en relieve, como el puerto de fluidos). Genera en la escena abierta dos objetos, «port_input» y
# «port_output», iguales salvo la flecha: verde y hacia dentro (entrada) o ámbar y hacia fuera (salida).
# Convenciones: el puerto se modela en el lado NORTE (+Y) de una casilla de 1 m. El origen es el centro
# de la casilla, a ras de suelo, así que Godot solo tiene que ponerlo en el centro de la casilla del
# puerto y girarlo según su lado. La cara exterior queda a ras del borde de la casilla (y = 0,5).
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Si los objetos ya existen, los rehace.
# Dónde tocar: las medidas están en las constantes de abajo; los colores, como (fila, columna).

import bpy
import bmesh
import math
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"

WIDTH = 0.8            # ancho del marco (X)
DEPTH = 0.25           # fondo del marco (Y): de y = 0,25 a y = 0,5
HEIGHT = 0.6           # alto del marco (Z)
MOUTH_W = 0.31         # media anchura de la boca: 0,62 m de punta a punta (hexágono alargado)
MOUTH_H = 0.19         # media altura de la boca: 0,38 m entre los lados planos de arriba y abajo
# Cinta estándar: banda de unos 0,55 m de ancho, que entra en la boca con holgura.
HEX_Z = 0.30           # centro de la boca: base plana a 0,11 m, sobre la cinta (0,1 m)
OUTER_Y = 0.485        # cara exterior, 1,5 cm dentro del borde: los remaches llegan justo al borde (0,5)

FRAME = (5, 3)         # gris del Nexo
MOUTH = (5, 6)         # interior oscuro
ARROW_IN = (2, 2)      # verde: entra
ARROW_OUT = (6, 2)     # ámbar: sale
RIVET = (5, 2)         # tornillos del bisel, gris claro (sobre el bisel oscuro)
BEZEL = (5, 4)         # bisel hundido alrededor de la boca, anillo del túnel, cantoneras y placa de la flecha
BEZEL_W = 0.035        # ancho del bisel alrededor de la boca
BEZEL_D = 0.02         # lo que se hunde el bisel en la cara exterior
# Detalles v2 (César: «los puertos son lo más básico y lo que más se ve»). Nada sobresale por delante de la
# casilla (y = 0,5) ni cambia la boca o el fondo: la unión con máquinas y cintas no cambia.
BAND_TEXTURE = "//../../assets/textures/belt_band.png"
BAND_TEX_PER_M = 2     # repeticiones de la textura de la banda por metro: el TEX_PER_M de conveyor_blockout.py
TONGUE_SHELL = (5, 3)  # artesa de la lengüeta: el mismo gris que el marco y que la cinta


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_band_material():
    # El mismo material «belt_band» que la cinta (en Godot, el .tres compartido que hace avanzar la banda).
    mat = bpy.data.materials.get("belt_band")
    if mat is not None:
        return mat
    img = bpy.data.images.load(BAND_TEXTURE, check_existing=True)
    mat = bpy.data.materials.new("belt_band")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-350, 0)
    tex.image = img
    tex.interpolation = "Closest"
    bsdf.inputs["Roughness"].default_value = 0.9
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def get_palette_material():
    mat = bpy.data.materials.get("palette")
    if mat is not None:
        return mat
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    mat = bpy.data.materials.new("palette")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-350, 0)
    tex.image = img
    tex.interpolation = "Closest"
    bsdf.inputs["Roughness"].default_value = 0.8
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def hex_rivet(center, normal, r: float = 0.017, depth: float = 0.02, bm=None):
    # Remache o tornillo HEXAGONAL (guía de arte: nada de cubitos): prisma de 6 lados con el eje en
    # `normal`, medio hundido en la superficie. Con `bm`, se añade a esa malla y devuelve sus caras.
    target = bm if bm is not None else bmesh.new()
    n = Vector(normal).normalized()
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(n).to_matrix()
    c = Vector(center)
    low, high = [], []
    for i in range(6):
        a = 2.0 * math.pi * i / 6
        p = Vector((r * math.cos(a), r * math.sin(a), 0.0))
        low.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, -depth / 2)))))
        high.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, depth / 2)))))
    faces = [target.faces.new(list(reversed(low))), target.faces.new(high)]
    for i in range(6):
        j = (i + 1) % 6
        faces.append(target.faces.new((low[i], low[j], high[j], high[i])))
    bmesh.ops.recalc_face_normals(target, faces=faces)
    return faces if bm is not None else target


def hex_prism(bm, w: float, h: float, y0: float, y1: float, cz: float) -> list:
    # Prisma hexagonal ALARGADO a lo largo de Y: puntas a ±w en X, lados planos arriba y abajo a ±h.
    # Las esquinas de arriba y abajo se retiran h · tan 30° de las puntas, como en un hexágono regular.
    k = w - h * math.tan(math.radians(30))
    outline = [(w, 0.0), (k, h), (-k, h), (-w, 0.0), (-k, -h), (k, -h)]
    front, back = [], []
    for (ox, oz) in outline:
        x, z = ox, cz + oz
        back.append(bm.verts.new((x, y0, z)))
        front.append(bm.verts.new((x, y1, z)))
    faces = [bm.faces.new(back), bm.faces.new(list(reversed(front)))]
    for i in range(6):
        j = (i + 1) % 6
        faces.append(bm.faces.new((back[i], back[j], front[j], front[i])))
    return faces


def box_faces(bm, size, center) -> list:
    # Caja añadida a `bm`; devuelve sus caras.
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    cx, cy, cz = center
    v = [bm.verts.new((cx + sx * hx, cy + sy * hy, cz + sz * hz))
         for sx, sy, sz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
    faces = [bm.faces.new(f) for f in ((v[0], v[3], v[2], v[1]), (v[4], v[5], v[6], v[7]), (v[0], v[1], v[5], v[4]),
                                       (v[2], v[3], v[7], v[6]), (v[1], v[2], v[6], v[5]), (v[3], v[0], v[4], v[7]))]
    return faces


def tunnel_ring(bm, y: float) -> list:
    # Aro dentro del túnel (paredes de arriba y techo): la mitad de arriba del hexágono de la boca, metida
    # 2 cm hacia dentro, de 3 cm de largo.
    w, h = MOUTH_W, MOUTH_H
    k = w - h * math.tan(math.radians(30))
    outer = [(w, 0.0), (k, h), (-k, h), (-w, 0.0)]
    inset = 0.02
    inner = [(w - inset * 1.15, 0.0), (k - inset * 0.58, h - inset), (-k + inset * 0.58, h - inset), (-w + inset * 1.15, 0.0)]
    faces = []
    rows = []
    for yy in (y - 0.015, y + 0.015):
        rows.append(([bm.verts.new((x, yy, HEX_Z + z)) for x, z in outer], [bm.verts.new((x, yy, HEX_Z + z)) for x, z in inner]))
    (o0, i0), (o1, i1) = rows
    for a in range(3):
        b = a + 1
        faces.append(bm.faces.new((i0[a], i0[b], i1[b], i1[a])))   # cara de dentro
        faces.append(bm.faces.new((o0[a], o0[b], i0[b], i0[a])))   # canto de atrás
        faces.append(bm.faces.new((o1[a], i1[a], i1[b], o1[b])))   # canto de delante
    for side in (0, 3):
        faces.append(bm.faces.new((o0[side], i0[side], i1[side], o1[side])))
    return faces


def hex_strip(bm, d_in: float, d_out: float, y0: float, y1: float) -> list:
    # Aro que rodea TODO el hexágono del bisel, separado de él entre d_in y d_out (César, sesión 49).
    # Devuelve sus caras.
    def path(d: float):
        w, h = MOUTH_W + BEZEL_W, MOUTH_H + BEZEL_W
        # Desplazar un hexágono `d` hacia fuera: las puntas se alejan d / cos 30°, los lados planos d.
        w2, h2 = w + d / math.cos(math.radians(30)), h + d
        k2 = w2 - h2 * math.tan(math.radians(30))
        return [(w2, 0.0), (k2, h2), (-k2, h2), (-w2, 0.0), (-k2, -h2), (k2, -h2)]
    rows = {}
    for key, d in (("o", d_out), ("i", d_in)):
        for yy in (y0, y1):
            rows[(key, yy)] = [bm.verts.new((x, yy, HEX_Z + z)) for x, z in path(d)]
    of, ob, inf, inb = rows[("o", y1)], rows[("o", y0)], rows[("i", y1)], rows[("i", y0)]
    faces = []
    for a in range(6):
        b = (a + 1) % 6
        faces.append(bm.faces.new((inf[a], inf[b], of[b], of[a])))   # cara de delante
        faces.append(bm.faces.new((ob[a], ob[b], inb[b], inb[a])))   # cara de atrás
        faces.append(bm.faces.new((of[a], of[b], ob[b], ob[a])))     # canto de fuera
        faces.append(bm.faces.new((inb[a], inb[b], inf[b], inf[a]))) # canto de dentro
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return faces


# --- v4 (sesión 51, César): marco hexagonal alargado y redondeado, como el puerto de fluidos ---
# Boca en ARCO (César: la cinta chocaba con los lados inclinados): mitad de arriba hexagonal y lados rectos abajo, con el
# ancho del carril de la cinta (0,34 m de medio ancho a 0,23 m de alto; su franja naranja, 0,38 m). Es el perfil de la
# artesa, «medio hexágono». Mismo alto que antes (de 0,11 a 0,49 m, centro 0,3): tubería, lengüeta y máquinas no cambian.
# Esquinas en (x, z), en orden: punta derecha, techo, punta izquierda y abajo.
MOUTH_ARCH = [(0.355, 0.27), (0.215, 0.49), (-0.215, 0.49), (-0.355, 0.27), (-0.355, 0.11), (0.355, 0.11)]
BAND_ARCH = [(0.4, 0.285), (0.24, 0.535), (-0.24, 0.535), (-0.4, 0.285), (-0.4, 0.07), (0.4, 0.07)]
FRAME_ARCH = [(0.44, 0.3), (0.27, 0.6), (-0.27, 0.6), (-0.44, 0.3), (-0.44, 0.0), (0.44, 0.0)]
ROUND = 0.2                      # fracción de cada lado que ocupa el redondeo de las esquinas
ROUND_POINTS = 3
BAND_W = 0.045                   # franja de color alrededor de la boca (verde entra, ámbar sale)
BRASS = (10, 2)
SEAT = (5, 5)                    # rebaje donde asienta la placa de las flechas
PLATE = (5, 4)


def rounded_hex(w: float, h: float, k_bottom: float = None):
    # Hexágono alargado (puntas a ±w en X, lados planos a ±h en Z) con las esquinas redondeadas; lista de (x, z).
    # `k_bottom`: medio ancho del lado de abajo, si no es el del hexágono regular (el marco tiene el pie ancho).
    k = w - h * math.tan(math.radians(30))
    kb = k if k_bottom is None else k_bottom
    corners = [Vector((w, 0.0)), Vector((k, h)), Vector((-k, h)), Vector((-w, 0.0)), Vector((-kb, -h)), Vector((kb, -h))]
    out = []
    for i in range(6):
        c, prev, nxt = corners[i], corners[i - 1], corners[(i + 1) % 6]
        a, b = c + (prev - c) * ROUND, c + (nxt - c) * ROUND
        for n in range(ROUND_POINTS):
            t = n / (ROUND_POINTS - 1)
            out.append(a * (1 - t) ** 2 + c * 2 * t * (1 - t) + b * t ** 2)
    return out


def rounded_poly(corners):
    # Contorno de esquinas [(x, z)] con las esquinas redondeadas (misma cantidad de puntos para todos); lista de Vector.
    cs = [Vector(c) for c in corners]
    out = []
    for i in range(len(cs)):
        c, prev, nxt = cs[i], cs[i - 1], cs[(i + 1) % len(cs)]
        a, b = c + (prev - c) * ROUND, c + (nxt - c) * ROUND
        for n in range(ROUND_POINTS):
            t = n / (ROUND_POINTS - 1)
            out.append(a * (1 - t) ** 2 + c * 2 * t * (1 - t) + b * t ** 2)
    return out


def poly_prism_y(bm, outline, y0: float, y1: float) -> list:
    # Prisma a lo largo de Y con el contorno `outline` [Vector (x, z)]; devuelve sus caras.
    back = [bm.verts.new((p.x, y0, p.y)) for p in outline]
    front = [bm.verts.new((p.x, y1, p.y)) for p in outline]
    faces = [bm.faces.new(back), bm.faces.new(list(reversed(front)))]
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        faces.append(bm.faces.new((back[i], back[j], front[j], front[i])))
    return faces


def hex_annulus_y(bm, outer, inner, y0: float, y1: float, cz: float) -> dict:
    # Aro entre dos contornos (misma cantidad de puntos) a lo largo de Y. Devuelve sus caras por grupo.
    of = [bm.verts.new((p.x, y1, cz + p.y)) for p in outer]
    ob = [bm.verts.new((p.x, y0, cz + p.y)) for p in outer]
    inf = [bm.verts.new((p.x, y1, cz + p.y)) for p in inner]
    inb = [bm.verts.new((p.x, y0, cz + p.y)) for p in inner]
    groups = {"front": [], "back": [], "outer": [], "inner": []}
    n = len(outer)
    for a in range(n):
        b = (a + 1) % n
        groups["front"].append(bm.faces.new((inf[a], inf[b], of[b], of[a])))
        groups["back"].append(bm.faces.new((ob[a], ob[b], inb[b], inb[a])))
        groups["outer"].append(bm.faces.new((of[a], of[b], ob[b], ob[a])))
        groups["inner"].append(bm.faces.new((inb[a], inb[b], inf[b], inf[a])))
    return groups


def prism_up(bm, outline, cx: float, cy: float, z0: float, z1: float) -> list:
    # Prisma vertical de contorno `outline` [(x, y)] en planta; devuelve sus caras.
    low = [bm.verts.new((cx + x, cy + y, z0)) for x, y in outline]
    high = [bm.verts.new((cx + x, cy + y, z1)) for x, y in outline]
    faces = [bm.faces.new(list(reversed(low))), bm.faces.new(high)]
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        faces.append(bm.faces.new((low[i], low[j], high[j], high[i])))
    return faces


def build_port(name: str, inward: bool, arrow_color: tuple, mat) -> None:
    for child_name in ("belt_tongue_" + name.split("_")[-1],):
        old_child = bpy.data.objects.get(child_name)
        if old_child is not None:
            child_mesh = old_child.data
            bpy.data.objects.remove(old_child, do_unlink=True)
            if child_mesh is not None and child_mesh.users == 0:
                bpy.data.meshes.remove(child_mesh)
    old = bpy.data.objects.get(name)
    if old is not None:
        old_mesh = old.data
        bpy.data.objects.remove(old, do_unlink=True)
        if old_mesh is not None and old_mesh.users == 0:
            bpy.data.meshes.remove(old_mesh)

    bm = bmesh.new()
    colors = {}
    def paint(faces, color):
        for f in faces:
            colors[f] = color
    y0, y1 = OUTER_Y - DEPTH, OUTER_Y
    mouth = rounded_poly(MOUTH_ARCH)
    band = rounded_poly(BAND_ARCH)
    frame = rounded_poly(FRAME_ARCH)
    # 1) Marco: hexágono alargado y redondeado, con el túnel de la boca (oscuro por dentro).
    body = hex_annulus_y(bm, frame, band, y0, y1 - 0.012, 0.0)
    paint(body["front"] + body["back"] + body["outer"], FRAME)
    paint(body["inner"], MOUTH)
    # 2) Franja de color alrededor de la boca, a ras de la cara (sobresale 1,2 cm del marco).
    strip = hex_annulus_y(bm, band, mouth, y1 - 0.03, y1, 0.0)
    paint(strip["front"] + strip["outer"], arrow_color)
    paint(strip["inner"] + strip["back"], MOUTH)
    tunnel = hex_annulus_y(bm, band, mouth, y0, y1 - 0.03, 0.0)
    paint(tunnel["inner"], MOUTH)
    paint(tunnel["front"] + tunnel["back"] + tunnel["outer"], MOUTH)
    # 3) Tapón oscuro al fondo del túnel (por detrás, del gris del marco: no asoma si la máquina no lo tapa).
    # Sesión 51: 5 cm de grosor (antes 3): el frente queda por delante de los sillares del horno (3 cm) y no parpadea
    plug = poly_prism_y(bm, mouth, y0, y0 + 0.05)
    paint(plug, MOUTH)
    # 4) Cuatro tornillos de latón en el marco, entre la franja y el borde (en las puntas y arriba; abajo queda la artesa).
    for n in range(4):
        k = n * ROUND_POINTS + ROUND_POINTS // 2
        p = (band[k] + frame[k]) * 0.5
        paint(hex_rivet((p.x, y1 - 0.012, p.y), (0, 1, 0), 0.016, 0.02, bm=bm), BRASS)
    # 5) Placa de las flechas en lo alto, como la del puerto de fluidos: rebaje, hexágono en relieve, dos tornillos y tres
    #    flechas que apuntan a +Y (salida) o a −Y (entrada).
    top = FRAME_ARCH[1][1]
    y_mid = (y0 + y1) / 2
    plate_outline = [(p.x, p.y) for p in rounded_hex(0.15, 0.085)]
    seat_outline = [(p.x, p.y) for p in rounded_hex(0.165, 0.097)]
    paint(prism_up(bm, seat_outline, 0.0, y_mid, top - 0.01, top + 0.003), SEAT)
    paint(prism_up(bm, plate_outline, 0.0, y_mid, top - 0.005, top + 0.016), PLATE)
    for sx in (-1, 1):
        paint(hex_rivet((sx * 0.11, y_mid, top + 0.018), (0, 0, 1), 0.012, 0.01, bm=bm), BRASS)
    sign = -1.0 if inward else 1.0
    ca, ct, cd, cstep = 0.06, 0.017, 0.03, 0.04
    chevron = [(-ca, 0.0), (0.0, cd), (ca, 0.0), (ca, -ct), (0.0, cd - ct), (-ca, -ct)]
    shift = -((cd + 2 * cstep) - ct) / 2
    for n in range(3):
        base = shift + n * cstep
        outline = [(x, sign * (base + y)) for x, y in chevron]
        if sign < 0:
            outline.reverse()
        paint(prism_up(bm, outline, 0.0, y_mid, top + 0.012, top + 0.024), arrow_color)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        target = swatch_uv(*colors.get(f, FRAME))
        for loop in f.loops:
            loop[uv].uv = target
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(35))
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    tris += build_tongue(obj, mat)
    print(name, "triángulos (con lengüeta):", tris)


# Perfil de la pared de la cinta (copiado de conveyor_blockout.py, `wall_profile`): si cambia allí, cambiarlo aquí.
BELT_BAND_HALF, BELT_BAND_TOP, BELT_BAND_THICK = 0.19, 0.125, 0.01
BELT_WALL_TOP_X, BELT_WALL_TOP_Z, BELT_LIP = 0.27, 0.23, 0.08
BELT_SHELL_BOTTOM, BELT_KNEE_Z = (0.29, 0.06), 0.13
BELT_ROUND, BELT_ROUND_POINTS = 0.3, 4


def belt_wall_profile():
    bx, bz = BELT_SHELL_BOTTOM
    floor_z = BELT_BAND_TOP - BELT_BAND_THICK
    xo = BELT_WALL_TOP_X + BELT_LIP
    pts = [(xo, BELT_WALL_TOP_Z), (BELT_WALL_TOP_X, BELT_WALL_TOP_Z), (BELT_BAND_HALF, floor_z), (BELT_BAND_HALF, bz), (bx, bz),
           (xo, BELT_KNEE_Z)]
    out = []
    for i, c in enumerate(pts):
        c = Vector(c)
        if i not in (0, 1, 5):
            out.append((c.x, c.y))
            continue
        prev, nxt = Vector(pts[i - 1]), Vector(pts[(i + 1) % len(pts)])
        a, b = c + (prev - c) * BELT_ROUND, c + (nxt - c) * BELT_ROUND
        for k in range(BELT_ROUND_POINTS):
            t = k / (BELT_ROUND_POINTS - 1)
            p = a * (1 - t) ** 2 + c * 2 * t * (1 - t) + b * t ** 2
            out.append((p.x, p.y))
    return out


def build_tongue(port_obj, mat) -> int:
    # Lengüeta de cinta dentro de la boca: el mismo perfil de MEDIO HEXÁGONO que la cinta (artesa gris)
    # y su misma banda animada (material «belt_band»), para que la cinta parezca seguir dentro de la máquina. Godot la
    # muestra SOLO si el puerto está conectado. Se llama «belt_tongue_input» o «belt_tongue_output».
    # Los números del perfil son los de conveyor_blockout.py: si cambian allí, cambiarlos aquí.
    # v4 (sesión 51, César): el perfil redondeado de la pared de la cinta (conveyor_blockout.py, `wall_profile`), con las
    # dos paredes y el fondo en una sola pieza, para que la cinta siga dentro de la boca sin escalón.
    band_half, band_top = 0.19, 0.125
    name = "belt_tongue_" + port_obj.name.split("_")[-1]
    y0, y1 = OUTER_Y - DEPTH + 0.03, OUTER_Y + 0.015   # del tapón del fondo al borde de la casilla
    east = belt_wall_profile()
    i_floor = next(i for i, (x, z) in enumerate(east) if abs(x - BELT_BAND_HALF) < 1e-6 and z > BELT_SHELL_BOTTOM[1] + 1e-6)
    i_bottom = next(i for i, (x, z) in enumerate(east) if abs(x - BELT_BAND_HALF) < 1e-6 and abs(z - BELT_SHELL_BOTTOM[1]) < 1e-6)
    top_part = east[:i_floor + 1]            # de fuera arriba a la orilla de la banda
    bottom_part = east[i_bottom + 1:]        # del fondo de fuera al codo
    mirror = lambda pts: [(-x, z) for x, z in pts]
    profile = top_part + mirror(top_part)[::-1] + mirror(bottom_part)[::-1] + bottom_part
    bm = bmesh.new()
    back = [bm.verts.new((x, y0, z)) for x, z in profile]
    front = [bm.verts.new((x, y1, z)) for x, z in profile]
    shell = [bm.faces.new(back), bm.faces.new(list(reversed(front)))]
    for i in range(len(profile)):
        j = (i + 1) % len(profile)
        shell.append(bm.faces.new((back[i], back[j], front[j], front[i])))
    shell = set(shell)
    bmesh.ops.recalc_face_normals(bm, faces=list(shell))
    # Banda: una sola cara hacia arriba con el material «belt_band» de la cinta, para que avance con ella.
    band = bm.faces.new([bm.verts.new((-band_half, y0, band_top)), bm.verts.new((band_half, y0, band_top)),
                         bm.verts.new((band_half, y1, band_top)), bm.verts.new((-band_half, y1, band_top))])
    band.normal_update()
    if band.normal.z < 0.0:
        band.normal_flip()
    band.material_index = 1
    is_input = name.endswith("input")
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        if f is band:
            # Igual que la banda de la cinta: u a lo ancho, v a lo largo en el sentido de avance, 2 por metro,
            # con v entero en el borde de la casilla (y = 0,5) para que los chevrones casen con la cinta.
            # Entrada: los ítems van hacia dentro (−Y); salida: hacia fuera (+Y).
            for loop in f.loops:
                co = loop.vert.co
                if is_input:
                    loop[uv].uv = Vector(((band_half - co.x) / (2 * band_half), (0.5 - co.y) * BAND_TEX_PER_M))
                else:
                    loop[uv].uv = Vector(((co.x + band_half) / (2 * band_half), (co.y - 0.5) * BAND_TEX_PER_M))
            continue
        target = swatch_uv(*TONGUE_SHELL)
        for loop in f.loops:
            loop[uv].uv = target
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    mesh.materials.append(get_band_material())
    tongue = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(tongue)
    tongue.parent = port_obj
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(40))   # como la cinta (SMOOTH de conveyor_blockout.py): misma luz, sin corte
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def build() -> None:
    cube = bpy.data.objects.get("Cube")
    if cube is not None:
        bpy.data.objects.remove(cube, do_unlink=True)
    mat = get_palette_material()
    build_port("port_input", True, ARROW_IN, mat)
    build_port("port_output", False, ARROW_OUT, mat)


build()
