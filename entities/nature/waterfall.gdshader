// Cascada de juguete (C5.4e). Una cortina de agua pegada a la caída, con franjas blancas que bajan deprisa, el borde
// de arriba más claro donde el agua se asoma y, al pie, espuma que hierve sobre el río y se va apagando.
// UV: x a lo ancho (m) e y lo recorrido por la cortina (m, desde el borde; medido sobre ella, así las franjas no
// parpadean en la parte vertical). UV2.x: 0 en la caída, 1 en la espuma del pie; UV2.y: de 0 arriba a 1 donde cae.
// COLOR.r: de 0 a 1 de un lado al otro; COLOR.a: 1 donde los lados se deshilachan; COLOR.b: 1 en la cortina de dentro;
// COLOR.g: 0 donde una pared de los lados aún no se ve (1 en lo demás). Dónde tocar: los colores y los valores de abajo.
// Sesión 40 (César: el comienzo de la cascada era un corte brusco): el cauce, del lago al filo, empieza como el agua del
// lago (su color, lisa y algo transparente, con ondas lentas) y **se va acelerando**: las franjas blancas rápidas aparecen
// poco a poco hasta el filo (`brink_travel`, lo pone `TerrainView`). La franja clara ya no está en la orilla del lago
// (allí se veía como una raya) sino en el filo, donde el agua se curva para caer.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec3 water_color : source_color = vec3(0.45, 0.86, 0.9);
uniform vec3 foam_color : source_color = vec3(0.97, 1.0, 1.0);
// Velocidad a la que bajan las franjas (m/s).
uniform float fall_speed = 3.2;
// Cuánta parte de la cortina es franja blanca (más bajo = más blanco).
uniform float streak_threshold = 0.55;
uniform float alpha_fall = 0.95;   // antes 0,82: la cortina dejaba ver su parte de atrás
// Sesión 37, como el agua «natural»: franjas de borde más suave (menos pintadas), espuma del pie con borde suave y la
// cortina más brillante, que recoge la luz del sol.
uniform float streak_softness = 0.22;
// Dónde está el filo, medido como UV.y (m recorridos desde la orilla del lago por la cortina de fuera).
uniform float brink_travel = 2.0;
// Color del agua del cauce al salir del lago (el de su agua poco profunda) y lo transparente que es ahí.
uniform vec3 channel_color : source_color = vec3(0.36, 0.78, 0.84);
// Sesión 40 (César: desde el lago se veía la cara de atrás de la cortina): casi opaco desde el principio (antes 0,72).
uniform float alpha_channel = 0.96;
// Velocidad de las ondas del cauce antes de acelerarse (m/s).
uniform float channel_speed = 0.9;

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

void fragment() {
	vec2 p = UV;
	float pool = UV2.x;
	vec3 color;
	float alpha;
	if (pool < 0.5) {
		// Lo que se ha acelerado el agua: 0 al salir del lago, 1 al llegar al filo (y en todo el salto).
		float ramp = smoothstep(-0.3, brink_travel + 0.2, p.y);
		ramp = ramp * ramp * (3.0 - 2.0 * ramp);
		// La caída: franjas alargadas que bajan; dos capas a distinta velocidad para que no se vea un dibujo fijo.
		float a = value_noise(vec2(p.x * 3.0, (p.y - TIME * fall_speed) * 0.5));
		float b = value_noise(vec2(p.x * 5.0 + 11.0, (p.y - TIME * fall_speed * 1.35) * 0.8));
		float fast = smoothstep(streak_threshold, streak_threshold + streak_softness, max(a, b));
		// El cauce: ondas lentas y anchas, apenas más claras (como la superficie del lago que empieza a correr).
		float slow_a = value_noise(vec2(p.x * 1.6, (p.y - TIME * channel_speed) * 0.9));
		float slow = smoothstep(0.62, 0.95, slow_a) * 0.25;
		float streak = mix(slow, fast, ramp);
		color = mix(mix(channel_color, water_color, ramp), foam_color, streak);
		// En el filo, donde el agua se curva y se estira, más clara; abajo, la espuma del golpe.
		float lip = smoothstep(brink_travel - 0.7, brink_travel, p.y) * (1.0 - smoothstep(brink_travel, brink_travel + 0.9, p.y));
		color = mix(color, foam_color, lip * 0.6);   // blanca en el filo, como los rápidos que llegan (sesión 40)
		color = mix(color, foam_color, smoothstep(0.75, 1.0, UV2.y) * 0.8);
		alpha = mix(mix(alpha_channel, alpha_fall, ramp), 0.95, streak);
		// Aparece en el corto trecho antes del filo, sobre los rápidos (sesión 40: ya no hay tramo tumbado sobre el lago).
		alpha *= smoothstep(brink_travel - 0.3, brink_travel - 0.05, p.y);
		// Los lados, deshilachados: el agua se abre y se rompe en los bordes al caer.
		float side = min(COLOR.r, 1.0 - COLOR.r);
		float fray = value_noise(vec2(p.x * 4.0, (p.y - TIME * fall_speed) * 0.7) + 31.0);
		alpha *= mix(1.0, smoothstep(0.0, 0.08 + fray * 0.12 + UV2.y * 0.08, side), COLOR.a);
		// La cortina de dentro (COLOR.b = 1), algo más transparente: da volumen sin tapar la de fuera.
		alpha *= mix(1.0, 0.9, COLOR.b);
		// Las paredes de los lados (COLOR.g < 1 arriba) aparecen poco a poco al empezar el salto.
		alpha *= COLOR.g;
	} else {
		// La espuma del pie: hierve y se va apagando río abajo (UV2.y va de 0 junto a la caída a 1 al final).
		float churn = value_noise(p * 3.0 + vec2(TIME * 0.8, -TIME * 1.1));
		churn = max(churn, value_noise(p * 5.5 - vec2(TIME * 1.3, TIME * 0.6) + 7.0));
		float fade = 1.0 - smoothstep(0.1, 1.0, UV2.y);
		float foam = smoothstep(0.4 - fade * 0.35, 0.68 - fade * 0.3, churn) * fade;
		color = foam_color;
		alpha = foam * 0.95;
	}
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
