# Fotos de los ítems para los iconos del inventario (C1, paso 7).
# Uso: abrir art/props/items.blend y ejecutar este script. Escribe assets/textures/icons/<id>.png
# (128 px, fondo transparente, cámara ortográfica en 3/4). Deja la escena como estaba.
import math
import os
import bpy
from mathutils import Vector

SIZE = 128
MARGIN = 1.12  # aire alrededor del objeto dentro del icono
VIEW_DIR = Vector((0.55, -1.0, 0.75)).normalized()  # del objeto hacia la cámara
OUT_DIR = bpy.path.abspath("//../../assets/textures/icons/")
# Ítems pulidos (sesión 43): el cielo gris azulado de la escena se reflejaba en su contorno como una línea clara. Al
# fotografiarlos se baja la fuerza del cielo; la luz principal es el sol, así que se ven como los demás.
GLOSSY_ITEMS = {"resin": 0.25, "date": 0.35, "tar": 0.25,   # sesión 46: la brea, negra y pulida
                "crushed_slag": 0.4}                          # sesión 48: sus esquirlas de vidrio pulido
ITEMS = ["wood", "stone", "acorn", "copper_ore", "charcoal", "copper_ingot", "slag", "copper_coil",
        "iron_ingot", "solar_cell", "gravel", "pine_cone", "timber", "stone_tile", "plank", "resin", "date", "date_seed", "tar",
        "crushed_slag", "crushed_charcoal", "fertilizer", "nexus_cell"]


def _mesh_points(root: bpy.types.Object) -> list:
    points = []
    for obj in [root] + list(root.children_recursive):
        if obj.type == "MESH":
            points += [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    return points


def _setup_camera() -> bpy.types.Object:
    cam_data = bpy.data.cameras.new("icon_camera")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("icon_camera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.rotation_euler = (-VIEW_DIR).to_track_quat("-Z", "Y").to_euler()
    return cam


def _frame(cam: bpy.types.Object, points: list) -> None:
    rot = cam.rotation_euler.to_matrix()
    right, up = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
    xs, ys = [p.dot(right) for p in points], [p.dot(up) for p in points]
    center = sum(points, Vector()) / len(points)
    # Centra el rectángulo proyectado, no la media de puntos
    cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    center = center - right * (center.dot(right) - cx) - up * (center.dot(up) - cy)
    cam.location = center + VIEW_DIR * 5.0
    cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * MARGIN


def _defringe(path: str, reach: int = 2) -> None:
    # Quita el halo claro del contorno (sesión 43, César: en la resina y los dátiles, pulidos, el borde reflejaba el
    # cielo y parecía mal recortado): cada píxel semitransparente toma el color medio de los píxeles opacos que tiene a
    # `reach` píxeles o menos. El alfa no cambia, así el borde sigue suave.
    import numpy as np
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    solid = px[:, :, 3] >= 0.999
    total = np.zeros((h, w, 3), dtype=np.float32)
    count = np.zeros((h, w), dtype=np.float32)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            shifted = np.roll(np.roll(solid, dy, 0), dx, 1)
            colors = np.roll(np.roll(px[:, :, :3], dy, 0), dx, 1)
            total += colors * shifted[:, :, None]
            count += shifted
    edge = (~solid) & (px[:, :, 3] > 0.0) & (count > 0)
    px[edge, :3] = total[edge] / count[edge][:, None]
    img.pixels[:] = px.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def _world_background():
    world = bpy.context.scene.world
    if world is None or not world.use_nodes:
        return None
    return next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)


def render_all(only: list = []) -> None:
    # `only`: ids a fotografiar (vacío = los de ITEMS). Sesión 43: resin, date y date_seed.
    scene = bpy.context.scene
    os.makedirs(OUT_DIR, exist_ok=True)
    saved = (scene.camera, scene.render.resolution_x, scene.render.resolution_y,
            scene.render.resolution_percentage, scene.render.film_transparent, scene.render.filepath)
    ids = only if only else ITEMS
    # Sesión 58: con ítems recién creados, sus posiciones no están al día hasta actualizar la escena (salía en blanco)
    bpy.context.view_layer.update()
    roots = [bpy.data.objects["item_" + i] for i in ids]
    hidden = {o.name: o.hide_render for o in bpy.data.objects}
    background = _world_background()
    world_strength = background.inputs["Strength"].default_value if background is not None else 1.0
    cam = _setup_camera()
    scene.camera = cam
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    try:
        for item, root in zip(ids, roots):
            keep = {root} | set(root.children_recursive)
            for o in bpy.data.objects:
                if o.type == "MESH":
                    o.hide_render = o not in keep
            _frame(cam, _mesh_points(root))
            background = _world_background()
            if background is not None:
                background.inputs["Strength"].default_value = GLOSSY_ITEMS.get(item, world_strength)
            scene.render.filepath = os.path.join(OUT_DIR, item + ".png")
            bpy.ops.render.render(write_still=True)
            _defringe(scene.render.filepath)
            print("icono", item)
    finally:
        if background is not None:
            background.inputs["Strength"].default_value = world_strength
        for name, h in hidden.items():
            if name in bpy.data.objects:
                bpy.data.objects[name].hide_render = h
        (scene.camera, scene.render.resolution_x, scene.render.resolution_y,
            scene.render.resolution_percentage, scene.render.film_transparent, scene.render.filepath) = saved
        cam_data = cam.data
        bpy.data.objects.remove(cam)
        bpy.data.cameras.remove(cam_data)


if __name__ == "__main__":
    render_all()
