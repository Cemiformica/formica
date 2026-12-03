shader_type spatial;
render_mode cull_disabled;   // las aletas son de una cara
// Bancos de peces del fondo del mar (sesión 38, hoja `Fondo-del-mar.md` §6): cada pez es una instancia de un MultiMesh
// (`SeabedView`) y nada en círculos alrededor del centro de su banco, todo calculado aquí (sin coste en el procesador).
// La instancia trae el centro del banco (origen) y el tamaño del pez (escala), y en INSTANCE_CUSTOM:
//   r = fase en el círculo (0 a 1), g = radio (m), b = altura sobre el centro (m), a = velocidad (rad/s; negativa, al revés).
// El modelo mira a +X con la cola hacia -X (`seabed_blockout.py`). La cola se mueve de lado a lado, el banco sube y baja
// un poco y los peces se apartan de Mira cuando se acerca.
// Dónde tocar: `tail_*` (coletazo), `bob_*` (subir y bajar), `flee_*` (huida) y los colores de la hondura.

global uniform vec3 player_position;
global uniform float water_time;

uniform sampler2D palette_texture : source_color, filter_nearest, repeat_disable;
uniform float tail_amount = 0.035;     // m que se mueve la punta de la cola (a escala 1)
uniform float tail_speed = 11.0;
uniform float bob_amount = 0.12;       // m que sube y baja cada pez
uniform float bob_speed = 0.7;
uniform float flee_radius = 2.2;       // a menos de esto de Mira, se apartan
uniform float flee_strength = 1.4;
// Altura del mar y tinte con la hondura (como `seabed_plants.gdshader`).
uniform float sea_y = -0.25;
uniform vec3 bed_deep : source_color = vec3(0.10, 0.38, 0.50);
uniform float bed_tint : hint_range(0.0, 1.0) = 0.3;
uniform float bed_from = 0.1;
uniform float bed_to = 2.0;
uniform vec3 abyss : source_color = vec3(0.04, 0.14, 0.22);
uniform float abyss_from = 2.5;
uniform float abyss_to = 11.0;
uniform float fade_start = 28.0;
uniform float fade_end = 38.0;

varying float v_depth;


void vertex() {
	float fish_scale = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.r * TAU;
	float radius = INSTANCE_CUSTOM.g;
	float speed = INSTANCE_CUSTOM.a;
	float angle = phase + water_time * speed;

	// Coletazo: lo de detrás (x < 0) se mueve de lado, más cuanto más atrás.
	float behind = clamp(-VERTEX.x / 0.12, 0.0, 1.0);
	VERTEX.z += sin(water_time * tail_speed + phase * 3.0 + VERTEX.x * 25.0) * tail_amount * behind * behind;

	// Hacia dónde nada (la tangente del círculo) y dónde está.
	vec2 along = vec2(-sin(angle), cos(angle)) * sign(speed);
	vec3 offset = vec3(cos(angle) * radius, INSTANCE_CUSTOM.b + sin(water_time * bob_speed + phase * 2.0) * bob_amount,
			sin(angle) * radius);
	// Se apartan de Mira (en el mundo) y miran hacia donde huyen.
	vec3 here = center + offset;
	vec3 away = here - player_position;
	float dist = length(away);
	float flee = 1.0 - smoothstep(flee_radius * 0.4, flee_radius, dist);
	vec3 flee_dir = dist > 0.001 ? away / dist : vec3(1.0, 0.0, 0.0);
	flee_dir.y *= 0.3;   // huyen sobre todo de lado: sin salir del agua ni meterse en la arena
	offset += flee_dir * flee * flee_strength;
	vec2 heading = normalize(mix(along, normalize(flee_dir.xz + vec2(0.0001)), flee * 0.8));

	// Girar el pez para que +X mire a `heading` (X → (hx, 0, hz); Z → (-hz, 0, hx)) y llevarlo a su sitio. El offset se
	// divide por la escala porque MODEL_MATRIX la vuelve a aplicar.
	vec3 v = VERTEX;
	VERTEX = vec3(heading.x * v.x - heading.y * v.z, v.y, heading.y * v.x + heading.x * v.z) + offset / fish_scale;
	vec3 nrm = NORMAL;
	NORMAL = vec3(heading.x * nrm.x - heading.y * nrm.z, nrm.y, heading.y * nrm.x + heading.x * nrm.z);

	// Encoger con la distancia a la cámara.
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float shrink = 1.0 - smoothstep(fade_start, fade_end, distance(world, CAMERA_POSITION_WORLD));
	vec3 fish_center = offset / fish_scale;
	VERTEX = fish_center + (VERTEX - fish_center) * shrink;
	v_depth = sea_y - world.y;
}


void fragment() {
	vec3 color = texture(palette_texture, UV).rgb;
	color = mix(color, bed_deep, smoothstep(bed_from, bed_to, v_depth) * bed_tint);
	color = mix(color, abyss, smoothstep(abyss_from, abyss_to, v_depth));
	ALBEDO = color;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
