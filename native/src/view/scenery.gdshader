shader_type canvas_item;
render_mode unshaded;
// Objects at the back of the bench and the acoustic panel behind them, lit like the equipment.
#include "res://src/view/lights.gdshaderinc"

uniform bool foam = false;

varying vec2 at;
varying vec2 place;
varying flat float zoom;

void vertex() {
	at = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	zoom = length(MODEL_MATRIX[0].xy);
}

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 normal = vec3(0.0, 0.0, 1.0);
	vec4 paint = COLOR;
	float open = 1.0;
	if (foam) {
		vec2 tile = UV * vec2(8.0, 4.0), cell = fract(tile);
		bool across = mod(floor(tile.x) + floor(tile.y), 2.0) > 0.5;
		float along = (across ? cell.y : cell.x) * 5.0;
		float height = 1.0 - abs(fract(along) * 2.0 - 1.0);
		float slope = fract(along) < 0.5 ? -1.0 : 1.0;
		normal = normalize(vec3(across ? vec2(0.0, slope) : vec2(slope, 0.0), 0.75));
		normal = normalize(mix(vec3(0.0, 0.0, 1.0), normal, smoothstep(0.12, 0.35, zoom)));
		open = mix(0.35, 1.0, height);
		vec2 edge = min(cell, 1.0 - cell);
		open *= smoothstep(0.0, 0.035, min(edge.x, edge.y)) * 0.6 + 0.4;
		paint = vec4(vec3(0.24 + 0.05 * (grain(at * 1.6) - 0.5) * smoothstep(0.5, 1.2, zoom)), 1.0);
	}
	vec3 light = ambient * (0.42 + 0.58 * max(dot(normal, normalize(vec3(-0.3, -0.72, 0.8))), 0.0) * 1.3) * open;
	for (int i = 0; i < light_count; i++) {
		vec3 toward = normalize(vec3((lights[i].xy - place) / zoom, 220.0));
		light += light_colors[i].rgb * weight_of(i, place) * max(dot(normal, toward), 0.0) * 0.9 * open;
	}
	COLOR = vec4(paint.rgb * light, paint.a);
}
