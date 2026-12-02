class_name SingularTreeView
extends Node3D
## Árbol singular de Isla Alba (sesión 35, hoja `Arbol-singular.md`, D-159): el roble-hormiguero enorme y viejo de la
## cumbre, en las casillas `G` del plano. Es decorado indestructible: choca con su forma exacta (no es un `TreeView`, así
## que ni se tala ni se arranca), lleva el material de los árboles (`nature.gdshader`: la misma corteza y las mismas hojas)
## y, de cerca, le caen hojas. Lo coloca `TerrainView` (`_build_singular_tree`).
## Dónde tocar: las constantes de las hojas que caen.

const SCENE: PackedScene = preload("res://assets/models/props/singular_tree.glb")
const NATURE_SHADER: Shader = preload("res://entities/nature/nature.gdshader")
const PALETTE_TEXTURE: Texture2D = preload("res://assets/textures/palette.png")
const SURFACE_TEXTURE: Texture2D = preload("res://assets/textures/palette_surface.png")

## Hojas que caen (hoja §3, detalle 4): pocas, despacio y meciéndose, solo cerca del árbol.
const LEAF_COUNT: int = 14
const LEAF_LIFETIME: float = 9.0
const LEAF_SIZE: float = 0.16
const LEAF_GRAVITY: float = 0.22            # m/s² hacia abajo; con el freno, caen a menos de 1 m/s
const LEAF_DAMPING: float = 0.35
const LEAF_SWAY: float = 1.4                # fuerza del vaivén (turbulencia)
const LEAF_VISIBLE_DISTANCE: float = 60.0   # más lejos no se dibujan
## De dónde salen, en el espacio del árbol: bajo la terraza de abajo de la copa, que se va al sur con la inclinación.
const LEAF_BOX_CENTER: Vector3 = Vector3(0.3, 7.6, 1.2)
const LEAF_BOX_EXTENTS: Vector3 = Vector3(5.0, 0.8, 5.0)
## Verdes de la paleta (fila 2): cada hoja elige uno.
const LEAF_COLORS: Array[Color] = [Color8(0xb5, 0xe0, 0x61), Color8(0x8c, 0xcb, 0x45), Color8(0x66, 0xb0, 0x3a), Color8(0x4a, 0x92, 0x34)]


func _ready() -> void:
	var mesh: Mesh = _load_mesh()
	if mesh == null:
		push_warning("SingularTreeView: singular_tree.glb no tiene malla")
		return
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = mesh
	model.material_override = _make_material()
	add_child(model)
	# Choque con la forma exacta: tronco, raíces (se pasa bajo los arcos que dejan sitio) y el fondo de la boca.
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	add_child(_make_falling_leaves())


static func _load_mesh() -> Mesh:
	var scene: Node = SCENE.instantiate()
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	scene.free()
	return mesh


static func _make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = NATURE_SHADER
	material.set_shader_parameter(&"palette_texture", PALETTE_TEXTURE)
	material.set_shader_parameter(&"surface_texture", SURFACE_TEXTURE)
	return material


func _make_falling_leaves() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = LEAF_BOX_EXTENTS
	process.direction = Vector3.DOWN
	process.spread = 25.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.25
	process.gravity = Vector3(0.0, -LEAF_GRAVITY, 0.0)
	process.damping_min = LEAF_DAMPING
	process.damping_max = LEAF_DAMPING
	process.turbulence_enabled = true
	process.turbulence_noise_strength = LEAF_SWAY
	process.turbulence_noise_scale = 3.0
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.15
	process.particle_flag_rotate_y = true
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -120.0
	process.angular_velocity_max = 120.0
	process.scale_min = 0.8
	process.scale_max = 1.2
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	colors.colors = PackedColorArray(LEAF_COLORS)
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = colors
	process.color_initial_ramp = color_ramp
	# Se encogen al final de su vida, para no desaparecer de golpe.
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.85, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var shrink_texture := CurveTexture.new()
	shrink_texture.curve = shrink
	process.scale_curve = shrink_texture

	var leaf := QuadMesh.new()
	leaf.size = Vector2(LEAF_SIZE, LEAF_SIZE * 0.7)
	var leaf_material := StandardMaterial3D.new()
	leaf_material.vertex_color_use_as_albedo = true
	leaf_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_material.roughness = 0.8
	leaf.material = leaf_material

	var particles := GPUParticles3D.new()
	particles.name = "FallingLeaves"
	particles.amount = LEAF_COUNT
	particles.lifetime = LEAF_LIFETIME
	particles.preprocess = LEAF_LIFETIME   # al llegar ya hay hojas cayendo
	particles.randomness = 0.5
	particles.process_material = process
	particles.draw_pass_1 = leaf
	particles.position = LEAF_BOX_CENTER
	particles.visibility_aabb = AABB(Vector3(-7.0, -9.0, -7.0), Vector3(14.0, 11.0, 14.0))
	particles.visibility_range_end = LEAF_VISIBLE_DISTANCE
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles
