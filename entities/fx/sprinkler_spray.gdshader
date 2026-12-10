// Nube de agua del aspersor (sesión 52, César: «más denso, esparcido, con bruma», como el de Solarpunk). Cada instancia
// de un MultiMesh es una gota o un velo de bruma que sube a la boquilla y cae en arco; la posición sale de TIME en el
// vértice (sin partículas de GPU ni trabajo de CPU por gota). Las partículas se quedan donde el cabezal las soltó:
// con el cabezal girando dejan una estela curva, como el agua de verdad. `SprinklerSpray` pasa la boquilla, la
// velocidad de salida, el giro y la fuerza (0 apagado, 1 a pleno).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform vec3 origin = vec3(0.0);                 // base del aspersor, en el mundo
uniform vec3 head_x = vec3(1.0, 0.0, 0.0);       // «hacia fuera» del cabezal, horizontal y unitario, en el mundo
uniform vec3 head_z = vec3(0.0, 0.0, 1.0);       // el lado del cabezal
uniform float omega = 0.0;                       // giro del cabezal, rad/s
uniform vec2 start = vec2(0.38, 1.3);            // boquilla: distancia al eje y altura sobre la base
uniform vec2 launch = vec2(1.2, 0.65);           // velocidad de salida: horizontal y vertical, m/s
uniform float lifetime = 0.65;                   // lo que tarda el chorro en caer, s
uniform float gravity = 9.8;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;                        // otra nube distinta por boquilla
uniform vec3 water_color : source_color = vec3(0.42, 0.82, 0.9);
uniform vec3 core_color : source_color = vec3(0.95, 0.99, 1.0);

varying float v_mist;
varying float v_fade;
varying float v_seed;

float hash11(float n) {
	return fract(sin(n * 127.1 + 31.7) * 43758.5453);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float id = float(INSTANCE_ID) + seed;
	float s1 = hash11(id + 1.0);
	float s2 = hash11(id + 2.0);
	float s3 = hash11(id + 3.0);
	float s4 = hash11(id + 4.0);
	float s5 = hash11(id + 5.0);
	float s6 = hash11(id + 6.0);
	// Cada partícula repite su viaje cada `lifetime` s, con la fase al azar: salida continua.
	float cycle = fract(TIME / lifetime + s1);
	float age = cycle * lifetime;
	float on = step(s2, strength);   // con menos fuerza, menos partículas
	float k = (0.84 + 0.16 * strength) * (0.78 + 0.44 * s3);   // cada una sale con su velocidad: abanico de alcances
	float radial = start.x + launch.x * k * age;
	float lateral = (s4 - 0.5) * (0.08 + 1.1 * cycle);        // y se abre a los lados al alejarse (abanico ancho, César)
	float height = start.y + launch.y * k * age - 0.5 * gravity * age * age + (s5 - 0.5) * 0.25 * cycle;
	vec3 flat_pos = head_x * radial + head_z * lateral;
	float a = -omega * age;   // el cabezal ha girado `omega * age` desde que la soltó
	flat_pos = vec3(flat_pos.x * cos(a) + flat_pos.z * sin(a), 0.0, -flat_pos.x * sin(a) + flat_pos.z * cos(a));
	vec3 centre = origin + flat_pos + vec3(0.0, max(height, 0.0), 0.0);
	v_mist = step(0.4, s6);   // más velos de bruma que gotas (sesión 52, César: que parezca bruma)
	float size = mix(0.045 + 0.03 * s4, 0.1 + 0.27 * cycle, v_mist);
	v_fade = on * smoothstep(0.0, 0.04, height) * smoothstep(0.0, 0.06, cycle) * (1.0 - smoothstep(0.88, 1.0, cycle));
	v_seed = s1;
	// Cartel que mira a la cámara (sin transformar por el modelo: la posición ya está en el mundo).
	vec3 world = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = value_noise(q * 2.0 + v_seed * 31.0);
	float drop = 1.0 - smoothstep(0.5, 1.0, d);
	float puff = 1.0 - smoothstep(0.25, 1.0, d + (n - 0.5) * 0.7);   // velo irregular, con el borde roto por el ruido
	float shape = mix(drop, puff, v_mist);
	vec3 col = mix(water_color, core_color, mix(0.8, 0.45, v_mist) * (1.0 - d * 0.5));
	ALBEDO = col;
	ALPHA = shape * mix(0.5, 0.22, v_mist) * v_fade;
}
