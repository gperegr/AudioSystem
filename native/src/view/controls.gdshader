shader_type canvas_item;
render_mode unshaded;
// Models knobs, keys, switches, faders and sockets as solids in front of a panel. Each pixel follows a ray
// into the control, so its sides, its shadow and its highlights change with the view and with the lights.
// One material holds all the controls of a device; the whole part of UV.x says which one a pixel belongs to.
#include "res://src/view/lights.gdshaderinc"

const int MAX_CONTROLS = 48;
const int KNOB = 0, KEY = 1, ROCKER = 2, LEVER = 3, FADER = 4, SLIDE = 5, JACK = 6;
const int GRAPHITE = 0, ALUMINIUM = 1, BAKELITE = 2, BRASS = 3, IVORY = 4, GREEN = 5;

uniform vec4 shapes[MAX_CONTROLS]; // Kind, finish and half size.
uniform vec4 states[MAX_CONTROLS]; // Angle or travel, lamp, whether it lies across, whether it is round.
uniform vec4 places[MAX_CONTROLS]; // Centre in the device and height.
uniform vec3 tints[MAX_CONTROLS]; // Lamp or socket colour.
uniform vec2 cast = vec2(0.0, 0.35); // Where shadows fall.

varying flat int index;
varying flat vec2 lean;
varying flat float zoom;
varying vec2 at; // From the centre of the control, in device units.
varying vec2 place;

void vertex() {
	index = int(floor(UV.x + 0.001));
	at = VERTEX - places[index].xy;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
	lean = lean_at((MODEL_MATRIX * vec4(places[index].xy, 0.0, 1.0)).xy);
}

float rounded(vec2 p, vec2 size, float radius) {
	vec2 d = abs(p) - size + radius;
	return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius;
}

// Gives a flat outline a height from "low" to "high" with soft edges.
float raise(float outline, float z, float low, float high, float radius) {
	vec2 d = vec2(outline + radius, abs(z - (low + high) * 0.5) - (high - low) * 0.5 + radius);
	return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius;
}

float capsule(vec3 p, vec3 a, vec3 b, float thin, float thick) {
	float h = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	return length(p - mix(a, b, h)) - mix(thin, thick, h);
}

vec2 turned(vec2 p, float angle) {
	float c = cos(angle), s = sin(angle);
	return vec2(c * p.x + s * p.y, c * p.y - s * p.x);
}

