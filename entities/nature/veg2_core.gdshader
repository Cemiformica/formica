shader_type spatial;
// Vegetación 2.0, núcleo sólido de la copa (variante C, sesión 63).
// Malla real y redondeada que no gira con la cámara: da el volumen y la sombra. Las láminas de `veg2_leaf` van
// solo por la superficie, para que el contorno siga pareciendo hojas sueltas.
// Datos por vértice (COLOR): A = altura dentro de la copa (0 abajo, 1 arriba).
render_mode cull_back;

uniform vec3 leaf_deep : source_color = vec3(0.07, 0.24, 0.22);
uniform vec3 leaf_mid : source_color = vec3(0.27, 0.57, 0.20);
uniform vec3 leaf_light : source_color = vec3(0.62, 0.82, 0.28);
uniform vec3 leaf_warm : source_color = vec3(1.05, 1.00, 0.80);
uniform float top_bias = 0.35;
uniform float core_dark = 0.92;
uniform float mottle_scale = 3.2;
uniform float wrap_amount = 0.2;
uniform float backlight = 0.25;

varying vec3 v_local;
varying float v_height;
varying vec2 v_inst;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1, 0, 0));
	float n010 = hash13(i + vec3(0, 1, 0));
	float n110 = hash13(i + vec3(1, 1, 0));
	float n001 = hash13(i + vec3(0, 0, 1));
	float n101 = hash13(i + vec3(1, 0, 1));
	float n011 = hash13(i + vec3(0, 1, 1));
	float n111 = hash13(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y), mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void vertex() {
	v_local = VERTEX;
	v_height = COLOR.a;
	v_inst = INSTANCE_CUSTOM.xy;
}

void fragment() {
	// Moteado de hojas: dos escalas de ruido para que no parezca una bola lisa.
	float mottle = value_noise(v_local * mottle_scale) * 0.6 + value_noise(v_local * mottle_scale * 2.7) * 0.4;
	// Mismo cálculo de tono que las láminas en la superficie (profundidad ~0,8; el moteado hace de textura de hojas),
	// para que el núcleo que se asome entre las hojas tenga su mismo color y no se note el cambio.
	float tone = clamp(0.8 * 0.6 + (mottle - 0.5) * 0.7 + 0.5 * 0.5 + (v_height - 0.5) * top_bias, 0.0, 1.0);
	vec3 col = tone < 0.5 ? mix(leaf_deep, leaf_mid, tone * 2.0) : mix(leaf_mid, leaf_light, (tone - 0.5) * 2.0);
	col *= core_dark;
	col = mix(col, col * leaf_warm, v_inst.x * 0.3);
	col *= 0.85 + v_inst.y * 0.3;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrapped = clamp((ndl + wrap_amount) / (1.0 + wrap_amount), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	float back = clamp(dot(-NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += back * backlight * ATTENUATION * LIGHT_COLOR * vec3(0.9, 1.0, 0.5) / PI;
}
