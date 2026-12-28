shader_type canvas_item;
render_mode unshaded;
// The room behind the bench, in planes at different distances: the view outside, rain between it and the
// glass, water running down the panes, the wall, and a floor that comes towards the viewer.
// Everything is computed in pixels of the room picture (2304 x 720).

const vec2 SIZE = vec2(2304.0, 720.0);
const float HORIZON = 530.0;
const int MAX_LAMPS = 8;

uniform sampler2D image : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D outside : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D dark_view : source_color, repeat_disable, filter_linear_mipmap; // What the windows show at night.
uniform vec3 dark_area = vec3(0.0, 720.0, 1.0); // First row, rows and pixels for each pixel of the room.
uniform sampler2D glass : repeat_disable, filter_linear_mipmap;
uniform vec2 eye = vec2(0.0); // Where the viewer stands, -1 to 1.
uniform float depth = 1.0; // Strength of the parallax.
uniform float focus = 1.6; // Blur of the wall in screen pixels.
uniform float rain = 0.0;
uniform float clock = 0.0;
uniform vec3 light = vec3(1.0); // Colour of the light inside.
uniform float saturation = 1.0;
uniform float night = 0.0;
uniform vec3 sky = vec3(1.0);
uniform int lamp_count = 0;
uniform vec4 lamps[MAX_LAMPS]; // Position, reach and strength.
uniform vec4 lamp_colors[MAX_LAMPS]; // Colour and whether a shade blocks the light above.

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Height of the water on the glass: a drop that slides in bursts, the beads it leaves, and still droplets.
// y tells how much the pane was wiped clean by the trail.
vec2 running(vec2 p, vec2 cell, float t, float seed) {
	float column = floor(p.x / cell.x);
	float shift = hash(vec2(column, seed));
	float y = p.y - t * cell.y * (0.35 + 0.3 * shift) + shift * cell.y * 7.0;
	float row = floor(y / cell.y);
	vec2 local = vec2(fract(p.x / cell.x) - 0.5, fract(y / cell.y));
	float chance = hash(vec2(column + seed * 7.0, row));
	if (chance > 0.35 + 0.6 * rain) {
		return vec2(0.0);
	}
	float phase = fract(t * (0.2 + 0.1 * chance) + chance * 5.0);
	float at = 0.78 - 0.6 * smoothstep(0.0, 1.0, phase) * smoothstep(1.0, 0.72, phase); // Clings, then slips.
	float sway = (hash(vec2(row, column)) - 0.5) * 0.45 + sin(p.y * 0.14 + chance * 40.0) * 0.07;
	vec2 to_drop = (local - vec2(sway, at)) * cell;
	float size = 1.5 + 1.5 * chance / (0.35 + 0.6 * rain);
	to_drop.y *= to_drop.y < 0.0 ? 0.62 : 1.0; // Narrower on top.
	float drop = smoothstep(size, size * 0.2, length(to_drop));
	float above = smoothstep(0.0, 4.0, (at - local.y) * cell.y);
	float trail = smoothstep(size * 0.75, size * 0.2, abs(to_drop.x)) * above * smoothstep(0.0, 0.6, local.y);
	float bead_y = fract(p.y / 5.0) - 0.5;
	float bead = smoothstep(1.3, 0.3, length(vec2(to_drop.x + (hash(vec2(floor(p.y / 5.0), column)) - 0.5) * 1.5, bead_y * 5.0))) * above * local.y;
	float seam = smoothstep(0.0, 0.04, local.y) * smoothstep(1.0, 0.96, local.y); // Nothing crosses to the next cell.
	return vec2(max(drop, bead * 0.55), trail) * seam;
}

float droplets(vec2 p, float size, float t) {
	vec2 cell = floor(p / size);
	vec2 spot = vec2(hash(cell), hash(cell + 17.3)) * 0.6 + 0.2;
	float life = fract(hash(cell + 5.1) + t * 0.035);
	float radius = 0.3 * hash(cell + 9.7) * smoothstep(0.0, 0.15, life) * smoothstep(1.0, 0.85, life);
	return smoothstep(radius, radius * 0.25, length(fract(p / size) - spot)) * step(hash(cell + 2.9), 0.25 + rain * 0.6);
}

vec2 water(vec2 p) {
	vec2 big = running(p, vec2(17.0, 62.0), clock, 1.0);
	vec2 small = running(p * 1.7 + 31.0, vec2(15.0, 48.0), clock * 1.2, 2.0);
	float still = max(droplets(p, 5.0, clock), droplets(p + 40.0, 3.0, clock) * 0.8);
	return vec2(max(max(big.x, small.x * 0.7), still * 0.8 * (1.0 - big.y)), max(big.y, small.y));
}

// Falling rain seen through the window; far layers are finer and slower.
float falling(vec2 p) {
	float total = 0.0;
	for (int i = 0; i < 3; i++) {
		float near = float(i + 1);
		vec2 q = p + eye * depth * near * 9.0;
		q.x += q.y * 0.09;
		float wide = 1.6 + 0.9 * near;
		float column = floor(q.x / wide);
		float offset = hash(vec2(column, near));
		float y = q.y / (70.0 + 45.0 * near) - clock * (2.6 + 0.8 * near + offset) + offset * 19.0;
		float across = abs(fract(q.x / wide) - 0.5);
		float streak = smoothstep(0.72, 0.97, fract(y)) * smoothstep(1.0, 0.97, fract(y)) * smoothstep(0.17, 0.02, across) * step(hash(vec2(column + near * 71.0, floor(y))), 0.18 + 0.4 * rain);
		total += streak * (0.16 + 0.07 * near);
	}
	return total;
}