// Distance to the control, and in "part" 0 for its frame and 1 for the part that moves.
float solid(vec3 p, out float part) {
	int kind = int(shapes[index].x), finish = int(shapes[index].y);
	vec2 size = shapes[index].zw;
	vec4 state = states[index];
	float high = places[index].z;
	float frame = 1e5, body = 1e5;
	if (kind == KNOB) {
		float r = length(p.xy), z = clamp(p.z / high, 0.0, 1.0);
		vec2 q = turned(p.xy, state.x);
		float around = atan(q.y, q.x);
		float side = size.x * (finish == BAKELITE ? 0.80 : 0.84) - size.x * 0.07 * z;
		if (finish == BAKELITE) {
			side -= size.x * 0.05 * (0.5 + 0.5 * cos(around * 12.0)) * smoothstep(0.98, 0.7, z);
		} else if (finish == IVORY) {
			side -= size.x * 0.035 * (0.5 + 0.5 * cos(around * 20.0)) * smoothstep(1.0, 0.75, z);
		} else if (finish != ALUMINIUM) {
			side -= size.x * 0.022 * (0.5 + 0.5 * cos(around * 32.0)) * smoothstep(0.9, 0.75, z) * smoothstep(0.12, 0.25, z);
		}
		body = raise(r - side, p.z, -2.0, high, min(1.5, size.x * 0.07));
		// A shallow dish on the top and a flange at the foot.
		body = max(body, -(length(vec3(p.xy, p.z - high - size.x * 2.6)) - size.x * 2.64));
		frame = raise(r - size.x * 0.95, p.z, -2.0, high * 0.13 + 0.5, 0.6);
	} else if (kind == KEY) {
		float corner = state.w > 0.5 ? size.x : 2.6;
		vec2 cap = size - 2.6;
		vec3 q = p + vec3(0.0, 0.0, 0.55 * (1.0 - clamp(dot(p.xy / cap, p.xy / cap), 0.0, 1.0)));
		body = raise(rounded(p.xy, cap, max(1.4, corner - 2.6)), q.z, -3.0, mix(high, high * 0.42, state.x), 1.1);
		frame = raise(abs(rounded(p.xy, size - 0.9, corner)) - 0.8, p.z, -2.0, 1.3, 0.5);
	} else if (kind == ROCKER) {
		vec2 q = state.z > 0.5 ? vec2(p.y, p.x) : p.xy;
		vec2 half_size = state.z > 0.5 ? size.yx : size;
		vec2 cap = half_size - 3.4;
		float along = q.y / cap.y;
		float top = high * 0.62 + along * state.x * high * 0.42 + abs(along) * high * 0.1;
		body = raise(rounded(q, cap, 1.0), p.z - top, -14.0, 0.0, 0.8) * 0.86;
		frame = raise(abs(rounded(q, half_size - 1.5, 2.4)) - 1.4, p.z, -2.0, 2.2, 0.7);
	} else if (kind == LEVER) {
		float r = length(p.xy), wide = min(size.x, 10.0);
		vec2 h = abs(turned(p.xy, 0.26));
		frame = min(raise(max(h.x * 0.866 + h.y * 0.5, h.y) - wide * 0.72, p.z, -2.0, 2.6, 0.4), raise(r - wide * 0.52, p.z, -2.0, 4.2, 0.5));
		body = capsule(p, vec3(0.0, 0.0, 3.0), vec3(0.0, state.x * size.y * 0.4, high), wide * 0.17, wide * 0.32);
	} else if (kind == FADER) {
		vec2 q = p.xy - vec2(0.0, state.x);
		float grip = 1.2 * smoothstep(3.4, 0.0, abs(q.y)) + 0.25 * cos(q.y * 3.6) * smoothstep(2.6, 3.6, abs(q.y));
		body = raise(rounded(q, vec2(size.x, 6.2), 1.2), p.z + grip, 1.2, high, 0.9) * 0.8;
	} else if (kind == SLIDE) {
		vec2 cap = vec2(size.x * 0.44, size.y - 3.4);
		vec2 q = p.xy - vec2(state.x * (size.x - cap.x - 3.0), 0.0);
		body = raise(rounded(q, cap, 1.4), p.z + 0.45 * (0.5 + 0.5 * cos(q.x * 2.4)) * step(abs(q.x), cap.x - 2.4), -2.0, high, 0.9) * 0.85;
		frame = raise(abs(rounded(p.xy, size - 1.2, 3.4)) - 1.1, p.z, -2.0, 1.8, 0.6);
	} else {
		float r = length(p.xy);
		vec2 h = abs(p.xy);
		body = raise(abs(r - size.x * 0.66) - size.x * 0.2, p.z, -2.0, high, 0.7);
		frame = raise(r - size.x * 0.98, p.z, -2.0, 1.0, 0.45);
		frame = max(frame, size.x * 0.47 - r);
	}
	part = step(body, frame);
	return min(body, frame);
}

float solid_only(vec3 p) {
	float part;
	return solid(p, part);
}

// Dark openings in the panel itself.
float opening(vec2 p) {
	int kind = int(shapes[index].x);
	vec2 size = shapes[index].zw;
	if (kind == KEY) return rounded(p, size - 1.4, states[index].w > 0.5 ? size.x : 2.4);
	if (kind == ROCKER || kind == SLIDE) return rounded(p, size - 1.8, 2.4);
	if (kind == FADER) return rounded(p, vec2(1.7, size.y), 1.6);
	if (kind == JACK) return length(p) - size.x * 0.5;
	return 1e5;
}

vec3 normal_at(vec3 p) {
	vec2 e = vec2(0.09, 0.0);
	return normalize(vec3(solid_only(p + e.xyy) - solid_only(p - e.xyy), solid_only(p + e.yxy) - solid_only(p - e.yxy), solid_only(p + e.yyx) - solid_only(p - e.yyx)));
}

// A room to reflect: a bright window above, a dim floor below.
float reflected(vec3 n, vec3 view) {
	vec3 r = reflect(-view, n);
	return 0.34 + 0.75 * smoothstep(-0.05, 0.75, -r.y) - 0.24 * smoothstep(0.0, 0.7, r.y) + 0.38 * smoothstep(0.3, 0.5, -r.y) * smoothstep(0.85, 0.65, -r.y) + 0.52 * smoothstep(0.55, 1.0, r.z);
}

