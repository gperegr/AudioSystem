shader_type canvas_item;
render_mode unshaded;
// Headphones on their stand, modelled as solids. Each pixel follows a ray through distances to the parts.
// The two sides are the same solid mirrored, except for the lights and the view.
#include "res://src/view/lights.gdshaderinc"

const int STAND = 0, BAND = 1, STRAP = 2, PAD = 3, SHELL = 4, METAL = 5, CABLE = 6, CLOTH = 7;
const int LEATHER = 0, WOOD = 1, STEEL = 2, CARBON = 3, PLASTIC = 4;
const float NEAR = 62.0, FAR = -62.0;

uniform int band_form = 0; // 0 one padded band, 1 rods and a strap, 2 wide band and a strap, 3 wooden arch.
uniform int band_skin = 0;
uniform int shell_skin = 4;
uniform bool wired = true;
uniform bool vented = false; // Slots around the open cups.
uniform vec3 band_color = vec3(0.09, 0.10, 0.11);
uniform vec3 strap_color = vec3(0.16, 0.18, 0.19);
uniform vec3 pad_color = vec3(0.13, 0.15, 0.16);
uniform vec3 shell_color = vec3(0.24, 0.27, 0.28);
uniform vec2 cast = vec2(0.0, 0.35);

varying flat vec2 lean;
varying flat float zoom;
varying vec2 at;
varying vec2 place;

