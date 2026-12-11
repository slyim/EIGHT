shader_type canvas_item;
render_mode blend_mul, unshaded;
#include "res://shaders/canvas_color.gdshaderinc"
// PLACEHOLDER-tunable darkness. The Lighting group's children (the lights) arrive in
// screen_texture; this pass multiplies the finished world by a cold ambient plus the warm
// lights. Lights roll off on a soft shoulder toward max_light, so a stack of lights brightens
// the art without clipping it to white: the angel always stands in its own lights, and an
// over-bright pass here is what blew its sprite out and fed it to the bloom (the blur).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// Cool: shadows lean blue against the warm lava and lamp light.
uniform vec4 ambient : source_color = vec4(1.0, 1.03, 1.14, 1.0);
// Brightest light added to the ambient.
uniform float max_light : hint_range(0.1, 2.0) = 0.9;
void fragment() {
	// The light buffer stores linear intensity in both renderers.
	vec3 light = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	float level = max(light.r, max(light.g, light.b));
	if (level > 0.0) {
		// Linear when faint, easing into max_light; scaled by level so coloured light keeps its hue.
		light *= max_light * (1.0 - exp(-level / max_light)) / level;
	}
	vec3 multiplier = canvas_to_linear(ambient.rgb) + light;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Multiplication blends in sRGB here. Convert the gain as a ratio, without an offset.
	multiplier = pow(multiplier, vec3(1.0 / 2.2));
#endif
	COLOR = vec4(multiplier, 1.0);
}
