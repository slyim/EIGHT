shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/canvas_color.gdshaderinc"
// Cooling plates and narrow hot seams in the molten fill, flowing smoothly; the seams run past
// the glow threshold so lava carries the warm light of the scene. The rim and bubbles keep their ink.
uniform float shimmer : hint_range(0.0, 0.5) = 0.12;
// World units per flow cell: the size of the plates.
uniform float flow_scale = 2.0;
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec4 color = COLOR;
	vec3 ink = canvas_to_linear(color.rgb);
	// LavaPools draws just the molten layer with this midrange orange.
	if (ink.r > 0.35 && ink.g > 0.10 && ink.g < 0.32) {
		vec2 cell = world / flow_scale;
		float t = TIME * shimmer;
		float flow = sin(cell.y * 0.17 + 1.8 * sin(cell.x * 0.13) - t * 3.8);
		flow += 0.72 * cos(cell.x * 0.19 - 1.6 * sin(cell.y * 0.11) + t * 2.8);
		float seam = abs(flow - 0.30);
		// Edges one screen pixel wide: smooth at any zoom, never stair-stepped.
		float aa = max(fwidth(flow), 0.002);
		vec3 molten = mix(vec3(0.20, 0.028, 0.018), vec3(0.58, 0.095, 0.028), smoothstep(0.45 + aa, 0.45 - aa, flow));
		molten = mix(molten, vec3(0.86, 0.21, 0.052), smoothstep(0.40 + aa, 0.40 - aa, seam));
		molten = mix(molten, vec3(1.13, 0.44, 0.11), smoothstep(0.13 + aa, 0.13 - aa, seam));
		color.rgb = linear_to_canvas(molten);
	}
	COLOR = color;
}
