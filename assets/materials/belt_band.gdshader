shader_type spatial;
// Banda de las cintas (sesión 49, D-419): el dibujo se calcula aquí, sin textura, para que no se deforme en las curvas.
//
// Cada pieza mide 1 «unidad de cinta» a lo largo (una casilla; en la malla, v de 0 a 2) y el avance va en unidades, así
// que el dibujo casa de pieza a pieza sin acumular nada, aunque la red tenga cruces y bucles.
//
// Chevrones rígidos: cada chevrón tiene un centro sobre el EJE de la cinta y se dibuja sin deformar, girado según la
// dirección del eje en ese punto. El eje de esta pieza (recta o curva, `curve_turn`) se prolonga por detrás y por
// delante con la forma REAL de las piezas vecinas (`back_turn` y `front_turn`, que pone `BuildingView` por instancia).
// Así un chevrón que cruza una unión lo calculan igual las dos piezas y no se quiebra.
//
// Además, nervios finos y un grano suave (siguen la v: en las curvas, en abanico, como las lamas de una cinta curva).
// El avance llega en el parámetro global `belt_scroll` (IslandView), igual para todas las cintas.
//
// Marco de cada pieza (el de Blender, sin girar): entra por (0, −0,5) hacia +Y; +X a su derecha.

global uniform float belt_scroll;

// Esta pieza: 0 = recta, cruce o vuelta de banda (se mide con la UV); 1 = curva a la izquierda; −1 = a la derecha (se
// mide con la posición en la malla, como `bend()` de conveyor_blockout.py).
uniform float curve_turn = 0.0;
// Piezas vecinas, en el sentido de avance: 0 = recta (o nada); 1 = curva a la izquierda; −1 = curva a la derecha.
instance uniform float back_turn = 0.0;
instance uniform float front_turn = 0.0;

uniform vec3 band_color : source_color = vec3(0.173, 0.176, 0.173);
uniform vec3 chevron_color : source_color = vec3(1.0, 0.722, 0.227);
// Chevrones por unidad de cinta: debe dividir 2 (1, 2 o 4) para que el salto de `belt_scroll` al volver a 0 no se note.
uniform float chevrons_per_m = 2.0;
// Medidas del chevrón en metros: medio ancho, fondo de la V y medio grosor del trazo.
uniform float chevron_half_width = 0.09;
uniform float chevron_depth = 0.065;
uniform float chevron_stroke = 0.016;
// Oscurecido de los bordes de la banda (0 = nada).
uniform float edge_shade = 0.35;
// Nervios a lo ancho: cuántos por unidad (debe dividir 2: 2, 4, 8…), medio grosor en metros y cuánto aclaran.
uniform float ribs_per_m = 8.0;
uniform float rib_half_width = 0.005;
uniform float rib_strength = 0.12;
// Grano de la goma: tamaño de cada mota (que 0,5 / tamaño sea entero) y cuánto varía el color.
uniform float grain_size = 0.025;
uniform float grain_strength = 0.07;

const float BAND_HALF = 0.19;      // como BAND_HALF de conveyor_blockout.py
const float TEX_PER_M = 2.0;       // como TEX_PER_M y BELT_TEXTURE_PER_M
const float CENTER_RADIUS = 0.5;   // radio del eje de la curva

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

