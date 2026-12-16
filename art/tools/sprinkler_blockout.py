# Aspersor (sesión 52; `Fluidos.md` §5; César: «extraerán el agua del subsuelo, solo a cables»). 1×1: toma el agua del
# subsuelo (no lleva tuberías), solo pide cable, y su cabezal gira soltando un chorro que riega la casilla de alrededor
# (3 × 3). La tierra de una parcela se humedece cuando el chorro pasa por su casilla (César).
# Convenciones: norte = +Y, este = +X, origen en el centro de la huella a ras de suelo, todo dentro de x, y ∈ [−0,5, 0,5].
#
# Para Godot:
#   - sprinkler_head_pivot: la cabeza de hormiga, que gira alrededor del eje vertical (en Blender, Z). Sus dos antenas
#     acodadas son las boquillas, una a cada lado;
#   - sprinkler_nozzle y sprinkler_nozzle_b (vacíos bajo la cabeza): las puntas de las boquillas; su +X apunta hacia fuera
#     y hacia arriba, en la dirección del chorro;
#   - glass_pane: el cristal del depósito (Godot le pone material transparente); el agua va dentro;
#   - la toma de cable común, en la cara este del cuerpo.
#
# Uso: con art/buildings/sprinkler.blend abierto → Alt+P. Borra y rehace «sprinkler».
# Exportar: export_hierarchy("sprinkler", "//../../assets/models/buildings/sprinkler.glb") (export_glb.py).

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
BLUE = (14, 3)           # esmalte azul de los puertos de fluido: por aquí sale agua
NEXUS, NEXUS_DARK = (5, 2), (5, 4)
IRON, IRON_DARK = NEXUS, NEXUS_DARK   # hierro: el gris del Nexo
CONCRETE = (1, 3)
GLASS = (7, 0)
WATER = (7, 3)

sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # toma de cable común (Puertos-de-cable.md)

ROOT = "sprinkler"
PLINTH_R, PLINTH_H = 0.42, 0.07        # base hexagonal de hormigón
BODY_R, BODY_Z1 = 0.24, 0.34           # cuerpo hexagonal gris (con la toma de cable en su cara este)
HEAD_R = 0.13                          # radio de la cabeza (redonda, sesión 53)
HEAD_Z = 1.0                           # altura del eje del cabezal
PIPE_LOW_R = 0.15                      # tubo de abajo (con la toma de cable)
TANK_R, TANK_Z0, TANK_Z1 = 0.11, 0.5, 0.7   # mirilla de cristal entre dos bridas
PIPE_HIGH_R = 0.065                    # tubo de arriba: un poco más ancho que el cuello de cobre (0,05)
TILT = math.radians(28)                # las boquillas suben 28°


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


def hex_soft(r, z0, z1, b=0.015, angle=math.radians(30)):
    # Prisma hexagonal de aristas redondeadas (sesión 52, César: «hexagonal pero con bordes suavizados»): se achaflanan todas
    # las aristas con dos tramos, de modo que las esquinas del hexágono y sus bordes quedan curvos.
    bm = prism_z(r, z0, z1, 6, angle)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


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


def box(cx, cy, cz, sx, sy, sz):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(cx, cy, cz), verts=bm.verts)
    return bm


def sphere(r, sides=12, rings=6):
    # Esfera (cerrada) de radio r centrada en el origen.
    profile = [(max(r * math.sin(math.pi * k / rings), 1e-4), -r * math.cos(math.pi * k / rings)) for k in range(rings + 1)]
    return lathe(profile, sides)


def taper_hex(r0, r1, z0, z1, b=0.015, angle=math.radians(30)):
    # Prisma hexagonal que se estrecha de r0 (abajo) a r1 (arriba), con todas las aristas redondeadas.
    bm = bmesh.new()
    bottom = [bm.verts.new((r0 * math.cos(angle + math.pi * i / 3), r0 * math.sin(angle + math.pi * i / 3), z0)) for i in range(6)]
    top = [bm.verts.new((r1 * math.cos(angle + math.pi * i / 3), r1 * math.sin(angle + math.pi * i / 3), z1)) for i in range(6)]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