vec3 paint(vec3 p, vec3 n, float part, vec3 view) {
	int kind = int(shapes[index].x), finish = int(shapes[index].y);
	vec2 size = shapes[index].zw;
	vec4 state = states[index];
	float high = places[index].z;
	const vec3 STEEL = vec3(0.80, 0.82, 0.84);
	vec3 color = kind == KEY ? vec3(0.125, 0.135, 0.148) : vec3(0.075, 0.083, 0.092);
	float metal = 0.0, gloss = 0.35, spun = 0.0, glow = 0.0;
	if (finish == ALUMINIUM) { color = vec3(0.80, 0.82, 0.83); metal = 1.0; }
	else if (finish == BAKELITE) { color = vec3(0.085, 0.055, 0.04); gloss = 0.6; }
	else if (finish == BRASS) { color = vec3(0.86, 0.70, 0.42); metal = 1.0; }
	else if (finish == IVORY) { color = vec3(0.82, 0.76, 0.62); gloss = 0.4; }
	else if (finish == GREEN) { color = vec3(0.13, 0.21, 0.12); gloss = 0.4; }
	if (kind == KNOB) {
		vec2 q = turned(p.xy, state.x);
		float r = length(p.xy) / size.x;
		float top = smoothstep(0.85, 0.96, n.z) * part;
		float disc = smoothstep(0.62, 0.6, r) * top;
		if (part < 0.5) {
			color = finish == BRASS || finish == BAKELITE ? vec3(0.62, 0.49, 0.28) : finish == ALUMINIUM ? vec3(0.62, 0.64, 0.66) : vec3(0.16, 0.17, 0.185);
			metal = 1.0;
		} else if (finish == GRAPHITE) {
			color = mix(color, vec3(0.30, 0.325, 0.35), disc); metal = disc; spun = disc;
		} else if (finish == BAKELITE) {
			color = mix(color, vec3(0.80, 0.64, 0.37), disc); metal = disc; spun = disc;
		} else if (finish != IVORY) {
			spun = top;
			color *= 1.0 - 0.28 * smoothstep(0.03, 0.0, abs(r - 0.61)) * top;
		}
		// The pointer is inlaid in the top.
		float line = smoothstep(0.35, 0.0, abs(q.x) - max(0.8, size.x * 0.05)) * step(q.y, -size.x * 0.34) * part * smoothstep(0.35, 0.8, n.z);
		vec3 ink = finish == ALUMINIUM || finish == BRASS ? vec3(0.07) : finish == IVORY ? vec3(0.50, 0.10, 0.06) : vec3(0.97, 0.96, 0.92);
		color = mix(color, ink, line); metal *= 1.0 - line; spun *= 1.0 - line;
		glow = line * state.y * 0.5;
	} else if (part < 0.5) {
		bool bright = kind == LEVER || kind == JACK;
		color = bright ? STEEL : finish == ALUMINIUM ? vec3(0.42, 0.44, 0.46) : finish == BRASS ? vec3(0.42, 0.33, 0.19) : vec3(0.10, 0.108, 0.118);
		if (bright && finish == BRASS) color = vec3(0.86, 0.72, 0.46);
		metal = bright || finish == ALUMINIUM || finish == BRASS ? 1.0 : 0.35;
	} else if (kind == LEVER) {
		color = STEEL; metal = 1.0;
	} else if (kind == JACK) {
		color = tints[index]; gloss = 0.7; metal = 0.0;
	} else if (kind == ROCKER) {
		color = vec3(0.105, 0.11, 0.118); gloss = 0.55; metal = 0.0;
	} else if (kind == FADER) {
		float line = smoothstep(0.35, 0.05, abs(p.y - state.x) - 0.5);
		color = mix(color, finish == ALUMINIUM || finish == BRASS ? vec3(0.08) : vec3(0.95), line);
		metal *= 1.0 - line;
	} else if (kind == SLIDE) {
		gloss = 0.5;
	} else if (kind == KEY && metal > 0.5) {
		// Brushed along the key.
		color *= 0.95 + 0.07 * fract(sin(floor(p.y * 5.0) * 78.233) * 43758.5);
	}
	vec3 key = normalize(vec3(-0.34, -0.72, 0.85));
	float facing = max(dot(n, key), 0.0);
	float polish = pow(max(dot(n, normalize(key + view)), 0.0), mix(14.0, 70.0, gloss));
	float shade = 0.34 + 0.16 * n.z - 0.14 * n.y + 0.62 * facing;
	float mirror = reflected(n, view);
	if (spun > 0.0) {
		float ray = atan(p.y, p.x) + lean.x * 2.2 + 0.75;
		mirror = mix(mirror, 0.46 + 0.62 * pow(abs(cos(ray)), 5.0) + 0.3 * pow(abs(cos(ray + 1.25)), 9.0) + 0.025 * sin(length(p.xy) * 9.0), spun);
	}
	vec3 result = ambient * mix(color * shade + vec3(polish * gloss * 0.5 + pow(1.0 - max(n.z, 0.0), 3.0) * 0.035), color * mirror, metal);
	for (int i = 0; i < light_count; i++) {
		float weight = weight_of(i, place);
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 330.0));
		float shine = pow(max(dot(n, normalize(toward + view)), 0.0), mix(18.0, 60.0, max(gloss, metal * 0.6)));
		result += light_colors[i].rgb * weight * (color * max(dot(n, toward), 0.0) * mix(0.95, 0.7, metal) + mix(vec3(gloss), color, metal) * shine * 0.8);
	}
	// Lamp set in the lower edge of a key.
	if (kind == KEY && state.y > 0.0) {
		vec2 cap = size - 2.6;
		float wide = state.w > 0.5 ? cap.x * 0.3 : cap.x * 0.42;
		float lamp = rounded(p.xy - vec2(0.0, cap.y * 0.72), vec2(wide, 0.7), 0.7);
		float lit = smoothstep(0.35, -0.1, lamp) * step(0.5, n.z);
		result = mix(result, tints[index] * 1.15, lit * state.y);
		result += tints[index] * exp(-max(lamp, 0.0) * 0.55) * 0.2 * state.y;
	}
	return result + color * glow;
}

