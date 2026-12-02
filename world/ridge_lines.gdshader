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
// The line's color, from the ramps.
uniform vec3 line_color : source_color;

void vertex() {
	// Covers the screen whatever the camera. 0.5 lies inside the clip range of both depth conventions.
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

// The view depth at uv, kept within the centers of the edge pixels, since a sample past them wraps
// to the other side of the screen and drew a line along every edge.
float depth_at(vec2 uv, vec2 texel, mat4 inv_projection) {
	uv = clamp(uv, texel * 0.5, 1.0 - texel * 0.5);
	float raw = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
	vec4 view = inv_projection * vec4(ndc, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	float here = depth_at(SCREEN_UV, texel, INV_PROJECTION_MATRIX);
	float behind = max(
		max(depth_at(SCREEN_UV - vec2(0.0, texel.y), texel, INV_PROJECTION_MATRIX), depth_at(SCREEN_UV + vec2(0.0, texel.y), texel, INV_PROJECTION_MATRIX)),
		max(depth_at(SCREEN_UV - vec2(texel.x, 0.0), texel, INV_PROJECTION_MATRIX), depth_at(SCREEN_UV + vec2(texel.x, 0.0), texel, INV_PROJECTION_MATRIX)));
	if (behind - here < jump) {
		discard;
	}
	ALBEDO = line_color;
}
