shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/canvas_color.gdshaderinc"
// PLACEHOLDER-tunable light palette. Pixels painted in `key` glow as `glow` x `energy`; the
// key is matched on the original texture, so hit flashes and tints cannot switch a glow off.
// `whole` is for things made of light (spear, bow, arrows, shots): every pixel glows.
uniform vec4 key : source_color = vec4(0.902, 0.886, 0.62, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.03, 0.05, 1.0);
// Optional second palette entry (the angel's cream halo); alpha 0 switches it off.
uniform vec4 key2 : source_color = vec4(0.0);
uniform vec4 glow2 : source_color = vec4(1.0);
uniform float energy : hint_range(0.0, 12.0) = 2.5;
uniform float tolerance : hint_range(0.0, 0.2) = 0.025;
uniform bool whole = false;
uniform float reflected_light : hint_range(0.0, 0.1) = 0.0;
// Rim light: a cold back light from above catches the silhouette's upper edges, so a figure
// separates from the dark ground. `rim_texels` is how far in from the edge it reaches.
uniform vec4 rim_color : source_color = vec4(0.62, 0.74, 1.0, 1.0);
uniform float rim_light : hint_range(0.0, 1.0) = 0.0;
uniform float rim_texels : hint_range(0.5, 6.0) = 1.5;
// Glow pulse: the keyed glow swells by up to `pulse` and back. 0 is a steady glow.
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed = 3.0;
// Recolor exact sprite inks using colors from the team's portraits.
instance uniform vec3 ink_from_0 = vec3(-1.0);
instance uniform vec3 ink_from_1 = vec3(-1.0);
instance uniform vec3 ink_from_2 = vec3(-1.0);
instance uniform vec3 ink_from_3 = vec3(-1.0);
instance uniform vec3 ink_to_0 = vec3(0.0);
instance uniform vec3 ink_to_1 = vec3(0.0);
instance uniform vec3 ink_to_2 = vec3(0.0);
instance uniform vec3 ink_to_3 = vec3(0.0);
instance uniform float emission_scale = 1.0;
varying vec4 item_color;
void vertex() { item_color = COLOR; }
bool matches_ink(vec3 ink, vec3 source) {
	return source.x >= 0.0 && distance(ink, srgb_to_linear_rgb(source)) < 0.003;
}
vec3 boss_ink(vec3 ink) {
	if (matches_ink(ink, ink_from_0)) {
		return srgb_to_linear_rgb(ink_to_0);
	}
	if (matches_ink(ink, ink_from_1)) {
		return srgb_to_linear_rgb(ink_to_1);
	}
	if (matches_ink(ink, ink_from_2)) {
		return srgb_to_linear_rgb(ink_to_2);
	}
	if (matches_ink(ink, ink_from_3)) {
		return srgb_to_linear_rgb(ink_to_3);
	}
	return ink;
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 ink = canvas_to_linear(tex.rgb);
	vec3 base = ink * canvas_to_linear(item_color.rgb);
	vec3 tint = canvas_to_linear(glow.rgb);
	float beat = 1.0 + pulse * sin(TIME * pulse_speed);
	if (whole) {
		base *= tint * energy * emission_scale;
	} else if (tex.a > 0.5 && distance(ink, canvas_to_linear(key.rgb)) < tolerance) {
		base = tint * energy * beat * emission_scale;
	} else if (tex.a > 0.5 && key2.a > 0.5 && distance(ink, canvas_to_linear(key2.rgb)) < tolerance) {
		base = canvas_to_linear(glow2.rgb) * energy * emission_scale;
	} else {
		if (ink_from_0.x >= 0.0) {
			base = boss_ink(ink) * canvas_to_linear(item_color.rgb);
		}
		base += tint * reflected_light * (1.0 - smoothstep(0.03, 0.22, max(ink.r, max(ink.g, ink.b))));
		if (rim_light > 0.0 && tex.a > 0.5) {
			// Lit where the art ends just above (and a little to the left of) this texel.
			float open = 1.0 - texture(TEXTURE, UV + vec2(-0.35, -1.0) * TEXTURE_PIXEL_SIZE * rim_texels).a;
			base += canvas_to_linear(rim_color.rgb) * rim_light * open;
		}
	}
	// Keep saturated eyes and ammunition distinct when the canvas clips its highlights.
	base /= max(1.0, max(base.r, max(base.g, base.b)) / 1.45);
	COLOR = vec4(linear_to_canvas(base), tex.a * item_color.a);
}
