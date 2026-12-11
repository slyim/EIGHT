shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://shaders/canvas_color.gdshaderinc"
// PLACEHOLDER-tunable atmosphere over the world: a gentle vignette always; on HIGH and above
// (haze_strength > 0) two layers of drifting fog, light shafts falling from above, and
// rising embers with drifting dust. It never reads the screen: fog and vignette blend over
// the world and the light is added, so the pass costs one quad and no screen copy, and the
// gameplay below keeps its own sharp edges. Smooth at any resolution (no pixel grid).
// Light shafts adapted from "God Rays shader - inspired by pend00 - Godot 4.5" by artunicore
// (CC0, see shaders/CREDITS.md).
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.5;
uniform vec4 vignette_color : source_color = vec4(0.0, 0.004, 0.02, 1.0);
// Master switch and amount for fog, shafts and particles; 0 (LOW, MEDIUM) skips them all.
uniform float haze_strength : hint_range(0.0, 0.3) = 0.045;
uniform vec4 fog_color : source_color = vec4(0.3, 0.26, 0.4, 1.0);
// World units per fog cell, and fog cells drifted per second.
uniform float haze_scale = 260.0;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.05;
uniform vec4 shaft_color : source_color = vec4(0.72, 0.8, 1.0, 1.0);
uniform float shaft_strength : hint_range(0.0, 0.3) = 0.035;
uniform float shaft_angle = -0.35;
uniform vec4 ember_color : source_color = vec4(1.0, 0.45, 0.14, 1.0);
uniform float ember_strength : hint_range(0.0, 2.0) = 0.8;
uniform vec4 dust_color : source_color = vec4(0.62, 0.66, 0.8, 1.0);
uniform float dust_strength : hint_range(0.0, 1.0) = 0.1;
// Set every frame by Run: the world point at the view's top-left and the world size it spans.
uniform vec2 world_origin = vec2(0.0);
uniform vec2 world_size = vec2(1280.0, 720.0);

// Exact integer hash so shared cell corners match bit-for-bit across adjacent noise cells.
float hash(ivec2 p) {
	uvec2 q = uvec2(p) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float(n >> 8u) * (1.0 / 16777216.0);
}

float value_noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + ivec2(1, 0)), f.x), mix(hash(i + ivec2(0, 1)), hash(i + ivec2(1, 1)), f.x), f.y);
}

// Soft drifting particles: at most one per world cell, one cell in eight lit, each wobbling
// and twinkling on its own phase. `size` is the dot radius in world units.
float motes(vec2 at, float cell, vec2 drift, float size, float t) {
	vec2 p = at / cell + drift * t;
	ivec2 id = ivec2(floor(p));
	float h = hash(id);
	if (h < 0.875) {
		return 0.0;
	}
	vec2 home = vec2(hash(id + ivec2(17, 3)), hash(id + ivec2(5, 29))) * 0.6 + 0.2;
	home += 0.12 * vec2(sin(t * 1.3 + h * 40.0), cos(t * 1.7 + h * 70.0));
	float d = length(fract(p) - home) * cell;
	float twinkle = 0.55 + 0.45 * sin(t * (1.2 + 2.0 * h) + h * 90.0);
	// A bright core in a soft halo.
	return twinkle * (smoothstep(size, 0.0, d) * 0.6 + smoothstep(size * 0.4, 0.0, d) * 0.4);
}

void fragment() {
	float edge = smoothstep(0.28, 0.75, length((SCREEN_UV - 0.5) * vec2(1.15, 1.0)));
	float vignette = edge * vignette_strength * strength;
	vec3 add = vec3(0.0);
	float fog = 0.0;
	float amount = haze_strength * strength;
	if (amount > 0.0) {
		// Scaled so the HIGH value (0.045) is a light, readable veil.
		float k = amount / 0.045;
		vec2 world = world_origin + SCREEN_UV * world_size;
		vec2 centre = world_origin + 0.5 * world_size;
		float t = TIME;
		// Ground mist pinned to the world, and a higher layer that slides 20% faster than the
		// ground for depth.
		vec2 low = world / haze_scale + vec2(t, t * 0.6) * drift_speed;
		vec2 high = (world + centre * 0.2) / (haze_scale * 1.7) - vec2(t * 0.8, t * 0.3) * drift_speed;
		float mist = value_noise(low) * 0.65 + value_noise(low * 2.3 + 7.0) * 0.35;
		float cloud = value_noise(high) * 0.7 + value_noise(high * 2.1 - 3.0) * 0.3;
		fog = smoothstep(0.42, 0.9, mist) * 0.6 + smoothstep(0.5, 0.95, cloud) * 0.4;
		fog *= 0.09 * k * (1.0 - edge * 0.4);
		// Light shafts: soft angled rays from the top of the view, drifting with the camera so
		// they read as light from the sky, gathered into a few patches.
		float c = cos(shaft_angle);
		float s = sin(shaft_angle);
		vec2 r = mat2(vec2(c, -s), vec2(s, c)) * (SCREEN_UV - vec2(0.5, -0.2));
		r.y = r.y / (r.y * 0.5 + 1.0);
		float across = r.x + world_origin.x / max(world_size.x, 1.0) * 0.15;
		float rays = value_noise(vec2(across * 7.0 + sin(t * 0.1) * 1.4, 0.0));
		rays += 0.3 * value_noise(vec2(across * 26.0 + sin(t * 0.2) * 1.4, 5.0));
		rays = smoothstep(0.4, 1.05, rays);
		rays *= smoothstep(0.0, 0.7, 1.0 - SCREEN_UV.y) * (0.4 + 0.6 * smoothstep(0.35, 0.75, value_noise(vec2(across * 2.0, t * 0.05))));
		add += canvas_to_linear(shaft_color.rgb) * rays * shaft_strength * k;
		// Embers rise from the hells; dust hangs in the air.
		float ember = motes(world, 130.0, vec2(0.04, -0.3), 5.0, t);
		ember += 0.6 * motes(world * 1.25 + centre * 0.25, 100.0, vec2(-0.03, -0.42), 3.5, t);
		add += canvas_to_linear(ember_color.rgb) * ember * ember_strength * k;
		float dust = motes(world + vec2(37.0, 11.0), 80.0, vec2(0.06, 0.02), 3.0, t);
		add += canvas_to_linear(dust_color.rgb) * dust * dust_strength * k;
	}
	// Fog first, then the vignette over it, as one premultiplied blend: out = rgb + world * (1 - a).
	// Source colours already arrive in the canvas's own space; only the added light converts.
	vec3 tint = fog_color.rgb * fog * (1.0 - vignette) + vignette_color.rgb * vignette;
	float cover = 1.0 - (1.0 - fog) * (1.0 - vignette);
	COLOR = vec4(tint + linear_to_canvas(add), cover);
}
