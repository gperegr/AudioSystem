shader_type canvas_item;
render_mode unshaded;
// Models the drivers, ports, grilles and cabinets of loudspeakers in relief. Every part is a height over the
// baffle; each pixel follows a ray to it, so cones are really deep and their depth moves with the view.
// One material holds all the parts of a device; the whole part of UV.x says which one a pixel belongs to.
#include "res://src/view/lights.gdshaderinc"
#include "res://src/view/shade.gdshaderinc"

const int MAX_PARTS = 16;
const int CONE = 0, DOME = 1, BALL = 2, PORT = 3, GUIDE = 4, CLOTH = 5, WAFFLE = 6, BOX = 7, EDGE = 8, COAX = 9;
const int BARE = 0, SLOTS = 1, MESH = 2, FINS = 3, GLASS = 4, SCREWS = 5, HANDLE = 6, LAYERS = 7, SEAM = 8; // As in Bodies.
const int PAPER = 0, METAL = 1, CARBON = 2, FLAX = 3, PLAIN = 4, WOOD = 5, LACQUER = 6, ROW = 7;

uniform sampler2D picture : filter_linear_mipmap; // Atlas, for the names printed on grilles.
uniform vec4 picture_area = vec4(0.0); // Device rectangle in the atlas, in texture coordinates.
uniform vec2 device_size = vec2(1.0);
uniform vec4 areas[MAX_PARTS]; // Centre and half size.
uniform vec4 kinds[MAX_PARTS]; // Kind, material, corner radius, share of the cap or width of wooden cheeks, depth.
uniform vec4 corners[MAX_PARTS]; // Radii of a cabinet, clockwise from the top left.
uniform vec4 shapes[MAX_PARTS]; // Thickness of the front panel, step behind it, fittings of the top and of the sides.
uniform vec3 shells[MAX_PARTS]; // Frame, or side of a cabinet.
uniform vec3 fills[MAX_PARTS]; // Cone, cloth or block.
uniform vec3 caps[MAX_PARTS]; // Dust cap or dome.
uniform vec2 cast = vec2(0.0, 0.35);

varying flat int index;
varying flat vec2 lean;
varying flat float zoom;
varying vec2 at;
varying vec2 place;

