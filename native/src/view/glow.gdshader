shader_type canvas_item;
// Soft coloured outline that follows the silhouette of a device.
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 region; // Atlas area in texture coordinates: position and size.
uniform float spread = 5.0; // Texels at the atlas scale.

float inside(sampler2D image, vec2 uv, vec2 texel) {
	vec2 low = step(region.xy, uv), high = step(uv, region.xy + region.zw);
	return texture(image, uv).a * low.x * low.y * high.x * high.y;
}

void fragment() {
	float amount = 0.0;
	for (int i = 0; i < 24; i++) {
		float angle = float(i) * 0.785398 + float(i / 8) * 0.26;
		float ring = float(i / 8 + 1) / 3.0;
		amount += inside(TEXTURE, UV + vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE * spread * ring, TEXTURE_PIXEL_SIZE) * (1.2 - ring);
	}
	COLOR = vec4(tint.rgb, clamp(amount / 9.0, 0.0, 1.0) * tint.a);
}
