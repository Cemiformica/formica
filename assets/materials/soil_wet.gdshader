// Tierra mojada de la parcela (sesión 53, D-447). Capa encima (`material_overlay`) que multiplica el color: oscurece solo
// los píxeles de las casillas de tierra de la paleta (caballón, caballón oscuro y surco; ver farm_plot_blockout.py) según
// `wetness` (0 seca, 1 empapada), que pone BuildingView. Los troncos quedan igual.
// Dónde tocar: `wet_tint` (cuánto y hacia qué color se oscurece).
shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, cull_back, fog_disabled;

instance uniform float wetness = 0.0;
uniform vec3 wet_tint : source_color = vec3(0.52, 0.47, 0.44);

void fragment() {
	vec2 cell = floor(UV * 16.0);
	bool ridge = cell.y == 4.0 && (cell.x == 7.0 || cell.x == 6.0);
	bool furrow = cell.y == 0.0 && cell.x == 7.0;
	float k = (ridge || furrow) ? clamp(wetness, 0.0, 1.0) : 0.0;
	ALBEDO = mix(vec3(1.0), wet_tint, k);
}