void vertex() {
	index = int(floor(UV.x + 0.001));
	at = VERTEX - areas[index].xy;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
	lean = view_lean;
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

float rounded(vec2 p, vec2 size, float radius) {
	vec2 d = abs(p) - size + radius;
	return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius;
}

float bump(float r, float middle, float half_width) {
	float t = (r - middle) / half_width;
	return sqrt(max(0.0, 1.0 - t * t));
}

float deepest() {
	return kinds[index].w;
}

float highest() {
	int kind = int(kinds[index].x);
	return kind == BALL ? areas[index].z * 0.95 : kind == WAFFLE ? 11.0 : kind == CLOTH ? 7.0 : max(3.0, areas[index].z * 0.07) + 1.0;
}

// Height over the baffle, in units of the device.
float height(vec2 p) {
	int kind = int(kinds[index].x);
	vec2 size = areas[index].zw;
	float R = size.x, r = length(p) / R, deep = kinds[index].w, share = kinds[index].z;
	if (kind == CONE || kind == COAX) {
		float rim = 2.4 * smoothstep(1.0, 0.97, r) * smoothstep(0.885, 0.91, r);
		float roll = R * 0.062 * bump(r, 0.815, 0.072);
		float t = clamp((0.745 - r) / (0.745 - share), 0.0, 1.0);
		float cone = -deep * (1.0 - pow(1.0 - t, 1.35)) - 1.2 * smoothstep(0.93, 0.88, r);
		if (kind == CONE) {
			cone = max(cone, r < share ? -deep + R * share * 0.72 * bump(r, 0.0, share) : -1e4);
		} else if (r < share) {
			float q = r / share; // A small horn with its own dome at the bottom of the cone.
			cone = -deep + R * 0.05 - R * 0.10 * smoothstep(0.95, 0.45, q) + R * share * 0.42 * bump(q, 0.0, 0.46);
		}
		return rim + roll + cone;
	}
	if (kind == DOME) {
		float plate = 2.0 * smoothstep(1.0, 0.965, r);
		float horn = -deep * smoothstep(0.74, share, r);
		return plate + horn + R * share * 0.78 * bump(r, 0.0, share) + 0.9 * bump(r, 0.76, 0.035);
	}
	if (kind == BALL) {
		float globe = R * 0.92 * bump(r, 0.0, 1.0);
		float rim = R * 0.92 * bump(share + 0.12, 0.0, 1.0);
		return r > share + 0.12 ? globe : rim - R * 0.12 * smoothstep(share + 0.12, share, r) + R * share * 0.6 * bump(r, 0.0, share);
	}
	if (kind == PORT) {
		float d = rounded(p, size, share) / min(size.x, size.y); // 0 at the edge, -1 in the middle.
		return 2.2 * bump(d, -0.12, 0.12) - deep * smoothstep(-0.16, -0.42, d);
	}
	if (kind == GUIDE) {
		float e = length(p / size), c = length(p) / size.y;
		return 1.6 * bump(e, 0.95, 0.05) - deep * smoothstep(0.95, 0.12, e) + size.y * share * 0.85 * bump(c, 0.0, share);
	}
	if (kind == CLOTH) {
		float d = rounded(p, size, share);
		return 5.0 * sqrt(clamp(-d / 6.0, 0.0, 1.0)) + 1.0 * smoothstep(0.0, -40.0, d);
	}
	if (kind == WAFFLE) {
		vec2 cell = size * 2.0 / vec2(8.0, 12.0);
		vec2 q = abs(fract((p + size) / cell) - 0.5) * cell;
		float d = rounded(q, cell * 0.5 - 2.6, 3.0);
		return 1.0 + 9.0 * smoothstep(0.0, -7.0, d) - 1.6 * smoothstep(-8.0, -17.0, d);
	}
	return 0.0;
}

// Threads and fibres, too fine to be followed by the ray: a small slope and a change of colour.
vec3 grain(vec2 p, int material, float r) {
	if (texture_detail < 0.5) return vec3(0.0);
	float fine = smoothstep(0.45, 1.3, zoom);
	if (material == PAPER) {
		return vec3(p / max(length(p), 0.01) * sin(r * 75.0) * 0.16 * smoothstep(0.2, 0.5, zoom), (noise(p * 0.7) - 0.5) * 0.09 + (noise(p * 2.6) - 0.5) * 0.10 * fine);
	}
	if (material == CARBON || material == FLAX) {
		float side = material == CARBON ? 5.0 : 3.4;
		vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071 / side;
		vec2 f = fract(q) - 0.5;
		float over = mod(floor(q.x) + floor(q.y), 2.0) * 2.0 - 1.0;
		return vec3((over > 0.0 ? vec2(f.x, f.x) : vec2(f.y, -f.y)) * 0.55, over * 0.10 + (hash(floor(q)) - 0.5) * 0.10) * fine;
	}
	if (material == METAL) return vec3(0.0, 0.0, 0.03 * sin(r * 210.0) * fine);
	if (material == WOOD) {
		float ring = noise(vec2(p.x * 0.16 + noise(p * vec2(0.03, 0.008)) * 5.0, p.y * 0.006));
		return vec3(0.0, 0.0, (ring - 0.5) * 0.30 + (noise(p * vec2(1.7, 0.05)) - 0.5) * 0.22);
	}
	return vec3(0.0);
}

float reflected(vec3 n, vec3 view) {
	vec3 r = reflect(-view, n);
	return 0.34 + 0.75 * smoothstep(-0.05, 0.75, -r.y) - 0.24 * smoothstep(0.0, 0.7, r.y) + 0.38 * smoothstep(0.3, 0.5, -r.y) * smoothstep(0.85, 0.65, -r.y) + 0.4 * smoothstep(0.55, 1.0, r.z);
}

vec3 shaded(vec3 color, vec3 n, vec3 view, float metal, float gloss, float open, float mirror) {
	vec3 key = normalize(vec3(-0.34, -0.72, 0.85));
	float facing = max(dot(n, key), 0.0) * open;
	float polish = pow(max(dot(n, normalize(key + view)), 0.0), mix(9.0, 60.0, gloss)) * open;
	float shade = 0.34 + 0.16 * n.z - 0.14 * n.y + 0.62 * facing;
	vec3 result = ambient * mix(color * shade + vec3(polish * gloss * 0.42), color * mirror * mix(0.6, 1.0, open), metal);
	for (int i = 0; i < light_count; i++) {
		float weight = weight_of(i, place) * mix(0.35, 1.0, open);
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 330.0));
		float shine = pow(max(dot(n, normalize(toward + view)), 0.0), mix(12.0, 60.0, max(gloss, metal * 0.6)));
		result += light_colors[i].rgb * weight * (color * max(dot(n, toward), 0.0) * mix(0.95, 0.7, metal) + mix(vec3(gloss), color, metal) * shine * 0.7);
	}
	return result;
}