vec3 view_outside(vec2 p, float blur, float sharp) {
	vec3 color = textureLod(outside, p / SIZE, blur).rgb;
	vec3 day = color * sky;
	if (night > 0.0) {
		vec2 at = vec2(p.x / SIZE.x, (p.y - dark_area.x) / dark_area.y);
		vec3 dark = textureLod(dark_view, at, max(blur + log2(dark_area.z) - 0.6, sharp)).rgb;
		// Distant lamps shimmer in the air, and spread instead of fading behind wet glass.
		float bright = smoothstep(0.25, 0.7, max(dark.r, dark.b));
		dark *= 1.0 + bright * (noise(p * 1.1 + vec2(clock * 1.3, -clock)) - 0.5) * 0.22;
		dark += dark * smoothstep(0.34, 0.62, dark.r) * clamp(blur - 0.6, 0.0, 2.0) * 0.6;
		dark += (hash(p * 7.0) - 0.5) / 255.0; // No bands in the sky.
		day = mix(day, dark, night);
	}
	return mix(day, vec3(dot(day, vec3(0.3, 0.6, 0.1))) * vec3(0.86, 0.93, 1.02), rain * mix(0.42, 0.1, night));
}

vec3 window_view(vec2 p, vec2 pixel) {
	float sharp = log2(max(pixel.x * dark_area.z, 1.0)); // Finest detail that the screen can show.
	vec2 far = p + eye * depth * vec2(30.0, 12.0);
	if (rain <= 0.0) {
		return view_outside(far, 0.6, sharp);
	}
	vec2 here = water(p);
	float detail = smoothstep(2.6, 0.9, pixel.x); // Drops melt into mist when seen from afar.
	vec2 slope = (vec2(water(p + vec2(0.7, 0.0)).x, water(p + vec2(0.0, 0.7)).x) - here.x) * detail;
	float mist = 2.6 * (0.35 + 0.65 * rain) * (1.0 - max(here.y, smoothstep(0.1, 0.6, here.x)) * detail);
	vec3 color = view_outside(far - slope * 34.0, max(0.4, mist), sharp);
	color = mix(color, color * 0.93 + vec3(0.045, 0.05, 0.055) * (1.0 - night * 0.9), mist / 2.6);
	color += falling(p) * mix(vec3(0.55, 0.6, 0.66), vec3(0.12, 0.15, 0.22), night) * (1.0 - 0.7 * here.x);
	color *= 1.0 - clamp(slope.y * 1.4, -0.12, mix(0.45, 0.24, night)); // Dark meniscus below the light, glint above.
	color += smoothstep(0.35, 0.8, -slope.x - slope.y * 0.6) * mix(0.42, 0.07, night);
	return color;
}

void fragment() {
	vec2 p = UV * SIZE;
	vec2 pixel = vec2(length(dFdx(p)), length(dFdy(p)));
	float near = clamp((p.y - HORIZON) / (SIZE.y - HORIZON), 0.0, 1.0);
	vec2 wall = p + vec2(eye.x * depth * near * -46.0, 0.0); // The floor slides more the closer it is.
	vec3 base = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 2.399963, radius = sqrt((float(i) + 0.5) / 8.0) * focus;
		base += texture(image, (wall + vec2(cos(angle), sin(angle)) * radius * pixel) / SIZE).rgb;
	}
	base /= 8.0;
	float grey = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 surface = mix(vec3(grey), base, saturation);
	vec3 color = surface * light * (1.0 - rain * 0.16);
	color = mix(color, grey * vec3(0.115, 0.15, 0.24) + surface * 0.045, night);
	if (near > 0.0) {
		// Light from the windows ripples on the floor as water crosses the glass.
		float sheen = smoothstep(0.42, 0.75, grey) * smoothstep(0.0, 0.2, near);
		float ripple = noise(vec2(wall.x * 0.05, wall.y * 0.022 - clock * 0.9)) + noise(vec2(wall.x * 0.11 + 9.0, wall.y * 0.04 - clock * 1.7)) - 1.0;
		color *= 1.0 + ripple * sheen * rain * 0.4;
		color += night * sheen * vec3(0.05, 0.075, 0.13);
	}
	for (int i = 0; i < lamp_count; i++) {
		vec2 away = p - lamps[i].xy;
		float distance = length(away * vec2(1.0, 0.92));
		float cone = mix(1.0, smoothstep(-0.12, 0.34, away.y / max(distance, 1.0)), lamp_colors[i].a);
		float fall = 1.0 / (1.0 + pow(distance / lamps[i].z * 3.0, 2.0)) * smoothstep(lamps[i].z * 1.5, 0.0, distance);
		vec3 warm = lamp_colors[i].rgb * lamps[i].w * fall * cone;
		color += surface * warm * (0.95 - 0.4 * dot(light, vec3(0.333)) * (1.0 - night));
		color += warm * near * 0.05;
	}
	vec3 bright = max(color - 0.7, 0.0);
	color = min(color, 0.7) + bright / (1.0 + bright * 2.4); // Lamps roll off instead of clipping.
	float pane = texture(glass, p / SIZE).r;
	if (pane > 0.004) {
		color = mix(color, window_view(p, pixel), pane);
	}
	COLOR = vec4(color, 1.0);
}
