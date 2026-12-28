shader_type canvas_item;
render_mode unshaded;
// Shadow and reflection of equipment on the floor. Every pixel is a place of the floor, from which the
// windows behind the equipment and the lamps are seen or not past its boxes.
#include "res://src/view/lights.gdshaderinc"
#include "res://src/view/shade.gdshaderinc"

const float WINDOW_BACK = 1100.0, WINDOW_RADIUS = 330.0, LAMP_FRONT = 170.0, LAMP_RADIUS = 60.0;

uniform vec4 region; // The front in the atlas.
uniform vec2 device_size = vec2(1.0);
uniform float floor_line = 0.0; // Height of the floor, in units of the device.
uniform float reflection = 0.15;
uniform int window_count = 0; // The first lights are windows.

varying flat vec2 lean;
varying flat float zoom;
varying flat vec2 origin;
varying vec2 at;

void vertex() {
	at = VERTEX;
	origin = MODEL_MATRIX[3].xy;
	zoom = length(MODEL_MATRIX[0].xy);
	lean = lean_at((MODEL_MATRIX * vec4(device_size * 0.5, 0.0, 1.0)).xy);
	lean.y = max(lean.y, 0.1);
}

void fragment() {
	float back = (floor_line - at.y) / lean.y;
	vec3 p = vec3(at.x + lean.x * back, floor_line, back);
	vec2 place = origin + p.xy * zoom;
	float room = dot(ambient, vec3(0.3333)) * 1.15;
	float full = room, left = room * openness(p);
	for (int i = 0; i < light_count; i++) {
		bool window = i < window_count;
		float power = weight_of(i, place) * (window ? 4.5 : 1.0);
		if (power < 0.01) continue;
		vec3 light = vec3((lights[i].xy - origin) / zoom, window ? WINDOW_BACK : -LAMP_FRONT);
		full += power;
		left += power * reached(p, light, window ? WINDOW_RADIUS : LAMP_RADIUS);
	}
	float dark = (1.0 - left / full) * smoothstep(900.0, 500.0, back);
	// The mirrored front fades towards the viewer.
	vec4 color = vec4(0.0);
	float down = (at.y - floor_line) / 150.0;
	if (reflection > 0.0 && down > 0.0) {
		vec2 share = vec2(at.x, 2.0 * floor_line - at.y) / device_size;
		for (int i = 0; i < 5; i++) {
			vec2 q = share + vec2((float(i) - 2.0) * (1.0 + down * 7.0) / device_size.x, 0.0);
			if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) color += textureLod(TEXTURE, region.xy + q * region.zw, 1.0 + clamp(down, 0.0, 1.0) * 3.5) * 0.2;
		}
	}
	float mirror = color.a * reflection * exp(-down * 2.6);
	float alpha = mirror + dark * (1.0 - mirror);
	COLOR = vec4(color.rgb / max(color.a, 0.001) * ambient * mirror / max(alpha, 0.001), alpha);
}
