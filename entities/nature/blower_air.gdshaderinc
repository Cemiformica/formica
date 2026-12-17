// Chorro de la sopladora sobre el césped y las plantas (sesión 58, D-507). Lo incluyen `grass.gdshader` y
// `plants.gdshader`. Lo pone `player.gd` cada fotograma (Project Settings → Shader Globals):
//   blower_air = (boca del chorro en el mundo, fuerza 0 apagado a 1 a tope; la fuerza es la del cono de `FirstPersonArm`)
//   blower_dir = hacia dónde sopla (unitario: hacia donde mira la cámara).
global uniform vec4 blower_air;
global uniform vec3 blower_dir;

const float BLOWER_RANGE = 4.0;          // m que llega el aire desde la boca (se apaga desde el 55 %)
const float BLOWER_RADIUS_NEAR = 0.15;   // radio del chorro en la boca (m)
const float BLOWER_SPREAD = 0.28;        // radio que gana el chorro por cada metro
const float BLOWER_STRENGTH = 0.55;      // m que se aparta la punta (el empuje de Mira es 0,45)
const float BLOWER_SHIVER = 0.35;        // parte de la fuerza que tiembla
const float BLOWER_SHIVER_SPEED = 26.0;  // rápido: es aire a presión, no brisa

// Desplazamiento (m, horizontal) de la punta de una planta con la raíz en `root`. `phase` (radianes) desfasa el temblor
// de cada mata para que no tiemblen todas a la vez.
vec3 blower_push(vec3 root, float phase) {
	if (blower_air.w <= 0.001) {
		return vec3(0.0);
	}
	vec3 rel = root - blower_air.xyz;
	float along = dot(rel, blower_dir);
	if (along <= 0.0) {
		return vec3(0.0);
	}
	vec3 across = rel - blower_dir * along;
	float radius = BLOWER_RADIUS_NEAR + along * BLOWER_SPREAD;
	float jet = blower_air.w * (1.0 - smoothstep(BLOWER_RANGE * 0.55, BLOWER_RANGE, along))
			* (1.0 - smoothstep(radius * 0.45, radius, length(across)));
	if (jet <= 0.0) {
		return vec3(0.0);
	}
	// Hacia delante y, mirando al suelo, hacia fuera desde donde choca: cuanto más hacia abajo, más pesa el lado.
	vec3 flow = vec3(blower_dir.x, 0.0, blower_dir.z);
	vec3 side = vec3(across.x, 0.0, across.z);
	float side_len = length(side);
	vec3 push_dir = flow + (side_len > 0.001 ? side / side_len : vec3(0.0)) * (0.3 + 0.9 * max(-blower_dir.y, 0.0));
	float push_len = length(push_dir);
	if (push_len < 0.001) {
		return vec3(0.0);
	}
	push_dir /= push_len;
	vec3 cross_dir = vec3(-push_dir.z, 0.0, push_dir.x);
	float shiver = sin(TIME * BLOWER_SHIVER_SPEED + phase);
	float shiver_side = sin(TIME * BLOWER_SHIVER_SPEED * 1.37 + phase * 2.3);
	return (push_dir * (1.0 + shiver * BLOWER_SHIVER) + cross_dir * shiver_side * BLOWER_SHIVER * 0.6)
			* jet * BLOWER_STRENGTH;
}