void vertex() {
	at = VERTEX;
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

float block(vec3 p, vec3 size, float radius) {
	vec3 d = abs(p) - size + radius;
	return min(max(d.x, max(d.y, d.z)), 0.0) + length(max(d, 0.0)) - radius;
}

float strip(float across, float z, float thick, float deep, float radius) {
	vec2 d = abs(vec2(across, z)) - vec2(thick, deep) + radius;
	return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius;
}

float capsule(vec3 p, vec3 a, vec3 b, float radius) {
	float h = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	return length(p - mix(a, b, h)) - radius;
}

float oval(vec2 p, vec2 radii) {
	float outer = length(p / radii), inner = length(p / (radii * radii));
	return inner < 1e-4 ? -min(radii.x, radii.y) : outer * (outer - 1.0) / inner;
}

// Arch of a band, closed below its ends.
float arch(vec3 p, vec2 middle, vec2 radii, float thick, float deep, float low) {
	float d = strip(oval(p.xy - middle, radii), p.z, thick, deep, min(thick, deep) * 0.8);
	return max(d, p.y - low);
}

float join(float a, float b, float smoothness) {
	float h = clamp(0.5 + 0.5 * (b - a) / smoothness, 0.0, 1.0);
	return mix(b, a, h) - smoothness * h * (1.0 - h);
}

// Place inside a cup: across, up and out of the pad.
vec3 in_cup(vec3 p) {
	bool round_cup = band_form == 3;
	vec3 c = round_cup ? vec3(79.0, 236.0, 0.0) : vec3(100.0, 237.0, 0.0);
	float tilt = round_cup ? 0.0 : 0.19, face = 0.56;
	vec3 up = vec3(sin(tilt), -cos(tilt), 0.0);
	vec3 out_ward = vec3(-cos(tilt) * sqrt(1.0 - face * face), -sin(tilt) * sqrt(1.0 - face * face), face);
	vec3 across = cross(up, out_ward);
	p -= c;
	return vec3(dot(p, across), dot(p, up), dot(p, out_ward));
}

// Distance to the nearest part and which one it is. x is mirrored around the post.
vec2 solid(vec3 p) {
	vec3 whole = vec3(p.x - 175.0, p.y, p.z);
	vec3 q = vec3(abs(whole.x), whole.y, whole.z);
	// Stand.
	float stand = block(whole - vec3(0.0, 390.5, -8.0), vec3(147.0, 13.0, 33.0), 4.0);
	stand = min(stand, block(whole - vec3(0.0, 222.0, -10.0), vec3(18.0, 160.0, 11.0), 5.0));
	float cradle = max(length(vec2(whole.x * 0.62, whole.y - 76.0)) - 28.0, abs(whole.z + 6.0) - 24.0);
	stand = min(stand, max(cradle, whole.y - 69.0));
	vec2 best = vec2(stand, float(STAND));
	// Band.
	float band, strap = 1e5, rods = 1e5;
	if (band_form == 0) {
		band = arch(q, vec2(0.0, 172.0), vec2(130.0, 143.0), 7.5 - 2.5 * smoothstep(60.0, 170.0, q.y), 18.0, 172.0);
		strap = arch(q, vec2(0.0, 170.0), vec2(120.0, 131.0), 6.5 - 2.0 * smoothstep(60.0, 160.0, q.y), 14.5, 158.0);
	} else if (band_form == 1) {
		vec3 r = vec3(q.xy, abs(q.z) - 11.0);
		band = max(length(vec2(oval(r.xy - vec2(0.0, 172.0), vec2(136.0, 151.0)), r.z)) - 3.1, q.y - 176.0);
		strap = arch(q, vec2(0.0, 166.0), vec2(121.0, 108.0), 3.6, 20.0, 158.0);
	} else if (band_form == 2) {
		band = arch(q, vec2(0.0, 172.0), vec2(131.0, 146.0), 6.0, 17.0, 172.0);
		strap = arch(q, vec2(0.0, 168.0), vec2(118.0, 112.0), 3.8, 19.0, 162.0);
	} else {
		float line = q.y < 190.0 ? oval(q.xy - vec2(0.0, 190.0), vec2(137.0, 165.0)) : (q.x - 137.0 + (q.y - 190.0) * 0.07);
		band = max(strip(line, q.z, 6.0, 19.0, 2.4), q.y - 284.0);
		band = max(band, -block(vec3(line, q.y - 218.0, q.z), vec3(20.0, 58.0, 5.0), 4.0));
		strap = arch(q, vec2(0.0, 184.0), vec2(126.0, 146.0), 4.5, 15.0, 68.0);
	}
	if (band < best.x) best = vec2(band, float(BAND));
	if (strap < best.x) best = vec2(strap, float(STRAP));
	// Cups: shell behind, padded ring in front.
	vec3 c = in_cup(q);
	bool round_cup = band_form == 3;
	vec2 radii = round_cup ? vec2(50.0, 62.0) : vec2(47.0, 60.0);
	float reach = length(c) - 82.0;
	if (reach > 8.0) {
		if (reach < best.x) best = vec2(reach, float(PAD));
	} else {
		float ring = oval(c.xy, radii - 16.0);
		vec2 squash = vec2(ring, (c.z - 9.0) * 1.12);
		float crease = 0.35 * sin(atan(c.y, c.x) * 26.0) * smoothstep(4.0, 16.0, ring);
		float pad = (length(max(abs(squash) - vec2(4.0, 3.0), 0.0)) - 12.0 + crease) * 0.9;
		float cloth = max(oval(c.xy, radii - 14.0), abs(c.z + 1.5) - 2.0);
		float shell;
		if (round_cup) {
			float ribs = 1.1 * sin(c.z * 1.15);
			shell = max(oval(c.xy, radii - 7.0 + ribs), abs(c.z + 17.0) - 15.0) - 1.5;
		} else {
			float bowl = (length(vec3(c.xy / (radii + 1.0), min(c.z + 6.0, 0.0) / 32.0)) - 1.0) * 27.0;
			shell = max(bowl, c.z + 6.0) * 0.85;
			if (vented) {
				float slot = abs(fract(atan(c.y, c.x) * 34.0 / TAU) - 0.5);
				shell += 1.5 * smoothstep(0.34, 0.2, slot) * smoothstep(4.0, 0.0, abs(c.z + 14.0) - 4.0);
			}
		}
		if (pad < best.x) best = vec2(pad, float(PAD));
		if (cloth < best.x) best = vec2(cloth, float(CLOTH));
		if (shell < best.x) best = vec2(shell, float(SHELL));
	}
	// Forks between the band and the cups.
	float fork = round_cup ? min(capsule(q, vec3(139.0, 235.0, 0.0), vec3(96.0, 236.0, -16.0), 3.2), length(q - vec3(139.0, 235.0, 5.0)) - 7.5)
		: min(capsule(q, vec3(131.0, 160.0, 0.0), vec3(136.0, 196.0, -8.0), 3.0), capsule(q, vec3(136.0, 196.0, -8.0), vec3(132.0, 232.0, -20.0), 3.6));
	if (fork < best.x) best = vec2(fork, float(METAL));
	if (wired) {
		// Two leads meet in a sleeve above the socket.
		vec3 a = vec3(74.0, 297.0, 4.0), b = vec3(70.0, 330.0, 10.0), e = vec3(0.0, 346.0, 24.0);
		float cable = 1e5;
		vec3 last = a;
		float around = block(q - vec3(37.0, 324.0, 14.0), vec3(42.0, 38.0, 16.0), 1.0);
		if (around < 16.0) {
			for (int i = 1; i <= 7; i++) {
				float t = float(i) / 7.0;
				vec3 next = mix(mix(a, b, t), mix(b, e, t), t);
				cable = min(cable, capsule(q, last, next, 1.7));
				last = next;
			}
			float sleeve = max(length(vec2(q.x, q.z - 20.0)) - 5.0, abs(q.y - 352.0) - 8.0);
			if (sleeve < best.x) best = vec2(sleeve, float(METAL));
		} else {
			cable = around;
		}
		if (cable < best.x) best = vec2(cable, float(CABLE));
	}
	return best;
}

vec3 normal_at(vec3 p) {
	vec2 e = vec2(0.35, -0.35);
	return normalize(e.xyy * solid(p + e.xyy).x + e.yyx * solid(p + e.yyx).x + e.yxy * solid(p + e.yxy).x + e.xxx * solid(p + e.xxx).x);
}

float reflected(vec3 n, vec3 view) {
	vec3 r = reflect(-view, n);
	return 0.34 + 0.75 * smoothstep(-0.05, 0.75, -r.y) - 0.24 * smoothstep(0.0, 0.7, r.y) + 0.38 * smoothstep(0.3, 0.5, -r.y) * smoothstep(0.85, 0.65, -r.y) + 0.45 * smoothstep(0.55, 1.0, r.z);
}

vec3 wood(vec3 color, vec2 q) {
	if (texture_detail < 0.5) return color * 0.95;
	float wave = noise(vec2(q.x * 0.012, q.y * 0.10)) * 3.0;
	float ring = 0.5 + 0.5 * sin((q.y * 0.32 + wave) * 2.4);
	return color * (0.84 + 0.22 * ring + (noise(q * vec2(0.06, 2.2)) - 0.5) * 0.24);
}

void fragment() {
	vec4 modulation = COLOR;
	vec3 view = normalize(vec3(-lean, 1.0));
	float pixel = 1.0 / zoom, nearest = 1e5;
	vec3 p = vec3(at - lean * NEAR, NEAR), closest = p;
	bool hit = false;
	for (int i = 0; i < 64; i++) {
		float d = solid(p).x;
		if (d < nearest) { nearest = d; closest = p; }
		if (d < 0.06) { hit = true; break; }
		if (p.z < FAR) break;
		p -= view * d * 0.92;
	}
	float cover = hit ? 1.0 : clamp(1.0 - nearest / pixel, 0.0, 1.0);
	if (cover <= 0.0) discard;
	p = closest;
	int part = int(solid(p).y + 0.5);
	vec3 n = normal_at(p);
	vec3 q = vec3(abs(p.x - 175.0), p.y, p.z);
	float fine = smoothstep(0.6, 1.5, zoom);
	vec3 color = vec3(0.5);
	float metal = 0.0, gloss = 0.3;
	bool cap = part == BAND && (band_form == 0 || band_form == 2) && p.y > 157.0; // Metal ends of the band.
	int skin = cap ? STEEL : part == BAND ? band_skin : part == SHELL ? shell_skin : part == STAND ? WOOD : part == METAL ? STEEL : part == STRAP || part == PAD ? LEATHER : PLASTIC;
	if (part == STAND) {
		bool post = q.x < 19.0 && p.y > 69.0 && p.y < 377.0;
		color = wood(vec3(0.60, 0.42, 0.26) * (p.y > 370.0 ? 0.82 : 1.0), post ? vec2(p.y, p.x + p.z) : abs(n.y) > 0.6 ? p.xz : p.xy);
		gloss = 0.3;
	} else if (part == BAND) {
		color = cap ? vec3(0.42, 0.44, 0.46) * smoothstep(0.0, 1.2, abs(p.y - 158.2)) : band_color;
	} else if (part == STRAP) {
		color = strap_color;
	} else if (part == PAD) {
		color = pad_color; gloss = 0.22;
	} else if (part == SHELL) {
		color = shell_color; gloss = 0.5;
	} else if (part == METAL) {
		color = vec3(0.70, 0.72, 0.74);
		if (q.x > 125.0 && p.y < 200.0) color *= 1.0 - 0.5 * smoothstep(0.32, 0.42, abs(fract(p.y / 4.5) - 0.5)) * fine; // Steps of the adjustment.
	} else if (part == CABLE) {
		color = vec3(0.05, 0.055, 0.06); gloss = 0.5;
	} else {
		color = vec3(0.045, 0.05, 0.055); gloss = 0.05;
		vec2 weave = fract(in_cup(q).xy * 0.6) - 0.5;
		color *= 1.0 - 0.6 * smoothstep(0.35, 0.2, length(weave)) * fine;
	}
	if (skin == WOOD && part != STAND) {
		color = wood(color, part == BAND ? vec2(atan(p.y - 190.0, p.x - 175.0) * 140.0, p.z * 1.4 + length(p.xy - vec2(175.0, 190.0)) * 0.5) : in_cup(q).yx);
		gloss = 0.5;
	} else if (skin == LEATHER) {
		vec2 g = part == PAD ? in_cup(q).xy * 0.9 : vec2(atan(p.y - 172.0, p.x - 175.0) * 130.0, p.z);
		float e = 0.6;
		vec2 slope = vec2(noise(g + vec2(e, 0.0)) - noise(g - vec2(e, 0.0)), noise(g + vec2(0.0, e)) - noise(g - vec2(0.0, e)));
		n = normalize(n + vec3(slope * 0.28 * fine, 0.0));
		// Seams.
		if (part != PAD) {
			float seam = smoothstep(0.7, 0.3, abs(abs(p.z) - (part == BAND ? 14.5 : 11.5))) * step(0.42, fract(g.x / 5.0));
			color = mix(color, color * 1.6 + 0.12, seam * smoothstep(0.35, 0.8, zoom));
		} else {
			float seam = abs(oval(in_cup(q).xy, vec2(38.0, 51.0)));
			color *= 1.0 - 0.35 * smoothstep(0.9, 0.3, seam);
		}
	} else if (skin == STEEL) {
		metal = 1.0;
	} else if (skin == CARBON) {
		vec2 g = vec2(atan(p.y - 172.0, p.x - 175.0) * 130.0, p.z + length(p.xy - vec2(175.0, 172.0))) / 4.2;
		color *= 1.0 + 0.55 * (mod(floor(g.x) + floor(g.y), 2.0) - 0.5) * smoothstep(0.3, 0.8, zoom);
		gloss = 0.6;
	} else if (part == SHELL) {
		// A bright line where the shell meets the pad.
		float rim = smoothstep(1.4, 0.5, abs(in_cup(q).z + 8.0));
		color = mix(color, vec3(0.62, 0.65, 0.67), rim * 0.8); metal = rim * 0.8;
	}
	// Shadow of the other parts and closeness to them.
	vec3 toward_key = normalize(vec3(-0.34 - cast.x * 0.5, -0.72, 0.85));
	float open = 1.0, walked = 2.0;
	for (int i = 0; i < 18; i++) {
		float d = solid(p + n * 1.2 + toward_key * walked).x;
		open = min(open, clamp(0.35 + d * 5.0 / walked, 0.0, 1.0));
		walked += clamp(d, 1.6, 12.0);
		if (open <= 0.0 || walked > 90.0) break;
	}
	float air = clamp(0.5 + solid(p + n * 5.0).x / 10.0, 0.0, 1.0) * clamp(0.4 + solid(p + n * 14.0).x / 23.0, 0.0, 1.0);
	float facing = max(dot(n, toward_key), 0.0) * open;
	float polish = pow(max(dot(n, normalize(toward_key + view)), 0.0), mix(10.0, 60.0, gloss)) * open;
	float shade = (0.36 + 0.16 * n.z - 0.16 * n.y) * mix(0.35, 1.0, air) + 0.66 * facing;
	vec3 result = ambient * mix(color * shade + vec3(polish * gloss * 0.45), color * reflected(n, view) * mix(0.4, 1.0, air), metal);
	for (int i = 0; i < light_count; i++) {
		float weight = weight_of(i, place) * mix(0.35, 1.0, open) * mix(0.5, 1.0, air);
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 330.0));
		float shine = pow(max(dot(n, normalize(toward + view)), 0.0), mix(12.0, 50.0, max(gloss, metal * 0.6)));
		result += light_colors[i].rgb * weight * (color * max(dot(n, toward), 0.0) * mix(0.95, 0.7, metal) + mix(vec3(gloss), color, metal) * shine * 0.6);
	}
	COLOR = vec4(result, cover) * modulation;
}
