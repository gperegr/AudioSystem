shader_type canvas_item;
render_mode unshaded;
// A record seen from above: grooves that catch the light in two fans, a label with the cover and the hole.
#include "res://src/view/lights.gdshaderinc"

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_art = false;
uniform float turn = 0.0;
uniform float label_size = 0.34;

varying vec2 place;
varying flat float zoom;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), soft = fwidth(r);
	float a = atan(p.y, p.x);
	float grooves = 0.5 + 0.5 * sin(r * 520.0);
	float band = smoothstep(0.012, 0.0, abs(fract(r * 5.6 + 0.2) - 0.5) / 5.6 * 2.0); // Silence between tracks.
	vec3 color = mix(vec3(0.035, 0.04, 0.045), vec3(0.085, 0.095, 0.1), grooves * smoothstep(0.6, 0.05, soft * 200.0)) + band * 0.03;
	float fan = pow(abs(cos(a + 0.95 + sin(turn) * 0.02)), 26.0) + 0.5 * pow(abs(cos(a - 0.35)), 40.0);
	color += fan * vec3(0.24, 0.26, 0.28) * smoothstep(0.36, 0.5, r) * smoothstep(1.0, 0.96, r);
	color += 0.2 * smoothstep(0.985, 0.992, r) * max(-p.y, 0.1);
	float edge = label_size;
	if (r < edge + 0.02) {
		vec2 q = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p / edge;
		vec3 label = has_art ? texture(art, q * 0.5 + 0.5).rgb : vec3(0.61, 0.45, 0.29);
		label *= 1.0 + 0.12 * (1.0 - r / edge);
		color = mix(label, vec3(0.045), smoothstep(edge - soft, edge + soft, r));
		color = mix(vec3(0.09, 0.1, 0.1), color, smoothstep(0.022 - soft, 0.022 + soft, r));
	}
	vec3 light = ambient;
	for (int i = 0; i < light_count; i++)
		light += light_colors[i].rgb * weight_of(i, place) * 0.8;
	COLOR = vec4(color * light, (1.0 - smoothstep(1.0 - soft * 1.5, 1.0, r)) * COLOR.a);
}
