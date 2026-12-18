// Agua de juguete (C5.4d, D-156; referencias de César: Fortnite y Solarpunk). Un solo shader para el canal y el
// estanque del sandbox, el río, el lago y el mar. La hondura sale de lo que hay debajo (la profundidad de la escena,
// medida en vertical: así no cambia de tono según desde dónde se mire): turquesa claro donde cubre poco, azul
// profundo donde cubre mucho, espuma blanca en las orillas y alrededor de lo que toca el agua, una red de brillos que
// se desliza, ondas suaves y, en el río, líneas de corriente.
// UV = velocidad de la corriente en ese punto (m/s, x y z del mundo), que pasa suave de una casilla a otra
// (ver `TerrainView._build_water()`). Todo lo demás se dibuja en coordenadas del mundo: sin cortes entre casillas.
// UV2.x (sesión 40): **rápidos** del cauce de la cascada, de 0 (agua del lago) a 1 (el filo). El agua se enturbia, se
// vuelve opaca y se llena de espuma que corre hacia la caída: así no se ve lo de debajo ni el dorso de la cortina
// (César: el cauce, muy claro, dejaba ver la cara interior de la cascada).
// UV2.y (sesión 40): **la caída de la cascada**, metros recorridos desde el filo (0 en el agua normal). La lámina que cae
// es parte de esta misma malla (`TerrainView._add_fall_sheet`): sin hondura ni orilla, con franjas que bajan deprisa,
// cada vez más blanca y opaca, y la normal de la curva para la luz. Así el lago y la cascada no tienen costura.
// `impact_zone` (sesión 40): **espuma del pie de la cascada** dibujada en esta agua (xy: centro de la línea de caída en el
// mundo, x y z; z: media anchura; w: alcance; 0 = no hay), que nace densa donde cae y se rompe en manchas al alejarse, y
// el agua de debajo del chorro hierve. Lo pone `TerrainView` al construir la cascada.
// Dónde tocar: los colores y los valores de abajo.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Sin suavizar (C5.6, César: salía un reborde blanco alrededor de la hierba y de todo lo que se ve contra el agua):
// suavizada, en el borde de lo que hay delante del agua mezclaba su profundidad con la del fondo y pintaba espuma.
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// Lo que hay detrás del agua, para torcerlo (refracción, paso 2 del agua de C9).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// Cuánto se tuerce lo que se ve a través del agua (fracción de la pantalla; 0 = nada). Se apaga en la orilla, donde el
// agua no cubre nada, y a lo lejos.
uniform float refraction_strength = 0.02;
// Aspecto de la superficie (sesión 37, César: los brillos blancos parecían pintados). «Juguete»: la red de brillos se
// pinta sobre el agua, como antes. «Natural»: la luz se ve en el fondo (cáusticas sobre la arena, a través del agua), la
// superficie refleja el cielo de lado (Fresnel) y los destellos salen del sol sobre las olas; espuma de borde suave.
uniform int surface_style : hint_enum("Juguete", "Natural") = 1;
// Revisión con las capturas de César (Fortnite): reflejo azul cielo, no lechoso, y sin cáusticas vistas desde fuera
// (se dejan para cuando se vea desde dentro del agua). Arrugas pequeñas mucho más suaves en el agua quieta.
uniform vec3 reflection_color : source_color = vec3(0.50, 0.72, 0.92);
uniform float reflection_strength = 0.5;
// Cuánto se notan las ondas pequeñas en el natural: en el agua quieta (mar, lago) y en la que corre (río).
uniform float natural_ripples_still = 0.25;
uniform float natural_ripples_flowing = 0.9;
uniform vec3 caustic_color : source_color = vec3(1.0, 0.98, 0.85);
// Desde fuera se ven, más flojas que dentro (sesión 37: el salto al sumergirse se notaba); en el río, estiradas a lo
// largo de la corriente y bajando con ella.
uniform float caustic_strength = 0.16;
uniform float caustic_speed = 3.0;
uniform float caustic_wobble = 0.35;
// Hasta qué hondura del fondo se ven las cáusticas (m): más hondo, se apagan.
uniform float caustic_depth = 2.5;

