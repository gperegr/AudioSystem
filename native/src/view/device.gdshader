shader_type canvas_item;
render_mode unshaded;
// Lights the artwork of a device with the windows and lamps of the room. The relief comes from the
// painted shading, and parts that glow (the difference between the "on" and "off" pictures) ignore the room.

#include "res://src/view/lights.gdshaderinc"

uniform vec2 off_shift = vec2(0.0); // From the "on" picture to the "off" one, in texture coordinates.
uniform float glowing = 0.0;
uniform float bulb = 0.0;
// Outline of the front. The edges and shadows painted around it give way to the modelled cabinet.
uniform int front_count = 0;
uniform vec4 fronts[3]; // Corner and size, in units of the device.
uniform vec4 corners[3]; // Radii, clockwise from the top left.
uniform vec3 to_device = vec3(0.0, 0.0, 1.0); // Origin of the picture and size of its pixels.

varying vec2 place;
varying vec2 at;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	at = VERTEX * to_device.z + to_device.xy;
}

float outside(vec2 p) {
	float nearest = 1e5;
	for (int i = 0; i < front_count; i++) {
		vec2 q = p - fronts[i].xy - fronts[i].zw * 0.5;
		vec2 side = q.x < 0.0 ? corners[i].xw : corners[i].yz;
		float radius = q.y < 0.0 ? side.x : side.y;
		vec2 d = abs(q) - fronts[i].zw * 0.5 + radius;
		nearest = min(nearest, min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius);
	}
	return nearest;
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
		float weight = weight_of(i, place);
		received += light_colors[i].rgb * weight * (0.72 + clamp(dot(slope, direction) * -0.9, -0.16, 0.22));
		// A soft reflection that travels over the panel as the bench moves.
		gleam += light_colors[i].rgb * weight * exp(-pow(to_light.x / (lights[i].z * 0.16), 2.0)) * 0.05;
	}
	vec3 lit = base.rgb * received + gleam * base.a * (0.4 + shine(base));
	float own = 0.0;
	if (glowing > 0.0) {
		vec4 off = texture(TEXTURE, UV + off_shift);
		own = smoothstep(0.13, 0.3, distance(base.rgb, off.rgb)) * glowing;
	}
	own = max(own, bulb * smoothstep(0.5, 0.8, shine(base)) * smoothstep(0.08, 0.3, base.r - base.b));
	float kept = front_count > 0 ? clamp(0.5 - outside(at) / fwidth(at.x), 0.0, 1.0) : 1.0;
	COLOR = vec4(mix(lit, base.rgb * (1.0 + 0.04 * glowing), own), base.a * kept);
}
