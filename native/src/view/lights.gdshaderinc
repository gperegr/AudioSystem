// Lights of the room, shared by the shaders of the equipment.
const int MAX_LIGHTS = 12;

uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS]; // Position and reach in window coordinates, and strength.
uniform vec4 light_colors[MAX_LIGHTS]; // Colour and whether a shade blocks the light above.
uniform vec3 ambient = vec3(1.0);
global uniform vec2 view_middle; // Centre of the view in window coordinates.
global uniform float texture_detail; // 0 leaves out grain, weave and brushing.
global uniform vec2 view_eye; // Small movement of the viewer with the pointer.

// Strength of a light on a place of the window.
float weight_of(int i, vec2 place) {
	vec2 to_light = lights[i].xy - place;
	float distance = max(length(to_light), 1.0);
	float reach = clamp(1.0 - distance / lights[i].z, 0.0, 1.0);
	return lights[i].w * reach * reach * mix(1.0, smoothstep(-0.1, 0.35, -to_light.y / distance), light_colors[i].a);
}

// How far a point one unit in front of a panel appears from its base: the viewer stands before the
// middle of the view, a little above it, so controls show their sides as the bench moves.
vec2 lean_at(vec2 place) {
	return clamp((place - view_middle) / 1500.0, vec2(-0.42), vec2(0.42)) + vec2(0.0, 0.17) - view_eye * 0.1;
}
