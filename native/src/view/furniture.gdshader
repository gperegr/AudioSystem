shader_type canvas_item;
render_mode unshaded;
// Boards, posts and legs of a piece of furniture as real boxes seen from the front. Each pixel follows a ray
// into the room and meets the nearest face, so the top, the inside of the bays and the far legs show.
#include "res://src/view/lights.gdshaderinc"
#include "res://src/view/shade.gdshaderinc"

const int MAX_BOARDS = 20;
const int METAL = 0, WOOD = 1, PANEL = 2, FELT = 3, STUDIO = 4;

uniform int board_count = 0;
uniform vec4 boards[MAX_BOARDS]; // Corner and size on the front.
uniform vec4 ranges[MAX_BOARDS]; // Front, back, material and tint.
uniform vec3 tints[5];
uniform bool front_only = false; // Only the faces level with the equipment, which cover its sides.
uniform vec2 cast = vec2(0.0, 0.35);

varying flat vec2 lean;
varying flat float zoom;
varying vec2 at;
varying vec2 place;

void vertex() {
	at = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
	// One direction for the whole piece keeps its boards parallel.
	lean = lean_at((MODEL_MATRIX * vec4(boards[0].xy + boards[0].zw * 0.5, 0.0, 1.0)).xy);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

// Nearest board along a ray: depth, and in "face" 0 for the front, 1 for a side and 2 for a top or bottom.
float meet(vec3 from, vec3 ray, float least, out int board, out int face) {
	float nearest = 1e5;
	board = -1;
	face = 0;
	vec3 safe = vec3(abs(ray.x) < 1e-5 ? 1e-5 : ray.x, abs(ray.y) < 1e-5 ? 1e-5 : ray.y, abs(ray.z) < 1e-5 ? 1e-5 : ray.z);
	for (int i = 0; i < board_count; i++) {
		vec3 low = (vec3(boards[i].xy, ranges[i].x) - from) / safe;
		vec3 high = (vec3(boards[i].xy + boards[i].zw, ranges[i].y) - from) / safe;
		vec3 enter = min(low, high), leave = max(low, high);
		float start = max(max(enter.x, enter.y), enter.z), end = min(min(leave.x, leave.y), leave.z);
		if (start < end && start > least && start < nearest) {
			nearest = start;
			board = i;
			face = start == enter.z ? 0 : start == enter.x ? 1 : 2;
		}
	}
	return nearest;
}

vec3 finish(int board, int face, vec3 p, out float gloss) {
	int material = int(ranges[board].z);
	vec3 color = tints[material];
	gloss = 0.35;
	if (texture_detail < 0.5) return color;
	bool upright = boards[board].w > boards[board].z;
	if (material == WOOD || material == PANEL && ranges[board].w > 0.5) {
		// The grain runs along the board.
		vec2 q = face == 0 ? (upright ? p.yx : p.xy) : face == 2 ? p.xz : p.yz;
		if (face == 1 && !upright) q = p.zy; // End grain.
		q += float(board) * vec2(71.0, 37.0);
		float wave = noise(vec2(q.x * 0.0045, q.y * 0.045)) * 4.0;
		float ring = 0.5 + 0.5 * sin((q.y * 0.17 + wave + noise(q * vec2(0.012, 0.11)) * 2.4) * 2.6);
		float fibre = noise(q * vec2(0.035, 1.5)) - 0.5;
		float pore = smoothstep(0.72, 0.9, noise(q * vec2(0.06, 2.6))) * smoothstep(0.35, 0.9, zoom);
		color *= 0.84 + 0.24 * ring + fibre * 0.26 - pore * 0.18;
		gloss = 0.28;
	} else if (material == FELT) {
		vec2 q = face == 0 ? p.xy : p.xz;
		color *= 0.9 + 0.2 * noise(q * 0.9) + 0.12 * (sin((q.x + q.y) * 1.6) + sin((q.x - q.y) * 1.6)) * 0.5 * smoothstep(0.4, 1.0, zoom);
		gloss = 0.03;
	} else if (material == STUDIO) {
		vec2 q = face == 0 ? p.xy : p.xz;
		color *= 0.95 + 0.1 * noise(q * vec2(0.8, 3.0));
		gloss = 0.22;
	} else {
		color *= 1.0 + (noise(p.xy * 1.7 + p.z) - 0.5) * 0.10 * smoothstep(0.4, 1.0, zoom);
	}
	return color;
}

vec4 seen(vec2 q) {
	int board, face;
	vec3 ray = vec3(lean, 1.0);
	float depth = meet(vec3(q, -1.0), ray, 0.0, board, face) - 1.0;
	if (board < 0) return vec4(0.0);
	vec3 p = vec3(q + lean * (depth + 1.0), depth);
	if (front_only && (face != 0 || depth > 12.0)) return vec4(0.0);
	vec4 box = boards[board];
	vec2 middle = box.xy + box.zw * 0.5;
	vec3 n = face == 0 ? vec3(0.0, 0.0, 1.0) : face == 1 ? vec3(-sign(lean.x), 0.0, 0.0) : vec3(0.0, -sign(lean.y), 0.0);
	float gloss;
	vec3 color = finish(board, face, p, gloss);
	int material = int(ranges[board].z);
	// Softly rounded edges catch the light.
	vec2 inside = box.zw * 0.5 - abs(p.xy - middle);
	if (material != PANEL) {
		if (face == 0) {
			vec2 roll = smoothstep(vec2(2.6), vec2(0.0), inside) * sign(p.xy - middle);
			n = normalize(n + vec3(roll * 0.9, 0.0));
		} else {
			n = normalize(n + vec3(0.0, 0.0, 0.8 * smoothstep(3.0, 0.0, p.z - ranges[board].x)));
		}
	}
	// Light from the room comes from above and in front; boards shade what lies behind and below them.
	vec3 start = p + vec3(n.xy, -n.z) * 0.4;
	float open = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 spread = vec2(float(i & 1) - 0.5, float(i >> 1) - 0.5);
		int other, side;
		float gap = meet(start, normalize(vec3(-cast.x * 0.6 + spread.x * 0.5, -0.62 + spread.y * 0.35, -0.9)), 0.05, other, side);
		open += (other < 0 ? 1.0 : smoothstep(120.0, 420.0, gap)) * 0.25;
	}
	// The equipment on the furniture leaves its shadow on the boards and on the back.
	if (depth > 0.5) open *= reached(start, start + vec3(-cast.x * 500.0, -620.0, -900.0), 260.0);
	float corner = depth > 0.5 ? mix(1.0, openness(start), 0.8) : 1.0;
	if (depth > 1.0) { // Corners of the bays are darker.
		for (int i = 0; i < board_count; i++) {
			if (i == board || int(ranges[i].z) == PANEL) continue;
			vec2 d = max(max(boards[i].xy - p.xy, p.xy - boards[i].xy - boards[i].zw), 0.0);
			corner *= 1.0 - 0.32 * exp(-length(d) / 16.0);
		}
		corner *= 1.0 - 0.22 * smoothstep(0.0, 140.0, depth);
	}
	vec3 view = normalize(vec3(-lean, 1.0));
	vec3 key = normalize(vec3(-0.3, -0.72, 0.8));
	float shade = 0.40 + 0.18 * n.z - 0.20 * n.y + 0.50 * max(dot(n, key), 0.0) * open;
	float polish = pow(max(dot(n, normalize(key + view)), 0.0), 22.0) * gloss * 0.22 * open;
	vec3 result = ambient * (color * shade + polish) * corner;
	for (int i = 0; i < light_count; i++) {
		float weight = weight_of(i, place) * mix(0.3, 1.0, open) * corner;
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 330.0 + depth));
		result += light_colors[i].rgb * weight * (color * max(dot(n, toward), 0.0) * 0.9 + vec3(gloss * 0.45) * pow(max(dot(n, normalize(toward + view)), 0.0), 26.0));
	}
	return vec4(result, 1.0);
}

void fragment() {
	vec4 modulation = COLOR;
	vec2 pixel = vec2(0.25 / zoom);
	vec4 total = vec4(0.0);
	int first = -2, kind = -2;
	bool plain = true;
	vec2 corners[4] = {vec2(-1.0, -1.0), vec2(1.0, -1.0), vec2(-1.0, 1.0), vec2(1.0, 1.0)};
	for (int i = 0; i < 4; i++) {
		int board, face;
		meet(vec3(at + corners[i] * pixel, -1.0), vec3(lean, 1.0), 0.0, board, face);
		if (i == 0) { first = board; kind = face; }
		else if (board != first || face != kind) plain = false;
	}
	if (plain) {
		total = seen(at);
	} else {
		for (int i = 0; i < 4; i++) total += seen(at + corners[i] * pixel) * 0.25;
		total.rgb /= max(total.a, 0.001);
	}
	COLOR = total * modulation;
}
