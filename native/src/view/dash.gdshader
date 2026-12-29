shader_type canvas_item;
// Dashes along a cable; they travel from output to input while audio passes.
uniform vec2 dash = vec2(0.0); // Length and gap, 0 for a continuous line.
uniform float width = 2.6;
uniform float speed = 0.0;

void fragment() {
	float along = UV.x * width - TIME * speed;
	if (dash.y > 0.0) {
		float place = mod(along, dash.x + dash.y);
		float soft = fwidth(UV.x * width) + 0.05;
		COLOR.a *= smoothstep(0.0, soft, place) * (1.0 - smoothstep(dash.x, dash.x + soft, place));
	}
}