void fragment() {
	float tint_alpha = COLOR.a;
	vec3 modulation = COLOR.rgb;
	vec3 view = normalize(vec3(-lean, 1.0));
	float pixel = 1.0 / zoom, top = places[index].z + 1.0;
	// The ray enters above the control and ends on the panel.
	vec3 p = vec3(at - lean * top, top), step_down = -view;
	float nearest = 1e5, travelled = 0.0, part = 0.0;
	vec3 closest = p;
	for (int i = 0; i < 40; i++) {
		float d = solid(p, part);
		if (d < nearest) { nearest = d; closest = p; }
		if (d < 0.02 || p.z < 0.0) break;
		p += step_down * max(d * 0.9, 0.04);
	}
	float cover = p.z < 0.0 && nearest > 0.02 ? clamp(1.0 - nearest / pixel, 0.0, 1.0) : 1.0;
	vec3 color = vec3(0.0);
	if (cover > 0.0) {
		solid(closest, part);
		color = paint(closest, normal_at(closest), part, view);
	}
	float behind = 0.0;
	vec3 floor_color = vec3(0.0);
	if (cover < 1.0) {
		vec3 base = vec3(at, 0.05);
		vec3 toward = normalize(vec3(-cast * 0.95, 1.0));
		float open = 1.0, walked = 0.5;
		for (int i = 0; i < 14; i++) {
			float d = solid_only(base + toward * walked);
			open = min(open, clamp(0.5 + d * 3.2 / walked, 0.0, 1.0));
			walked += clamp(d, 0.35, 2.5);
			if (walked > top * 1.7 || open <= 0.0) break;
		}
		float near = max(solid_only(base), 0.0);
		behind = 1.0 - (1.0 - (1.0 - open) * 0.52) * (1.0 - 0.42 * exp(-near * 0.75));
		float hole = smoothstep(pixel, -pixel, opening(at));
		behind = max(behind, hole * 0.93);
	}
	float alpha = cover + (1.0 - cover) * behind;
	COLOR = vec4(alpha > 0.0 ? color * cover / alpha : vec3(0.0), alpha) * vec4(modulation, tint_alpha);
}
