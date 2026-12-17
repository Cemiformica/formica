# Jambas de roca de la cascada de Isla Alba (sesión 41, opción A con César). Dos piezas de acantilado, una a cada lado
# de la caída, que tapan las paredes lisas de la garganta (el terreno no las deforma porque tocan el cauce y el agua) y
# sustituyen a las rocas medianas que había encima. Son losas apiladas como las repisas de los acantilados (LEDGE_STEP
# 1,1 m) y llevan el material «terrain_rock»: en Godot, el shader del terreno con `object_mode`, con los mismos estratos y
# la hierba en las caras de arriba.
# Desiguales a propósito (César): la del oeste es un contrafuerte ancho que baja en escalones hacia el río; la del este,
# un pilar estrecho y más alto, algo inclinado hacia fuera, con la punta rota y un trozo caído al pie.
# Para que no parezcan puestas encima: la parte de atrás se mete en la ladera, las losas de abajo se hunden por debajo
# del fondo del río y las de arriba se funden con lo alto (6 m).
#
# Coordenadas: las dos jambas comparten origen, el lado oeste de la garganta en la línea del filo y a la altura del río
# (en Godot, (95, 0, 53)). En Blender, +X es el mismo X de Godot (hacia el este) y -Y es +Z de Godot (río abajo); la
# garganta va de x = 0 a x = 4.
# Ninguna entra más de 0,35 m en la garganta (la cortina se mete 0,6 m en la roca de cada lado: queda tapada).
#
# Uso: con art/props/cascade_rocks.blend abierto, Editor de texto → abrir → Alt+P (o exec). Borra y rehace las dos piezas.
# Exportar: export_hierarchy("cascade_rocks", "//../../assets/models/props/cascade_rocks.glb") (export_glb.py).
# Dónde tocar: WEST y EAST (rectángulo y alturas de cada losa), SINK y las semillas.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

ROCK_MATERIAL = "terrain_rock"   # en Godot, `assets/materials/terrain_rock.tres` (el shader del terreno)
ROOT = "cascade_rocks"
SINK = 0.9                       # lo que bajan las losas de abajo (el fondo del río está a 0,8 m)
GORGE = 4.0                      # anchura de la garganta (casillas `C`)

# Losas de cada jamba: (x de, x a, y de, y a, z de abajo, z de arriba). Losas casi rectangulares, con las esquinas
# achaflanadas y los bordes movidos al azar: con losas redondas no se podía tapar la esquina de la pared sin que la roca
# sobresaliera mucho (segundo boceto). y negativa = río abajo.
# Paredes que hay que tapar (las lisas): la de la garganta (x = 0 al oeste, x = 4 al este) y su esquina con la pared de
# delante (y = −1). Cada losa queda 0,15–0,35 m por delante de esas paredes y entra mucho en la ladera; cada capa entra o
# sale un poco respecto a la de abajo, como las repisas.
# En el plano: al oeste, lo alto llega hasta y = −1 (x de −2 a 0) y hasta y = −2 más allá; al este, la casilla alta es
# x 4–5, y −1–0, con playa al este y al sur, y lo alto sigue río arriba (y > 0).
WEST = [
    (-4.2, 0.35, -1.7, 1.0, -SINK, 0.7),       # pie ancho que baja al río y se alarga hacia el oeste
    (-3.0, 0.3, -1.45, 1.2, 0.6, 2.1),
    (-1.3, 0.42, -2.0, -0.4, 0.5, 2.85),       # bulto que sobresale en la esquina: rompe el rectángulo
    (-2.6, 0.12, -1.2, 1.3, 2.0, 2.8),         # entra: repisa
    (-2.9, 0.3, -1.4, 1.4, 2.7, 4.25),         # sale otra vez, capa alta
    (-2.5, 0.18, -1.3, 1.5, 4.15, 4.8),        # capa fina
    (-3.1, 0.25, -1.35, 1.6, 4.7, 5.75),
    (-3.4, 0.15, -1.15, 1.7, 5.65, 6.2),       # remate: se funde con lo alto
    (-1.0, 0.1, 0.9, 1.75, 5.95, 6.35),        # repisa pequeña sobre el labio, donde estaban las rocas
    (-4.6, -2.4, -2.6, -1.2, -0.3, 0.55),      # escalón al pie, en la tierra baja del oeste
]
EAST = [
    (3.7, 5.45, -1.55, 0.6, -SINK, 1.6),
    (3.95, 5.3, -1.2, 0.75, 1.5, 2.3),         # entra mucho: una muesca
    (3.7, 5.4, -1.4, 0.7, 2.2, 3.9),
    (3.8, 5.2, -1.15, 0.8, 3.8, 4.5),          # entra
    (3.62, 5.35, -1.3, 0.9, 4.4, 6.35),        # capa alta hasta lo alto
    (3.95, 5.05, -0.85, 0.35, 6.25, 7.3),      # punta del pilar, más de 1 m por encima de lo alto
]
EAST_LEAN = math.radians(2.0)    # el pilar se inclina hacia fuera (hacia +X), girando sobre su pie
EAST_PIVOT = (4.6, -0.45)
# Punta rota del pilar (una losa caída de lado sobre la punta) y trozo caído al pie, en la playa.
EAST_CAP = (4.2, 5.2, -0.65, 0.15, 7.2, 7.5)
EAST_FALLEN = (5.4, 6.4, -2.3, -1.6, -0.25, 0.45)