// Outline of the part on the baffle.
float outline(vec2 p) {
	int kind = int(kinds[index].x);
	vec2 size = areas[index].zw;
	if (kind == PORT || kind == CLOTH) return rounded(p, size, kinds[index].z);
	if (kind == BOX || kind == EDGE) {
		vec2 side = p.x < 0.0 ? corners[index].xw : corners[index].yz;
		return rounded(p, size, p.y < 0.0 ? side.x : side.y);
	}
	if (kind == WAFFLE) return rounded(p, size, 2.0);
	if (kind == GUIDE) return (length(p / size) - 1.0) * size.y;
	return length(p) - size.x;
}

vec4 relief(vec3 view, float pixel) {
	int kind = int(kinds[index].x), material = int(kinds[index].y);
	vec2 size = areas[index].zw;
	float high = highest(), low = -deepest() - 1.0;
	// Walk down through the relief, then close in on the surface.
	float z = high, step_size = (high - low) / 28.0;
	bool inside = false;
	for (int i = 0; i < 29; i++) {
		vec2 q = at - lean * z;
		if (outline(q) < 0.0 && height(q) >= z) { inside = true; break; }
		z -= step_size;
	}
	if (!inside) return vec4(0.0);
	float above = z + step_size;
	for (int i = 0; i < 6; i++) {
		float middle = (z + above) * 0.5;
		vec2 q = at - lean * middle;
		if (outline(q) < 0.0 && height(q) >= middle) z = middle; else above = middle;
	}
	vec2 p = at - lean * z;
	float r = length(p) / size.x, share = kinds[index].z;
	float e = max(0.3, 0.6 * pixel);
	vec2 slope = vec2(height(p + vec2(e, 0.0)) - height(p - vec2(e, 0.0)), height(p + vec2(0.0, e)) - height(p - vec2(0.0, e))) / (2.0 * e);
	vec3 color = shells[index];
	float metal = 0.0, gloss = 0.25;
	vec3 weave = vec3(0.0);
	float printed = 0.0;
	float spin = 0.0;
	if (kind == CONE || kind == COAX) {
		if (r > 0.888) { gloss = 0.4; metal = 0.35; }
		else if (r > 0.745) { color = vec3(0.045, 0.048, 0.052); gloss = 0.3; }
		else if (r > share) {
			color = fills[index]; weave = grain(p, material, r);
			gloss = material == CARBON ? 0.6 : material == PLAIN ? 0.45 : 0.12;
			metal = material == METAL ? 0.85 : 0.0; spin = metal;
		} else {
			color = caps[index]; gloss = 0.45; metal = material == METAL || material == PLAIN ? 0.5 : 0.0;
			if (kind == COAX && r > share * 0.48) { // Petals of the waveguide.
				float petal = cos(atan(p.y, p.x) * 14.0);
				color = mix(fills[index] * 0.55, fills[index] * 1.15, smoothstep(-0.2, 0.4, petal)); metal = 0.6;
			}
		}
		// Bolts in the frame.
		float turn = atan(p.y, p.x) * 6.0 / TAU;
		float around = (fract(turn) - 0.5) * TAU / 6.0;
		vec2 bolt = vec2(cos(around), sin(around)) * r - vec2(0.945, 0.0);
		float head = length(bolt) * size.x;
		if (size.x > 44.0 && head < size.x * 0.026) { color = vec3(0.62, 0.64, 0.66); metal = 1.0; slope += normalize(p) * 0.25 * (head / (size.x * 0.026)); }
	} else if (kind == DOME) {
		if (r < share) { color = caps[index]; gloss = 0.55; metal = material == METAL ? 0.7 : 0.0; }
		else { gloss = 0.35; weave = grain(p, PLAIN, r); }
	} else if (kind == BALL) {
		gloss = 0.6; metal = 0.25;
		if (r < share + 0.12) { color = r < share ? caps[index] : shells[index] * 0.5; metal = 0.7; }
	} else if (kind == PORT) {
		color = z < -4.0 ? vec3(0.012) : shells[index]; gloss = z < -4.0 ? 0.0 : 0.4;
	} else if (kind == GUIDE) {
		if (length(p) < size.y * share) { color = caps[index]; metal = 0.6; vec2 g = fract(p * 0.42) - 0.5; color *= 1.0 - 0.75 * smoothstep(0.30, 0.18, length(g)) * smoothstep(0.7, 1.6, zoom); }
		gloss = 0.4;
	} else if (kind == CLOTH) {
		float fine = smoothstep(0.5, 1.4, zoom);
		vec2 q = p / 1.9, f = fract(q) - 0.5;
		float over = mod(floor(q.x) + floor(q.y), 2.0) * 2.0 - 1.0;
		color = fills[index] * (1.0 + (noise(p * vec2(0.9, 0.05)) - 0.5) * 0.12 + (noise(p * vec2(0.05, 0.9)) - 0.5) * 0.12);
		weave = vec3((over > 0.0 ? vec2(f.x, 0.0) : vec2(0.0, f.y)) * 0.9, over * 0.09 - 0.16 * smoothstep(0.3, 0.5, max(abs(f.x), abs(f.y)))) * fine;
		gloss = 0.05;
	} else if (kind == WAFFLE) {
		color = fills[index] * mix(0.35, 1.0, smoothstep(1.0, 7.5, z));
		weave = vec3(0.0, 0.0, (hash(floor(p * 1.4)) - 0.5) * 0.2 * smoothstep(0.5, 1.2, zoom));
		gloss = 0.08;
	}
	if (kind == CLOTH || kind == WAFFLE) {
		vec2 share_of = (areas[index].xy + at) / device_size;
		vec3 print = textureLod(picture, picture_area.xy + share_of * picture_area.zw, max(0.0, log2(1.0 / zoom))).rgb;
		float lettered = smoothstep(0.30, 0.42, min(print.r, min(print.g, print.b)) - (kind == CLOTH ? 0.22 : 0.16)) * step(size.y * 0.75, at.y) * step(abs(at.x), 60.0);
		color = mix(color, vec3(0.90, 0.85, 0.72), lettered); weave *= 1.0 - lettered; slope *= 1.0 - lettered; printed = lettered;
	}
	weave *= texture_detail;
	color *= 1.0 + weave.z;
	vec3 n = normalize(vec3(-slope - weave.xy, 1.0));
	// Light has to come over the rim to reach the bottom.
	vec3 toward = normalize(vec3(-cast * 1.1, 1.0));
	float open = 1.0, reach = (high - low) * 0.75 / 12.0;
	for (int i = 1; i <= 12; i++) {
		float walked = reach * (float(i) - 0.4);
		vec3 q = vec3(p, z + 0.2) + toward * walked;
		if (outline(q.xy) < 0.0) open = min(open, clamp(0.5 + (q.z - height(q.xy)) * 3.0 / walked, 0.0, 1.0));
	}
	float sunk = clamp(-z / max(deepest(), 1.0), 0.0, 1.0);
	open = mix(open, 1.0, max(0.12, printed));
	float mirror = reflected(n, view);
	if (spin > 0.0) {
		float ray = atan(p.y, p.x) + lean.x * 2.2 + 0.75;
		mirror = mix(mirror, 0.42 + 0.62 * pow(abs(cos(ray)), 5.0) + 0.3 * pow(abs(cos(ray + 1.25)), 9.0), 0.75);
	}
	vec3 lit = shaded(color, n, view, metal, gloss, open, mirror) * (1.0 - 0.38 * sunk);
	return vec4(lit, clamp(-outline(at - lean * max(z, 0.0)) / pixel + 0.5, 0.0, 1.0));
}

