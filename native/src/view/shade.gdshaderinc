// Shadows of boxes: gaps close to them get less light from the room, and lamps cast soft shadows past them.
const int MAX_SOLIDS = 24;

uniform int solid_count = 0;
uniform vec4 solids[MAX_SOLIDS]; // Corner and size, in units of the device.
uniform vec2 solid_depths[MAX_SOLIDS]; // Front and back.

// Share of the light of the room that reaches a point.
float openness(vec3 p) {
	float open = 1.0;
	for (int i = 0; i < solid_count; i++) {
		vec3 low = vec3(solids[i].xy, solid_depths[i].x), size = vec3(solids[i].zw, solid_depths[i].y - solid_depths[i].x);
		float gap = length(max(abs(p - low - size * 0.5) - size * 0.5, 0.0));
		float reach = clamp(min(size.x, min(max(size.y, 40.0), size.z)), 8.0, 90.0);
		open *= 1.0 - 0.72 * reach * reach / (reach * reach + 7.0 * gap * gap);
	}
	return open;
}

// Share of a round light seen from a point past the boxes.
float reached(vec3 p, vec3 light, float radius) {
	vec3 ray = light - p;
	vec3 safe = mix(ray, vec3(1e-3), lessThan(abs(ray), vec3(1e-3)));
	vec3 along = ray * ray / dot(ray, ray);
	float seen = 1.0;
	for (int i = 0; i < solid_count; i++) {
		vec3 low = vec3(solids[i].xy, solid_depths[i].x), high = low + vec3(solids[i].zw, solid_depths[i].y - solid_depths[i].x);
		vec3 a = (low - p) / safe, b = (high - p) / safe;
		vec3 enter = min(a, b), leave = max(a, b);
		float from = max(max(enter.x, enter.y), max(enter.z, 0.0)), to = min(min(leave.x, leave.y), min(leave.z, 1.0));
		float t = clamp((from + to) * 0.5, 0.0, 1.0);
		vec3 at_box = p + ray * t;
		float blur = radius * t + 0.8;
		vec3 covered = clamp((min(at_box + blur, high) - max(at_box - blur, low)) / (2.0 * blur), 0.0, 1.0);
		covered = mix(covered, vec3(1.0), along * step(0.001, covered));
		seen *= 1.0 - covered.x * covered.y * covered.z;
	}
	return seen;
}
