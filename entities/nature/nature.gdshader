shader_type spatial;
// Recorte de las hojas suavizado con el MSAA (sesión 60). PRUEBA: desactivado para medir si manda todo este material a la
// pasada de transparencias (con los árboles, esa pasada subía de 0,34 a 1,95 ms). Para volver a activarlo, quitar el «//».
// render_mode alpha_to_coverage;
// Naturaleza (César, sesión 23): igual que el material paleta (`palette.tres`: color de la paleta, y brillo y
// rugosidad del mapa de superficie, D-105), pero
// - cada árbol tiñe un poco su madera y sus hojas para que no salgan todos del mismo color exacto. El tono lo pone
//   `TreeView` por casilla, con parámetros por instancia: todos comparten este material y se dibujan juntos;
// - una textura de juguete sin imágenes, como la de los acantilados (`toy_noise.gdshaderinc`): vetas de corteza en
//   la madera (nudos de juguete con el borde marcado), manchas y motas en las hojas, motas en la piedra, y la copa más oscura por abajo que por arriba.
// El dibujo va en coordenadas del modelo: se mueve con él (el árbol que cae se lleva su corteza).
// En la paleta (art/tools/make_palette.py), la fila 0 es la madera, la 1 la piedra y la 2 los verdes. La palmera
// (sesión 43) usa la madera curtida (fila 11) y los musgos secos (fila 15): se tiñen como la madera y las hojas, y sus
// frondas llevan las manchas y la sombra de las hojas, pero su tronco no lleva los nudos ni los surcos (sus marcas son
// las anillas del modelo).
// Dónde tocar: las constantes de abajo (fuerza de cada efecto; 0 = sin él).

#include "res://entities/nature/toy_noise.gdshaderinc"

uniform sampler2D palette_texture : source_color, filter_nearest;
uniform sampler2D surface_texture : filter_nearest;

// Multiplicadores de color (1, 1, 1 = como en la paleta).
instance uniform vec3 wood_tint = vec3(1.0);
instance uniform vec3 leaf_tint = vec3(1.0);

// Madera: lisa, como un juguete, con nudos sueltos de borde marcado (César: las vetas difuminadas parecían buscar
// realismo). La superficie se divide en casillas (cuántas alrededor del tronco y cuántas por metro de alto) y en
// algunas hay una marca, de uno de tres tipos (César: que no fueran todas iguales ni tan geométricas), con el borde
// abollado y un giro al azar:
//   0 nudo: mancha oscura con un aro fino más claro;
//   1 ojo: almendra con el borde oscuro y una pupila oscura en el centro;
//   2 rama cortada: disco claro con un aro oscuro.
const float KNOT_CELLS_AROUND = 5.0;
const float KNOT_CELLS_PER_M = 2.6;
const float KNOT_CHANCE = 0.52;       // parte de las casillas con nudo (sesión 31: +37 %, antes 0,38; César, D-208)
const float KNOT_RADIUS = 0.15;       // en casillas (el nudo nunca sale de la suya)
const float KNOT_DARK = 0.55;         // centro del nudo
const float KNOT_RING = 1.18;         // aro de alrededor
const float KNOT_RING_WIDTH = 0.05;
const float KNOT_WOBBLE = 0.25;       // cuánto se abolla el borde (0 = formas perfectas)
const float KNOT_TILT = 0.45;         // giro máximo de cada marca (radianes)
const float CUT_LIGHT = 1.22;         // centro claro de la rama cortada
const float BARK_SPECKS = 0.04;       // motas casi imperceptibles
// Corteza (sesión 31, César, D-208: los troncos se veían planos): surcos verticales de juguete, con el borde marcado
// (nada de vetas difuminadas, D-181), que ondulan al subir y se cortan a trozos; solo en los costados (el corte de
// un tocón queda liso) y apartándose de los nudos. La base del tronco, más oscura.
const float BARK_GROOVES = 7.0;       // surcos alrededor del tronco
const float GROOVE_WIDTH = 0.07;      // medio ancho de cada surco (en surcos: 0,5 = todo surco)
const float GROOVE_DARK = 0.72;       // lo oscuro del surco
const float GROOVE_WANDER = 0.55;     // cuánto ondula (en surcos)
const float GROOVE_KEEP = 0.7;        // parte de cada tramo de surco que se dibuja (el resto, cortado)
const float GROOVE_SEGMENTS_PER_M = 2.4;
const float BASE_DARK = 0.8;          // color al pie del tronco
const float BASE_HEIGHT = 0.55;       // hasta dónde llega lo oscuro (m del modelo)
// Hojas: manchas grandes, motas finas y sombra de juguete (abajo más oscuro, arriba más claro).
const float LEAF_PATCHES = 0.34;      // sesión 60: manchas de grupos de hojas más marcadas (antes 0,22)
const float LEAF_SPECKS = 0.10;
const float LEAF_SHADE_LOW = 0.72;
const float LEAF_SHADE_HIGH = 1.08;
// Color de la luz en la copa (sesión 60, referencia: Quadrillion Carrots; César: hojas más vivas): arriba, más cálida y
// amarillenta; abajo, verde azulada en vez de solo más oscura. Multiplican el color de la hoja (1, 1, 1 = sin cambio).
const vec3 LEAF_TOP_TINT = vec3(1.12, 1.07, 0.76);
const vec3 LEAF_BOTTOM_TINT = vec3(0.72, 0.90, 0.96);
// Borde luminoso de la copa vista de lado (0 = sin él) y cuánto toma del color de la hoja (1) frente al de la luz (0).
const float LEAF_RIM = 0.35;
const float LEAF_RIM_TINT = 0.6;
// Luz verde que se cuela por las hojas cuando el sol queda detrás de la copa (0, 0, 0 = sin ella).
const vec3 LEAF_BACKLIGHT = vec3(0.20, 0.30, 0.07);
// Piedra: motas.
const float STONE_SPECKS = 0.16;

