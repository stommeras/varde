// Draws a dark line along the edge of every ridge that stands in front of land farther away, so the
// player can tell which mountain stands in front. Shading alone left overlapping ridges in the same
// light as one grey mass. It runs on a quad that covers the screen and reads the depth buffer.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// World units of depth that must lie between a pixel and a neighbor before the pixel counts as a
// ridge's edge. On flat ground a pixel's neighbor lies about a twentieth of a unit farther at zoom 40,
// so this only catches real jumps. Lowering it outlines smaller steps, raising it only the tall ridges.
uniform float jump = 3.0;
// The line's color, from the ramps, before the light's tint.
uniform vec3 line_color : source_color;

// For is_fogged(). The fog hides the land's shape, so no line is drawn where the terrain draws fog,
// and lines show where god mode or the end of a run clears the fog for show.
#include "res://world/ground.gdshaderinc"

void vertex() {
	// Covers the screen whatever the camera. 0.5 lies inside the clip range of both depth conventions.
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

// The view-space position of the surface at uv, kept within the centers of the edge pixels, since a
// sample past them wraps to the other side of the screen and drew a line along every edge.
vec3 view_at(vec2 uv, vec2 texel, mat4 inv_projection) {
	uv = clamp(uv, texel * 0.5, 1.0 - texel * 0.5);
	float raw = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
	vec4 view = inv_projection * vec4(ndc, 1.0);
	return view.xyz / view.w;
}

float depth_at(vec2 uv, vec2 texel, mat4 inv_projection) {
	return -view_at(uv, texel, inv_projection).z;
}

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec3 view = view_at(SCREEN_UV, texel, INV_PROJECTION_MATRIX);
	float here = -view.z;
	float behind = max(
		max(depth_at(SCREEN_UV - vec2(0.0, texel.y), texel, INV_PROJECTION_MATRIX), depth_at(SCREEN_UV + vec2(0.0, texel.y), texel, INV_PROJECTION_MATRIX)),
		max(depth_at(SCREEN_UV - vec2(texel.x, 0.0), texel, INV_PROJECTION_MATRIX), depth_at(SCREEN_UV + vec2(texel.x, 0.0), texel, INV_PROJECTION_MATRIX)));
	if (behind - here < jump) {
		discard;
	}
	// The terrain's cell under this pixel. A cell's center sits at (column + 0.5, row + 0.5).
	vec2 cell = (INV_VIEW_MATRIX * vec4(view, 1.0)).xz;
	if (is_fogged(cell, warp_at(cell), 0.0)) {
		discard;
	}
	vec3 world_position = (INV_VIEW_MATRIX * vec4(view, 1.0)).xyz;
	ALBEDO = line_color * light_tint(dither(screen_pixel(world_position, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE)));
}