// Outline of the body behind the front panel, which can be a little smaller.
float body_outline(vec2 p, float d) {
	vec4 shape = shapes[index];
	if (d < shape.x || shape.y == 0.0) return outline(p);
	vec2 side = p.x < 0.0 ? corners[index].xw : corners[index].yz;
	return rounded(p, areas[index].zw - shape.y, max((p.y < 0.0 ? side.x : side.y) - shape.y, 2.0));
}

// A line of some half width around zero, softened by the size of a pixel.
float mark(float x, float half_width, float soft) {
	return clamp((half_width - abs(x)) / soft + 0.5, 0.0, 1.0) * min(1.0, half_width * 2.0 / soft);
}

float repeated(float x, float period) {
	return (fract(x / period + 0.5) - 0.5) * period;
}

// Head of a screw: 1 inside it, and in "y" the slot.
vec2 screw(vec2 q, vec2 soft) {
	float r = length(q), blur = max(soft.x, soft.y);
	return vec2(clamp((4.2 - r) / blur + 0.5, 0.0, 1.0), mark(q.x + q.y, 0.9, blur) * step(r, 3.6));
}

// What is cut or fixed on a face of the body. "q" is measured from its middle, the second axis into the room,
// "size" is half the face. x: how dark the cut is, y: light on its edge, z: bare metal.
vec3 fittings(int style, vec2 q, vec2 size, vec2 soft, bool top) {
	vec3 result = vec3(0.0);
	if (style == SLOTS) {
		float period = top ? 11.0 : 9.0;
		float group = top ? max(abs(abs(q.x) - size.x * 0.46) - size.x * 0.32, 0.0) : max(abs(q.x) - size.x * 0.62, 0.0);
		float x = top ? repeated(q.x, period) : repeated(q.x, period);
		float inside = step(group, 0.0) * mark(q.y, size.y * 0.55, soft.y);
		result.x = mark(x, period * 0.24, soft.x) * inside;
		result.y = mark(x - period * 0.34, period * 0.09, soft.x) * inside;
	} else if (style == MESH) {
		vec2 cell = vec2(9.0, 17.0);
		float row = floor(q.y / cell.y + 0.5);
		vec2 h = vec2(repeated(q.x + row * cell.x * 0.5, cell.x), repeated(q.y, cell.y));
		float inside = step(abs(q.x), size.x * 0.82) * step(abs(q.y), size.y * 0.72);
		result.x = mark(h.x, 2.8, soft.x) * mark(h.y, 5.5, soft.y) * inside;
		result.y = mark(h.x - 3.4, 0.7, soft.x) * mark(h.y, 5.5, soft.y) * inside;
	} else if (style == FINS) {
		float period = top ? 13.0 : 15.0;
		float x = top ? q.x : q.y;
		float inside = top ? step(abs(q.x), size.x * 0.86) * mark(q.y, size.y * 0.84, soft.y) : mark(q.y, size.y * 0.86, soft.y) * step(abs(q.x), size.x * 0.94);
		float blur = top ? soft.x : soft.y;
		result.x = mark(repeated(x, period), period * 0.29, blur) * inside * 0.9;
		result.y = mark(repeated(x - period * 0.38, period), period * 0.09, blur) * inside * 1.3;
	} else if (style == HANDLE) {
		vec2 middle = top ? q : q + vec2(size.x * 0.42, 0.0);
		float d = rounded(middle, top ? vec2(60.0, 12.0) : vec2(13.0, 34.0), 11.0);
		float blur = max(soft.x, soft.y * 0.5);
		result.x = clamp(-d / blur + 0.5, 0.0, 1.0) * 0.9;
		result.y = mark(d - 2.0, 1.2, blur);
	} else if (style == LAYERS) {
		result.x = 0.5 * max(mark(q.y + size.y * 0.3, 1.6, soft.y), mark(q.y - size.y * 0.3, 1.6, soft.y));
		result.y = 0.6 * max(mark(q.y + size.y * 0.3 - 3.0, 1.4, soft.y), mark(q.y - size.y * 0.3 - 3.0, 1.4, soft.y));
	} else if (style == SEAM) {
		float x = top ? q.y - size.y * 0.55 : q.y - size.y * 0.55;
		result.x = 0.75 * mark(x, 1.4, soft.y);
		result.y = 0.5 * mark(x - 3.0, 1.2, soft.y);
	}
	if (style == SCREWS || style == SLOTS || style == MESH) { // Sheet folded over the body and held by screws.
		vec2 corner = abs(q) - (size - vec2(13.0, 15.0));
		vec2 head = screw(corner, soft);
		if (style == SCREWS && top) {
			vec2 middle = screw(vec2(abs(q.x), abs(q.y) - size.y + 15.0), soft);
			head = max(head, middle);
		}
		result.z = head.x;
		result.x = max(result.x * (1.0 - head.x), head.y * 0.7);
		result.x = max(result.x, 0.45 * mark(abs(q.x) - size.x + 3.0, 0.7, soft.x));
	}
	return result;
}

