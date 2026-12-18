shader_type spatial;
// Vegetación 2.0: fronda de palmera de geometría real (sesión 63). Es una tira arqueada, fija en el espacio (no gira
// con la cámara), con los foliolos recortados por la textura. UV.x = ancho, UV.y = de la base (0) a la punta (1).
render_mode cull_disabled;

uniform sampler2D frond_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 frond_deep : source_color = vec3(0.10, 0.28, 0.17);
uniform vec3 frond_mid : source_color = vec3(0.28, 0.50, 0.24);
uniform vec3 frond_light : source_color = vec3(0.58, 0.72, 0.32);
uniform float wrap_amount = 0.35;
uniform float backlight = 0.45;
uniform float wind = 1.0;
uniform float wind_speed = 1.0;

void vertex() {
	// Viento: la punta se balancea más que la base. La fase sale de la instancia, para que cada palmera vaya a lo suyo.
	float t = TIME * wind_speed + INSTANCE_CUSTOM.x * 6.2831853 + UV.y * 1.5;
	float amp = UV.y * UV.y * 0.09 * wind;
	VERTEX.y += sin(t) * amp;
	VERTEX.x += sin(t * 0.7 + 1.0) * amp * 0.6;
}

void fragment() {
	vec4 tex = texture(frond_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float tone = clamp(tex.g * 0.7 + UV.y * 0.25 + tex.r * 0.15, 0.0, 1.0);
	ALBEDO = tone < 0.5 ? mix(frond_deep, frond_mid, tone * 2.0) : mix(frond_mid, frond_light, (tone - 0.5) * 2.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrapped = clamp((ndl + wrap_amount) / (1.0 + wrap_amount), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	float back = clamp(dot(-NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += back * backlight * ATTENUATION * LIGHT_COLOR * vec3(0.8, 1.0, 0.4) / PI;
}
