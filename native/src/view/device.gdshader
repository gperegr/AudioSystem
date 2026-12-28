shader_type canvas_item;
render_mode unshaded;
// Lights the artwork of a device with the windows and lamps of the room. The relief comes from the
// painted shading, and parts that glow (the difference between the "on" and "off" pictures) ignore the room.

const int MAX_LIGHTS = 12;

uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS]; // Position and reach in window coordinates, and strength.
uniform vec4 light_colors[MAX_LIGHTS]; // Colour and whether a shade blocks the light above.
uniform vec3 ambient = vec3(1.0);
uniform vec2 off_shift = vec2(0.0); // From the "on" picture to the "off" one, in texture coordinates.
uniform float glowing = 0.0;
uniform float bulb = 0.0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float shine(vec4 color) {
	return dot(color.rgb, vec3(0.3, 0.6, 0.1)) * color.a;
}

void fragment() {
	vec4 base = COLOR; // Already the texture times the modulation.
	vec2 texel = TEXTURE_PIXEL_SIZE * 2.5;
	vec2 slope = vec2(shine(textureLod(TEXTURE, UV + vec2(texel.x, 0.0), 1.5)) - shine(textureLod(TEXTURE, UV - vec2(texel.x, 0.0), 1.5)),
		shine(textureLod(TEXTURE, UV + vec2(0.0, texel.y), 1.5)) - shine(textureLod(TEXTURE, UV - vec2(0.0, texel.y), 1.5)));
	vec3 received = ambient;
	vec3 gleam = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec2 to_light = lights[i].xy - place;
		float distance = max(length(to_light), 1.0);
		vec2 direction = to_light / distance;
		float reach = clamp(1.0 - distance / lights[i].z, 0.0, 1.0);
		float cone = mix(1.0, smoothstep(-0.1, 0.35, -direction.y), light_colors[i].a);
		float weight = lights[i].w * reach * reach * cone;
		received += light_colors[i].rgb * weight * (0.72 + clamp(dot(slope, direction) * -0.9, -0.16, 0.22));
		// A soft reflection that travels over the panel as the bench moves.
		gleam += light_colors[i].rgb * weight * exp(-pow(to_light.x / (lights[i].z * 0.16), 2.0)) * 0.05;
	}
	vec3 lit = base.rgb * received + gleam * base.a * (0.4 + shine(base));
	float own = 0.0;
	if (glowing > 0.0) {
		vec4 off = texture(TEXTURE, UV + off_shift);
		own = smoothstep(0.05, 0.22, distance(base.rgb, off.rgb)) * glowing;
	}
	own = max(own, bulb * smoothstep(0.5, 0.8, shine(base)) * smoothstep(0.08, 0.3, base.r - base.b));
	COLOR = vec4(mix(lit, base.rgb * (1.0 + 0.04 * glowing), own), base.a);
}
