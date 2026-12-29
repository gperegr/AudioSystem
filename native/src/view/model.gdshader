shader_type canvas_item;
render_mode unshaded;
// What stands on a cabinet, such as the platter and arm of a turntable or the valves of an amplifier, as solids.
// Each pixel follows a ray to rods, cylinders and blocks measured in the units of the device: across, down and
// into the room. The view shortens what goes into the room as much as the cabinet, along the same direction.
#include "res://src/view/lights.gdshaderinc"

const int MAX_SOLIDS = 64, MAX_NEAR = 24;
const int ROD = 0, CYLINDER = 1, BLOCK = 2;
const int METAL = 0, PAINT = 1, RUBBER = 2, VINYL = 3, DOTTED = 4, KNURLED = 5, CARBON = 6, LAMP = 7, DIAL = 8, SLATS = 9, NOTCHED = 10, BRUSHED = 11, GLASS = 12;
const float FAR = 1e5;

uniform int solid_count = 0;
uniform vec4 heads[MAX_SOLIDS]; // One end and radius; middle and half length of a block.
uniform vec4 tails[MAX_SOLIDS]; // The other end; direction and half width of a block.
uniform vec4 kinds[MAX_SOLIDS]; // Shape, material, half height of a block, roundness of its edges.
uniform vec3 tints[MAX_SOLIDS];
uniform float shorten = 0.23; // Depth on the screen of one unit into the room.
uniform vec4 plinth = vec4(0.0); // Left, right, height of its top and real depth.
uniform vec3 disc = vec3(0.0); // Middle of the platter and its radius; without one, zero.
uniform float heat = 0.0; // Of the valves.
uniform float turn = 0.0; // Of the record, in turns.
uniform float strobe = 0.0; // Of the marks of the platter, in marks.
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_art = false;
uniform float label_size = 0.34;
uniform vec4 spot = vec4(0.0); // Lamp over the needle, and its strength.
uniform vec2 cast = vec2(0.0, 0.35);

varying vec2 at;
varying vec2 place;
varying flat float zoom;

void vertex() {
	at = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
}

float rod(vec3 from, vec3 ray, vec3 a, vec3 b, float r, out vec3 n) {
	vec3 ba = b - a, oa = from - a;
	float baba = dot(ba, ba), bard = dot(ba, ray), baoa = dot(ba, oa), rdoa = dot(ray, oa), oaoa = dot(oa, oa);
	float k2 = baba - bard * bard, k1 = baba * rdoa - baoa * bard, k0 = baba * oaoa - baoa * baoa - r * r * baba;
	float h = k1 * k1 - k2 * k0;
	n = vec3(0.0);
	if (h < 0.0) return FAR;
	float t = (-k1 - sqrt(h)) / k2, y = baoa + t * bard;
	if (y > 0.0 && y < baba) {
		n = (oa + t * ray - ba * y / baba) / r;
		return t;
	}
	vec3 oc = y <= 0.0 ? oa : from - b; // Round ends.
	float c1 = dot(ray, oc);
	h = c1 * c1 - dot(oc, oc) + r * r;
	if (h < 0.0) return FAR;
	t = -c1 - sqrt(h);
	n = (oc + t * ray) / r;
	return t;
}

float cylinder(vec3 from, vec3 ray, vec3 a, vec3 b, float r, out vec3 n) {
	vec3 ba = b - a, oc = from - a;
	float baba = dot(ba, ba), bard = dot(ba, ray), baoc = dot(ba, oc);
	float k2 = baba - bard * bard, k1 = baba * dot(oc, ray) - baoc * bard, k0 = baba * dot(oc, oc) - baoc * baoc - r * r * baba;
	float h = k1 * k1 - k2 * k0;
	n = vec3(0.0);
	if (h < 0.0) return FAR;
	h = sqrt(h);
	float t = (-k1 - h) / k2, y = baoc + t * bard;
	if (y > 0.0 && y < baba) {
		n = (oc + t * ray - ba * y / baba) / r;
		return t;
	}
	t = ((y < 0.0 ? 0.0 : baba) - baoc) / bard;
	if (abs(k1 + k2 * t) < h) {
		n = ba * sign(y) / sqrt(baba);
		return t;
	}
	return FAR;
}