uniform vec3 shallow_color : source_color = vec3(0.42, 0.88, 0.86);
uniform vec3 deep_color : source_color = vec3(0.07, 0.38, 0.62);
uniform vec3 foam_color : source_color = vec3(0.97, 1.0, 1.0);
uniform vec3 glint_color : source_color = vec3(0.85, 1.0, 0.98);
// Metros de agua (en vertical) a partir de los que ya es azul profundo.
uniform float deep_distance = 1.6;
// Transparencia: en la orilla se ve el fondo; en lo hondo, casi nada.
uniform float alpha_shallow = 0.45;
uniform float alpha_deep = 0.88;
// Espuma: ancho de la franja de la orilla (m de hondura) y cuánto respira.
uniform float foam_width = 0.18;
uniform float foam_breath = 0.05;
// Hasta dónde llega la espuma de contacto en horizontal (m), se mire como se mire (paso 3 del agua de C9). Con la vista
// rasante, una franja de `foam_width` m de hondura se estiraba por el agua en rayas bajo las patas verticales de la
// pasarela; la hondura de la espuma se limita para que su ancho en el agua no pase de esto.
uniform float foam_reach = 0.35;
// Cuánto se nota la corriente en las líneas (más es más rápido) y cada cuánto se reinicia el dibujo (s).
uniform float flow_visual = 1.6;
// Rápidos (UV2.x): color del agua revuelta, cuánto tapa en el filo y cuánta espuma llega a tener.
uniform vec3 rapids_color : source_color = vec3(0.6, 0.84, 0.82);
uniform float rapids_opacity : hint_range(0.0, 1.0) = 0.96;
uniform float rapids_foam : hint_range(0.0, 1.0) = 0.85;
// Caída (UV2.y): velocidad de las franjas (m/s), cuánto tarda en pasar de rápidos a caída (m) y su opacidad.
uniform float fall_speed = 3.2;
// Pie de la cascada: zona (ver arriba), sentido de la caída (x, z) y lo que hierve el agua debajo del chorro (m).
uniform vec4 impact_zone = vec4(0.0);
uniform vec2 impact_dir = vec2(0.0, 1.0);
uniform float impact_boil = 0.07;
uniform float fall_blend = 0.6;
// Segunda versión (César: desde el lago parecía un panel de cristal): opaca enseguida y más blanca al caer, y los lados
// deshilachados (COLOR.r: distancia al lado / 2 m), que se abren más cuanto más cae.
uniform float fall_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec3 fall_color : source_color = vec3(0.62, 0.88, 0.88);
uniform float fall_side_fray = 0.45;
uniform float flow_cycle = 3.0;
// Ondas: cuánto mueven la luz.
uniform float wave_strength = 0.18;
// El agua que se alarga por la orilla (COLOR.g = 1) desaparece donde debajo hay más de esta caída (m): así su borde
// sigue el filo de un acantilado o de la cascada en lugar de quedar en el aire (César).
uniform float shore_max_depth = 0.7;
// A lo lejos, los brillos y las ondas se apagan (si no, a distancia se vuelven ruido, César): desde dónde empiezan
// a apagarse y dónde ya no se ven (m).
uniform float detail_fade_start = 150.0;
uniform float detail_fade_end = 500.0;
// Distancia (m) en la que las ondas pequeñas pasan a ser grandes.
uniform float wave_far_start = 12.0;
uniform float wave_far_end = 45.0;
// Entre qué ciclos por píxel se funde el detalle (ver `detail_visible`): subir los dos = más detalle de lejos, con más
// riesgo de parpadeo; bajarlos = más liso y estable.
uniform vec2 pixel_fade = vec2(0.4, 1.0);
// Rugosidad del agua natural a lo lejos (sesión 44): cuando un píxel ocupa de `glint_blur_from` (1 m) a `glint_blur_to` (4 m) metros de
// agua, el reflejo pasa de 0,05 a esta rugosidad, y el destello del sol se ensancha en lugar de brillar y apagarse
// píxel a píxel. 0,05 = apagado.
uniform float far_roughness : hint_range(0.05, 0.6) = 0.25;
uniform float glint_blur_from = 1.0;
uniform float glint_blur_to = 4.0;

