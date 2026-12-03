shader_type sky;
// Cielo de Isla Alba (sesión 39, partes 1 y 2 de `Cielo.md`): sustituye al cielo procedural de Godot. Tiene lo mismo
// (degradado del cielo, horizonte del suelo, disco de sol con halo) y una **capa de nubes planas** al estilo de
// Solarpunk: manchas de ruido recortadas con borde nítido sobre un plano alto del cielo (con perspectiva: se achican y se
// aplastan hacia el horizonte y no giran con la cámara). Dos tonos: blanco cálido, y azul claro donde la nube es más
// espesa (su base). **Se mueven y cambian de forma**: cada capa de detalle del ruido deriva a otra velocidad y en otra
// dirección, así que los bordes se van rehaciendo mientras avanzan (sesión 39, César).
// Dónde tocar: los colores (los mismos que tenía el cielo procedural), `sun_size` y `sun_glow` (el disco y su halo), y
// para las nubes: `cloud_cover` (más o menos cielo cubierto), `cloud_scale` (más = manchas más pequeñas),
// `horizon_thin` (cuánto se despeja hacia el horizonte), `cloud_core` (cuánto azul en lo espeso), `cloud_edge` (nitidez),
// `cloud_speed` (lo que avanzan) y `cloud_morph` (lo que cambian de forma).
// Sesión 40 (César: el sol se veía redondo, sin efecto y a través de las nubes): las nubes **tapan el disco** (el halo
// sigue un poco por encima y las tiñe de cálido), el disco es **más brillante que el blanco** (`sun_brightness`, así el
// resplandor de la escena lo hace brillar) y tiene **rayos** suaves que giran muy despacio (`sun_rays`). Los destellos de
// lente al mirarlo los dibuja `SunFlare`, que repite en el procesador la cuenta de las nubes (`cloud_density`): si se
// cambia aquí, cambiarla allí.

uniform vec3 sky_top_color : source_color = vec3(0.27, 0.52, 0.86);
uniform vec3 sky_horizon_color : source_color = vec3(0.96, 0.84, 0.66);
uniform float sky_curve : hint_range(0.01, 1.0) = 0.25;
uniform vec3 ground_horizon_color : source_color = vec3(0.74, 0.74, 0.70);
uniform vec3 ground_bottom_color : source_color = vec3(0.04, 0.14, 0.22);
uniform float ground_curve : hint_range(0.01, 1.0) = 0.02;

uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.75);
// Radio del disco y del halo, en radianes (0,05 son unos 3 grados).
// Sesión 40: algo más pequeño (antes 0,05) y de borde más suave; el resplandor lo agranda a la vista.
uniform float sun_size : hint_range(0.005, 0.2) = 0.038;
uniform float sun_glow : hint_range(0.05, 1.0) = 0.42;
uniform float sun_glow_strength : hint_range(0.0, 2.0) = 0.7;
// Brillo del disco (más de 1 = más que el blanco: lo recoge el resplandor de la escena).
uniform float sun_brightness : hint_range(1.0, 8.0) = 3.5;
// Rayos (sesión 40, segunda versión: César los vio simétricos y marcados): irregulares, de anchos y largos distintos,
// sacados de ruido alrededor del sol y que cambian muy despacio. Lo largos que son (radianes), su fuerza y cuántos hay
// (más = más finos y juntos).
uniform float sun_ray_length : hint_range(0.02, 0.6) = 0.2;
uniform float sun_rays : hint_range(0.0, 1.0) = 0.22;
uniform float sun_ray_density : hint_range(2.0, 20.0) = 7.0;
// Cuánto halo se ve por encima de una nube que tapa el sol (0 = nada, 1 = todo).
uniform float sun_glow_through_clouds : hint_range(0.0, 1.0) = 0.45;
// Rayos que dependen de la vista (sesión 40, César): hacia dónde mira la cámara (lo pone `SunFlare` en cada fotograma).
// Mirando al sol, los rayos son más fuertes; los que apuntan hacia el centro de la vista, más largos; y al mover la vista
// el dibujo de los rayos se desplaza (unos se ven más y otros menos), como el brillo en una lente.
uniform vec3 view_forward = vec3(0.0, 0.0, -1.0);
// Cuánto cambian con la vista: refuerzo de los que apuntan al centro y desplazamiento del dibujo.
uniform float sun_ray_view_bias : hint_range(0.0, 2.0) = 0.9;
uniform float sun_ray_view_shift : hint_range(0.0, 4.0) = 1.6;
// Cuánto apaga una nube los rayos que pasan por detrás de ella (1 = del todo).
uniform float sun_ray_cloud_block : hint_range(0.0, 1.0) = 1.0;

