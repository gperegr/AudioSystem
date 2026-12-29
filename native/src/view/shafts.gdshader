shader_type canvas_item;
render_mode unshaded, blend_add;
// Light entering through the panes, made visible by the air, and the dust that crosses it.

const vec2 SIZE = vec2(2304.0, 720.0);
const int STEPS = 14;

uniform sampler2D glass : repeat_disable, filter_linear_mipmap;
uniform vec2 projection = vec2(32.0, 195.0); // Where the light of a pane lands, in picture pixels.
uniform vec3 tint = vec3(1.0, 0.72, 0.48);
uniform float strength = 0.2;
uniform float dust = 0.0;
uniform float plane = 0.0; // 0 behind the equipment, 1 in front of it.
uniform vec2 eye = vec2(0.0);
uniform float depth = 1.0;
uniform float clock = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float beam(vec2 p, float jitter) {
	float total = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float t = (float(i) + jitter) / float(STEPS) * 1.75;
		total += textureLod(glass, (p - projection * t) / SIZE, 1.0 + t * 1.6).r * exp(-t * 1.1);
	}
	return total / float(STEPS);
}

float motes(vec2 p, float size, float speed) {
	float total = 0.0;
	vec2 q = p + vec2(sin(clock * 0.11) * 20.0, -clock * speed);
	vec2 cell = floor(q / size);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float seed = hash(c);
			if (seed > 0.02 + dust * 0.14) {
				continue;
			}
			vec2 at = vec2(hash(c + 3.7), hash(c + 8.1)) + 0.28 * vec2(sin(clock * (0.3 + seed) + seed * 40.0), cos(clock * (0.24 + seed) + seed * 70.0));
			float radius = (0.45 + hash(c + 1.3) * 0.9) * (1.0 + plane * 0.7);
			float twinkle = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(clock * (0.5 + seed * 1.4) + seed * 90.0), 2.0);
			float distance = length(q - (c + at) * size);
			total += (smoothstep(radius, radius * 0.25, distance) + 0.18 * smoothstep(radius * 3.4, 0.0, distance)) * twinkle;
		}
	}
	return total;
}

void fragment() {
	vec2 p = UV * SIZE + eye * depth * vec2(-34.0, -8.0) * plane;
	float shaft = beam(p, hash(FRAGCOORD.xy));
	float haze = 0.82 + 0.18 * sin(p.x * 0.011 + clock * 0.13) * sin(p.y * 0.017 - clock * 0.09);
	float value = shaft * strength * haze * mix(1.0, 0.4, plane);
	if (dust > 0.0) {
		value += motes(p, mix(30.0, 52.0, plane), mix(1.1, 2.0, plane)) * smoothstep(0.02, 0.2, shaft) * (0.16 + strength * 0.8);
	}
	COLOR = vec4(tint * value, 1.0);
}
