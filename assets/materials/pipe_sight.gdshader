// Franja de cristal de las tuberías (sesión 53). UV propias (pipe_blockout.py): U en metros a lo largo del tubo desde el
// lado de entrada de la pieza, V de un borde de la franja al otro. Dibuja el agua del color del fluido con vetas de luz y
// burbujas que avanzan con la corriente (`offset`: metros avanzados, con signo, lo lleva BuildingView). Al llenarse o
// vaciarse (`fill` de 0 a 1), el frente del agua entra por el lado de donde viene (`from_end`: 0 inicio, 1 final, 0,5 los dos).
// Dónde tocar: `bubble_cell` (separación de las burbujas), `bubble_chance` (cuántas), `streak_strength` (vetas).
shader_type spatial;
render_mode cull_back;

instance uniform vec4 fluid_color : source_color = vec4(0.3, 0.6, 0.85, 1.0);
instance uniform float fill = 0.0;
instance uniform float from_end = 0.0;
instance uniform float offset = 0.0;
instance uniform float piece_len = 1.0;

uniform vec3 glass_tint : source_color = vec3(0.07, 0.09, 0.1);
uniform float strip_width = 0.09;
uniform float bubble_cell = 0.07;
uniform float bubble_chance = 0.45;
uniform float streak_strength = 0.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float u = UV.x;
	float across = UV.y;
	float vm = (across - 0.5) * strip_width;
	// Frente del agua al llenarse o vaciarse, con un borde algo ondulado.
	float edge_wobble = sin(across * 9.0 + TIME * 6.0) * 0.012;
	float from_start = u + edge_wobble;
	float from_far = piece_len - u + edge_wobble;
	float reach = fill * piece_len;
	float wet_start = 1.0 - smoothstep(reach - 0.02, reach, from_start);
	float wet_end = 1.0 - smoothstep(reach - 0.02, reach, from_far);
	float wet_both = 1.0 - smoothstep(reach * 0.5 - 0.02, reach * 0.5, min(from_start, from_far));
	float wet = from_end < 0.25 ? wet_start : (from_end > 0.75 ? wet_end : wet_both);
	wet *= step(0.001, fill);

	// Agua: más oscura en los bordes, vetas de luz largas que avanzan con la corriente.
	vec3 water = fluid_color.rgb * mix(0.55, 0.85, 1.0 - abs(across - 0.5) * 2.0);
	float streak = noise(vec2((u - offset * 0.8) * 7.0, across * 3.0 + TIME * 0.15));
	streak = smoothstep(0.6, 0.85, streak) * streak_strength;
	water += vec3(0.85, 0.95, 1.0) * streak;

	// Burbujas: una como mucho por celda, que viaja con la corriente y se mece un poco.
	float x = u - offset;
	float cell = floor(x / bubble_cell);
	float bubble = 0.0;
	for (int k = -1; k <= 1; k++) {
		float c = cell + float(k);
		float h = hash(vec2(c, 7.0));
		if (h < bubble_chance) {
			float bx = (c + 0.2 + 0.6 * hash(vec2(c, 3.0))) * bubble_cell;
			float by = (hash(vec2(c, 11.0)) - 0.5) * strip_width * 0.6 + sin(TIME * 2.0 + c) * 0.004;
			float r = mix(0.005, 0.011, hash(vec2(c, 19.0)));
			float d = length(vec2(x - bx, vm - by));
			float ring = smoothstep(r, r * 0.75, d) - smoothstep(r * 0.75, r * 0.45, d) * 0.6;
			bubble = max(bubble, ring);
		}
	}
	water = mix(water, vec3(0.92, 0.98, 1.0), bubble * 0.75);

	ALBEDO = mix(glass_tint, water, wet);
	EMISSION = water * wet * 0.1;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	RIM = 0.3;
	RIM_TINT = 0.4;
}
