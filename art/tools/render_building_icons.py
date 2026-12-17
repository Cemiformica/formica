# Fotos de las construcciones para el catálogo (C2.3), como los iconos de los ítems (render_item_icons.py).
# Uso: con cualquier .blend abierto y guardado (no lo toca: trabaja en una escena temporal y al acabar la
# borra). Importa cada assets/models/buildings/<id>.glb, le pone la paleta con su mapa de superficie (brillo
# como en Godot) y escribe assets/textures/icons/buildings/<id>.png (128 px, fondo transparente, 3/4).
# El cable no tiene modelo: se dibuja aquí uno pequeño (dos clavijas y un cable de cobre colgando, sesión 36).
# Planos (sesión 30): las construcciones que se aprenden reparando y aún no existen como construcción (escalera de mano,
# valla) se montan con piezas de assets/models/props/ (PROP_ICONS). Solo ellas: `render_props()`.
import math
import os
import bpy
import bmesh
from mathutils import Vector

SIZE = 128
MARGIN = 1.08
VIEW_DIR = Vector((0.55, -1.0, 0.75)).normalized()
PROJECT = os.path.normpath(os.path.join(os.path.dirname(bpy.data.filepath), "..", ".."))
MODELS = os.path.join(PROJECT, "assets", "models", "buildings")
OUT_DIR = os.path.join(PROJECT, "assets", "textures", "icons", "buildings")
PALETTE = os.path.join(PROJECT, "assets", "textures", "palette.png")
SURFACE = os.path.join(PROJECT, "assets", "textures", "palette_surface.png")
## Piezas que Godot enseña solo en algunos casos y que no salen en el icono: los tramos de unión de la cinta
## (se ve la vuelta de banda) y los túneles girados de la caja logística (se ve el recto).
HIDDEN = ("belt_join_", "tunnel_left", "tunnel_right", "tunnel_v", "belt_side_east_open", "belt_side_west_open",
          "belt_side_east_band", "belt_side_west_band", "belt_corner", "belt_hub",  # cinta: recta y costados cerrados (C2b)
          "join_open_", "join_fill_", "join_corner_", "join_stub_",  # piezas de unión (sesión 32): sale la construcción suelta
          "glass_pane",  # cristal de la trituradora (sesión 47): sin él se ve el sinfín
          "input_mid",   # entrada central de la ensambladora (sesión 50): el icono enseña la variante E2
          "belt_dock",   # acople de la cinta con el puerto (sesión 51): el icono, sin él
          "cook_charcoal", "charcoal_wood", "charcoal_glow", "cook_grill", "cook_kettle")   # hoguera (sesión 57): el icono, con el fuego abierto
BUILDINGS = ["workbench", "water_wheel", "solar_panel", "power_pole", "conveyor", "tree_cutter",
        "charcoal_kiln", "furnace", "extractor", "storage_chest", "logistic_box", "farm_plot", "crusher", "assembler", "constructor", "pipe", "well", "sprinkler", "campfire", "pit_furnace"]


PROPS = os.path.join(PROJECT, "assets", "models", "props")
## Icono → (modelo de props, [(pieza, posición, estirar en X)]). La escalera mira con la pared detrás (+Y), como la cámara.
PROP_ICONS = {
    "hand_ladder": ("ladder.glb", [("ladder_foot", (0, 0, 0), 1.0), ("ladder_mid", (0, 0, 0), 1.0),
            ("ladder_mid", (0, 0, 1), 1.0), ("ladder_top", (0, 0, 2), 1.0)]),
    "fence": ("fence.glb", [("fence_post", (0, 0, 0), 1.0), ("fence_post", (1.2, 0, 0), 1.0),
            ("fence_log", (0, 0, 0), 1.2)]),
}


def palette_material():
    mat = bpy.data.materials.new("icon_palette")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(PALETTE, check_existing=True)
    tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage")
    stex.image = bpy.data.images.load(SURFACE, check_existing=True)
    stex.image.colorspace_settings.name = "Non-Color"
    stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def cable_icon_model(scene, mat):
    # Dos clavijas (assets/models/props/cable_plug.glb) mirando hacia arriba y un cable de cobre que cuelga entre
    # ellas (sesión 36: antes, dos bornes y un cable negro).
    def uv_to(bm, col, row):
        uv = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            for loop in f.loops:
                loop[uv].uv = ((col * 8 + 4) / 128, 1.0 - (row * 8 + 4) / 128)
    def add(name, bm, col, row):
        uv_to(bm, col, row)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
    tip = 0.105   # largo de la clavija (cable_plug_blockout.py)
    for side in (-1, 1):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PROPS, "cable_plug.glb"))
        new = [o for o in bpy.data.objects if o not in before]
        _apply_palette(new, mat)
        for ob in new:
            if ob.parent is None:
                ob.rotation_mode = "XYZ"   # el importador de glTF las deja en cuaterniones
                ob.rotation_euler = (math.radians(90), 0.0, 0.0)   # sale hacia +Y: así mira hacia arriba
                ob.location = (side * 0.35, 0.0, 0.0)
    # El cable sale hacia arriba de cada clavija y cuelga en medio: dos curvas de Bézier, de la punta al centro.
    def bezier(p0, p1, p2, p3, t):
        u = 1.0 - t
        return p0 * u ** 3 + p1 * 3 * u * u * t + p2 * 3 * u * t * t + p3 * t ** 3
    half = 12
    points = []
    for sx in (-1, 1):
        p0, p1 = Vector((sx * 0.35, 0.0, tip - 0.01)), Vector((sx * 0.35, 0.0, tip + 0.16))
        p2, p3 = Vector((sx * 0.16, 0.0, tip - 0.1)), Vector((0.0, 0.0, tip - 0.1))
        seg = [bezier(p0, p1, p2, p3, i / half) for i in range(half + 1)]
        points += seg if sx < 0 else list(reversed(seg))[1:]
    bm = bmesh.new()
    prev = None
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        across = Vector((0.0, 1.0, 0.0))
        other = tangent.cross(across).normalized()
        ring = []
        for k in range(6):
            a = math.tau * k / 6
            ring.append(bm.verts.new(point + (across * math.cos(a) + other * math.sin(a)) * 0.018))
        if prev is not None:
            for k in range(6):
                bm.faces.new((prev[k], prev[(k + 1) % 6], ring[(k + 1) % 6], ring[k]))
        prev = ring
    add("cable_wire", bm, 1, 3)   # cobre, como en el juego


