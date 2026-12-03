// Vista bajo el agua (C9, sesión 37): niebla azul que oscurece con la hondura y se aclara al mirar hacia la superficie.
// Un cuadrado que ocupa toda la pantalla (lo pone `UnderwaterView` delante de la cámara) y solo se ve con la cámara
// sumergida. La distancia sale del búfer de profundidad; hacia arriba se corta en la superficie (`water_level`), para que
// se vea el agua por debajo.
// Dónde tocar: los colores, `fog_density` (más = se ve menos lejos) y `darken_depth` (a qué hondura ya es azul oscuro).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// Altura del agua sobre la cámara (la pone `UnderwaterView` cada fotograma).
uniform float water_level = 0.0;
// Cuánto se ve (0 a 1): el fundido al entrar y salir del agua (`UnderwaterView`, sesión 38).
uniform float strength = 1.0;
uniform vec3 shallow_fog : source_color = vec3(0.16, 0.58, 0.70);
uniform vec3 deep_fog : source_color = vec3(0.02, 0.12, 0.26);
uniform vec3 light_from_above : source_color = vec3(0.55, 0.88, 0.92);
uniform float fog_density = 0.16;
uniform float darken_depth = 6.0;
// Algo de niebla siempre, aunque lo que se mira esté muy cerca (el agua no es aire).
uniform float min_fog = 0.12;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec3 ray = world - CAMERA_POSITION_WORLD;
	float dist = length(ray);
	vec3 dir = ray / max(dist, 0.0001);
	// Mirando hacia arriba, el agua se acaba en la superficie.
	if (dir.y > 0.001) {
		dist = min(dist, max(water_level - CAMERA_POSITION_WORLD.y, 0.0) / dir.y);
	}
	float fog = 1.0 - exp(-dist * fog_density);
	float below = clamp((water_level - CAMERA_POSITION_WORLD.y) / darken_depth, 0.0, 1.0);
	vec3 color = mix(shallow_fog, deep_fog, below);
	color = mix(color, light_from_above, smoothstep(0.0, 1.0, dir.y) * 0.6 * (1.0 - below));
	ALBEDO = color;
	ALPHA = clamp(fog + min_fog, 0.0, 1.0) * strength;
}