float block(vec3 from, vec3 ray, vec3 middle, vec3 along, vec3 size, out vec3 n) {
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), along)), up = cross(along, across);
	mat3 axes = mat3(along, up, across);
	vec3 o = (from - middle) * axes, d = ray * axes;
	d = mix(d, vec3(1e-5), lessThan(abs(d), vec3(1e-5)));
	vec3 k = abs(size / d), low = -o / d - k, high = -o / d + k;
	float t = max(max(low.x, low.y), low.z);
	n = vec3(0.0);
	if (t > min(min(high.x, high.y), high.z)) return FAR;
	n = axes * (-sign(d) * step(low.yzx, low.xyz) * step(low.zxy, low.xyz));
	return t;
}

// Solids that can be under this pixel.
int gather(vec2 q, out int[MAX_NEAR] list) {
	int count = 0;
	float margin = 1.5 / zoom;
	for (int i = 0; i < solid_count && count < MAX_NEAR; i++) {
		vec3 a = heads[i].xyz, b = tails[i].xyz;
		vec2 reach = vec2(heads[i].w);
		if (int(kinds[i].x) == BLOCK) {
			b = a;
			reach = vec2(heads[i].w + tails[i].w, kinds[i].z + (heads[i].w + tails[i].w) * (0.4 * shorten + abs(tails[i].y)));
		} else if (abs(a.x - b.x) + abs(a.z - b.z) < 0.01 && int(kinds[i].x) == CYLINDER) {
			reach.y *= shorten * 0.45;
		}
		vec2 from = a.xy - view_lean * shorten * a.z, to = b.xy - view_lean * shorten * b.z;
		if (all(greaterThan(q, min(from, to) - reach - margin)) && all(lessThan(q, max(from, to) + reach + margin))) {
			list[count] = i;
			count++;
		}
	}
	return count;
}

float trace(vec3 from, vec3 ray, int[MAX_NEAR] list, int count, bool past_glass, out int found, out vec3 n) {
	float nearest = FAR;
	found = -1;
	n = vec3(0.0);
	for (int k = 0; k < count; k++) {
		int i = list[k];
		int shape = int(kinds[i].x);
		if (past_glass && int(kinds[i].y) == GLASS) continue;
		vec3 own;
		float t = shape == ROD ? rod(from, ray, heads[i].xyz, tails[i].xyz, heads[i].w, own)
			: shape == CYLINDER ? cylinder(from, ray, heads[i].xyz, tails[i].xyz, heads[i].w, own)
			: block(from, ray, heads[i].xyz, tails[i].xyz, vec3(heads[i].w, kinds[i].z, tails[i].w), own);
		if (t < nearest) {
			nearest = t;
			found = i;
			n = own;
		}
	}
	return nearest;
}

// Share of the light over a level surface that solids above it let through.
float open_above(vec3 p, int self) {
	float open = 1.0;
	for (int i = 0; i < solid_count; i++) {
		if (i == self) continue;
		vec3 a = heads[i].xyz, b = tails[i].xyz;
		float r = heads[i].w;
		if (int(kinds[i].x) == BLOCK) {
			b = a + tails[i].xyz * heads[i].w * 0.6;
			a -= tails[i].xyz * heads[i].w * 0.6;
			r = tails[i].w;
		}
		float share = clamp(dot(p.xz - a.xz, b.xz - a.xz) / max(dot(b.xz - a.xz, b.xz - a.xz), 0.001), 0.0, 1.0);
		vec3 q = mix(a, b, share);
		float over = p.y - q.y;
		if (over < 0.3) continue;
		vec2 shift = vec2(cast.x * 0.9, -0.25) * over; // Light comes from the front and above.
		float blur = 2.0 + over * 0.35;
		open *= 1.0 - 0.62 * r / (r + over * 0.12) * smoothstep(r + blur, r - blur, length(p.xz - q.xz - shift));
	}
	return open;
}

float reflected(vec3 n, vec3 view) {
	vec3 r = reflect(-view, n);
	return 0.30 + 0.80 * smoothstep(-0.05, 0.75, -r.y) - 0.22 * smoothstep(0.0, 0.7, r.y) + 0.42 * smoothstep(0.3, 0.5, -r.y) * smoothstep(0.85, 0.65, -r.y) + 0.35 * smoothstep(0.55, 1.0, r.z);
}

