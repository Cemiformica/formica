// Fondo de la cortina de la cascada (sesión 41): lámina **opaca** de agua revuelta por debajo de la cortina, que solo se
// ve desde el lago (`TerrainView._build_cascade_back`). Tapa el hueco de la caída que se veía por el agua transparente
// del cauce. Es opaca a propósito: así el agua del lago la ve en su refracción (la bruma, transparente, no saldría).
// UV: x a lo ancho (m), y lo recorrido desde su comienzo (m).
// Dónde tocar: los colores, la velocidad y `foam_amount` (cuánto blanco hay).
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 water_color : source_color = vec3(0.55, 0.87, 0.88);
uniform vec3 foam_color : source_color = vec3(0.97, 1.0, 1.0);
uniform float fall_speed = 3.2;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.7;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// Chorros que bajan, como los de la cortina, y más blanco cuanto más abajo.
	float a = value_noise(vec2(UV.x * 3.0, (UV.y - TIME * fall_speed) * 0.45));
	float b = value_noise(vec2(UV.x * 5.5 + 11.0, (UV.y - TIME * fall_speed * 1.4) * 0.8));
	float jets = smoothstep(0.45, 0.75, max(a, b));
	float foam = max(jets, smoothstep(0.0, 2.5, UV.y)) * foam_amount;
	ALBEDO = mix(water_color, foam_color, foam);
	ROUGHNESS = 0.3;
	SPECULAR = 0.4;
}
