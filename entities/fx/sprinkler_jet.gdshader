// Chorro del aspersor (sesión 52, César: «más denso o vistoso», con azul pastel/aguamarina luminoso, casi blanco en el
// centro, y un borde blanco brillante). Se pinta sobre una cinta que sigue el arco del agua (`SprinklerSpray`):
// UV.x cruza la cinta (0..1) y UV.y va de la boquilla (0) al suelo (1). Sin iluminación: el agua se lee siempre clara.
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never;

uniform vec3 water_color : source_color = vec3(0.42, 0.82, 0.9);   // aguamarina pastel
uniform vec3 core_color : source_color = vec3(0.93, 0.99, 1.0);    // casi blanco en el centro
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);      // borde y espuma
uniform float flow_speed = 2.6;
uniform float streaks = 6.0;
// 0 = apagado, 1 = a pleno: el chorro crece desde la boquilla hasta el suelo.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Giro del cabezal (rad/s) y lo que tarda el agua en caer (s): la cinta se curva hacia atrás como la nube, para que el
// chorro y la bruma vayan juntos (César: «separados no queda bien»).
uniform float omega = 0.0;
uniform float lifetime = 0.65;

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
	// El agua de la punta salió hace `UV.y * lifetime` s, cuando el cabezal estaba girado atrás: se gira lo mismo.
	float a = -omega * UV.y * lifetime;
	float c = cos(a);
	float s = sin(a);
	VERTEX = vec3(VERTEX.x * c + VERTEX.z * s, VERTEX.y, -VERTEX.x * s + VERTEX.z * c);
	NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);   // 0 en el centro, 1 en el borde
	float along = UV.y;
	// Vetas de agua que corren hacia el suelo, y una segunda capa más fina y rápida (espuma).
	float flow = value_noise(vec2(UV.x * streaks, along * 5.0 - TIME * flow_speed));
	float fine = value_noise(vec2(UV.x * streaks * 2.3 + 7.0, along * 11.0 - TIME * flow_speed * 1.7));
	float streak = smoothstep(0.3, 0.8, flow);
	float foam = smoothstep(0.62, 0.9, fine);
	// Cuerpo con los bordes laterales difuminados, y borde blanco brillante (con un toque de Fresnel).
	// Sesión 52 (César: «demasiado sólidos, que parezcan bruma»): cuerpo de bordes muy suaves y roto por el ruido.
	float body = (1.0 - smoothstep(0.1, 1.0, across)) * mix(0.35, 1.0, flow);
	float rim = smoothstep(0.5, 0.85, across) * (1.0 - smoothstep(0.88, 1.0, across));
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	rim = clamp(rim + fresnel * 0.25, 0.0, 1.0);
	vec3 col = mix(water_color, core_color, clamp((1.0 - across) * 0.9 + streak * 0.3, 0.0, 1.0));
	col = mix(col, foam_color, clamp(rim * 0.85 + foam * 0.35, 0.0, 1.0));
	// Aparece desde la boquilla, crece con `strength` y se difumina en el extremo que toca el suelo.
	float grow = 1.0 - smoothstep(strength - 0.12, strength, along);
	float start = smoothstep(0.0, 0.06, along);
	// El chorro compacto se deshace en bruma a mitad del arco (de ahí en adelante lo pinta `sprinkler_spray.gdshader`).
	float tail = 1.0 - smoothstep(0.2, 0.5, along);
	ALBEDO = col;
	ALPHA = clamp(body * (0.18 + 0.2 * streak) + rim * 0.08 + foam * 0.12, 0.0, 1.0) * grow * start * tail;
}