def get_rock_material():
    # En Blender, solo para verlo: estratos de 1,1 m en tres tonos rojizos (en Godot lo sustituye el shader del terreno).
    mat = bpy.data.materials.get(ROCK_MATERIAL) or bpy.data.materials.new(ROCK_MATERIAL)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.9
    coord = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    div = nt.nodes.new("ShaderNodeMath"); div.operation = "DIVIDE"; div.inputs[1].default_value = 1.1
    frac = nt.nodes.new("ShaderNodeMath"); frac.operation = "FRACT"
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    els[0].position = 0.0; els[0].color = (0.42, 0.17, 0.10, 1)
    els[1].position = 0.33; els[1].color = (0.55, 0.25, 0.14, 1)
    e = els.new(0.66); e.color = (0.35, 0.14, 0.09, 1)
    e = els.new(0.97); e.color = (0.18, 0.07, 0.05, 1)
    nt.links.new(coord.outputs["Position"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], div.inputs[0])
    nt.links.new(div.outputs[0], frac.inputs[0])
    nt.links.new(frac.outputs[0], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def hull(points):
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    return bm


def slab(box, rng, taper=0.06):
    # Losa casi rectangular: abajo, el rectángulo `box` con las esquinas achaflanadas y los bordes movidos un poco; arriba,
    # lo mismo un pelo más metido (`taper` m) y la cara casi plana, un poco inclinada.
    x0, x1, y0, y1, z0, z1 = box
    tilt = (rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04))
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    outline = []
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    for i, (px, py) in enumerate(corners):
        nx, ny = corners[(i + 1) % 4]
        cut = rng.uniform(0.12, 0.3)
        length = math.hypot(nx - px, ny - py)
        dx, dy = (nx - px) / length, (ny - py) / length
        # Chaflán de la esquina y un punto en medio del lado, salido o metido unos centímetros.
        outline.append((px + dx * cut, py + dy * cut))
        mid = rng.uniform(0.35, 0.65)
        bump = rng.uniform(-0.08, 0.1)
        outline.append((px + dx * length * mid + dy * bump, py + dy * length * mid - dx * bump))
        outline.append((nx - dx * cut, ny - dy * cut))
    points = []
    for x, y in outline:
        points.append((x, y, z0))
        tx = x - math.copysign(taper * rng.uniform(0.6, 1.4), x - cx)
        ty = y - math.copysign(taper * rng.uniform(0.6, 1.4), y - cy)
        points.append((tx, ty, z1 + (x - cx) * tilt[0] + (y - cy) * tilt[1] + rng.uniform(-0.03, 0.03)))
    return hull(points)


# Cantos redondeados (sesión 59, como las rocas de los acantilados de D-510): bisel de 2 tramos en las aristas que doblan
# más de ROUND_MIN_ANGLE: solo las esquinas de verdad (con 20° y 3 tramos salían 7.800 triángulos; así, unos 2.500).
ROUND_RADIUS = 0.08
ROUND_SEGMENTS = 2
ROUND_MIN_ANGLE = math.radians(55)


def finish(name, bm, parent, material):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0.0) > ROUND_MIN_ANGLE]
    bmesh.ops.bevel(bm, geom=edges, offset=ROUND_RADIUS, segments=ROUND_SEGMENTS, affect="EDGES", profile=0.5,
                    clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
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
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


def empty(name, parent=None, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.5
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def clear():
    old = bpy.data.objects.get(ROOT)
    if old is None:
        return
    for obj in [old] + list(old.children_recursive):
        mesh = obj.data if obj.type == "MESH" else None
        bpy.data.objects.remove(obj, do_unlink=True)
        if mesh is not None and mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def build_jamb(name, root, rock, slabs, rng, lean=0.0):
    piece = empty(name, root)
    for i, box in enumerate(slabs):
        bm = slab(box, rng)
        if lean != 0.0:
            # Se inclina girando sobre el pie, hacia +X (fuera de la garganta).
            bmesh.ops.rotate(bm, verts=bm.verts, cent=(EAST_PIVOT[0], EAST_PIVOT[1], -SINK), matrix=Matrix.Rotation(-lean, 3, "Y"))
        finish("%s_slab_%d" % (name, i), bm, piece, rock)
    return piece


def build():
    clear()
    rock = get_rock_material()
    root = empty(ROOT)
    build_jamb("cascade_jamb_w", root, rock, WEST, random.Random(4101))
    east = build_jamb("cascade_jamb_e", root, rock, EAST, random.Random(4102), EAST_LEAN)
    rng = random.Random(4103)
    cap = slab(EAST_CAP, rng)
    bmesh.ops.rotate(cap, verts=cap.verts, cent=(EAST_PIVOT[0], EAST_PIVOT[1], -SINK), matrix=Matrix.Rotation(-EAST_LEAN, 3, "Y"))
    bmesh.ops.rotate(cap, verts=cap.verts, cent=(EAST_CAP[1], EAST_CAP[2], EAST_CAP[4]),
                     matrix=Matrix.Rotation(math.radians(-24), 3, "Y"))   # caída de lado: la punta rota
    finish("cascade_jamb_e_cap", cap, east, rock)
    fallen = slab(EAST_FALLEN, rng)
    bmesh.ops.rotate(fallen, verts=fallen.verts, cent=Vector((EAST_FALLEN[0], EAST_FALLEN[2], 0.0)),
                     matrix=Matrix.Rotation(math.radians(18), 3, "X"))
    finish("cascade_jamb_e_fallen", fallen, east, rock)


build()
