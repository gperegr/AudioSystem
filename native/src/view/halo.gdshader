shader_type canvas_item;
render_mode unshaded, blend_add;
// Light spilled by displays, lamps and valves: the blurred difference between "on" and "off".
uniform vec4 region; // Atlas area of the "on" picture.
uniform vec2 off_shift = vec2(0.0);
uniform float amount = 1.0;

void fragment() {
	vec3 total = vec3(0.0);
	for (int i = 0; i < 20; i++) {
		float angle = float(i) * 2.399963, radius = sqrt((float(i) + 0.5) / 20.0) * 46.0;
		vec2 at = UV + vec2(cos(angle), sin(angle)) * radius * TEXTURE_PIXEL_SIZE;
		if (all(greaterThan(at, region.xy)) && all(lessThan(at, region.xy + region.zw))) {
			vec4 on = textureLod(TEXTURE, at, 3.0), off = textureLod(TEXTURE, at + off_shift, 3.0);
			total += max(on.rgb * on.a - off.rgb * off.a - 0.08, 0.0) * (1.0 - radius / 60.0);
		}
	}
	// The glass itself is already bright: only its surroundings receive the light.
	float own = smoothstep(0.03, 0.2, distance(textureLod(TEXTURE, UV, 2.0).rgb, textureLod(TEXTURE, UV + off_shift, 2.0).rgb));
	vec2 border = min(UV - region.xy, region.xy + region.zw - UV) / TEXTURE_PIXEL_SIZE;
	total *= smoothstep(0.0, 16.0, min(border.x, border.y));
	COLOR = vec4(total / 20.0 * amount * (1.0 - 0.93 * own), 1.0);
}