// Viento (sesión 59, César: que las hojas se mezan con el aire). El mismo viento que el césped y las plantas
// (`grass.gdshader`, `plants.gdshader`: misma textura de ráfagas, dirección y ritmo), así una ráfaga mueve césped,
// matas y árboles a la vez.
// Regla (César: la primera versión parecía gelatina, como el aire caliente del desierto): nada se mueve punto a punto.
//  - Roble y pino: el árbol ENTERO se dobla (más cuanto más arriba; la raíz quieta), con la ráfaga lenta y un
//    balanceo algo más rápido, igual en todo el árbol. La copa se mueve como un bloque y no se separa del tronco.
//  - Palmera: además, cada fronda (fila 15 de la paleta) sube y baja entera, más en la punta que junto al tronco,
//    con su propio ritmo según hacia dónde apunta. Las frondas no se deforman: se doblan como una vara.
// `wind_noise` lo pone `TreeView` con la misma textura que `plants.tres`. Sin ella, solo queda el vaivén suave.
// Lo bajo (tocones, rocas, palos) apenas se mueve: todo va con la altura en el modelo.
uniform sampler2D wind_noise : hint_default_black, filter_linear, repeat_enable;
const vec2 WIND_DIRECTION = vec2(1.0, 0.35);   // los de `plants.gdshader` (si se cambian allí, cambiarlos aquí)
const float WIND_SCALE = 0.025;
const float WIND_SPEED = 0.05;
const float GUST_THRESHOLD = 0.4;
const float SWAY_SPEED = 1.3;
const float SWAY_FREQUENCY = 0.35;
const float TREE_GUST = 0.12;          // m que se inclina la copa a TREE_BEND_HEIGHT con la ráfaga a tope
const float TREE_SWAY = 0.03;          // m del vaivén lento de siempre
const float TREE_ROCK = 0.025;         // m del balanceo rápido (todo el árbol a la vez), más fuerte con la ráfaga
const float TREE_ROCK_SPEED = 2.1;
const float TREE_BEND_HEIGHT = 3.0;    // altura (m del modelo) a la que se dobla «del todo»
const float FROND_FLAP = 0.06;         // m que sube y baja la punta de una fronda (a 1 m del tronco)
const float FROND_FLAP_SPEED = 2.4;
// Tarjetas de hojas de los robles (sesión 60, César: hojas que se muevan con el aire). El modelo lleva un color de vértice
// «wind» (art/tools/nature_blockout.py): R = cuánto se mueve (0 en la base de la tarjeta, 1 arriba), G = el desfase de la
// tarjeta, B = 0 y A = 1 (marca de tarjeta). Cada tarjeta se mece ENTERA (sin ondas dentro de ella: la regla de arriba) y
// lo que se mueve crece con R al cuadrado, así la base no se despega de la bola. Las piezas sin ese color (tronco, pinos,
// palmeras, versión lejana: Godot les da blanco, B = 1) no se mueven.
const float LEAF_FLUTTER = 0.025;      // m del modelo que se mece lo alto de una tarjeta (César: la mitad de 0,05)
const float LEAF_FLUTTER_SPEED = 2.6;
const float LEAF_GUST = 0.05;          // m extra que empuja la ráfaga a la punta de la hoja, en la dirección del viento
// Interruptor para medir (sesión 59: los fps bajaron a 115-120 en pantalla completa): false = árboles quietos.
const bool TREE_WIND = true;
// Aleteo de las frondas (fila 15). El árbol singular lo apaga (`SingularTreeView`): su musgo seco usa la misma fila
// y aleteaba como si estuviera vivo (sesión 59, César).
uniform bool frond_flap = true;

