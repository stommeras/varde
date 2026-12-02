shader_type spatial;
// Draws the trees, lit like the figure: light picks a position along the ramp of the part in
// Ramps.FIGURE, and ordered dithering snaps it to one of the two nearest steps. Each vertex's red
// color channel holds its Ramps.FigurePart, so trunk and crown share one mesh and one draw call.
//
// A tree stays hidden until the fog under its cell has half cleared, then dithers in over
// fade_seconds. Under the fog it collapses in vertex(), which runs in the shadow pass too, so a tree
// the player hasn't seen casts no shadow on known land.
render_mode ambient_light_disabled;

#include "res://world/ground.gdshaderinc"

// Ramps.FIGURE as Figure.ramps() builds it, one row per Ramps.FigurePart.
uniform sampler2D figure_ramps : filter_nearest, repeat_disable;
// Steps in each figure ramp.
uniform int steps = 3;
// The same as figure.gdshader's dither_band. Lowering it gives flatter steps.
uniform float dither_band = 0.3;
// Seconds after the player first sees a cell before its tree starts to show, as Game.SHOW_SECONDS
// for the vardes. The fog over the cell is half clear by then. Lowering it shows trees on the fog.
uniform float show_after = 0.5;
// Seconds a tree takes to dither in. Raising it makes trees appear more slowly.
uniform float fade_seconds = 0.5;

// Share of each tree that draws at the camera's zoom, which IslandTrees sets as the camera pulls back.
uniform float zoom_fade = 1.0;

// How far the tree has faded in, from 0 hidden to 1 whole.
varying float shown;
varying float row;
varying vec2 world_pixel;

void vertex() {
	// For a MultiMesh instance, MODEL_MATRIX holds the instance's transform, so its origin is the
	// tree's foot.
	vec2 foot = MODEL_MATRIX[3].xz;
	if (show_all || distance(foot, show_from) < show_within) {
		shown = 1.0;
	} else {
		ivec2 size = textureSize(reveal_map, 0);
		float revealed = texelFetch(reveal_map, clamp(ivec2(floor(foot)), ivec2(0), size - 1), 0).r;
		shown = clamp((reveal_now - revealed - show_after) / fade_seconds, 0.0, 1.0);
	}
	shown *= zoom_fade;
	if (shown <= 0.0) {
		// All vertices on one point draw nothing.
		VERTEX = vec3(0.0);
	}
	row = round(COLOR.r * 255.0);
}

void fragment() {
	world_pixel = screen_pixel((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (shown < 1.0 && shown <= dither(world_pixel)) {
		discard;
	}
	ALBEDO = vec3(1.0);
}

void light() {
	// The same lighting as figure.gdshader's light().
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float lit = facing * ATTENUATION * light_energy;
	float cast = (1.0 - ATTENUATION) * smoothstep(0.0, 0.05, facing) * light_energy;
	float position = mix(shade, 1.0, lit) * float(steps - 1) - shadow_steps * cast;
	float lower = floor(position);
	float between = clamp((position - lower - 0.5) / max(dither_band, 0.001) + 0.5, 0.0, 1.0);
	float threshold = dither(world_pixel);
	int ramp_step = clamp(int(lower) + int(between > threshold), 0, steps - 1);
	DIFFUSE_LIGHT = texelFetch(figure_ramps, ivec2(ramp_step, int(row)), 0).rgb * light_tint(threshold);
}
