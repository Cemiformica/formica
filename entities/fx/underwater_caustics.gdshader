// Cáusticas bajo el agua (C9, sesión 37): la red de luz que se mueve sobre la arena, las rocas y todo lo sumergido.
// Solo con la cámara bajo el agua (desde fuera se apagaron: parecía una piscina, César). Un cuadrado de pantalla
// completa que suma luz donde lo que se ve está por debajo de la superficie, más fuerte cerca y en lo poco hondo.
// Dónde tocar: `caustic_strength`, `caustic_reach` (hasta qué distancia se ven) y `caustic_depth`.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float water_level = 0.0;
// Cuánto se ve (0 a 1): el fundido al entrar y salir del agua (`UnderwaterView`, sesión 38).
uniform float strength = 1.0;
uniform vec3 caustic_color : source_color = vec3(0.85, 1.0, 0.95);
uniform float caustic_strength = 0.22;
// Lo deprisa que se mueve la red (César: parecía pintada en el suelo) y cuánto la ondula el agua.
uniform float caustic_speed = 3.0;
uniform float caustic_wobble = 0.35;
uniform float caustic_reach = 14.0;
uniform float caustic_depth = 6.0;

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

// La misma red que los brillos del agua: las líneas donde dos ruidos que se mueven distinto se cruzan.
float net(vec2 p, float t) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float a = value_noise(p * 0.9 + vec2(t * 0.11, t * 0.07));
	float b = value_noise(turn * p * 0.9 - vec2(t * 0.09, -t * 0.12) + 13.0);
	float d = abs(a - b);
	float pixel = fwidth(d);
	return (1.0 - smoothstep(0.0, 0.07 + pixel * 1.5, d)) * (1.0 - smoothstep(0.04, 0.2, pixel));
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float dist = length(world - CAMERA_POSITION_WORLD);
	float under = water_level - world.y;
	float t = TIME * caustic_speed;
	vec2 q = world.xz + vec2(sin(world.z * 1.7 + TIME * 1.9), cos(world.x * 1.5 + TIME * 1.6)) * caustic_wobble;
	float c = net(q * 1.3 + vec2(t * 0.05, -t * 0.03), t);
	c = max(c, net(q * 0.9 + 21.0 - vec2(t * 0.04, t * 0.06), t * 0.8) * 0.6);
	float fade = smoothstep(0.0, 0.3, under) * (1.0 - smoothstep(1.0, caustic_depth, under))
			* (1.0 - smoothstep(caustic_reach * 0.5, caustic_reach, dist));
	ALBEDO = caustic_color;
	ALPHA = clamp(c * caustic_strength * fade, 0.0, 1.0) * strength;
}
