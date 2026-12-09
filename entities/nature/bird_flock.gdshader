shader_type spatial;
// Bandadas de aves lejanas (sesión 38): cada ave es una instancia de un MultiMesh (`BirdFlocks`), una «V» diminuta de
// cara a la cámara que bate las alas. La forma de la bandada se calcula aquí, sin coste en el procesador:
//   - Nube de estorninos (`flock_kind` 0): cada ave tiene un sitio en una bola (INSTANCE_CUSTOM.rgb, de 0 a 1) que se
//     estira, se aplasta, se pliega y gira con el tiempo; además, cada una se mueve un poco a su aire.
//   - Formación en V (`flock_kind` 1): INSTANCE_CUSTOM.r = puesto desde la cabeza (0 a 1, por 16), g = lado (0 o 1).
// INSTANCE_CUSTOM.a = fase del aleteo. El centro de la bandada es la posición del nodo; `BirdFlocks` lo mueve y hace
// crecer o encoger la bandada al aparecer y al irse (`flock_grow`).
// Dónde tocar: el tamaño y color de las aves, la neblina, el aleteo y las medidas de la nube y de la V.
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled, fog_disabled;

instance uniform float flock_kind = 0.0;
instance uniform float flock_grow = 1.0;
instance uniform float flock_seed = 0.0;
instance uniform vec3 flock_heading = vec3(1.0, 0.0, 0.0);
// Tamaño de las aves de esta bandada (sesión 39): 1 lejos; menos en las que pasan por encima, a su tamaño real.
instance uniform float flock_scale = 1.0;
// Sesión 42: 1 = esta bandada no debe verse de cerca (la mayoría); 0 = danza y paso por encima, que sí.
instance uniform float flock_keep = 1.0;

// Tan lejos, un ave real no llega ni a un píxel: estas miden `bird_size` m de punta a punta para que se vean como motas.
uniform float bird_size = 2.6;
// Sesión 40 (César: demasiado oscuras): de casi negro (0,09) a un gris pizarra, que de lejos se funde mejor con el cielo.
uniform vec3 bird_color : source_color = vec3(0.24, 0.26, 0.32);
// Neblina propia (la de la escena las borraba): se aclaran hacia el color del horizonte con la distancia. Desde la
// sesión 39, más suave: con el cielo de nubes blancas, si se aclaraban mucho se perdían (César).
uniform vec3 haze_color : source_color = vec3(0.78, 0.85, 0.92);
// Sesión 40: empieza antes y aclara más (antes 220, 700 y 0,3) para que se vean lejanas y difuminadas.
uniform float haze_start = 140.0;
uniform float haze_end = 520.0;
uniform float haze_max : hint_range(0.0, 1.0) = 0.5;
// Sesión 42 (César: que no se les vea la silueta): cada ave más cerca de `near_fade_start` m de la cámara se encoge hasta
// desaparecer en `near_fade_end`. Es el seguro; `BirdFlocks.keep_distance` ya desvía las bandadas antes.
uniform float near_fade_start = 140.0;
uniform float near_fade_end = 100.0;
uniform float flap_speed = 9.0;
uniform float flap_amount = 0.7;
// Nube: radio (m) y lo deprisa que cambia de forma.
uniform float cloud_radius = 28.0;
uniform float cloud_speed = 1.0;
// Acrobacias (sesión 38, César: más momentos sincronizados y acelerones). `burst`: cuánto se acelera y se frena el tiempo
// de la bandada (0 = siempre igual; por debajo de ~1 nunca va hacia atrás). `sync_compress`: tamaño de la nube cuando va
// sincronizada (0,5 = la mitad). `swoop_size`: m de los grandes barridos de toda la bandada alrededor de su camino.
uniform float burst : hint_range(0.0, 1.0) = 0.9;
uniform float sync_compress : hint_range(0.2, 1.0) = 0.5;
uniform float swoop_size = 18.0;
// V: separación entre aves (m) y lo abierta que es.
uniform float v_spacing = 4.5;
uniform float v_open = 0.8;

