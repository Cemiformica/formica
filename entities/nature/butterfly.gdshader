shader_type spatial;
// Mariposas (sesión 38): cada una es una instancia de un MultiMesh (`ButterflyFlocks`) y revolotea alrededor del centro de
// su grupo con un vuelo errático (la suma de ondas de varias velocidades), mirando hacia donde va, batiendo las alas y a
// ratos planeando. Se apartan un poco de Mira. Todo se calcula aquí (sin coste en el procesador).
// La instancia trae el centro del grupo (origen) y el tamaño (escala), y en INSTANCE_CUSTOM:
//   r = especie + fase (la parte entera es la especie, de 0 a 5; la decimal, la fase), g = radio del revoloteo (m),
//   b = altura sobre el centro (m), a = rapidez (alrededor de 1).
// Colores (sesión 38, César: más variedad, grupos mezclados y una especial): las alas del modelo están en tres zonas
// pintadas con casillas «llave» de la paleta (fila 14, columnas 1, 2 y 4: delante por dentro, delante por fuera y
// atrás; `fauna_blockout.py`). Aquí cada zona toma el color de su especie: las cinco normales, de un color (las alas de
// atrás algo más oscuras); la especial (5), azul, magenta y amarillo.
// El modelo mira a +X, con las alas a los lados (±Z en Godot) y saliendo del eje del cuerpo (`fauna_blockout.py`).
// Dónde tocar: el aleteo, el revoloteo, la huida y la distancia a la que se encogen.
render_mode cull_disabled;   // las alas son de una cara

global uniform vec3 player_position;

uniform sampler2D palette_texture : source_color, filter_nearest, repeat_disable;
uniform float flap_speed = 15.0;
// Ángulo de las alas (rad) abajo del todo y arriba del todo.
uniform float flap_low = -0.3;
uniform float flap_high = 1.2;
// Planeo: parte del tiempo en que casi no bate (0 = nunca planea).
uniform float glide_amount : hint_range(0.0, 1.0) = 0.3;
uniform float flutter_speed = 0.9;
uniform float flee_radius = 1.6;
uniform float flee_strength = 0.9;
uniform float fade_start = 22.0;
uniform float fade_end = 30.0;
// Color de cada especie normal: (columna, fila) de la paleta. Amarilla, blanca, azul, naranja y morada.
const vec2 SPECIES[5] = {vec2(1.0, 14.0), vec2(0.0, 14.0), vec2(3.0, 14.0), vec2(2.0, 6.0), vec2(5.0, 14.0)};
// La especial: delante por dentro, delante por fuera y atrás.
const vec2 SPECIAL[3] = {vec2(3.0, 14.0), vec2(6.0, 14.0), vec2(1.0, 14.0)};
// Lo que se oscurecen las alas de atrás en las normales.
uniform float hind_shade : hint_range(0.5, 1.0) = 0.85;

varying flat float v_species;


// Dónde está la mariposa a la hora `t` (relativo al centro del grupo).
vec3 path(float t, float radius, float height) {
	return vec3((sin(t * 0.7) + 0.35 * sin(t * 1.9 + 1.3) + 0.1 * sin(t * 3.7)) * radius,
			height + 0.25 * sin(t * 1.3 + 0.5) + 0.07 * sin(t * 4.1),
			(cos(t * 0.55 + 0.7) + 0.3 * sin(t * 2.3 + 2.0) + 0.1 * cos(t * 3.3)) * radius);
}


void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	vec4 data = INSTANCE_CUSTOM;
	float species = floor(data.r);
	data.r = fract(data.r);   // la fase
	v_species = species;
	float t = TIME * flutter_speed * data.a + data.r * 50.0;
	vec3 here = path(t, data.g, data.b);
	vec3 ahead = path(t + 0.05, data.g, data.b);
	vec2 heading = normalize((ahead - here).xz + vec2(0.0001, 0.0));

	// Se aparta de Mira.
	vec3 away = center + here - player_position;
	float dist = length(away);
	float flee = 1.0 - smoothstep(flee_radius * 0.3, flee_radius, dist);
	vec3 flee_dir = dist > 0.001 ? away / dist : vec3(0.0, 1.0, 0.0);
	flee_dir.y = abs(flee_dir.y) + 0.3;   // hacia arriba, no al suelo
	here += normalize(flee_dir) * flee * flee_strength;

	// Aleteo: las alas giran sobre el eje del cuerpo; a ratos planea (casi no bate).
	float glide = smoothstep(1.0 - glide_amount, 1.0, 0.5 + 0.5 * sin(t * 0.37 + data.r * 9.0));
	float beat = 0.5 + 0.5 * sin(TIME * flap_speed * (0.85 + 0.3 * data.a) + data.r * 20.0);
	float angle = mix(mix(flap_low, flap_high, beat), 0.35, glide);
	vec3 v = VERTEX;
	float lateral = abs(v.z);
	v.y += lateral * sin(angle);
	v.z = v.z * cos(angle);

	// Girar para que +X mire a `heading` (X → (hx, 0, hz); Z → (-hz, 0, hx)) y llevarla a su sitio.
	vec3 turned = vec3(heading.x * v.x - heading.y * v.z, v.y, heading.y * v.x + heading.x * v.z);
	vec3 local_here = here / size;
	vec3 world = center + here;
	float shrink = 1.0 - smoothstep(fade_start, fade_end, distance(world, CAMERA_POSITION_WORLD));
	VERTEX = local_here + turned * shrink;
	vec3 n = NORMAL;
	NORMAL = vec3(heading.x * n.x - heading.y * n.z, n.y, heading.y * n.x + heading.x * n.z);
}


void fragment() {
	vec2 cell = floor(UV * 16.0);   // (columna, fila) de la casilla de la paleta
	int zone = -1;
	if (cell.y == 14.0) {
		zone = cell.x == 1.0 ? 0 : (cell.x == 2.0 ? 1 : (cell.x == 4.0 ? 2 : -1));
	}
	vec3 color = texture(palette_texture, UV).rgb;
	if (zone >= 0) {
		int species = int(v_species + 0.5);
		vec2 target = species >= 5 ? SPECIAL[zone] : SPECIES[clamp(species, 0, 4)];
		color = texture(palette_texture, (target + 0.5) / 16.0).rgb;
		if (species < 5 && zone == 2) {
			color *= hind_shade;
		}
	}
	ALBEDO = color;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
