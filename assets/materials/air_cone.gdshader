// Cono de aire de la sopladora (sesión 57, César, con la referencia que trajo): un cilindro abierto, más ancho lejos
// de la boquilla, con líneas de viento blancas y nítidas (estilo dibujo, sin degradados) que corren de la boquilla hacia
// fuera. Las líneas salen de una textura de ruido estirada a lo largo del cono que se desplaza deprisa. Se apaga en los
// dos extremos y en los bordes que se ven de canto (Fresnel), y entero con `intensity` (0 apagado, 1 a tope).
// Uso: `FirstPersonArm._make_air_cone`. UV del CylinderMesh: x alrededor, y de lejos (0) a la boquilla (1).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 line_color : source_color = vec4(0.94, 0.98, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
// Cuánto ruido cabe a lo largo del cono (menos = líneas más largas) y a qué velocidad corren.
uniform float stretch = 0.22;
uniform float speed = 2.6;
// Corte de las líneas: qué parte del ruido se queda (más alto = menos líneas) y lo seco del borde.
// Sesión 57 (César): menos marcadas y más transparentes (antes corte 0,62, borde 0,02 y opacidad 0,55).
uniform float cut = 0.66;
uniform float edge = 0.06;
uniform float opacity = 0.28;

void fragment() {
	// Dos capas a velocidades distintas: las ráfagas no se repiten iguales.
	float a = texture(noise, vec2(UV.x, UV.y * stretch + TIME * speed)).r;
	float b = texture(noise, vec2(UV.x * 2.0 + 0.37, UV.y * stretch * 1.6 + TIME * speed * 1.45)).r;
	float n = max(a, b * 0.92);
	float lines = smoothstep(cut, cut + edge, n);
	// Se apaga en la boquilla (y = 1) y, más despacio, lejos (y = 0).
	float ends = smoothstep(1.0, 0.82, UV.y) * smoothstep(0.0, 0.45, UV.y);
	// De canto, las líneas se juntan y parecen una pared: ahí se apaga.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = smoothstep(0.08, 0.45, facing);
	ALBEDO = line_color.rgb;
	ALPHA = lines * ends * fresnel * intensity * opacity * line_color.a;
}
