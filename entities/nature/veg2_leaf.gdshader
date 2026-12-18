shader_type spatial;
// Vegetación 2.0, prototipo del roble (sesión 63).
// Cada racimo de hojas es un «quad degenerado»: sus 4 vértices están en el centro del racimo y la esquina
// la da la UV. El shader abre el quad mirando a la cámara, así el racimo siempre se ve de frente.
// Datos por vértice (COLOR): R = tamaño/2 m, G = profundidad (0 dentro, 1 en la superficie de la copa),
// B = fase aleatoria (también da el giro fijo del racimo), A = altura dentro de la copa (0 abajo, 1 arriba).
// Datos por instancia (INSTANCE_CUSTOM): X = calidez (0..1), Y = brillo (0..1).
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 leaf_deep : source_color = vec3(0.07, 0.24, 0.22);
uniform vec3 leaf_mid : source_color = vec3(0.27, 0.57, 0.20);
uniform vec3 leaf_light : source_color = vec3(0.62, 0.82, 0.28);
uniform vec3 leaf_warm : source_color = vec3(1.05, 1.00, 0.80);
uniform float top_bias = 0.35;
uniform float inner_dark = 0.30;
uniform float wrap_amount = 0.2;
uniform float backlight = 0.25;
uniform float max_clump_size = 2.0;
uniform float bulge_amount = 0.35;
// 1 = el relieve se hace en la malla (el centro del racimo se adelanta hacia la cámara), no escribiendo la profundidad por píxel.
// Solo tiene sentido con la variante del shader que no escribe DEPTH (sesión 64).
uniform float geo_bulge = 0.0;
// Forma de la copa (en el espacio del modelo): el tono y la normal salen de la posición de cada punto de la lámina,
// no de un valor fijo por racimo, así dos racimos vecinos coinciden donde se cruzan y no se ven parches cuadrados.
uniform vec3 canopy_center = vec3(0.0, 3.1, 0.0);
uniform vec3 canopy_radii = vec3(1.9, 1.35, 1.9);
uniform float normal_blend = 0.5;
uniform float wind = 1.0;
uniform float wind_speed = 1.1;

varying float v_depth;
varying float v_height;
varying vec2 v_inst;
varying float v_size;
varying vec3 v_unit;

void vertex() {
	vec2 corner = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float size = COLOR.r * max_clump_size;
	float phase = COLOR.b * 6.2831853;
	float t = TIME * wind_speed * 0.7 + phase;
	// Giro fijo de cada racimo. El viento ya no lo gira: girar la textura hacía parpadear las hojas del borde.
	float ang = (COLOR.b - 0.5) * 1.0;
	float ca = cos(ang);
	float sa = sin(ang);
	corner = vec2(ca * corner.x - sa * corner.y, sa * corner.x + ca * corner.y);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world_off = (right * corner.x + up * corner.y) * size;
	vec3 look = -INV_VIEW_MATRIX[2].xyz;
	vec3 bob = vec3(sin(t * 0.9), sin(t * 1.3 + 1.0) * 0.6, cos(t * 0.7)) * 0.04 * wind;
	// El cabeceo solo mueve el racimo de lado y arriba/abajo en pantalla, nunca hacia o desde la cámara:
	// así el orden entre racimos no cambia y las hojas no aparecen y desaparecen.
	bob -= look * dot(bob, look);
	// Orden fijo entre racimos: los de dentro un poco más lejos, y cada uno con su propio desfase.
	world_off += look * ((1.0 - COLOR.g) * 0.5 + (COLOR.b - 0.5) * 0.2);
	vec2 uc = UV * 2.0 - 1.0;
	world_off -= look * sqrt(max(1.0 - dot(uc, uc) / 0.7, 0.0)) * size * bulge_amount * geo_bulge;
	// Del mundo al espacio del modelo (la instancia puede ir escalada).
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (world_off + bob);
	vec3 rel = (VERTEX - canopy_center) / canopy_radii;
	v_unit = rel;
	NORMAL = normalize(mix(NORMAL, normalize(rel / canopy_radii), normal_blend));
	v_depth = COLOR.g;
	v_height = COLOR.a;
	v_inst = INSTANCE_CUSTOM.xy;
	v_size = size;
}

void fragment() {
	// UV2 elige una de las 4 formas de racimo del atlas (2x2); UV recorre la casilla.
	vec4 tex = texture(leaf_tex, UV2 + UV * 0.5);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Profundidad abombada: cada racimo se comporta como una bola achatada y no como una lámina plana.
	// Así, al moverte, dos racimos que se cruzan se mezclan poco a poco por una curva y no «saltan» de golpe.
	vec2 c = UV * 2.0 - 1.0;
	float bulge = sqrt(max(1.0 - dot(c, c) / 0.7, 0.0));
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX.xy, VERTEX.z + bulge * v_size * bulge_amount, 1.0);
	DEPTH = clip.z / clip.w;
	float depth = clamp(length(v_unit), 0.0, 1.0);
	float height = clamp(v_unit.y * 0.5 + 0.5, 0.0, 1.0);
	float tone = clamp(depth * 0.6 + tex.g * 0.5 + (height - 0.5) * top_bias, 0.0, 1.0);
	vec3 col = tone < 0.5 ? mix(leaf_deep, leaf_mid, tone * 2.0) : mix(leaf_mid, leaf_light, (tone - 0.5) * 2.0);
	col = mix(col, col * leaf_warm, tex.r * 0.35);
	col *= mix(inner_dark, 1.0, smoothstep(0.1, 0.9, depth));
	col = mix(col, col * leaf_warm, v_inst.x * 0.3);
	col *= 0.85 + v_inst.y * 0.3;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	// Luz envolvente: el lado en sombra no se queda negro, como en las hojas reales.
	float ndl = dot(NORMAL, LIGHT);
	float wrapped = clamp((ndl + wrap_amount) / (1.0 + wrap_amount), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	// Luz que atraviesa la hoja cuando el sol está detrás.
	float back = clamp(dot(-NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += back * backlight * ATTENUATION * LIGHT_COLOR * vec3(0.9, 1.0, 0.5) / PI;
}
