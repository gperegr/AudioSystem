shader_type canvas_item;
render_mode unshaded;
// Reflection and shadow of equipment standing on the floor; both fade towards the viewer.
uniform vec4 region;
uniform float reflection = 0.2;
uniform float shadow = 0.5;
uniform float lean = 0.0; // Sideways slant of the shadow, away from the window.
uniform float pad = 0.25; // Extra width on each side, in widths of the device.
uniform vec3 ambient = vec3(1.0);

void fragment() {
	// UV.y runs from the base of the device (0) towards the viewer (1).
	vec2 uv = vec2(UV.x * (1.0 + 2.0 * pad) - pad, UV.y);
	vec2 mirrored = region.xy + vec2(uv.x, 1.0 - uv.y * 0.55) * region.zw;
	vec4 color = vec4(0.0);
	for (int i = 0; i < 5; i++) {
		color += textureLod(TEXTURE, mirrored + vec2((float(i) - 2.0) * 3.0 * TEXTURE_PIXEL_SIZE.x * (0.4 + uv.y * 3.0), 0.0), 1.0 + uv.y * 3.5);
	}
	color *= step(0.0, uv.x) * step(uv.x, 1.0) / 5.0;
	float side = uv.x - uv.y * lean;
	float soft = 0.02 + uv.y * 0.16;
	float cast = smoothstep(-soft * 0.5, soft, side) * smoothstep(1.0 + soft * 0.5, 1.0 - soft, side) * exp(-uv.y * 2.6);
	float mirror = color.a * reflection * exp(-uv.y * 3.2);
	float dark = cast * shadow;
	COLOR = vec4(color.rgb * ambient * mirror / max(mirror + dark, 0.001), clamp(mirror + dark, 0.0, 0.85));
}