uniform vec3 cloud_light_color : source_color = vec3(1.0, 0.985, 0.95);
uniform vec3 cloud_shade_color : source_color = vec3(0.84, 0.89, 0.97);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_scale : hint_range(0.1, 3.0) = 0.55;
uniform float horizon_thin : hint_range(0.0, 0.3) = 0.1;
uniform float cloud_core : hint_range(0.02, 0.4) = 0.1;
uniform float cloud_edge : hint_range(0.001, 0.05) = 0.006;
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.95;
uniform float cloud_speed : hint_range(0.0, 0.1) = 0.008;
uniform float cloud_morph : hint_range(0.0, 0.05) = 0.006;
uniform vec2 cloud_wind = vec2(1.0, 0.35);


float cloud_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 cloud_gradient(vec2 cell) {
	float angle = cloud_hash(cell) * 6.2831853;
	return vec2(cos(angle), sin(angle));
}

// Ruido de gradiente (Perlin): sin bordes rectos alineados con su rejilla.
float perlin(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(cloud_gradient(cell), f);
	float b = dot(cloud_gradient(cell + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(cloud_gradient(cell + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(cloud_gradient(cell + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Espesor de las nubes en `p` (más o menos de 0 a 1). Cinco capas de detalle, giradas entre sí; cada una deriva con el
// viento a su propia velocidad y se desliza de lado a otra, y por eso las nubes cambian de forma. `detail` (0 a 1)
// apaga las capas más finas a lo lejos, donde solo harían ruido de píxeles.
float cloud_density(vec2 p, float detail) {
	vec2 wind = normalize(cloud_wind);
	vec2 side = vec2(-wind.y, wind.x);
	// Deformación leve (la fuerte de antes las hacía parecer líquidas).
	vec2 warp = vec2(perlin(p * 0.7 + wind * TIME * cloud_morph), perlin(p * 0.7 + vec2(5.2, 1.3) - side * TIME * cloud_morph));
	p += warp * 0.3;
	float value = 0.0;
	float amplitude = 0.5;
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		vec2 drift = wind * TIME * cloud_speed * (1.0 + 0.35 * fi) + side * TIME * cloud_morph * (fi - 1.5);
		float weight = (i >= 3) ? detail : 1.0;
		value += amplitude * weight * perlin(p + drift);
		p = turn * p * 2.03 + vec2(11.7, 5.3);
		amplitude *= 0.5;
	}
	return value + 0.5;
}

// Cuánto tapa la nube la dirección `d` (0 = cielo, 1 = nube espesa) y, en `core`, su parte más espesa.
float cloud_body(vec3 d, out float core) {
	core = 0.0;
	if (d.y <= 0.0) {
		return 0.0;
	}
	vec2 plane = d.xz / max(d.y, 0.02);
	float far = length(plane);
	float detail = 1.0 - smoothstep(2.0, 7.0, far);
	float n = cloud_density(plane * cloud_scale, detail);
	// Hacia el horizonte quedan menos (sube el umbral) y más finas.
	float threshold = mix(0.72, 0.32, cloud_cover) + horizon_thin * smoothstep(1.2, 6.0, far);
	// Borde de un par de píxeles: crece con la distancia, porque allí cada píxel abarca más plano.
	float edge = cloud_edge * (1.0 + far * far * 0.5);
	core = smoothstep(threshold + cloud_core - edge, threshold + cloud_core + edge, n);
	return smoothstep(threshold - edge, threshold + edge, n) * cloud_opacity * smoothstep(0.02, 0.12, d.y);
}

void sky() {
	vec3 dir = EYEDIR;
	float v_angle = acos(clamp(dir.y, -1.0, 1.0));
	vec3 color;
	if (dir.y >= 0.0) {
		float c = 1.0 - v_angle / (PI * 0.5);
		color = mix(sky_horizon_color, sky_top_color, clamp(1.0 - pow(1.0 - c, 1.0 / sky_curve), 0.0, 1.0));
	} else {
		float c = (v_angle - PI * 0.5) / (PI * 0.5);
		color = mix(ground_horizon_color, ground_bottom_color, clamp(1.0 - pow(1.0 - c, 1.0 / ground_curve), 0.0, 1.0));
	}

	// Capa de nubes: la vista se proyecta sobre un plano alto (perspectiva de verdad).
	float cloud_mask = 0.0;   // cuánto tapa la nube en esta dirección (para el sol)
	if (dir.y > 0.0) {
		float core;
		cloud_mask = cloud_body(dir, core);
		color = mix(color, mix(cloud_light_color, cloud_shade_color, core), cloud_mask);
	}

	// Disco de sol y halo, hacia donde apunta la primera luz direccional.
	if (LIGHT0_ENABLED) {
		vec3 to_sun = normalize(LIGHT0_DIRECTION);
		float sun_angle = acos(clamp(dot(to_sun, dir), -1.0, 1.0));
		float clear = 1.0 - cloud_mask;
		float disc = (1.0 - smoothstep(sun_size * 0.7, sun_size, sun_angle)) * clear;
		float glow = pow(clamp(1.0 - sun_angle / sun_glow, 0.0, 1.0), 3.0) * sun_glow_strength;
		glow *= mix(sun_glow_through_clouds, 1.0, clear);
		// Rayos: ruido sobre un círculo alrededor del sol (así no hay costura), unos anchos y otros finos, cada uno con su
		// largo, y que se rehacen muy despacio.
		vec3 side = normalize(cross(to_sun, abs(to_sun.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 up_axis = cross(side, to_sun);
		float around = atan(dot(dir, up_axis), dot(dir, side));
		vec2 ring = vec2(cos(around), sin(around));
		// La vista, vista desde el sol: hacia dónde queda el centro de la pantalla (`toward`) y lo directo que se mira.
		vec2 view_flat = vec2(dot(view_forward, side), dot(view_forward, up_axis));
		float facing = smoothstep(0.55, 0.995, dot(normalize(view_forward), to_sun));
		vec2 shift = view_flat * sun_ray_view_shift;
		float wide = smoothstep(0.08, 0.45, perlin(ring * sun_ray_density + shift + vec2(TIME * 0.015, 3.1)));
		float thin = smoothstep(0.15, 0.5, perlin(ring * sun_ray_density * 3.3 - shift * 1.7 + vec2(7.7, -TIME * 0.02))) * 0.5;
		float reach = sun_ray_length * (0.45 + 1.1 * (perlin(ring * 2.5 + shift * 0.5 + vec2(1.9, TIME * 0.01)) + 0.5));
		vec2 toward = length(view_flat) > 0.001 ? normalize(view_flat) : vec2(0.0);
		reach *= 1.0 + sun_ray_view_bias * max(dot(ring, toward), 0.0);
		float rays = (wide + thin) * exp(-sun_angle / max(reach, 0.01)) * sun_rays * clear
				* smoothstep(sun_size * 0.7, sun_size * 1.6, sun_angle) * mix(0.35, 1.0, facing);
		// Las nubes cortan los rayos: los que pasan por detrás de una nube (entre el sol y este punto) se apagan, y si la
		// nube tapa el sol, todos. Solo cerca del sol, donde hay rayos (para no gastar en todo el cielo).
		if (rays > 0.002 && sun_ray_cloud_block > 0.0) {
			float unused;
			float blocked = cloud_body(to_sun, unused);
			for (int k = 1; k <= 3; k++) {
				vec3 between = normalize(mix(to_sun, dir, float(k) * 0.25));
				blocked = max(blocked, cloud_body(between, unused));
			}
			rays *= 1.0 - blocked * sun_ray_cloud_block;
		}
		color = mix(color, sun_color, clamp(glow, 0.0, 1.0));
		color += sun_color * rays;
		color = mix(color, sun_color * sun_brightness, disc);
	}
	COLOR = color;
}
