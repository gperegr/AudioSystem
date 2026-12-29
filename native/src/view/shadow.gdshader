shader_type canvas_item;
render_mode unshaded;
// Soft shadow of a device on the wall behind it.
uniform vec4 region;
uniform float spread = 26.0; // Texels.
uniform float strength = 0.5;

void fragment() {
	float total = 0.0;
	for (int i = 0; i < 20; i++) {
		float angle = float(i) * 2.399963, radius = sqrt((float(i) + 0.5) / 20.0) * spread;
		vec2 at = UV + vec2(cos(angle), sin(angle)) * radius * TEXTURE_PIXEL_SIZE;
		vec2 inside = step(region.xy, at) * step(at, region.xy + region.zw);
		total += textureLod(TEXTURE, at, 2.0).a * inside.x * inside.y;
	}
	COLOR = vec4(0.0, 0.0, 0.0, total / 20.0 * strength);
}