varying float v_haze;


vec2 turn(vec2 p, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
}


void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 shape = VERTEX - center;   // la «V» del modelo, en su plano XY (unos ±0,5)
	vec4 data = INSTANCE_CUSTOM;
	float t = TIME * cloud_speed + flock_seed * 97.0;
	vec3 p;
	if (flock_kind < 0.5) {
		// Acelerones: el tiempo de la bandada corre más o menos deprisa a ratos (la suma de dos senos lentos; con `burst`
		// por debajo de 1, su ritmo nunca llega a cero ni va hacia atrás).
		float tw = t + burst * (1.8 * sin(t * 0.23) + 1.2 * sin(t * 0.41 + 2.0));
		// Momentos sincronizados: a ratos la nube se compacta y cada ave deja de ir a su aire.
		float sync = smoothstep(0.35, 0.75, 0.5 + 0.3 * sin(tw * 0.09 + flock_seed * 5.0) + 0.2 * sin(tw * 0.155 + 1.7));
		float radius = cloud_radius * mix(1.0, sync_compress, sync);
		vec3 b = data.rgb * 2.0 - 1.0;
		vec3 stretch = vec3(1.0 + 0.55 * sin(tw * 0.21), 0.45 + 0.25 * sin(tw * 0.17 + 1.3), 1.0 - 0.45 * sin(tw * 0.19 + 2.1));
		p = b * stretch * radius;
		// Remolino: lo de fuera gira más que lo de dentro, y cambia de sentido.
		p.xz = turn(p.xz, sin(tw * 0.13) * 0.9 * length(p.xz) / radius);
		// Pliegues que recorren la nube (más marcados cuando va sincronizada: se mueve como un solo cuerpo).
		float fold = mix(0.22, 0.3, sync);
		p.y += sin(p.x * 0.09 / max(radius / cloud_radius, 0.2) + tw * 0.6) * radius * fold;
		p.x += sin(p.z * 0.07 + tw * 0.45) * radius * 0.18;
		// Cada ave, un poco a su aire (casi nada cuando va sincronizada).
		p += vec3(sin(t * 1.1 + data.a * 31.0), sin(t * 0.9 + data.a * 17.0), cos(t * 1.3 + data.a * 23.0))
				* mix(1.4, 0.25, sync);
		p.xz = turn(p.xz, tw * 0.08);
		// Barridos de toda la bandada alrededor de su camino, con los mismos acelerones.
		p += vec3(sin(tw * 0.31), 0.4 * sin(tw * 0.47 + 1.0), cos(tw * 0.27)) * swoop_size;
	} else {
		vec3 fwd = normalize(vec3(flock_heading.x, 0.0, flock_heading.z));
		vec3 side = normalize(cross(fwd, vec3(0.0, 1.0, 0.0)));
		float rank = data.r * 16.0;
		p = -fwd * rank * v_spacing + side * (data.g * 2.0 - 1.0) * rank * v_spacing * v_open;
		p.y += sin(t * 0.8 + rank * 1.5) * 0.6;
		p += vec3(sin(t * 0.7 + data.a * 13.0), 0.0, cos(t * 0.6 + data.a * 7.0)) * 0.4;
	}
	// Aleteo: las puntas de las alas suben y bajan.
	shape.y += abs(shape.x) * sin(TIME * flap_speed + data.a * TAU) * flap_amount;
	// De cara a la cámara.
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 bird = center + p * flock_grow;
	float close_fade = mix(1.0, smoothstep(near_fade_end, near_fade_start, distance(bird, CAMERA_POSITION_WORLD)), flock_keep);
	VERTEX = bird + (right * shape.x + up * shape.y) * bird_size * flock_scale * flock_grow * close_fade;
	v_haze = smoothstep(haze_start, haze_end, distance(VERTEX, CAMERA_POSITION_WORLD)) * haze_max;
}


void fragment() {
	ALBEDO = mix(bird_color, haze_color, v_haze);
}
