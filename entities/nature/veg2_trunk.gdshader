shader_type spatial;
// Vegetación 2.0: corteza de palmera (sesión 63). UV.x da la vuelta al tronco (0..1), UV.y cuenta las cicatrices
// de las frondas cortadas (1 por cada vuelta de anillo). Todo es procedural: rombos de bases de fronda, fibras
// verticales y anillos oscuros en cada cicatriz. Nada de facetas: la malla es redonda y la textura hace el resto.
render_mode cull_disabled;

uniform vec3 bark_light : source_color = vec3(0.62, 0.47, 0.32);
uniform vec3 bark_dark : source_color = vec3(0.27, 0.18, 0.12);
uniform float cells_around = 8.0;
uniform float cell_rows = 3.0;
uniform float fiber_density = 22.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Ruido de valor que se repite cada `period` celdas en X: no deja costura al dar la vuelta al tronco.
float vnoise_wrap(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(vec2(mod(i.x, period), i.y));
	float b = hash21(vec2(mod(i.x + 1.0, period), i.y));
	float c = hash21(vec2(mod(i.x, period), i.y + 1.0));
	float d = hash21(vec2(mod(i.x + 1.0, period), i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

varying float v_brightness;

void vertex() {
	v_brightness = INSTANCE_CUSTOM.y;
}

void fragment() {
	float a = UV.x * cells_around + UV.y * cell_rows;
	float b = UV.x * cells_around - UV.y * cell_rows;
	float lattice = max(abs(fract(a) - 0.5), abs(fract(b) - 0.5));
	float cell_edge = smoothstep(0.30, 0.5, lattice);
	float fibers = vnoise_wrap(vec2(UV.x * fiber_density, UV.y * 2.5), fiber_density);
	float blotch = vnoise_wrap(vec2(UV.x * 5.0, UV.y * 1.3), 5.0);
	float scar = pow(abs(cos(UV.y * PI)), 10.0);
	float dark = clamp(cell_edge * 0.65 + (1.0 - fibers) * 0.35 + scar * 0.55 + (blotch - 0.5) * 0.3, 0.0, 1.0);
	ALBEDO = mix(bark_light, bark_dark, dark) * (0.9 + v_brightness * 0.2);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