// Olas de Gerstner (C9, D-208, D-246): cuatro olas suaves. Los números salen de `WaterWaves` (GDScript), que los
// pasa a estos uniformes y repite la misma fórmula para que el código del juego sepa a qué altura está el agua.
// Los valores de aquí son solo de reserva. `water_time` lo escribe `TerrainView` cada fotograma.
global uniform float water_time;
uniform vec4 wave_0 = vec4(1.0, 0.35, 9.0, 0.020);   // x, z de la dirección; longitud de onda (m); amplitud (m)
uniform vec4 wave_1 = vec4(-0.45, 1.0, 6.0, 0.015);
uniform vec4 wave_2 = vec4(0.75, -0.65, 4.6, 0.010);
uniform vec4 wave_3 = vec4(-1.0, -0.3, 3.4, 0.005);
uniform float wave_steepness = 0.5;
uniform float wave_speed = 0.5;
// A lo lejos las olas dejan de mover la malla (a distancia no se ven y la rejilla no las sigue): desde dónde y hasta dónde (m).
uniform float wave_fade_start = 60.0;
uniform float wave_fade_end = 110.0;

varying vec3 world_pos;
// Dónde estaría este punto sin olas, y cuánto se mueve (COLOR.b: 0 junto a la orilla, 1 en mar abierto; y se apaga a lo lejos).
varying vec3 rest_pos;
varying float wave_amount;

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

// Red de brillos (como las cáusticas de Solarpunk): las líneas donde dos ruidos que se mueven distinto se cruzan.
// A lo lejos, la línea se ensancha y se apaga sola según lo que ocupa cada píxel (si no, vibraba al moverse, César).
float glints(vec2 p, float t) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float a = value_noise(p * 0.9 + vec2(t * 0.11, t * 0.07));
	float b = value_noise(turn * p * 0.9 - vec2(t * 0.09, -t * 0.12) + 13.0);
	float d = abs(a - b);
	float pixel = fwidth(d);
	return (1.0 - smoothstep(0.0, 0.07 + pixel * 1.5, d)) * (1.0 - smoothstep(0.04, 0.2, pixel));
}

// Líneas de corriente: ruido estirado a lo largo de la corriente.
float streaks(vec2 p, vec2 dir) {
	vec2 side = vec2(-dir.y, dir.x);
	vec2 q = vec2(dot(p, side) * 2.2, dot(p, dir) * 0.35);
	return smoothstep(0.72, 0.82, value_noise(q));
}

// Cuánto se ve de un ruido de `freq` ciclos por metro, según los metros que ocupa un píxel del agua (`px`, de `fwidth`).
// Con más de ~0,5 ciclos por píxel el ruido ya no se puede dibujar y vibra al moverse (sesión 44, agua lejana, César):
// se desvanece entre `pixel_fade.x` y `pixel_fade.y` ciclos por píxel (0,4 y 1,0: más suave que 0,15 y 0,45, que apagaba
// el mar a 20 m con la vista rasante), sea cual sea la distancia o el ángulo. 1 = se ve entero. Los ruidos de valor de
// abajo pasan la mitad de su escala como `freq`: un ruido a `escala` tiene unos `escala / 2` ciclos por metro.
float detail_visible(float freq, float px) {
	return 1.0 - smoothstep(pixel_fade.x, pixel_fade.y, px * freq);
}

// Suma una ola de Gerstner: `disp` acumula el desplazamiento del punto y `grad` la pendiente (para la normal).
// `weight` (0 a 1) multiplica su amplitud: 1 en la malla; en la normal de cada píxel, lo que deja ver `detail_visible`.
void add_wave(vec4 wave, vec2 p, float t, float weight, inout vec3 disp, inout vec3 grad) {
	vec2 d = normalize(wave.xy);
	float k = 6.2831853 / wave.z;
	float phase = k * dot(d, p) - sqrt(9.8 * k) * wave_speed * t;
	float c = cos(phase);
	float s = sin(phase);
	float amp = wave.w * weight;
	disp.xz += d * (wave_steepness * amp * c);
	disp.y += amp * s;
	grad.xz += d * (k * amp * c);
	grad.y += wave_steepness * k * amp * s;
}