def build():
    clear_previous()
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)

    # Diseño v5 (sesión 52, César: «parece un faro, que tenga más aspecto de tubería»): una columna de tubos de hierro con
    # bridas atornilladas que se estrecha con reductores cónicos hasta el cuello de cobre de la hormiga, y una mirilla de
    # cristal entre dos bridas donde se ve el agua (como las de las tuberías).
    finish("sprinkler_plinth", hex_soft(PLINTH_R, 0.0, PLINTH_H, 0.022), CONCRETE, root, mat, smooth=True, sharp=60.0)

    def flange(name, r, z0, z1, bolt_r, bolts=6):
        finish(name, round_cyl(r, z0, z1, 16, 0.01), IRON_DARK, root, mat, smooth=True, sharp=35.0)
        for k in range(bolts):
            a = math.radians(30 + 360 / bolts * k)
            bolt = prism_z(0.016, z1 - 0.004, z1 + 0.014, 6, 0.0)
            bmesh.ops.translate(bolt, vec=(bolt_r * math.cos(a), bolt_r * math.sin(a), 0.0), verts=bolt.verts)
            finish("%s_bolt_%d" % (name, k), bolt, BRASS_DARK if k % 2 == 0 else IRON, root, mat, smooth=False)

    # Tubo de abajo, con la brida del suelo y la toma de cable.
    flange("sprinkler_flange_foot", 0.22, PLINTH_H, PLINTH_H + 0.045, 0.185, 6)   # solo aquí lleva tornillos
    finish("sprinkler_pipe_low", round_cyl(PIPE_LOW_R, PLINTH_H + 0.03, 0.4, 16, 0.012), IRON, root, mat, smooth=True, sharp=35.0)
    cable_socket.add_socket(finish, root, mat, (PIPE_LOW_R - 0.012, 0.0, 0.26), (1.0, 0.0, 0.0))   # sobre la brida de tornillos del suelo, sin tocarla (César)
    # Reductor y mirilla entre bridas.
    finish("sprinkler_reducer_low", lathe([(PIPE_LOW_R, 0.395), (TANK_R + 0.02, 0.455)], 16), IRON, root, mat, smooth=True, sharp=35.0)
    flange("sprinkler_flange_tank_low", TANK_R + 0.05, TANK_Z0 - 0.04, TANK_Z0 + 0.01, TANK_R + 0.03, 0)
    finish("sprinkler_water", lathe([(TANK_R - 0.018, TANK_Z0), (TANK_R - 0.018, TANK_Z1 - 0.05), (TANK_R - 0.032, TANK_Z1 - 0.045)], 16), WATER, root, mat, smooth=True, sharp=35.0)
    finish("glass_pane", round_cyl(TANK_R, TANK_Z0 - 0.005, TANK_Z1 + 0.005, 16, 0.008), GLASS, root, mat, smooth=True, sharp=35.0)
    flange("sprinkler_flange_tank_high", TANK_R + 0.05, TANK_Z1, TANK_Z1 + 0.05, TANK_R + 0.03, 0)
    # Reductor hasta el tubo de arriba, con una brida pequeña y una franja azul, y el cuello.
    finish("sprinkler_reducer_high", lathe([(TANK_R + 0.02, TANK_Z1 + 0.045), (PIPE_HIGH_R, TANK_Z1 + 0.12)], 16), IRON, root, mat, smooth=True, sharp=35.0)
    finish("sprinkler_pipe_high", round_cyl(PIPE_HIGH_R, TANK_Z1 + 0.11, HEAD_Z - 0.004, 16, 0.01), IRON, root, mat, smooth=True, sharp=35.0)
    finish("sprinkler_riser_band", round_cyl(PIPE_HIGH_R + 0.008, 0.86, 0.89, 16, 0.006), BLUE, root, mat, smooth=True, sharp=35.0)   # franja azul: sube agua
    flange("sprinkler_flange_neck", PIPE_HIGH_R + 0.03, HEAD_Z - 0.09, HEAD_Z - 0.05, PIPE_HIGH_R + 0.012, 0)

    # Cabeza de hormiga (gira): cabeza de cobre (sin ojos ni boca, César) y dos antenas acodadas que
    # terminan en las boquillas, una a cada lado.
    head = empty("sprinkler_head_pivot", root, (0.0, 0.0, HEAD_Z))
    # Sesión 53 (César): cabeza redonda, algo más grande y centrada en el eje, para que al girar no parezca oscilar.
    skull = sphere(HEAD_R, 18, 10)
    bmesh.ops.scale(skull, vec=(1.0, 1.0, 0.92), verts=skull.verts)
    bmesh.ops.translate(skull, vec=(0.0, 0.0, HEAD_R * 0.92 + 0.02), verts=skull.verts)
    finish("sprinkler_head", skull, COPPER, head, mat, smooth=True, sharp=80.0)
    finish("sprinkler_head_collar", round_cyl(0.05, -0.01, 0.06, 12, 0.01), COPPER, head, mat, smooth=True, sharp=60.0)
    for sy in (-1, 1):
        root_p = Vector((0.0, sy * 0.07, HEAD_R * 1.5))
        elbow = Vector((0.0, sy * 0.17, HEAD_R * 2.2 + 0.03))
        direction = Vector((0.0, sy * math.cos(TILT), math.sin(TILT)))
        tip = elbow + direction * 0.19
        finish("sprinkler_antenna_scape_%d" % (sy + 1), tube_3d(root_p, elbow, 0.022, sides=10), COPPER, head, mat, smooth=True, sharp=35.0)
        knob = sphere(0.033, 10, 6)
        bmesh.ops.translate(knob, vec=elbow, verts=knob.verts)
        finish("sprinkler_antenna_elbow_%d" % (sy + 1), knob, BRASS, head, mat, smooth=True, sharp=80.0)
        finish("sprinkler_antenna_%d" % (sy + 1), tube_3d(elbow, tip, 0.024, sides=10), COPPER, head, mat, smooth=True, sharp=35.0)
        mouth_start = tip + direction * 0.04
        mouth_end = tip + direction * 0.08
        finish("sprinkler_nozzle_tip_%d" % (sy + 1), tube_3d(tip, mouth_start, 0.04, sides=12), IRON, head, mat, smooth=True, sharp=50.0)
        finish("sprinkler_nozzle_mouth_%d" % (sy + 1), tube_3d(mouth_start, mouth_end, 0.045, sides=12), BLUE, head, mat, smooth=True, sharp=50.0)
        # Punta para Godot: +X en la dirección del chorro.
        nozzle = empty("sprinkler_nozzle" if sy == 1 else "sprinkler_nozzle_b", head, (0, 0, 0))
        nozzle.empty_display_type = "SINGLE_ARROW"
        side = Vector((0.0, 0.0, 1.0)).cross(direction).normalized()
        up = direction.cross(side).normalized()
        nozzle.matrix_basis = Matrix.Translation(mouth_end) @ Matrix((direction, side, up)).transposed().to_4x4()
        print("boquilla", nozzle.name, "radio %.3f altura %.3f" % (mouth_end.y * sy, HEAD_Z + mouth_end.z))

    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children_recursive if o.type == "MESH")
    print(ROOT, tris, "triángulos")


build()
