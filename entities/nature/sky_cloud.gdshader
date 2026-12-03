shader_type spatial;
// Nubes de juguete del cielo (sesión 39, `SkyClouds`). Sin luz ni niebla: el color sale de hacia dónde mira cada cara.
// Mismo estilo que los cúmulos planos del fondo (`sky.gdshader`): blanco cálido, y las caras que miran hacia abajo, azul
// claro con corte duro (sesión 39, César: «punto medio»). Las caras se ven facetadas.
// Dónde tocar: los colores (iguales que `cloud_light_color` y `cloud_shade_color` de `sky.gdshader`), `brightness` y
// `shade_below` (desde qué inclinación hacia abajo una cara es azul: más cerca de 0 = más azul).
render_mode unshaded, fog_disabled;

uniform vec3 light_color : source_color = vec3(1.0, 0.985, 0.95);
uniform vec3 shade_color : source_color = vec3(0.77, 0.84, 0.95);
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
uniform float shade_below : hint_range(-1.0, 0.5) = -0.3;
// Hacia dónde está el sol (x y z del mundo); `SkyClouds` lo pone a partir de la luz de la isla. Lo usa una sombra muy
// suave en las caras de espaldas al sol, para que se lea el volumen sin perder el estilo de dos tonos.
uniform vec3 to_sun = vec3(0.383, 0.643, -0.663);
uniform float back_shade : hint_range(0.0, 0.3) = 0.06;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 color = mix(light_color, shade_color, step(n.y, shade_below));
	float away = clamp(-dot(n, normalize(to_sun)), 0.0, 1.0);
	color = mix(color, shade_color, away * back_shade);
	ALBEDO = color * brightness;
}