// Racimos de hojas recortados (sesión 60, opción B1, Guía de arte: máscaras generadas por script). Las tarjetas de la copa
// leen la silueta de `leaf_clusters.png` (la genera `art/tools/make_leaf_mask.py`) con su segunda UV: A = forma (se recorta
// en 0,5, sin transparencia: va por el camino opaco) y R = matiz de cada hoja, que multiplica el color de la paleta.
// El borde del recorte se suaviza con el antialiasing (MSAA, «alpha to coverage»): sin eso, las hojas se veían pixeladas.
// (Se probó a adelgazar las tarjetas vistas de canto: al moverse, tramos de hojas aparecían y desaparecían. Quitado.)
// `TreeView` pone la máscara; sin ella (blanca) no se recorta nada.
uniform sampler2D leaf_clusters : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
const float LEAF_MASK_MEAN = 0.86;     // matiz medio de la máscara: se divide por él para que la copa no se oscurezca
// Al alejarse, la imagen se promedia y los bordes recortados se adelgazan hasta desaparecer: se compensa engordando la
// forma un poco por cada nivel de reducción (0 = sin compensar).
const float LEAF_MIP_KEEP = 0.15;   // sesión 60: la máscara con borde de distancia adelgaza menos (antes 0,3)
// Las hojas de las tarjetas encogen hasta desaparecer entre estas distancias (m de la cámara al árbol), y a partir de la
// última `TreeView` pone la versión lejana (solo las bolas): el cambio de modelo no se ve. LEAF_FADE_END debe ser igual a
// `TreeView.LEAF_DISTANCE`. (César: a 22–28 m los árboles se quedaban calvos demasiado cerca, y a 38–48 m el cambio aún se
// notaba.)
// Sesión 62 (César, referencia Quadrillion Carrots: miles de hojas juntas sin que los solapes se vean raros): dos oscurecimientos
// que hacen que lo que se tapa parezca sombra y no «otra hoja distinta» (1 = sin oscurecer):
//  - CARD_BASE_DARK: la base de cada tarjeta (de donde nace) es más oscura que la punta; donde una tarjeta tapa a otra queda
//    una sombra de contacto suave y las capas se leen como un solo montón.
//  - LEAF_CORE_DARK: la bola o piso de debajo de las tarjetas es más oscura que ellas; lo que se ve por los huecos parece el
//    interior en sombra de la copa y no una pieza lisa distinta (se veía como si las hojas flotaran).
const float CARD_BASE_DARK = 0.80;
const float LEAF_CORE_DARK = 0.72;
const float LEAF_FADE_START = 70.0;
const float LEAF_FADE_END = 90.0;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	// El dibujo (nudos, manchas) se calcula con la posición quieta: no «nada» sobre el árbol al moverse.
	local_pos = VERTEX;
	local_normal = NORMAL;

	// Godot no deja usar «return» en vertex(): todo el viento va dentro de este bloque.
	if (TREE_WIND) {
		vec3 root = NODE_POSITION_WORLD;
		float h = max(VERTEX.y, 0.0);
		vec2 dir = normalize(WIND_DIRECTION);
		vec2 side2 = vec2(-dir.y, dir.x);
		float gust = smoothstep(GUST_THRESHOLD, 1.0,
				textureLod(wind_noise, root.xz * WIND_SCALE - dir * (TIME * WIND_SPEED), 0.0).r);
		float sway = sin(dot(root.xz, dir) * SWAY_FREQUENCY - TIME * SWAY_SPEED);
		float phase = dot(root.xz, vec2(1.7, 2.3));
		float rock_a = sin(TIME * TREE_ROCK_SPEED + phase);
		float rock_b = sin(TIME * TREE_ROCK_SPEED * 0.77 + phase * 1.9);

		// 1) Todo el árbol se dobla a la vez (en metros del mundo, pasado al modelo, que va girado y escalado). El desfase
		// va por árbol, nunca por punto: así no hay ondas dentro de la copa.
		float bend = pow(clamp(h / TREE_BEND_HEIGHT, 0.0, 1.5), 2.0);
		float rock = TREE_ROCK * (0.5 + gust);
		vec2 push = dir * (gust * TREE_GUST + sway * TREE_SWAY + rock_a * rock) + side2 * (rock_b * rock * 0.6);
		mat3 to_model = inverse(mat3(MODEL_MATRIX));
		VERTEX += to_model * vec3(push.x, 0.0, push.y) * bend;

		// 1b) Mechones de hojas: cada uno se mece entero, con su propio desfase (COLOR.g), más con la ráfaga.
		float flex = COLOR.r * (1.0 - COLOR.b);
		if (flex > 0.0) {
			float t = TIME * LEAF_FLUTTER_SPEED + COLOR.g * 6.2832 + phase;
			vec3 swing = vec3(sin(t), 0.6 * sin(t * 1.37 + 1.3), cos(t * 0.83 + 0.5));
			vec3 gust_push = to_model * vec3(dir.x, 0.0, dir.y) * (gust * LEAF_GUST);
			VERTEX += (swing * LEAF_FLUTTER * (0.5 + gust) + gust_push) * flex * flex;
		}

		// 2) Frondas de la palmera: cada una sube y baja entera. Su ritmo sale de hacia dónde apunta (igual en toda la
		// fronda) y lo que se mueve crece con la distancia al eje del tronco (al cuadrado: se dobla como una vara).
		float row = floor(UV.y * 16.0);
		if (frond_flap && row > 14.5) {
			float reach = length(local_pos.xz);
			float frond_phase = atan(local_pos.z, local_pos.x) * 2.0 + phase;
			float flap = sin(TIME * FROND_FLAP_SPEED + frond_phase) * (0.6 + gust);
			VERTEX.y += flap * FROND_FLAP * min(reach * reach, 1.5);
		}
	}
}


