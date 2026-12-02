shader_type spatial;
// Draws Ambient's particles as flat ramp colors. A particle fades on the same ordered dither as the
// trees instead of blending, and takes the light's tint like the lit ground, so it sits in the scene's
// palette. COLOR holds the ramp step that ambient.gdshader picked, and its alpha how far it shows.
// Drawn in the transparent pass, after the ridge lines read the depth buffer. In the opaque pass
// every particle wrote depth, and the ridge lines outlined each one in black.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://world/dither.gdshaderinc"

// True to turn the quad to face the camera, false to leave it as the particle's transform lays it.
uniform bool billboard = true;
// True for a light of its own, which skips the light's tint, as for a firefly at night.
uniform bool glows = false;

void vertex() {
	if (billboard) {
		// The particle's position with the camera's axes, scaled as the particle is.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec2 pixel = screen_pixel((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	float threshold = dither(pixel);
	if (COLOR.a <= threshold) {
		discard;
	}
	ALPHA = 1.0;
	ALBEDO = glows ? COLOR.rgb : COLOR.rgb * light_tint(threshold);
}
