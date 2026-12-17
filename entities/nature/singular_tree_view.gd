class_name SingularTreeView
extends Node3D
## Árbol singular de Isla Alba (sesión 35, hoja `Arbol-singular.md`, D-159): el roble-hormiguero enorme y viejo de la
## cumbre, en las casillas `G` del plano. Es decorado indestructible: choca con su forma exacta (no es un `TreeView`, así
## que ni se tala ni se arranca) y lleva el material de los árboles (`nature.gdshader`: la misma corteza y las mismas hojas).
## Lo coloca `TerrainView` (`_build_singular_tree`).
## Las hojas que caían (partículas) se quitaron en la sesión 38 (César: se quedaban a media altura del tronco sin llegar
## al suelo).

const SCENE: PackedScene = preload("res://assets/models/props/singular_tree.glb")
const NATURE_SHADER: Shader = preload("res://entities/nature/nature.gdshader")
const PALETTE_TEXTURE: Texture2D = preload("res://assets/textures/palette.png")
const SURFACE_TEXTURE: Texture2D = preload("res://assets/textures/palette_surface.png")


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
	# Sesión 59: se mece con el árbol entero, pero sin el aleteo de las frondas (su musgo usa la fila de las frondas).
	material.set_shader_parameter(&"frond_flap", false)
	return material