// Row of cases of different heights: whatever the picture shows goes back into the room.
vec4 row(vec3 view, float pixel) {
	float back = deepest();
	for (int i = 0; i < 40; i++) {
		float d = back * float(i) / 39.0;
		vec2 p = areas[index].xy + at + lean * d, share_of = p / device_size;
		if (any(lessThan(share_of, vec2(0.0))) || any(greaterThan(share_of, vec2(1.0)))) continue;
		vec4 print = textureLod(picture, picture_area.xy + share_of * picture_area.zw, 0.0);
		if (print.a > 0.55) {
			vec2 e = vec2(1.5, 0.0) / device_size.x;
			float beside = textureLod(picture, picture_area.xy + (share_of - e) * picture_area.zw, 0.0).a;
			vec3 n = beside > 0.5 ? vec3(0.0, -1.0, 0.0) : vec3(-1.0, 0.0, 0.0);
			print = textureLod(picture, picture_area.xy + (share_of + vec2(4.5, 6.0) / device_size) * picture_area.zw, 1.0); // Inside its dark outline.
			vec3 lit = shaded(mix(print.rgb, vec3(0.55, 0.58, 0.6), 0.35), n, view, 0.0, 0.6, 1.0, 0.5);
			return vec4(lit * mix(1.0, 0.6, d / back), 1.0);
		}
	}
	return vec4(0.0);
}

