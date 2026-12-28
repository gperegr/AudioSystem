shader_type canvas_item;
render_mode unshaded;
// Printed lettering: follows the light of the room and, on a key, the height of its top.
#include "res://src/view/lights.gdshaderinc"

uniform float height = 0.0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	VERTEX += lean_at(place) * height;
}

void fragment() {
	vec3 received = ambient;
	for (int i = 0; i < light_count; i++) {
		received += light_colors[i].rgb * weight_of(i, place) * 0.72;
	}
	COLOR.rgb *= received;
}