void fragment() {
	// Tarjeta de hojas (A = 1 y B = 0 en el color de vértice): recorta con la máscara. Todo va sin «if»: las derivadas
	// (nivel de reducción) solo valen fuera de ramas.
	float is_card = step(0.5, COLOR.a) * (1.0 - step(0.5, COLOR.b));
	vec4 mask = texture(leaf_clusters, UV2);
	vec2 texel = UV2 * vec2(textureSize(leaf_clusters, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel)))));
	float keep = 1.0 - smoothstep(LEAF_FADE_START, LEAF_FADE_END, length(NODE_POSITION_WORLD - CAMERA_POSITION_WORLD));
	float card_alpha = clamp(mask.a * (1.0 + mip * LEAF_MIP_KEEP), 0.0, 1.0) * keep;
	ALPHA = mix(1.0, card_alpha, is_card);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// PRUEBA (sesión 60): sin el borde suavizado, por si escribirlo manda el material a la pasada de transparencias.
	// ALPHA_ANTIALIASING_EDGE = 0.3;
	// ALPHA_TEXTURE_COORDINATE = texel;
	float card_shade = mix(1.0, mask.r / LEAF_MASK_MEAN, is_card);
	card_shade *= mix(1.0, mix(CARD_BASE_DARK, 1.0, smoothstep(0.0, 0.7, COLOR.r)), is_card);   // COLOR.r = 0 en la base de la tarjeta, 1 en la punta

	vec3 color = texture(palette_texture, UV).rgb;
	vec4 surface = texture(surface_texture, UV);
	float row = floor(UV.y * 16.0);   // paleta B: 16 filas; las de siempre son la 0-7
	float is_wood = 1.0 - step(0.5, row);                        // fila 0
	float is_stone = step(0.5, row) * (1.0 - step(1.5, row));    // fila 1
	float is_leaf = step(1.5, row) * (1.0 - step(2.5, row));     // fila 2
	float is_palm_wood = step(10.5, row) * (1.0 - step(11.5, row));   // fila 11 (palmera)
	float is_palm_leaf = step(14.5, row);                             // fila 15 (palmera)
	vec3 tint = mix(vec3(1.0), wood_tint, max(is_wood, is_palm_wood));
	tint = mix(tint, leaf_tint, max(is_leaf, is_palm_leaf));

	// Nudos: casillas en (ángulo alrededor del tronco, altura). La de cada vuelta se repite (mod), así no hay costura
	// donde el ángulo pasa de 1 a 0.
	vec2 knot_p = vec2((atan(local_pos.z, local_pos.x) / 6.2832 + 0.5) * KNOT_CELLS_AROUND, local_pos.y * KNOT_CELLS_PER_M);
	vec2 knot_cell = floor(knot_p);
	vec2 knot_key = vec2(mod(knot_cell.x, KNOT_CELLS_AROUND), knot_cell.y);
	float has_knot = step(hash(knot_key + 3.7), KNOT_CHANCE);
	// Centro al azar dentro de la casilla, sin acercarse al borde; tamaño, giro y tipo distintos en cada una.
	vec2 knot_center = vec2(0.36, 0.36) + vec2(hash(knot_key + 11.0), hash(knot_key + 23.0)) * 0.28;
	float knot_size = KNOT_RADIUS * mix(0.7, 1.15, hash(knot_key + 41.0));
	float tilt = (hash(knot_key + 53.0) - 0.5) * 2.0 * KNOT_TILT;
	float knot_type = floor(hash(knot_key + 67.0) * 3.0);
	vec2 q = (fract(knot_p) - knot_center) / knot_size;
	q = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * q;
	// Borde abollado: ruido según la dirección desde el centro (sobre un círculo, así no hay costura).
	float knot_a = atan(q.y, q.x);
	float wobble = (value_noise(vec2(cos(knot_a), sin(knot_a)) * 1.7 + knot_key * 7.3) - 0.5) * 2.0 * KNOT_WOBBLE;
	float ring_w = KNOT_RING_WIDTH / knot_size;
	float mark = 1.0;
	if (knot_type < 0.5) {
		// Nudo: óvalo algo más alto que ancho.
		float d = length(q * vec2(1.0, 0.75)) * (1.0 + wobble);
		float core = 1.0 - smoothstep(0.9, 1.0, d);
		float ring = (1.0 - smoothstep(1.0, 1.0 + ring_w, d)) * (1.0 - core);
		mark = mix(1.0, KNOT_DARK, core) * mix(1.0, KNOT_RING, ring);
	} else if (knot_type < 1.5) {
		// Ojo: almendra con las puntas arriba y abajo; ancho que se cierra hacia las puntas.
		float half_height = 1.45;
		float width = 0.62 * (1.0 - pow(clamp(abs(q.y) / half_height, 0.0, 1.0), 2.0));
		float d = (abs(q.y) < half_height ? abs(q.x) / max(width, 0.001) : 2.0) * (1.0 + wobble * 0.6);
		float outline = smoothstep(0.62, 0.72, d) * (1.0 - smoothstep(0.95, 1.05, d));
		float pupil = 1.0 - smoothstep(0.26, 0.34, length(q * vec2(1.0, 0.8)) * (1.0 + wobble));
		mark = mix(1.0, KNOT_DARK, max(outline, pupil));
	} else {
		// Rama cortada: disco claro con el aro oscuro.
		float d = length(q) * (1.0 + wobble);
		float disc = 1.0 - smoothstep(0.62, 0.7, d);
		float ring = (1.0 - smoothstep(0.92, 1.0, d)) * (1.0 - disc);
		mark = mix(1.0, CUT_LIGHT, disc) * mix(1.0, KNOT_DARK, ring);
	}
	float wood_fine = value_noise(local_pos.xy * 22.0 + local_pos.zy * 17.0);
	float bark = 1.0 + (wood_fine - 0.5) * 2.0 * BARK_SPECKS;
	bark *= mix(1.0, mark, has_knot);

	// Surcos: en (vueltas al tronco, altura). El ondulado sale de un ruido sobre el círculo (sin costura) y la altura.
	float bark_a = atan(local_pos.z, local_pos.x);
	float wander = (value_noise(vec2(cos(bark_a) * 1.3 + local_pos.y * 1.7, sin(bark_a) * 1.3 + 4.0)) - 0.5)
			* 2.0 * GROOVE_WANDER;
	float groove_p = (bark_a / 6.2832 + 0.5) * BARK_GROOVES + wander;
	float groove_index = mod(floor(groove_p + 0.5), BARK_GROOVES);
	float groove_dist = abs(groove_p - floor(groove_p + 0.5));
	float groove_line = 1.0 - smoothstep(GROOVE_WIDTH, GROOVE_WIDTH + 0.025, groove_dist);
	float segment = floor(local_pos.y * GROOVE_SEGMENTS_PER_M + hash(vec2(groove_index, 7.0)) * 3.0);
	float groove_on = step(hash(vec2(groove_index * 13.0, segment)), GROOVE_KEEP);
	float sides = 1.0 - smoothstep(0.45, 0.75, abs(normalize(local_normal).y));
	float near_knot = has_knot * (1.0 - smoothstep(1.15, 1.7, length(q)));
	bark *= mix(1.0, GROOVE_DARK, groove_line * groove_on * sides * (1.0 - near_knot));
	bark *= mix(BASE_DARK, 1.0, smoothstep(0.0, BASE_HEIGHT, local_pos.y));

	// Hojas: dos planos de ruido cruzados para que se vea bien desde todos los lados.
	float patches = fbm(local_pos.xy * 1.8 + 5.0) * 0.5 + fbm(local_pos.zy * 1.8 + 31.0) * 0.5;
	float leaf_fine = value_noise(local_pos.xz * 14.0 + local_pos.y * 9.0);
	float leaf_up = normalize(local_normal).y * 0.5 + 0.5;   // 0 = mira abajo, 1 = mira arriba
	float shade = mix(LEAF_SHADE_LOW, LEAF_SHADE_HIGH, leaf_up);
	float leaf = (1.0 + (patches - 0.5) * 2.0 * LEAF_PATCHES + (leaf_fine - 0.5) * 2.0 * LEAF_SPECKS) * shade;

	float stone = 1.0 + (value_noise(local_pos.xz * 18.0 + local_pos.y * 11.0) - 0.5) * 2.0 * STONE_SPECKS;

	float toy = mix(1.0, bark, is_wood);
	toy = mix(toy, leaf, max(is_leaf, is_palm_leaf));
	toy = mix(toy, stone, is_stone);

	// Color de la luz de la copa, borde luminoso y luz a contraluz: solo en las hojas (las frondas de la palmera, también).
	float leaf_mask = max(is_leaf, is_palm_leaf);
	vec3 leaf_tone = mix(vec3(1.0), mix(LEAF_BOTTOM_TINT, LEAF_TOP_TINT, leaf_up), leaf_mask);

	float core_dark = mix(1.0, LEAF_CORE_DARK, is_leaf * (1.0 - is_card));
	ALBEDO = clamp(color * tint * toy * leaf_tone * card_shade * core_dark, 0.0, 1.0);
	RIM = LEAF_RIM * leaf_mask;
	RIM_TINT = LEAF_RIM_TINT;
	BACKLIGHT = LEAF_BACKLIGHT * leaf_mask;
	METALLIC = surface.r;
	ROUGHNESS = surface.g;
}