// Body behind the front: its panel, then a case with its own material and fittings on the top and sides.
vec4 sides(vec3 view, float pixel) {
	int material = int(kinds[index].y);
	vec4 shape = shapes[index];
	float back = deepest(), d = 0.0, near = 1e5, slope = max(length(lean), 0.05);
	for (int i = 0; i < 40; i++) {
		float gap = body_outline(at + lean * d, d);
		near = min(near, gap);
		if (gap < 0.02 || d >= back) break;
		float next = d + max(gap / slope, 0.3);
		d = d < shape.x && next > shape.x ? shape.x + 0.01 : min(back, next);
	}
	if (near > pixel) return vec4(0.0);
	vec2 p = at + lean * min(d, back);
	vec2 e = vec2(0.2, 0.0);
	vec3 n = normalize(vec3(body_outline(p + e.xy, d) - body_outline(p - e.xy, d), body_outline(p + e.yx, d) - body_outline(p - e.yx, d), 0.02));
	bool top = abs(n.y) > abs(n.x), panel = d < shape.x;
	vec2 half_size = areas[index].zw - (panel ? 0.0 : shape.y);
	vec3 color = panel ? shells[index] : fills[index];
	float gloss = material == LACQUER ? 0.5 : 0.15, metal = 0.0, cut = 0.0;
	bool cheek = kinds[index].z > 0.0 && half_size.x - abs(p.x) < kinds[index].z;
	if (cheek) { material = WOOD; color = caps[index]; panel = false; }
	// Pixels are longer on faces that go into the room.
	vec2 soft = vec2(pixel, pixel / max(top ? abs(lean.y) : abs(lean.x), 0.05));
	if (material == WOOD && !panel) {
		float across = top ? p.x : p.y;
		float ring = noise(vec2(d * 0.05 + noise(vec2(d * 0.02, across * 0.012)) * 4.0, across * 0.016));
		float fibre = noise(vec2(d * 0.55, across * 0.05));
		if (top) { ring = noise(vec2(across * 0.012, d * 0.11 + noise(vec2(across * 0.006, d * 0.03)) * 3.0)); fibre = noise(vec2(across * 0.09, d * 0.9)); }
		color *= 0.78 + 0.34 * ring + 0.26 * fibre * texture_detail;
		gloss = 0.3;
	} else if (material == METAL && !panel) {
		metal = 0.35; gloss = 0.35;
		color *= 0.97 + 0.08 * texture_detail * noise(vec2((top ? p.x : p.y) * 0.03, d * 1.4));
	} else if (material == PLAIN && !panel && texture_detail > 0.5) {
		color *= 0.95 + 0.10 * noise(vec2((top ? p.x : p.y) * 1.1, d * 0.8)) * smoothstep(0.5, 1.2, zoom);
	}
	float glass = 0.0, lit_edge = 0.0;
	if (!panel) {
		float length_in = back - shape.x;
		vec2 q = vec2(top ? p.x : p.y, d - shape.x - length_in * 0.5), size = vec2(top ? half_size.x : half_size.y, length_in * 0.5);
		int style = int(top ? shape.z : shape.w);
		if (top && kinds[index].z > 0.0) size.x -= kinds[index].z;
		if (style == GLASS) {
			glass = mark(q.x, size.x * 0.9, soft.x) * mark(q.y, size.y * 0.78, soft.y);
		} else if (!cheek && style != BARE) {
			vec3 fitted = fittings(style, q, size, soft, top);
			cut = fitted.x;
			lit_edge = fitted.y;
			color = mix(color, vec3(0.62, 0.64, 0.65), fitted.z);
			metal = mix(metal, 0.9, fitted.z);
		}
		if (kinds[index].z > 0.0 && top) cut = max(cut, 0.8 * mark(half_size.x - abs(p.x) - kinds[index].z, 0.9, soft.x)); // Joint of the cheek.
		// The far edge and the step behind the panel.
		n = normalize(n + vec3(0.0, 0.0, -0.9 * smoothstep(back - 4.0, back, d)));
		if (shape.y == 0.0 && shape.x > 0.0) cut = max(cut, 0.8 * mark(d - shape.x, 1.3, soft.y));
	} else {
		metal = material == METAL ? 0.5 : 0.0;
		gloss = max(gloss, 0.35);
		n = normalize(n + vec3(0.0, 0.0, 0.9 * smoothstep(3.0, 0.0, d) - 0.7 * smoothstep(shape.x - 3.0, shape.x, d)));
	}
	if (glass > 0.0) {
		color = mix(color, vec3(0.018, 0.026, 0.026), glass);
		gloss = mix(gloss, 0.9, glass);
		metal *= 1.0 - glass;
	}
	// What stands on the cabinet or beside it keeps the light away.
	vec3 q = vec3(p + areas[index].xy + n.xy * 0.4, d);
	float open = reached(q, q + vec3(-cast.x * 700.0 - 200.0, -900.0, -700.0), 260.0);
	if (!panel && shape.y > 0.0) open *= mix(0.45, 1.0, smoothstep(0.0, 4.0 + shape.y * 2.0, d - shape.x));
	vec3 lit = shaded(color, n, view, metal, gloss, open, reflected(n, view));
	if (glass > 0.0) lit += ambient * glass * 0.22 * smoothstep(0.10, 0.0, abs(fract((p.x + d * 0.9) / 330.0) - 0.5) - 0.10) * open;
	lit *= 1.22 * (1.0 - 0.86 * cut) * mix(1.0, 0.7, smoothstep(0.0, back, d)) * openness(q);
	lit += ambient * lit_edge * (0.05 + color * 0.35) * open;
	return vec4(lit, clamp(1.0 - near / pixel, 0.0, 1.0));
}

