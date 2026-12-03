// Chapuzón (sesión 38): al cruzar la superficie del agua, durante un instante, la imagen se ondula y se emborrona un
// poco y suben burbujas por la pantalla. Así el cambio de la vista de fuera a la de dentro se lee como algo buscado y no
// como un corte. Va en un ColorRect de pantalla completa en una CanvasLayer por debajo de la interfaz (`UnderwaterView`)
// y lee la imagen ya dibujada (con el agua y la niebla). Solo se dibuja mientras dura.
// Dónde tocar: `wobble` (ondulación), `blur` (emborronado), `bubble_*` (burbujas) y `flash` (destello).
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// De 1 (justo al cruzar) a 0 (se acabó); lo baja `UnderwaterView`.
uniform float splash : hint_range(0.0, 1.0) = 0.0;
// Cambia en cada chapuzón, para que las burbujas no salgan siempre en el mismo sitio.
uniform float seed = 0.0;
uniform float wobble = 0.012;   // cuánto se ondula la imagen (fracción de la pantalla)
uniform float blur = 2.0;       // emborronado al principio (nivel de mipmap)
uniform vec3 bubble_color : source_color = vec3(0.86, 0.97, 1.0);
uniform float bubble_columns = 7.0;   // tamaño de las burbujas: más columnas, burbujas más pequeñas
uniform float bubble_amount = 0.45;   // qué parte de las celdas lleva burbuja
uniform float bubble_rise = 1.6;      // cuánto suben (en pantallas) mientras dura
// Sentido de las burbujas: 1 suben (al entrar en el agua), -1 bajan como gotas que se escurren (al salir).
uniform float direction = 1.0;
uniform float flash = 0.08;           // aclarado de la imagen al cruzar

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Burbujas de una capa: una por celda (o ninguna), con su sitio y su tamaño al azar, que suben con el tiempo.
float bubbles(vec2 p, float columns, float rise, float layer_seed) {
	vec2 q = p * columns;
	q.y += rise * columns * direction;
	vec2 cell = floor(q);
	vec2 local = fract(q) - 0.5;
	float present = step(hash(cell + layer_seed), bubble_amount);
	vec2 center = (vec2(hash(cell + layer_seed + 3.1), hash(cell + layer_seed + 7.7)) - 0.5) * 0.5;
	// Se balancean un poco de lado a lado al subir.
	center.x += sin(q.y * 2.3 + hash(cell + 11.0) * 6.28) * 0.08;
	float radius = mix(0.12, 0.3, hash(cell + layer_seed + 5.3));
	float d = length(local - center);
	// Anillo claro con el centro casi transparente y un puntito de brillo arriba a la izquierda.
	float ring = smoothstep(radius, radius - 0.04, d) - smoothstep(radius - 0.06, radius - 0.14, d) * 0.75;
	float shine = smoothstep(radius * 0.28, radius * 0.1, length(local - center + vec2(radius * 0.35, radius * 0.35)));
	return (ring + shine) * present;
}

void fragment() {
	float s = splash;
	vec2 uv = SCREEN_UV;
	// Ondulación que se calma a medida que pasa.
	vec2 offset = vec2(sin(uv.y * 26.0 + TIME * 17.0), cos(uv.x * 21.0 - TIME * 14.0)) * wobble * s;
	vec3 color = textureLod(screen_texture, uv + offset, blur * s * s).rgb;
	// Burbujas en tres capas de distinto tamaño; suben más deprisa las grandes.
	float width_over_height = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = vec2(uv.x * width_over_height, uv.y) / max(width_over_height, 0.001);
	float t = 1.0 - s;   // de 0 a 1 mientras dura
	float b = bubbles(p, bubble_columns, t * bubble_rise * 1.3, seed);
	b += bubbles(p, bubble_columns * 1.7, t * bubble_rise, seed + 19.0) * 0.8;
	b += bubbles(p, bubble_columns * 2.8, t * bubble_rise * 0.7, seed + 37.0) * 0.6;
	// Las burbujas se apagan antes que la ondulación y no tapan el centro de la pantalla (la cruz).
	float center_clear = smoothstep(0.08, 0.3, length((uv - 0.5) * vec2(width_over_height, 1.0)));
	color = mix(color, bubble_color, clamp(b, 0.0, 1.0) * smoothstep(0.0, 0.6, s) * 0.75 * mix(0.35, 1.0, center_clear));
	color += flash * s * s;
	COLOR = vec4(color, 1.0);
}