// Desplazamiento y normal (en el mundo) del agua que en reposo está en `p` (x y z del mundo).
// `px` son los metros que ocupa un píxel (0 = la malla, sin recortar): las olas más cortas que dos píxeles se funden, en
// vez de dibujarse con aliasing (sesión 44, mar lejano: con la vista rasante ya ocurría a unos 60 m).
void waves_at(vec2 p, float t, float px, out vec3 disp, out vec3 wave_normal) {
	vec3 grad = vec3(0.0);
	disp = vec3(0.0);
	add_wave(wave_0, p, t, px > 0.0 ? detail_visible(1.0 / wave_0.z, px) : 1.0, disp, grad);
	add_wave(wave_1, p, t, px > 0.0 ? detail_visible(1.0 / wave_1.z, px) : 1.0, disp, grad);
	add_wave(wave_2, p, t, px > 0.0 ? detail_visible(1.0 / wave_2.z, px) : 1.0, disp, grad);
	add_wave(wave_3, p, t, px > 0.0 ? detail_visible(1.0 / wave_3.z, px) : 1.0, disp, grad);
	wave_normal = normalize(vec3(-grad.x, 1.0 - grad.y, -grad.z));
}

// Cáusticas, igual que bajo el agua (`underwater_caustics.gdshader`): una red que el agua ondula y mueve.
vec2 caustic_point(vec2 w) {
	return w + vec2(sin(w.y * 1.7 + TIME * 1.9), cos(w.x * 1.5 + TIME * 1.6)) * caustic_wobble;
}

float caustic_net(vec2 q, float t) {
	float c = glints(q * 1.3 + vec2(t * 0.05, -t * 0.03), t);
	return max(c, glints(q * 0.9 + 21.0 - vec2(t * 0.04, t * 0.06), t * 0.8) * 0.6);
}

// Una capa de ondas a una escala (las pequeñas cerca, las grandes lejos).
float waves(vec2 p, float scale, float seed) {
	return value_noise(p * scale + vec2(TIME * 0.2, TIME * 0.17) * (seed > 0.0 ? vec2(0.0, 1.0) : vec2(1.0, 0.0)) + seed);
}

// Las olas pequeñas (cerca) y las grandes (lejos) mezcladas según `far`. Solo se calcula la escala que se ve: con `far` en
// 0 o en 1 la otra no aporta nada (sesión 60: ahorro de ruidos por píxel, el resultado es el mismo).
float waves_far(vec2 p, float seed, float far) {
	float near_waves = far < 1.0 ? waves(p, 1.3, seed) : 0.0;
	float far_waves = far > 0.0 ? waves(p, 0.3, seed) : 0.0;
	return mix(near_waves, far_waves, far);
}

// Lo cerca que está `p` (x, z del mundo) de la línea de caída de la cascada: 1 justo debajo, 0 a `impact_zone.w` (detrás
// del chorro llega menos). 0 si no hay cascada.
float impact_amount(vec2 p) {
	if (impact_zone.w <= 0.0) {
		return 0.0;
	}
	vec2 side = vec2(-impact_dir.y, impact_dir.x);
	vec2 rel = p - impact_zone.xy;
	float across = max(abs(dot(rel, side)) - impact_zone.z, 0.0);
	float ahead = dot(rel, impact_dir);
	float dist = length(vec2(across, ahead > 0.0 ? ahead : -ahead * 2.5));
	return 1.0 - smoothstep(0.0, impact_zone.w, dist);
}