// Distancia al chevrón, con q = (a lo ancho desde su centro, adelante desde su centro), en metros.
float chevron_distance(vec2 q) {
	return segment_distance(vec2(abs(q.x), q.y), vec2(0.0, chevron_depth * 0.5),
			vec2(chevron_half_width, -chevron_depth * 0.5));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Ruido de valor que se repite cada `period` celdas a lo largo (x): así no salta cuando `belt_scroll` vuelve a 0.
float periodic_noise(vec2 g, float period) {
	vec2 i = floor(g);
	vec2 t = fract(g);
	t = t * t * (3.0 - 2.0 * t);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	float a = hash(vec2(x0, i.y));
	float b = hash(vec2(x1, i.y));
	float c = hash(vec2(x0, i.y + 1.0));
	float d = hash(vec2(x1, i.y + 1.0));
	return mix(mix(a, b, t.x), mix(c, d, t.x), t.y);
}

// Eje de una pieza que empieza en `start` mirando a `heading`, a `l` unidades (0–1) de su entrada: posición y dirección.
// `turn`: 0 recta (1 m por unidad), ±1 curva de radio 0,5 (un cuarto de vuelta por unidad).
void piece_axis(vec2 start, vec2 heading, float turn, float l, out vec2 pos, out vec2 dir) {
	if (abs(turn) < 0.5) {
		pos = start + heading * l;
		dir = heading;
	} else {
		vec2 left = vec2(-heading.y, heading.x);
		float a = l * PI * 0.5;
		pos = start + turn * left * CENTER_RADIUS * (1.0 - cos(a)) + heading * CENTER_RADIUS * sin(a);
		dir = heading * cos(a) + turn * left * sin(a);
	}
}

// Lo mismo hacia atrás: la pieza que ACABA en `end` mirando a `heading`, a `l` unidades antes de su salida.
void piece_axis_back(vec2 end, vec2 heading, float turn, float l, out vec2 pos, out vec2 dir) {
	if (abs(turn) < 0.5) {
		pos = end - heading * l;
		dir = heading;
	} else {
		vec2 left = vec2(-heading.y, heading.x);
		float a = l * PI * 0.5;
		pos = end + turn * left * CENTER_RADIUS * (1.0 - cos(a)) - heading * CENTER_RADIUS * sin(a);
		dir = heading * cos(a) - turn * left * sin(a);
	}
}

// Eje continuo en el marco de esta pieza: l < 0 en la de detrás, 0–1 en esta, > 1 en la de delante.
void band_axis(float l, out vec2 pos, out vec2 dir) {
	vec2 start = vec2(0.0, -0.5);
	vec2 heading = vec2(0.0, 1.0);
	if (l < 0.0) {
		piece_axis_back(start, heading, back_turn, -l, pos, dir);
	} else if (l <= 1.0) {
		piece_axis(start, heading, curve_turn, l, pos, dir);
	} else {
		vec2 exit_pos;
		vec2 exit_dir;
		piece_axis(start, heading, curve_turn, 1.0, exit_pos, exit_dir);
		piece_axis(exit_pos, exit_dir, front_turn, l - 1.0, pos, dir);
	}
}

void fragment() {
	float blender_v;      // v como en Blender: 0 en la entrada, 2 en la salida
	float across;         // metros a lo ancho desde el centro, positivo a la derecha
	vec2 p;               // posición en el marco de la pieza
	if (abs(curve_turn) > 0.5) {
		// Godot (x, y, z) = Blender (x, z, −y)
		p = vec2(local_pos.x, -local_pos.z);
		vec2 corner = vec2(curve_turn > 0.0 ? p.x + 0.5 : 0.5 - p.x, p.y + 0.5);
		float radius = length(corner);
		blender_v = atan(corner.y, corner.x) * 4.0 / PI;
		across = curve_turn * (radius - CENTER_RADIUS);
	} else {
		blender_v = 1.0 - UV.y;
		across = (UV.x - 0.5) * 2.0 * BAND_HALF;
		p = vec2(across, -0.5 + blender_v / TEX_PER_M);
	}
	float along = (blender_v - belt_scroll) / TEX_PER_M;
	float period = 1.0 / chevrons_per_m;
	// El chevrón más cercano y sus dos vecinos, cada uno rígido sobre el eje.
	float d = 1000.0;
	float nearest = floor(along / period);
	for (int i = -1; i <= 1; i++) {
		float center_l = (nearest + float(i) + 0.5) * period + belt_scroll / TEX_PER_M;
		vec2 center;
		vec2 forward;
		band_axis(center_l, center, forward);
		vec2 right = vec2(forward.y, -forward.x);
		vec2 rel = p - center;
		d = min(d, chevron_distance(vec2(dot(rel, right), dot(rel, forward))));
	}
	float aa = max(fwidth(d), 0.0001);
	float mark = 1.0 - smoothstep(chevron_stroke - aa, chevron_stroke + aa, d);
	mark *= clamp(chevron_stroke / aa, 0.0, 1.0);   // de lejos se apaga en lugar de parpadear
	// Nervios: líneas finas a lo ancho, que se apagan de lejos como el chevrón.
	float rib_period = 1.0 / ribs_per_m;
	float rib_d = abs(fract(along / rib_period) - 0.5) * rib_period;
	float rib_aa = max(fwidth(rib_d), 0.0001);
	float rib = (1.0 - smoothstep(rib_half_width - rib_aa, rib_half_width + rib_aa, rib_d))
			* clamp(rib_half_width / rib_aa, 0.0, 1.0);
	// Grano: se repite cada 0,5 unidades a lo largo, lo mismo que tarda `belt_scroll` en dar la vuelta.
	float grain = periodic_noise(vec2(along, across) / grain_size, 0.5 / grain_size) - 0.5;
	vec3 rubber = band_color * (1.0 + grain * 2.0 * grain_strength);
	rubber = mix(rubber, rubber * (1.0 + rib_strength * 4.0) + vec3(rib_strength * 0.25), rib);
	float edge = smoothstep(BAND_HALF - 0.035, BAND_HALF, abs(across)) * edge_shade;
	ALBEDO = mix(rubber * (1.0 - edge), chevron_color, mark);
	ROUGHNESS = 0.9;
}
