shader_type spatial;
// Draws the trees, lit like the figure: light picks a position along the ramp of the part in
// Ramps.FIGURE, and ordered dithering snaps it to one of the two nearest steps. Each vertex's red
// color channel holds its Ramps.FigurePart, so trunk and crown share one mesh and one draw call.
//
// A tree stays hidden until the fog under its cell has half cleared, then grows up from its foot over
// grow_seconds. Under the fog it collapses in vertex(), which runs in the shadow pass too, so a tree
// the player hasn't seen casts no shadow on known land, and a growing tree's shadow grows with it.
// Trees that dithered in instead drew as dark checkerboards with checkered shadows.
render_mode ambient_light_disabled;

#include "res://world/ground.gdshaderinc"
#include "res://world/wind.gdshaderinc"

// Ramps.FIGURE as Figure.ramps() builds it, one row per Ramps.FigurePart.
uniform sampler2D figure_ramps : filter_nearest, repeat_disable;
uniform int steps = 3;
// The same as figure.gdshader's dither_band. Lowering it gives flatter steps.
uniform float dither_band = 0.3;
// Seconds after the player first sees a cell before its tree starts to show, as Game.SHOW_SECONDS
// for the vardes. The fog over the cell is half clear by then. Lowering it shows trees on the fog.
uniform float show_after = 0.5;
// Seconds a tree takes to grow to its full size. Raising it makes trees appear more slowly.
uniform float grow_seconds = 0.5;

// World units a crown three units up leans downwind in calm air and in a full gust. The lean grows
// with the square of the height, so the trunk's foot stays put. At the walking zoom a pixel is about
// 0.075 units, so calm air moves a spruce's top by a pixel and a gust by about three.
uniform float sway_calm = 0.06;
uniform float sway_gust = 0.22;
// Radians a second of the sway's swing. TIME wraps every hour, so 3600 * sway_speed / TAU must be a
// whole number of swings or every tree jumps at the wrap. 1500 swings an hour is one in 2.4 s.
uniform float sway_speed = 2.6179939;

// Share of each tree's pixels that draw at the camera's zoom, which IslandTrees sets as the camera
// pulls back.
uniform float zoom_fade = 1.0;

varying float row;
varying vec2 world_pixel;

void vertex() {
	// For a MultiMesh instance, MODEL_MATRIX holds the instance's transform, so its origin is the
	// tree's foot.
	vec2 foot = MODEL_MATRIX[3].xz;
	// The tree's size, from 0 hidden to 1 full grown.
	float grown = 1.0;
	if (!show_all && distance(foot, show_from) >= show_within) {
		ivec2 size = textureSize(reveal_map, 0);
		float revealed = texelFetch(reveal_map, clamp(ivec2(floor(foot)), ivec2(0), size - 1), 0).r;
		grown = smoothstep(0.0, grow_seconds, reveal_now - revealed - show_after);
	}
	// The wind is in world space and the vertex in the tree's own, which the instance turns, leans
	// and scales, so the push goes back through the inverse of its basis.
	float bend = VERTEX.y * VERTEX.y / 9.0;
	float swing = 0.6 + 0.4 * sin(TIME * sway_speed + dot(foot, vec2(0.37, 0.53)));
	vec3 push = vec3(wind_direction.x, 0.0, wind_direction.y) * mix(sway_calm, sway_gust, wind_gust_at(foot)) * swing * bend;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	// The foot is the mesh's origin, so the tree grows out of the ground. At 0 all vertices lie on one
	// point and draw nothing.
	VERTEX *= grown;
	row = round(COLOR.r * 255.0);
}

void fragment() {
	world_pixel = screen_pixel((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (zoom_fade <= dither(world_pixel)) {
		discard;
	}
	ALBEDO = vec3(1.0);
}

void light() {
	// Each light adds its share, the sun or moon and then the lamp.
	DIFFUSE_LIGHT += figure_light(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, ATTENUATION * LIGHT_COLOR.r / PI, VIEW_MATRIX, figure_ramps, int(row), steps, shade, shadow_steps, 0.0, dither_band, world_pixel);
}