void vertex() {
	vec3 start = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rest_pos = start;
	float view_distance = length((VIEW_MATRIX * vec4(start, 1.0)).xyz);
	wave_amount = COLOR.b * (1.0 - smoothstep(wave_fade_start, wave_fade_end, view_distance));
	vec3 disp;
	vec3 unused_normal;
	waves_at(start.xz, water_time, 0.0, disp, unused_normal);
	// La malla del agua no se gira ni se escala: el desplazamiento del mundo vale en su espacio.
	VERTEX += disp * wave_amount;
	// Debajo del chorro de la cascada, el agua hierve: olas pequeñas y rápidas.
	float boil = impact_amount(start.xz);
	if (boil > 0.0) {
		VERTEX.y += (value_noise(start.xz * 2.2 + vec2(TIME * 3.1, -TIME * 2.3)) - 0.5) * 2.0 * impact_boil * boil * boil;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 mesh_normal = NORMAL;   // la de la malla: en la caída, la de la curva
	float falling = smoothstep(0.0, fall_blend, UV2.y);
	vec2 p = world_pos.xz;
	// Metros del agua que ocupa un píxel (sesión 44): cuanto más lejos o más rasante, más grande. Va antes de cualquier
	// `discard` para que las derivadas sean fiables.
	float px = max(length(fwidth(p)), 0.0001);
	vec2 flow = UV * flow_visual;
	float speed = length(flow);
	vec2 dir = speed > 0.001 ? flow / speed : vec2(0.0, 1.0);

	// La corriente arrastra el dibujo en dos fases que se cruzan (así no se estira ni se corta con el tiempo).
	float phase_a = fract(TIME / flow_cycle);
	float phase_b = fract(TIME / flow_cycle + 0.5);
	// El cruce entre las dos fases, corto (César: mientras coincidían parecía que había demasiadas ondas). En el agua
	// quieta (mar, lagos) no hace falta: un solo dibujo.
	float blend = speed > 0.001 ? smoothstep(0.3, 0.7, abs(phase_a * 2.0 - 1.0)) : 0.0;
	vec2 pa = p - flow * phase_a * flow_cycle;
	// La segunda fase lleva el dibujo desplazado (5,3 m) solo donde la corriente ya corre (sesión 41): donde el agua quieta
	// empieza a moverse, las dos fases son casi el mismo dibujo y no queda una línea recta (la entrada del cauce, César).
	// El paso es corto (hasta 0,08 m/s): con más, dos copias casi iguales del dibujo se mezclaban y salían manchas
	// redondeadas cada vez que se cruzaban las fases (César).
	vec2 pb = p - flow * phase_b * flow_cycle + 5.3 * smoothstep(0.0, 0.08, speed);

	// Hondura en vertical: el punto que hay detrás del agua, en coordenadas del mundo.
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	scene_view.xyz /= scene_view.w;
	vec3 scene_world = (INV_VIEW_MATRIX * vec4(scene_view.xyz, 1.0)).xyz;
	float thickness = max(world_pos.y - scene_world.y, 0.0);
	// Si lo que hay «detrás» está en realidad delante del agua (el borde de algo que la tapa: una brizna, el filo de la
	// hierba, una roca), no es una orilla: sin espuma (C5.6).
	if (-scene_view.z < -VERTEX.z - 0.05) {
		thickness = foam_width * 3.0;
	}
	float deep = smoothstep(0.0, deep_distance, thickness);
	if (falling > 0.0) {
		thickness = mix(thickness, 3.0, falling);   // cayendo no hay fondo ni orilla debajo
	}
	if (COLOR.g > 0.5 && thickness > shore_max_depth) {
		discard;
	}

	float near = 1.0 - smoothstep(detail_fade_start, detail_fade_end, length(VERTEX));
	bool natural = surface_style == 1;
	// En el natural, las ondas pequeñas casi no se ven en el agua quieta (parecía arrugada) y sí en el río, que corre.
	float ripples = natural ? mix(natural_ripples_still, natural_ripples_flowing, smoothstep(0.0, 0.3, speed)) : 1.0;

	vec3 color = mix(shallow_color, deep_color, deep);
	float alpha = mix(alpha_shallow, alpha_deep, deep);

	// Ondas: la normal se mueve con un ruido suave que sigue la corriente. De lejos, ondas más grandes: el mar sigue
	// teniendo oleaje, pero sin la vibración de las pequeñas.
	float far = smoothstep(wave_far_start, wave_far_end, length(VERTEX));
	float n1 = waves_far(pa, 0.0, far);
	float n2 = waves_far(pa, 7.0, far);
	// La segunda fase solo existe donde corre el agua y durante el cruce de las dos (sesión 60).
	if (blend > 0.0) {
		n1 = mix(n1, waves_far(pb, 0.0, far), blend);
		n2 = mix(n2, waves_far(pb, 7.0, far), blend);
	}
	// La normal de las olas de Gerstner, del punto en reposo que ocupa este píxel, más el ruido suave de las ondas.
	vec3 unused_disp;
	vec3 swell_normal;
	waves_at(rest_pos.xz, water_time, px, unused_disp, swell_normal);
	swell_normal = normalize(mix(vec3(0.0, 1.0, 0.0), swell_normal, wave_amount));
	vec3 swell_view = normalize((VIEW_MATRIX * vec4(swell_normal, 0.0)).xyz);
	NORMAL = normalize(swell_view + (VIEW_MATRIX * vec4(vec3(n1 - 0.5, 0.0, n2 - 0.5) * wave_strength * ripples * near * detail_visible(mix(0.65, 0.15, far), px), 0.0)).xyz);

	// Brillos que se deslizan, más en lo poco hondo (solo en el estilo de juguete).
	if (!natural) {
		float g = mix(glints(pa, TIME), glints(pb, TIME), blend);
		color = mix(color, glint_color, g * mix(0.55, 0.25, deep) * near);
	}

	// Corriente: líneas alargadas que avanzan río abajo, más fuertes donde corre más (más suaves en el natural).
	if (speed > 0.001) {
		float s = streaks(pa, dir);
		if (blend > 0.0) {
			s = mix(s, streaks(pb, dir), blend);
		}
		color = mix(color, foam_color, s * (natural ? 0.25 : 0.4) * smoothstep(0.0, 0.4, speed) * near * detail_visible(1.1, px));
	}

	// Rápidos del cauce de la cascada (UV2.x): el agua se enturbia y se llena de espuma que corre a la velocidad de la
	// corriente, cada vez más hacia el filo. Rayas alargadas en el sentido de la corriente y grumos que hierven.
	float rapids = UV2.x;
	if (rapids > 0.001) {
		vec2 side = vec2(-dir.y, dir.x);
		vec2 ra = vec2(dot(pa, side) * 2.2, dot(pa, dir) * 0.6);
		vec2 rb = vec2(dot(pb, side) * 2.2, dot(pb, dir) * 0.6);
		float stripes = mix(value_noise(ra * 2.0), value_noise(rb * 2.0), blend);
		float boil = value_noise(p * 3.5 + vec2(TIME * 0.9, -TIME * 0.7)) * 0.5 + value_noise(p * 7.0 - vec2(TIME * 1.4, TIME * 0.5)) * 0.5;
		float white = max(stripes, boil * 0.9);
		float churn = smoothstep(0.72 - 0.4 * rapids, 0.95 - 0.3 * rapids, white) * rapids_foam * smoothstep(0.0, 0.5, rapids);
		color = mix(color, rapids_color, smoothstep(0.0, 0.6, rapids) * 0.7);
		color = mix(color, foam_color, churn);
		alpha = mix(alpha, rapids_opacity, smoothstep(0.0, 0.7, rapids));
		alpha = mix(alpha, 0.98, churn);
	}

	// Espuma del pie de la cascada: densa donde cae y, al alejarse, manchas que se rompen y se van con el agua.
	float impact = impact_amount(p);
	if (impact > 0.0) {
		vec2 side = vec2(-impact_dir.y, impact_dir.x);
		vec2 rel = p - impact_zone.xy;
		float out_dist = (1.0 - impact) * impact_zone.w;
		float n1 = value_noise(vec2(dot(rel, side) * 1.8, out_dist * 2.4 - TIME * 1.7));
		float n2 = value_noise(p * 3.2 + vec2(TIME * 0.6, -TIME * 0.9) + 13.0);
		float n = n1 * 0.6 + n2 * 0.4;
		float impact_foam = smoothstep(0.78 - 0.7 * impact, 0.95 - 0.55 * impact, n);
		impact_foam = max(impact_foam, smoothstep(0.82, 0.97, impact));   // justo debajo, toda blanca
		color = mix(color, foam_color, impact_foam);
		alpha = mix(alpha, 0.97, impact_foam);
	}

	// Espuma de la orilla: una franja que respira, con el borde roto.
	// Hondura máxima de la espuma: la de siempre desde arriba; con la vista rasante, la que da `foam_reach` en horizontal
	// (hondura = alcance × tangente de la elevación de la mirada), para que no se estire en rayas.
	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	float look_tan = abs(look.y) / max(length(look.xz), 0.001);
	float foam_depth = max(min(foam_width, foam_reach * look_tan), 0.01);
	float breath = sin(TIME * 1.3 + p.x * 0.4 + p.y * 0.3) * foam_breath * (foam_depth / foam_width);
	// El borde de la espuma, con un ruido grande: así no sigue en línea recta los triángulos de la orilla (sesión 37).
	float wobble_detail = detail_visible(1.3, px);
	float shore_wobble = (value_noise(p * 0.8 + 3.7) - 0.5) * foam_depth * 0.9;
	if (wobble_detail > 0.0) {
		shore_wobble += (value_noise(p * 2.6) - 0.5) * foam_depth * 0.4 * wobble_detail;
	}
	float edge = 1.0 - smoothstep(0.0, max(foam_depth + breath + shore_wobble, 0.005), thickness);
	// De lejos, el ruido de la espuma se funde en su valor medio (0,5): la franja sigue ahí, sin parpadear.
	float foam_detail = detail_visible(1.5, px);
	float foam_noise = 0.5;
	if (foam_detail > 0.0) {
		float foam_value = value_noise(pa * 3.0);
		if (blend > 0.0) {
			foam_value = mix(foam_value, value_noise(pb * 3.0), blend);
		}
		foam_noise = mix(0.5, foam_value, foam_detail);
	}
	float foam_shape = edge * (0.65 + foam_noise * 0.7);
	float foam = natural ? smoothstep(0.35, 0.6, foam_shape) * 0.85 : step(0.45, foam_shape);
	color = mix(color, foam_color, foam);
	alpha = mix(alpha, 0.95, foam);

	// La caída: franjas alargadas que bajan (dos capas a distinta velocidad), más blanca y opaca cuanto más cae.
	if (falling > 0.0) {
		vec2 side = vec2(-dir.y, dir.x);
		float across = dot(p, side);
		float drop = UV2.y;
		float a = value_noise(vec2(across * 3.0, (drop - TIME * fall_speed) * 0.5));
		float b = value_noise(vec2(across * 5.0 + 11.0, (drop - TIME * fall_speed * 1.35) * 0.8));
		float stripe = smoothstep(0.45, 0.7, max(a, b));
		vec3 fall_tint = mix(fall_color, foam_color, stripe * 0.8);
		fall_tint = mix(fall_tint, foam_color, smoothstep(0.5, 3.0, drop) * 0.7);
		color = mix(color, fall_tint, falling);
		// Lados: se deshilachan con un ruido que baja con el agua, más abiertos cuanto más cae.
		float side_m = COLOR.r * 2.0;
		float fray = value_noise(vec2(across * 4.0, (drop - TIME * fall_speed) * 0.7) + 31.0);
		float edge_keep = smoothstep(0.0, 0.05 + fray * fall_side_fray * smoothstep(0.0, 2.0, drop) + 0.08, side_m);
		alpha = mix(alpha, fall_alpha * edge_keep, falling);
		NORMAL = normalize(mix(NORMAL, mesh_normal, falling));
	}

	// Refracción (C9): lo que hay detrás se ve torcido por dos capas de ondas que se mueven en sentidos opuestos, y se
	// tiñe con el color del agua según la hondura. Antes esto lo hacía la transparencia; ahora se mezcla a mano para
	// poder desplazar lo que se ve. Si algo tapa el agua en el punto torcido (una roca, la hierba), no se tuerce.
	float refract_amount = refraction_strength * smoothstep(0.0, 0.6, thickness) * near * detail_visible(1.15, px);
	// Los cuatro ruidos del torcido solo se calculan si el agua tuerce algo (en la orilla y a lo lejos, `refract_amount` es 0).
	vec2 refract_shift = vec2(0.0);
	if (refract_amount > 0.0) {
		vec2 shift_a = vec2(value_noise(p * 1.6 + vec2(TIME * 0.21, 0.0)), value_noise(p * 1.6 + vec2(17.0, TIME * 0.18))) - 0.5;
		vec2 shift_b = vec2(value_noise(p * 2.3 - vec2(TIME * 0.17, 9.0)), value_noise(p * 2.3 - vec2(5.0, TIME * 0.23) + 31.0)) - 0.5;
		refract_shift = (shift_a + shift_b) * refract_amount;
	}
	vec2 refracted_uv = clamp(SCREEN_UV + refract_shift, vec2(0.002), vec2(0.998));
	float refracted_depth = texture(depth_texture, refracted_uv).r;
	vec4 refracted_view = INV_PROJECTION_MATRIX * vec4(refracted_uv * 2.0 - 1.0, refracted_depth, 1.0);
	refracted_view.xyz /= refracted_view.w;
	bool refracted_ok = true;
	if (-refracted_view.z < -VERTEX.z - 0.05) {
		refracted_uv = SCREEN_UV;
		refracted_ok = false;
	}
	vec3 behind = texture(screen_texture, refracted_uv).rgb;

	if (natural) {
		// Cáusticas: la red de luz se dibuja sobre el fondo que se ve a través del agua (en su posición del mundo), más
		// viva donde cubre poco y apagada en lo hondo y a lo lejos.
		vec3 floor_world = scene_world;
		if (refracted_ok) {
			floor_world = (INV_VIEW_MATRIX * vec4(refracted_view.xyz, 1.0)).xyz;
		}
		float floor_depth = max(world_pos.y - floor_world.y, 0.0);
		float ct = TIME * caustic_speed;
		float caustic;
		if (speed > 0.001) {
			// Río: la red se estira a lo largo de la corriente y la corriente la arrastra (dos fases, como las ondas).
			vec2 side = vec2(-dir.y, dir.x);
			vec2 ca = floor_world.xz - flow * phase_a * flow_cycle;
			vec2 cb = floor_world.xz - flow * phase_b * flow_cycle + 5.3;
			vec2 sa = vec2(dot(ca, side) * 1.4, dot(ca, dir) * 0.45);
			vec2 sb = vec2(dot(cb, side) * 1.4, dot(cb, dir) * 0.45);
			caustic = mix(caustic_net(caustic_point(sa), ct), caustic_net(caustic_point(sb), ct), blend);
		} else {
			caustic = caustic_net(caustic_point(floor_world.xz), ct);
		}
		// En el río no: con el agua corriendo parecía una piscina (César).
		float caustic_fade = smoothstep(0.03, 0.25, floor_depth) * (1.0 - smoothstep(0.4, caustic_depth, floor_depth)) * near;
		behind += caustic_color * caustic * caustic_strength * caustic_fade * (1.0 - foam);
		// Fresnel: de lado, el agua refleja el cielo y deja ver menos el fondo.
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0) * (1.0 - foam);
		color = mix(color, reflection_color, fresnel * reflection_strength);
		alpha = mix(alpha, 1.0, fresnel * reflection_strength);
	}

	// Lo mismo que antes con la transparencia `alpha`, pero con lo de detrás ya torcido: el color del agua (iluminado)
	// pesa `alpha` y lo de detrás, el resto. ALPHA solo lleva el fundido de la desembocadura (COLOR.a).
	ALBEDO = color * alpha;
	EMISSION = behind * (1.0 - alpha);
	// Vista desde abajo (sesión 37, al bucear): la superficie deja ver el cielo, ondulado y teñido de agua, sin espuma.
	if (!FRONT_FACING && falling < 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = mix(behind, vec3(0.45, 0.82, 0.86), 0.35);
	}
	ALPHA = COLOR.a;
	// En el natural, más liso: el sol saca destellos pequeños de las olas en lugar de una mancha.
	ROUGHNESS = natural ? mix(0.05, far_roughness, smoothstep(glint_blur_from, glint_blur_to, px)) : 0.12;
	SPECULAR = natural ? 0.75 * alpha : 0.6 * alpha;
	METALLIC = 0.0;
}