vec3 shaded(vec3 p, vec3 color, vec3 n, vec3 view, float metal, float gloss, float open, float mirror) {
	vec3 key = normalize(vec3(-0.34, -0.72, 0.85));
	float facing = max(dot(n, key), 0.0) * open;
	float polish = pow(max(dot(n, normalize(key + view)), 0.0), mix(9.0, 60.0, gloss)) * open;
	float shade = 0.32 + 0.16 * n.z - 0.16 * n.y + 0.62 * facing;
	vec3 result = ambient * mix(color * shade * mix(0.6, 1.0, open) + vec3(polish * gloss * 0.42), color * mirror * mix(0.5, 1.0, open), metal);
	for (int i = 0; i < light_count; i++) {
		float weight = weight_of(i, place) * mix(0.35, 1.0, open);
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 330.0));
		float shine = pow(max(dot(n, normalize(toward + view)), 0.0), mix(12.0, 60.0, max(gloss, metal * 0.6)));
		result += light_colors[i].rgb * weight * (color * max(dot(n, toward), 0.0) * mix(0.95, 0.7, metal) + mix(vec3(gloss), color, metal) * shine * 0.7);
	}
	if (spot.w > 0.0) {
		vec3 way = spot.xyz - p;
		result += (color + gloss * 0.12) * vec3(1.0, 0.86, 0.62) * spot.w * max(dot(n, normalize(vec3(way.xy, -way.z))), 0.15) / (1.0 + dot(way, way) / 2600.0);
	}
	return result;
}

// Grooves, silence between tracks, label and hole, seen at a low angle.
vec3 vinyl(vec2 p, float radius, inout vec3 n, out float gloss, out float mirror) {
	float r = length(p) / radius, a = atan(p.y, p.x);
	float soft = fwidth(at.y) * 11.0 / radius;
	float grooves = (0.5 + 0.5 * sin(r * 430.0)) * smoothstep(0.03, 0.004, soft);
	float band = smoothstep(0.010, 0.002, abs(fract(r * 5.6 + 0.2) - 0.5) / 5.6);
	float edge = label_size * 272.0 / radius;
	vec3 color = vec3(0.028, 0.031, 0.035) + grooves * 0.022 + band * 0.02;
	// Grooves reflect the window as two narrow fans that stay still while the record turns.
	float wobble = sin(turn * TAU) * 0.03;
	mirror = 0.55 + 6.5 * pow(abs(cos(a - 1.95 + wobble)), 34.0) + 3.2 * pow(abs(cos(a - 0.95 - wobble)), 60.0) + 1.6 * pow(abs(cos(a - 2.6)), 24.0);
	mirror *= smoothstep(edge, edge + 0.05, r) * smoothstep(1.0, 0.97, r) * (0.8 + 0.4 * grooves);
	gloss = 0.35;
	if (r > 0.975) { mirror = 1.6; } // Raised rim.
	if (r < edge + 0.012) {
		vec2 q = mat2(vec2(cos(turn * TAU), -sin(turn * TAU)), vec2(sin(turn * TAU), cos(turn * TAU))) * p / (edge * radius);
		q.y = -q.y;
		vec3 label;
		if (has_art) {
			label = textureLod(art, q * 0.5 + 0.5, 2.0).rgb;
		} else {
			label = vec3(0.66, 0.42, 0.20);
			label = mix(label, vec3(0.93, 0.86, 0.70), smoothstep(0.04, -0.04, abs(q.y + 0.5) - 0.2));
			label = mix(label, vec3(0.16, 0.10, 0.07), step(abs(q.y - 0.42), 0.05) * step(abs(q.x), 0.55) + step(abs(q.y - 0.62), 0.035) * step(abs(q.x), 0.38));
			label *= 1.0 - 0.3 * smoothstep(0.03, 0.0, abs(length(q) - 0.9));
		}
		color = mix(label * 0.8, color, smoothstep(edge, edge + 0.012, r));
		gloss = 0.1;
		mirror = 0.0;
	}
	return color;
}