// Rounded edge of the front, and the material of the baffle, over the picture.
vec4 edge(float pixel) {
	int material = int(kinds[index].y);
	float d = outline(at);
	if (d > 0.0) return vec4(0.0);
	vec2 e = vec2(0.3, 0.0);
	vec2 out_ward = normalize(vec2(outline(at + e.xy) - outline(at - e.xy), outline(at + e.yx) - outline(at - e.yx)) + 1e-5);
	float roll = smoothstep(-5.0, 0.0, d);
	float light = dot(out_ward, normalize(vec2(-0.42, -0.9))) * roll;
	float tone = light * (light > 0.0 ? 0.42 : 0.6) + grain(at, material, 1.0).z * 0.45;
	return vec4(tone > 0.0 ? vec3(1.0, 0.97, 0.92) * ambient : vec3(0.0), min(abs(tone), 0.6) * clamp(-d / pixel, 0.0, 1.0));
}

void fragment() {
	vec4 modulation = COLOR;
	vec3 view = normalize(vec3(-lean, 1.0));
	float pixel = 1.0 / zoom;
	int kind = int(kinds[index].x);
	vec4 seen = kind == BOX ? int(kinds[index].y) == ROW ? row(view, pixel) : sides(view, pixel) : kind == EDGE ? edge(pixel) : relief(view, pixel);
	if (kind < BOX || kind == COAX) {
		// Raised parts darken the baffle beside them.
		float lift = kind == BALL ? 6.0 : kind == CLOTH || kind == WAFFLE ? 4.0 : 2.4;
		float d = outline(at - cast * lift * 1.6);
		float dark = 0.5 * smoothstep(lift * 1.8, -lift, d);
		seen = vec4(seen.a + dark > 0.0 ? seen.rgb * seen.a / max(seen.a + dark * (1.0 - seen.a), 0.001) : vec3(0.0), seen.a + dark * (1.0 - seen.a));
	}
	COLOR = seen * modulation;
}
