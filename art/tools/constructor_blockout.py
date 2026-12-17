# Constructor (sesión 50, D-423). 2 casillas de largo × 1 de ancho, 1 entrada y 1 salida: hace en serie las recetas de
# UN material del banco (tablón, madero, baldosa, bobina, cuerda y brea). Es la hermana pequeña de la ensambladora
# (assembler_blockout.py) y comparte su lenguaje: el mismo corte con el REBORDE alto al oeste que encaja el puerto de
# entrada, la CABEZA al este que encaja el de salida, con el borne en lo alto y las dos antenas, trampillas de cobre
# sobre las bandejas, un BRAZO DE HORMIGA (base que gira, hombro, codo y muñeca con mandíbulas) y un tornillo de banco.
# En el modo construir, F pasa del constructor a la ensambladora E2 y E3 (son construcciones distintas, enlazadas).
#
# Convenciones: sin girar, la ENTRADA está al OESTE (−X) y la SALIDA al ESTE (+X). Norte = +Y. Origen en el centro de la
# huella, a ras de suelo. Huella: x ∈ [−1, 1], y ∈ [−0,5, 0,5] (Godot: size = (2, 1)). Nada pasa de x = ±0,735.
#
# Nodos para Godot (los mismos que la ensambladora, con un solo brazo y una bandeja de entrada; los mueve AssemblerRig):
# arm_pivot_north, arm_shoulder_north, arm_elbow_north, arm_wrist_north, tray_in_north, tray_out, vise_origin,
# antenna_pivot_*, status_light_*, gear_pivot_south, cable_insulator, cable_anchor y cable_socket.
#
# Uso: con art/buildings/constructor.blend abierto, Editor de texto → abrir → Alt+P. Si ya existe «constructor», lo rehace.

import bpy
import importlib
import math
import os
import sys
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import assembler_blockout as ab   # piezas y medidas comunes con la ensambladora
importlib.reload(ab)

ROOT = "constructor"
L = 0.47              # medio ancho del cuerpo (y): tapa los puertos (0,415), como la cabeza de la ensambladora
TRAY_Y = -0.12        # bandejas y tornillo, algo al sur para dejar sitio al brazo
TRAY_R = 0.14
TRAY_IN_X = -0.37
TRAY_OUT_X = 0.27
VISE = Vector((-0.03, -0.14, ab.DECK))
ARM_BASE = Vector((0.0, 0.27, ab.DECK))


def clear_previous() -> None:
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def tray(prefix: str, x: float, y: float, root, mat) -> None:
    r = TRAY_R
    ab.finish(prefix + "_foot", ab.prism(6, r + 0.015, r, ab.DECK - 0.01, ab.DECK + 0.04, x, y), ab.METAL_DARK, root, mat, 0.008)
    # Fondo 2 mm más estrecho y más alto que el borde de cobre: no comparten caras (sesión 58).
    ab.finish(prefix + "_floor", ab.prism(6, r - 0.032, r - 0.032, ab.DECK + 0.042, ab.DECK + 0.05, x, y), ab.METAL, root, mat)
    ab.finish(prefix + "_rim", ab.ring(6, r - 0.03, r, ab.DECK + 0.04, ab.DECK + 0.085, x, y), ab.COPPER, root, mat, 0.006)


