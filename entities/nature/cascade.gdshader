// Cascada (sesión 40, rehecha con César a partir de cómo se hacen las cascadas estilizadas tipo Fortnite). Una sola
// malla (`TerrainView._build_cascade_sheet`): un **labio** que se monta sobre los rápidos del cauce y se funde con ellos,
// una **cresta** que se abomba en el filo y la **caída** en arco hasta meterse en el agua del río. Sin cortinas sueltas.
// UV: x a lo ancho (m) e y lo recorrido por la lámina desde su comienzo (m), continuo en toda la curva: las franjas nunca
// se cortan.
// COLOR.r: avance (0 al empezar el labio, 1 en el filo y en la caída): el agua acelera y aparecen las vetas blancas.
// COLOR.g: cresta (1 justo en el filo): se abomba hacia fuera y echa espuma.
// COLOR.b: lo que se ve (0 al empezar el labio y en los lados): se funde con el lago y con la roca sin líneas de corte.
// Además: espuma de contacto donde la lámina pasa junto a la roca o el agua (con la profundidad de la escena) y, abajo,
// se hunde en la espuma del río (`pool_y`, la altura del agua del río en el mundo; la pone `TerrainView`).
// Dónde tocar: los colores y los valores de abajo.
shader_type spatial;
// Solo se dibuja la cara de delante (sesión 41): la lámina no escribe profundidad y, con las dos caras, su parte de abajo
// (que desde el lago se ve por detrás del hombro del filo) se pintaba encima del labio y parecía una pared.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

uniform vec3 water_color : source_color = vec3(0.55, 0.87, 0.88);
uniform vec3 foam_color : source_color = vec3(0.97, 1.0, 1.0);
// Velocidad de las franjas en el labio y en la caída (m/s).
uniform float lip_speed = 0.9;
uniform float fall_speed = 3.2;
// Cuánto se abomba la cresta hacia fuera (m).
uniform float crest_bulge = 0.08;
// Opacidad del agua (sin espuma) y anchura de la espuma de contacto (m de distancia a lo que hay detrás).
uniform float alpha_body : hint_range(0.0, 1.0) = 0.93;
uniform float contact_width = 0.4;
// Dónde está el filo, en UV.y (m desde el comienzo del labio): de ahí en adelante es caída.
uniform float brink_uv = 0.7;
// Agua del río (altura en el mundo) y cuánto por debajo se termina de hundir la lámina.
uniform float pool_y = 0.0;
uniform float sink_depth = 0.4;

varying vec3 world_pos;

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

void vertex() {
	// La cresta se abomba hacia fuera: la inercia del agua antes de caer.
	VERTEX += NORMAL * COLOR.g * crest_bulge;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float progress = COLOR.r;
	vec2 uv = UV;
	float falling = smoothstep(brink_uv - 0.05, brink_uv + 0.4, uv.y);
	// Dos capas de ruido estirado que bajan a distinta velocidad (chorros) y, en el labio, ondas lentas.
	float slow = value_noise(vec2(uv.x * 1.6, (uv.y - TIME * lip_speed) * 0.9));
	float a = value_noise(vec2(uv.x * 3.0, (uv.y - TIME * fall_speed) * 0.45));
	float b = value_noise(vec2(uv.x * 5.5 + 11.0, (uv.y - TIME * fall_speed * 1.4) * 0.8));
	float jets = smoothstep(0.48, 0.72, max(a, b));
	float streak = mix(smoothstep(0.6, 0.95, slow) * 0.35, jets, progress);
	// Espuma de la cresta: vetas blancas que rompen justo en el filo.
	float crest = COLOR.g * smoothstep(0.3, 0.65, value_noise(vec2(uv.x * 6.0, (uv.y - TIME * fall_speed) * 1.5) + 5.0));
	vec3 color = mix(water_color, foam_color, max(streak, crest));
	// Más blanca cuanto más cae (el agua se airea).
	color = mix(color, foam_color, smoothstep(0.5, 3.5, uv.y - brink_uv) * 0.6);

	// Espuma de contacto: donde lo que hay detrás (la roca de los lados, el agua de abajo) queda muy cerca de la lámina.
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	scene_view.xyz /= scene_view.w;
	float gap = (-scene_view.z) - (-VERTEX.z);
	float contact = (1.0 - smoothstep(0.0, contact_width, gap)) * step(-0.05, gap) * falling;
	contact *= 0.6 + 0.4 * value_noise(vec2(uv.x * 4.0, (uv.y - TIME * fall_speed) * 0.8) + 17.0);
	color = mix(color, foam_color, contact);

	float alpha = mix(alpha_body, 1.0, max(max(streak, crest), contact));
	// Bordes: el comienzo del labio y los lados se funden (COLOR.b), y los lados se deshilachan al caer.
	float fray = value_noise(vec2(uv.x * 4.0, (uv.y - TIME * fall_speed) * 0.7) + 31.0);
	alpha *= smoothstep(0.0, 1.0, COLOR.b * (1.0 + fray * 0.6 * falling));
	// Abajo, se hunde en la espuma del río.
	alpha *= smoothstep(pool_y - sink_depth, pool_y + 0.2, world_pos.y);

	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = 0.1;
	SPECULAR = 0.6;
}
