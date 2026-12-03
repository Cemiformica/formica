shader_type spatial;
// Vida del fondo del mar (sesión 38, hoja `Fondo-del-mar.md`): hierba marina, conchas y estrellas de `seabed.glb`,
// repartidas por `SeabedView` en un MultiMesh por pieza. Cada instancia trae en INSTANCE_CUSTOM:
//   r = tono y fase (0 a 1), g = rigidez (0 = hierba que se mece, 1 = concha quieta), b = hondura bajo el mar (m).
// La hierba se mece despacio con la corriente (el reloj del agua, `water_time`) y se aparta al nadar cerca; todo se
// encoge a lo lejos y se tiñe del azul del fondo con la hondura, como la arena (`terrain.gdshader`).
// Las briznas son láminas de una cara: se dibujan por las dos (cull_disabled).
// world_vertex_coords: en vertex() VERTEX ya está en el mundo, así la corriente y el empuje se suman en metros.
render_mode cull_disabled, world_vertex_coords;

global uniform vec3 player_position;
global uniform float water_time;

group_uniforms colors;
uniform sampler2D palette_texture : source_color, filter_nearest, repeat_disable;
uniform float tint_variation : hint_range(0.0, 0.5) = 0.08;
// Más oscuro al pie de la mata (sombra dentro), hasta esta altura (m).
uniform float base_shade : hint_range(0.3, 1.0) = 0.7;
uniform float base_shade_height = 0.2;
// Tinte del fondo con la hondura: el mismo azul que la arena, pero menos (los colores vivos tienen que leerse) y la
// oscuridad igual que el suelo. Los valores de la arena están en `terrain.gdshader`.
uniform vec3 bed_deep : source_color = vec3(0.10, 0.38, 0.50);
uniform float bed_tint : hint_range(0.0, 1.0) = 0.35;
uniform float bed_from = 0.1;
uniform float bed_to = 2.0;
uniform vec3 abyss : source_color = vec3(0.04, 0.14, 0.22);
uniform float abyss_from = 2.5;
uniform float abyss_to = 11.0;

group_uniforms current;
// Vaivén de la corriente: metros que se mueve la punta de una mata flexible a `bend_height`, y su ritmo.
uniform float sway_strength = 0.09;
uniform float sway_speed = 0.9;
uniform float sway_frequency = 0.45;
uniform vec2 current_direction = vec2(0.6, 1.0);
// Ondulación a lo largo de la brizna (como una cinta en el agua).
uniform float ripple_strength = 0.025;
uniform float ripple_speed = 2.2;
uniform float bend_height = 0.5;

group_uniforms interaction;
// Se aparta al pasar nadando: radio (m), fuerza y diferencia de altura a la que todavía se nota.
uniform float push_radius = 0.9;
uniform float push_strength = 0.35;
uniform float push_height_gap = 1.6;

group_uniforms distance;
uniform float fade_start = 32.0;
uniform float fade_end = 45.0;

varying float v_tint;
varying float v_height;
varying float v_depth;


void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float height = max(VERTEX.y - root.y, 0.0);
	float stiffness = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);

	// 0) Encoger con la distancia a la cámara.
	float shrink = 1.0 - smoothstep(fade_start, fade_end, distance(root, CAMERA_POSITION_WORLD));
	VERTEX = root + (VERTEX - root) * shrink;
	height *= shrink;

	// 1) Corriente: vaivén lento de toda la mata y una onda que sube por la brizna.
	vec2 dir = normalize(current_direction);
	vec3 along = vec3(dir.x, 0.0, dir.y);
	vec3 side = vec3(-dir.y, 0.0, dir.x);
	float phase = INSTANCE_CUSTOM.r * TAU;
	float bend = pow(clamp(height / bend_height, 0.0, 1.6), 1.4);
	float sway = sin(dot(root.xz, dir) * sway_frequency - water_time * sway_speed + phase * 0.3);
	float ripple = sin(height * 9.0 - water_time * ripple_speed + phase);
	vec3 offset = (along * sway * sway_strength + side * ripple * ripple_strength) * bend;

	// 2) Mira la aparta al pasar nadando (también desde un poco más arriba).
	vec3 away = root - player_position;
	float gap = abs(away.y);
	away.y = 0.0;
	float dist = length(away);
	float push = (1.0 - smoothstep(push_radius * 0.3, push_radius, dist))
			* (1.0 - smoothstep(push_height_gap * 0.6, push_height_gap, gap));
	vec3 away_dir = dist > 0.001 ? away / dist : along;
	offset += away_dir * push * push_strength * clamp(height / bend_height, 0.0, 1.0);

	offset *= 1.0 - stiffness;
	VERTEX.xz += offset.xz;
	VERTEX.y -= length(offset.xz) * 0.3 * clamp(height / bend_height, 0.0, 1.0);

	v_tint = INSTANCE_CUSTOM.r;
	v_height = height;
	v_depth = INSTANCE_CUSTOM.b;
}


void fragment() {
	vec3 color = texture(palette_texture, UV).rgb;
	color *= mix(base_shade, 1.0, smoothstep(0.0, base_shade_height, v_height));
	color *= 1.0 + (v_tint - 0.5) * 2.0 * tint_variation;
	color = mix(color, bed_deep, smoothstep(bed_from, bed_to, v_depth) * bed_tint);
	color = mix(color, abyss, smoothstep(abyss_from, abyss_to, v_depth));
	ALBEDO = color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