def frame_and_render(scene, cam, objects, path):
    points = []
    for ob in objects:
        if ob.type == "MESH":
            points += [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    rot = cam.rotation_euler.to_matrix()
    right, up = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
    xs, ys = [p.dot(right) for p in points], [p.dot(up) for p in points]
    center = sum(points, Vector()) / len(points)
    cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    center = center - right * (center.dot(right) - cx) - up * (center.dot(up) - cy)
    cam.location = center + VIEW_DIR * 20.0
    cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * MARGIN
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=scene.name)


def _icon_scene():
    os.makedirs(OUT_DIR, exist_ok=True)
    previous = bpy.context.window.scene
    scene = bpy.data.scenes.new("building_icons")
    bpy.context.window.scene = scene
    scene.render.engine = previous.render.engine
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("icon_world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.45, 0.5, 0.58, 1)
    scene.world = world
    sun = bpy.data.objects.new("icon_sun", bpy.data.lights.new("icon_sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (0.8, 0.2, 0.6)
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("icon_cam", bpy.data.cameras.new("icon_cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100.0
    cam.rotation_euler = (-VIEW_DIR).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    return previous, scene, cam


def _apply_palette(objects, mat):
    for ob in objects:
        if ob.type == "MESH":
            for slot in ob.material_slots:
                # La banda de la cinta y lo emisivo llevan su propio material.
                if slot.material is not None and not slot.material.name.startswith(("palette_emissive", "belt_band")):
                    slot.material = mat


def render_props():
    previous, scene, cam = _icon_scene()
    mat = palette_material()
    try:
        for name, (model, parts) in PROP_ICONS.items():
            kept = []
            for part, offset, stretch in parts:
                before = set(bpy.data.objects)
                bpy.ops.import_scene.gltf(filepath=os.path.join(PROPS, model))
                new = [o for o in bpy.data.objects if o not in before]
                piece = next(o for o in new if o.name.split(".")[0] == part)
                world = piece.matrix_world.copy()
                piece.parent = None
                piece.matrix_world = world
                piece.location += Vector(offset)
                piece.scale.x *= stretch
                keep = [piece] + list(piece.children_recursive)
                for ob in new:
                    if ob not in keep:
                        bpy.data.objects.remove(ob, do_unlink=True)
                kept += keep
            bpy.context.view_layer.update()
            _apply_palette(kept, mat)
            frame_and_render(scene, cam, kept, os.path.join(OUT_DIR, name + ".png"))
            for ob in kept:
                bpy.data.objects.remove(ob, do_unlink=True)
            print("icono", name)
    finally:
        bpy.context.window.scene = previous
        bpy.data.scenes.remove(scene)


def render_all(only=None):
    # `only`: lista de ids para rehacer solo esos iconos (p. ej. ["crusher"]); sin ella, todos y el del cable.
    previous, scene, cam = _icon_scene()
    mat = palette_material()
    try:
        for name in (only if only else BUILDINGS):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"))
            new = [o for o in bpy.data.objects if o not in before]
            _apply_palette(new, mat)
            for ob in new:
                if ob.name.startswith(HIDDEN):
                    ob.hide_render = True
                # Tubería (sesión 51, v2): el icono enseña una recta este-oeste con su soporte y (sesión 53) la boca abierta al este.
                if name == "well" and ob.name.startswith("fluid_cap_"):
                    ob.hide_render = False   # pozo (sesión 51): en el icono, con los tapones puestos
                if name == "pipe" and ob.type == "MESH":
                    ob.hide_render = not ob.name.startswith(("pipe_straight_ew", "pipe_support", "pipe_clamp_ew", "pipe_flange_e"))
            frame_and_render(scene, cam, new, os.path.join(OUT_DIR, name + ".png"))
            for ob in new:
                bpy.data.objects.remove(ob, do_unlink=True)
            print("icono", name)
        if only:
            return
        before = set(bpy.data.objects)
        cable_icon_model(scene, mat)
        new = [o for o in bpy.data.objects if o not in before]
        frame_and_render(scene, cam, new, os.path.join(OUT_DIR, "cable.png"))
        print("icono cable")
    finally:
        bpy.context.window.scene = previous
        bpy.data.scenes.remove(scene)


if __name__ == "__main__":
    render_all()
