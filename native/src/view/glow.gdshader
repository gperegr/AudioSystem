shader_type canvas_item;
// Soft coloured outline that follows the silhouette of a device.
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 region; // Atlas area in texture coordinates: position and size.
uniform float spread = 5.0; // Texels at the atlas scale.

void fragment() {
	float amount = 0.0;
	for (int i = 0; i < 24; i++) {
		float angle = float(i) * 0.785398 + float(i / 8) * 0.26;
		float ring = float(i / 8 + 1) / 3.0;
		vec2 at = UV + vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE * spread * ring;
		vec2 inside = step(region.xy, at) * step(at, region.xy + region.zw);
		amount += texture(TEXTURE, at).a * inside.x * inside.y * (1.2 - ring);
	}
	COLOR = vec4(tint.rgb, clamp(amount / 9.0, 0.0, 1.0) * tint.a);
}