vec4 seen(vec2 q, int[MAX_NEAR] list, int count) {
	vec3 way = vec3(view_lean * shorten, 1.0), ray = normalize(way);
	vec3 from = vec3(q, 0.0) - way * 120.0;
	int found;
	vec3 n;
	float t = trace(from, ray, list, count, false, found, n);
	vec4 veil = vec4(0.0); // Light on the glass, and how much it hides.
	if (found >= 0 && int(kinds[found].y) == GLASS) {
		vec3 facing = vec3(n.xy, -n.z), view = normalize(vec3(-view_lean, 1.0));
		float rim = pow(1.0 - clamp(dot(facing, view), 0.0, 1.0), 2.5);
		float up = clamp((max(heads[found].y, tails[found].y) - (from + ray * t).y) / (abs(heads[found].y - tails[found].y) + heads[found].w), 0.0, 1.0);
		float silver = smoothstep(0.80, 0.97, up);
		float window = smoothstep(0.10, 0.03, abs(facing.x + 0.52)) * smoothstep(-0.75, -0.2, -abs(facing.y)) + 0.35 * smoothstep(0.08, 0.02, abs(facing.x - 0.66)) * smoothstep(-0.6, -0.2, -abs(facing.y));
		vec3 bright = shaded(from + ray * t, vec3(0.62, 0.68, 0.66), facing, view, 0.4, 0.9, 1.0, 0.5 + 0.6 * rim);
		veil = vec4(bright, clamp(0.05 + 0.55 * rim + 0.55 * window + 0.62 * silver, 0.0, 0.92));
		veil.rgb += vec3(1.0, 0.42, 0.12) * heat * 0.75 * exp(-up * 6.0);
		veil.a = max(veil.a, heat * 0.5 * exp(-up * 6.0));
		t = trace(from, ray, list, count, true, found, n);
	}
	if (found < 0) {
		// The top of the plinth belongs to the cabinet; only shadows fall on it from here.
		float deep = (plinth.z - q.y) / max(way.y, 0.001);
		vec3 p = vec3(q, 0.0) + way * deep;
		if (deep < 0.0 || deep > plinth.w || p.x < plinth.x || p.x > plinth.y) return veil;
		float open = open_above(p, -1);
		if (disc.z > 0.0) open *= 1.0 - 0.45 * exp(-max(length(p.xz - disc.xy) - disc.z, 0.0) / 14.0);
		float dark = (1.0 - open) * (1.0 - veil.a);
		return vec4(veil.rgb * veil.a / max(veil.a + dark, 0.001), veil.a + dark);
	}
	vec3 p = from + ray * t;
	int shape = int(kinds[found].x), material = int(kinds[found].y);
	vec3 color = tints[found], a = heads[found].xyz, b = tails[found].xyz;
	float r = heads[found].w, metal = 0.0, gloss = 0.3, spin = 0.0, glow = 0.0;
	bool flat_top = n.y < -0.7;
	float mirror = -1.0;
	vec3 axis = shape == BLOCK ? b : normalize(b - a);
	bool side = shape != BLOCK && abs(dot(n, axis)) < 0.7;
	// Turned edges: the light rolls over them.
	if (shape == CYLINDER) {
		vec3 out_ward = normalize(p - a - axis * dot(p - a, axis) + 1e-4);
		float roll = min(2.2, 0.25 * length(b - a));
		if (side) {
			float low = dot(p - a, axis), high = length(b - a) - low;
			n = normalize(n + axis * (smoothstep(roll, 0.0, high) - smoothstep(roll, 0.0, low)) * 0.9);
		} else {
			n = normalize(n + out_ward * smoothstep(r - roll, r, length(p - a - axis * dot(p - a, axis))) * 0.9);
		}
	}
	float angle = shape == BLOCK ? 0.0 : abs(axis.y) > 0.9 ? atan(p.z - a.z, p.x - a.x) : atan(p.y - mix(a.y, b.y, 0.5), dot(p - a, normalize(cross(axis, vec3(0.0, 1.0, 0.0)) + 1e-4)));
	float detail = texture_detail * smoothstep(0.35, 0.9, zoom);
	if (material == METAL) { metal = 0.9; gloss = 0.7; }
	else if (material == PAINT) { gloss = 0.4; }
	else if (material == RUBBER) {
		gloss = 0.06;
		if (flat_top) color *= 0.8 + 0.35 * smoothstep(0.35, 0.5, abs(fract(length(p.xz - a.xz) / 16.0) - 0.5)) * detail;
	} else if (material == VINYL) {
		if (side) { gloss = 0.7; } else color = vinyl(p.xz - a.xz, r, n, gloss, mirror);
	} else if (material == BRUSHED) {
		metal = 0.8; gloss = 0.4; spin = flat_top ? 1.0 : 0.0;
		if (side) color *= 1.0 + 0.05 * sin(p.y * 9.0) * detail;
	} else if (material == DOTTED) { // Rows of marks that seem to stand still at the right speed.
		metal = 0.75; gloss = 0.4; spin = flat_top ? 1.0 : 0.0;
		if (side) {
			float height = (p.y - min(a.y, b.y)) / abs(b.y - a.y);
			float row = height * 5.0 - 0.9, line = floor(row);
			if (line >= 0.0 && line < 3.0) {
				vec2 cell = vec2(fract((angle / TAU) * (170.0 + line * 6.0) + strobe) - 0.5, fract(row) - 0.5);
				float mark = smoothstep(0.34, 0.24, max(abs(cell.x), abs(cell.y) * 0.9));
				float shown = smoothstep(0.25, 0.6, abs(n.z)) * smoothstep(0.25, 0.7, zoom);
				color = mix(color * 0.42, vec3(0.95), mark * mix(0.0, 1.0, shown) + 0.22 * (1.0 - shown));
				metal = 0.35;
			}
		}
	} else if (material == NOTCHED) {
		metal = 0.7;
		if (side) color *= 0.45 + 0.75 * smoothstep(0.1, 0.3, abs(fract(angle / TAU * 90.0 + strobe) - 0.5));
	} else if (material == KNURLED) {
		metal = 0.8; gloss = 0.5;
		if (side) {
			float ridge = sin(angle * 44.0);
			color *= 1.0 + 0.28 * ridge * detail;
			n = normalize(n + 0.25 * cos(angle * 44.0) * detail * cross(axis, n));
		} else color *= 0.8;
	} else if (material == DIAL) {
		gloss = 0.35;
		if (side) color = mix(color, vec3(0.88), smoothstep(0.16, 0.08, abs(fract(angle / TAU * 24.0) - 0.5)) * detail * step(length(b - a) * 0.35, dot(p - a, axis)));
	} else if (material == CARBON) {
		gloss = 0.75;
		float along = dot(p - a, axis);
		float weave = mod(floor(along * 0.45 + angle * 1.9) + floor(along * 0.45 - angle * 1.9), 2.0);
		color *= 1.0 + (weave - 0.5) * 0.7 * detail;
	} else if (material == SLATS) {
		gloss = 0.2;
		if (n.z < -0.5) color *= 0.35 + 0.9 * smoothstep(0.15, 0.35, abs(fract(p.y / 6.0) - 0.5));
	} else if (material == LAMP) { glow = 1.0; }
	if (shape == BLOCK) {
		vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), b)), up = cross(b, across), o = p - a;
		vec3 local = vec3(dot(o, b), dot(o, up), dot(o, across)), size = vec3(heads[found].w, kinds[found].z, tails[found].w);
		vec3 roll = smoothstep(size - max(kinds[found].w, 0.01), size, abs(local)) * sign(local);
		n = normalize(n + 0.7 * (b * roll.x + up * roll.y + across * roll.z));
	}
	float open = flat_top || material == PAINT ? open_above(p, found) : mix(1.0, open_above(p, found), 0.5);
	open *= mix(1.0, 0.75, smoothstep(12.0, 0.0, plinth.z - p.y)); // The plinth is close.
	vec3 facing = vec3(n.xy, -n.z), view = normalize(vec3(-view_lean, 1.0));
	if (mirror < 0.0) {
		mirror = reflected(facing, view);
		if (spin > 0.0) mirror = 0.55 + 0.75 * pow(abs(cos(angle - 1.9)), 9.0) + 0.5 * pow(abs(cos(angle - 0.9)), 14.0);
		vec3 own = mix(shaded(p, color, facing, view, metal, gloss, open, mirror), color, glow);
		return vec4(mix(own, veil.rgb, veil.a), 1.0);
	}
	vec3 lit = shaded(p, color, facing, view, 0.0, gloss, open, 0.0);
	float room = dot(ambient, vec3(0.34));
	for (int i = 0; i < light_count; i++) room += dot(light_colors[i].rgb, vec3(0.2)) * weight_of(i, place);
	return vec4(lit + ambient * vec3(0.036, 0.039, 0.043) * mirror * open * min(room * 1.4, 1.5), 1.0);
}

void fragment() {
	float modulation = COLOR.a;
	vec2 pixel = vec2(dFdx(at.x), dFdy(at.y));
	vec4 total = vec4(0.0);
	int list[MAX_NEAR];
	int count = gather(at, list);
	int samples = texture_detail < 0.5 ? 1 : 4;
	for (int i = 0; i < samples; i++) {
		vec2 shift = samples == 1 ? vec2(0.0) : vec2(i < 2 ? -0.25 : 0.25, (i & 1) == 0 ? -0.25 : 0.25) + vec2((i & 1) == 0 ? 0.125 : -0.125, i < 2 ? 0.125 : -0.125);
		vec4 one = seen(at + shift * pixel, list, count);
		total += vec4(one.rgb * one.a, one.a);
	}
	total /= float(samples);
	COLOR = vec4(total.rgb / max(total.a, 0.001), total.a * modulation);
}