def place_reference_ports() -> None:
    refs = bpy.data.collections.get("ref_ports")
    if refs is None:
        refs = bpy.data.collections.new("ref_ports")
        bpy.context.scene.collection.children.link(refs)
    for obj in list(refs.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    wanted = {"port_input": None, "port_output": None}
    for name in wanted:
        wanted[name] = next((o for o in bpy.data.objects if o.name == name and o.library is not None), None)
    missing = [n for n, o in wanted.items() if o is None]
    if missing:
        with bpy.data.libraries.load("//port.blend", link=True) as (src, dst):
            dst.objects = [n for n in missing if n in src.objects]
        for obj in dst.objects:
            wanted[obj.name] = obj
    for name, angle, x in (("port_input", math.radians(90), -0.5), ("port_output", math.radians(-90), 0.5)):
        src = wanted.get(name)
        if src is None:
            continue
        obj = bpy.data.objects.new("ref_" + name, src.data)
        obj.location = (x, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, angle)
        refs.objects.link(obj)


def build() -> None:
    clear_previous()
    mat = ab.get_material()
    root = ab.empty(ROOT, (0, 0, 0), None, "PLAIN_AXES", 0.3)
    W, DECK = ab.W, ab.DECK

    # --- Zócalo, cuerpo con el reborde oeste y cabeza este (el mismo corte que la ensambladora) ---
    # Zócalo 6 mm más alto que donde empiezan las bandas y con un bisel pequeño: su canto de arriba queda escondido tras
    # ellas y no se ve una franja clara entre zócalo y banda (sesión 58, César).
    ab.finish("plinth", ab.box((2 * W + 0.02, 2 * L + 0.03, ab.PLINTH_TOP + 0.006), (0, 0, (ab.PLINTH_TOP + 0.006) / 2)), ab.METAL_DEEP,
              root, mat, 0.006)
    # Sesión 58 (parpadeos): el fondo del cuerpo 2 mm sobre el del zócalo y su pared este 3 mm dentro de la cara este de la
    # cabeza; la cabeza, 3 mm más larga que el cuerpo por cada lado (sus extremos quedan bajo las bandas).
    body = ab.finish("body", ab.solid_y(-L, L, ab.body_profile(z0=0.002, east_in=0.003), ab.BODY_ROOF), ab.METAL, root, mat, 0.015,
                     color3=ab.METAL_DEEP)
    ab.cut_mesh(body, ab.mouth(-W - 0.05, -W + 0.16, 0.0), ab.METAL_BLACK)
    head = ab.finish("head", ab.solid_y(-L - 0.003, L + 0.003, ab.head_profile(), (2, 3, 4)), ab.METAL_DARK, root, mat, 0.015,
                     color3=ab.METAL_DEEP)
    ab.cut_mesh(head, ab.mouth(W - 0.16, W + 0.05, 0.0), ab.METAL_BLACK)
    # En el cuerpo, la boca este 3 mm más ancha y honda que la de la cabeza: sus paredes no coinciden (sesión 58).
    ab.cut_mesh(body, ab.mouth(W - 0.163, W + 0.05, 0.0, -0.003), ab.METAL_BLACK)
    for sy in (1.0, -1.0):
        # Franja naranja abajo y bandas naranjas en los cantos norte y sur del reborde y de la cabeza.
        ab.finish("end_stripe_%d" % (sy > 0), ab.box((2 * W, 0.014, 0.05), (0, sy * (L + 0.007), ab.PLINTH_TOP + 0.025)),
                  ab.ACCENT, root, mat, 0.006)
        # La de la cabeza baja hasta la franja de abajo, como la del reborde (César).
        ab.finish("head_band_%d" % (sy > 0), ab.solid_y(sy * L - ab.BAND_HALF, sy * L + ab.BAND_HALF, ab.head_profile(0.012, ab.PLINTH_TOP)),
                  ab.ACCENT, root, mat, 0.012)
        rim = [p for p in ab.body_profile(0.012, ab.PLINTH_TOP) if p[0] <= ab.RIM_IN + 0.001]
        ab.finish("rim_band_%d" % (sy > 0), ab.solid_y(sy * L - ab.BAND_HALF, sy * L + ab.BAND_HALF,
                                                       [(-W - 0.012, ab.PLINTH_TOP), (ab.RIM_IN, ab.PLINTH_TOP)] + rim[1:]),
                  ab.ACCENT, root, mat, 0.012)

    # --- Borne en lo alto de la cabeza (común con la ensambladora), entre las dos antenas ---
    ab.head_socket(root, mat, TRAY_Y)
    head_x = ab.head_center().x
    for side, sy in (("north", 1.0), ("south", -1.0)):
        base = Vector((head_x, sy * 0.27, ab.RIM_TOP - 0.005))
        elbow_a = base + Vector((-0.05, sy * 0.05, 0.18))
        pivot = ab.empty("antenna_pivot_" + side, base, root, "ARROWS", 0.05)
        ab.finish("antenna_socket_" + side, ab.prism(12, 0.03, 0.026, base.z - 0.02, base.z + 0.02, base.x, base.y), ab.METAL_DEEP, root,
                  mat, 0.006)
        parts = [ab.finish("antenna_scape_" + side, ab.strut(base, elbow_a, 0.022, 8), ab.METAL_DARK, root, mat),
                 ab.finish("antenna_elbow_" + side, ab.bead(elbow_a, 0.02, 1), ab.ACCENT, root, mat)]
        prev = elbow_a
        for k in range(2):
            nxt = elbow_a + Vector((-0.035 * (k + 1), sy * 0.04 * (k + 1), 0.03 * (k + 1)))
            parts.append(ab.finish("antenna_seg_%s_%d" % (side, k), ab.strut(prev, nxt, 0.017, 8), ab.METAL_DARK, root, mat))
            prev = nxt
        parts.append(ab.finish("status_light_" + side, ab.bead(prev + Vector((-0.01, sy * 0.02, 0.015)), 0.03, 1, (1.0, 1.0, 1.3)),
                               ab.GLASS, root, mat))
        ab.hang(parts, pivot)

    # --- Bandejas con sus trampillas y tornillo de banco ---
    tray("tray_north", TRAY_IN_X, TRAY_Y, root, mat)
    ab.empty("tray_in_north", (TRAY_IN_X, TRAY_Y, DECK + 0.06), root, "CUBE", 0.05)
    ab.hatch("hatch_north", TRAY_Y, -1.0, root, mat)
    tray("tray_output", TRAY_OUT_X, TRAY_Y, root, mat)
    ab.empty("tray_out", (TRAY_OUT_X, TRAY_Y, DECK + 0.06), root, "CUBE", 0.05)
    v = VISE
    ab.finish("vise_base", ab.box((0.22, 0.2, 0.05), (v.x, v.y, DECK + 0.025)), ab.METAL_DEEP, root, mat, 0.01)
    ab.finish("vise_anvil", ab.box((0.13, 0.1, 0.05), (v.x, v.y, DECK + 0.075)), ab.COPPER_DARK, root, mat, 0.008)
    for sy in (1.0, -1.0):
        ab.finish("vise_jaw_%d" % (sy > 0), ab.box((0.13, 0.03, 0.08), (v.x, v.y + sy * 0.065, DECK + 0.09)), ab.IRON, root, mat, 0.006)
        ab.finish("vise_jaw_edge_%d" % (sy > 0), ab.box((0.13, 0.01, 0.012), (v.x, v.y + sy * 0.048, DECK + 0.126)), ab.IRON_EDGE, root, mat)
    ab.finish("vise_handle", ab.strut((v.x - 0.13, v.y, DECK + 0.075), (v.x - 0.13, v.y - 0.1, DECK + 0.075), 0.016, 8), ab.IRON, root, mat)
    ab.empty("vise_origin", (v.x, v.y, DECK + 0.12), root, "CUBE", 0.04)

    # --- Un brazo de hormiga, del lado norte, mirando al tornillo ---
    base = ARM_BASE
    ab.finish("arm_ring_north", ab.ring(6, 0.09, 0.13, DECK - 0.005, DECK + 0.035, base.x, base.y), ab.ACCENT, root, mat, 0.008)
    yaw = ab.empty("arm_pivot_north", base, root, "ARROWS", 0.1)
    shoulder_pos = base + Vector((0.0, 0.0, 0.2))
    turret = [ab.finish("arm_turret_north", ab.prism(6, 0.1, 0.085, DECK + 0.03, DECK + 0.1, base.x, base.y), ab.METAL_DARK, root, mat,
                        0.012),
              ab.finish("arm_column_north", ab.prism(12, 0.06, 0.05, DECK + 0.1, shoulder_pos.z, base.x, base.y), ab.METAL_DEEP, root, mat)]
    for sx in (1.0, -1.0):
        turret.append(ab.finish("arm_cheek_north_%d" % (sx > 0), ab.box((0.022, 0.095, 0.11), (base.x + sx * 0.072, base.y, shoulder_pos.z)),
                                ab.METAL_DARK, root, mat, 0.008))
    ab.hang(turret, yaw)
    elbow_pos = Vector((base.x, 0.12, DECK + 0.52))
    wrist_pos = Vector((v.x + 0.02, -0.08, DECK + 0.34))
    femur_mid = shoulder_pos.lerp(elbow_pos, 0.45)
    shoulder = ab.empty("arm_shoulder_north", shoulder_pos, yaw, "ARROWS", 0.07)
    ab.hang([ab.finish("arm_shoulder_joint_north", ab.along(ab.prism(16, 0.048, 0.048, -0.065, 0.065), "x", shoulder_pos), ab.COPPER, root, mat,
                       0.008),
             ab.finish("arm_upper_a_north", ab.strut(shoulder_pos, femur_mid, 0.07, 10, thick_end=0.1), ab.METAL_DARK, root, mat),
             ab.finish("arm_upper_b_north", ab.strut(femur_mid, elbow_pos, 0.1, 10, thick_end=0.058), ab.METAL_DARK, root, mat),
             ab.finish("arm_upper_band_north", ab.strut(shoulder_pos.lerp(elbow_pos, 0.4), shoulder_pos.lerp(elbow_pos, 0.5), 0.106, 10),
                       ab.ACCENT, root, mat)], shoulder)
    elbow = ab.empty("arm_elbow_north", elbow_pos, shoulder, "ARROWS", 0.05)
    ab.hang([ab.finish("arm_elbow_joint_north", ab.bead(elbow_pos, 0.044, 1), ab.COPPER, root, mat),
             ab.finish("arm_fore_north", ab.strut(elbow_pos, wrist_pos, 0.062, 10, thick_end=0.044), ab.METAL_DARK, root, mat)], elbow)
    wrist = ab.empty("arm_wrist_north", wrist_pos, elbow, "ARROWS", 0.045)
    tool = wrist_pos + Vector((0.0, 0.0, -0.065))
    parts = [ab.finish("arm_wrist_joint_north", ab.bead(wrist_pos, 0.03, 1), ab.METAL_DEEP, root, mat),
             ab.finish("arm_tool_north", ab.prism(12, 0.038, 0.03, tool.z, wrist_pos.z - 0.013, tool.x, tool.y), ab.COPPER, root, mat,
                       0.006)]
    for sx in (1.0, -1.0):
        a = tool + Vector((sx * 0.025, 0.0, 0.0))
        b = tool + Vector((sx * 0.047, 0.0, -0.045))
        c = tool + Vector((sx * 0.013, 0.0, -0.09))
        parts.append(ab.finish("arm_mandible_a_north_%d" % (sx > 0), ab.strut(a, b, 0.022, 8, thick_end=0.017), ab.IRON, root, mat))
        parts.append(ab.finish("arm_mandible_b_north_%d" % (sx > 0), ab.strut(b, c, 0.017, 8, thick_end=0.007), ab.IRON_EDGE, root, mat))
    ab.hang(parts, wrist)

    # --- Caja del motor entre el brazo y la cabeza, engranaje de cobre en la cara sur y emblema en las dos caras ---
    mx, my = 0.27, 0.3
    ab.finish("motor_box", ab.box((0.2, 0.22, 0.14), (mx, my, DECK + 0.06)), ab.METAL_DARK, root, mat, 0.01)
    for k in range(3):
        ab.finish("motor_fin_%d" % k, ab.box((0.18, 0.016, 0.028), (mx, my - 0.07 + k * 0.07, DECK + 0.144)), ab.METAL_DEEP, root, mat)
    gx, gz = 0.2, 0.28          # apartado de la banda de la cabeza
    gp = ab.empty("gear_pivot_south", (gx, -L - 0.025, gz), root, "ARROWS", 0.08)
    g = ab.finish("gear_south", ab.along(ab.gear(0.09, 11, 0.025), "y", (gx, -L - 0.025, gz)), ab.COPPER, root, mat)
    hub = ab.finish("gear_hub_south", ab.along(ab.prism(12, 0.028, 0.028, -0.022, 0.022), "y", (gx, -L - 0.045, gz)), ab.METAL_DEEP, root, mat,
                     0.006)
    ab.hang([g, hub], gp)
    for sy in (1.0, -1.0):
        ab.crest.add_crest(ab.finish, root, mat, location=(-0.22, sy * L, 0.3), facing=(0.0, sy, 0.0), scale=0.7, style="painted")
    ab.wall_panel("north_vent", (0.12, L, 0.27), (0, 1, 0), 0.32, 0.22, root, mat, 3)   # hacia el emblema (César)
    for k, y in enumerate((-0.3, 0.0, 0.3)):
        ab.finish("rim_rivet_%d" % k, ab.hex_rivet(((-W + 0.06 + ab.RIM_TOP_IN) / 2, y, ab.RIM_TOP), (0, 0, 1), 0.014, 0.014),
                  ab.METAL_LIGHT, root, mat)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("constructor: piezas:", len(root.children_recursive), "triángulos:", tris)
    place_reference_ports()


if __name__ == "__main__":
    build()
