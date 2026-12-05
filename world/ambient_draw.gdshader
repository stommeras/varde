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
// How far a flat particle, a wind line, strays to each side of its path, in world units. A pixel at
// zoom 40 is about 0.075 units, so 0.45 swings it 6 pixels each way. Raising it curves the path more.
uniform float wave_amplitude = 0.0;
// World units from one bend of the path to the next but one. The bends stay put on the ground while
// the line slides along them, so the line keeps its curve as it moves instead of wriggling. A
// ripple that ran along the line on its own clock looked like a tail. Lowering it bends the path more often.
uniform float wavelength = 7.0;
// The island's heights and the summit in world units, as ambient.gdshader has them. A wind line
// follows the ground's rise and fall along its length, instead of lying flat as the slope climbs
// through it.
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform float summit = 1.0;

float ground_at(vec2 point) {
	return max(texture(height_map, point / vec2(textureSize(height_map, 0))).r, 0.0) * summit;
}

// How far along a flat particle's length a pixel lies, from 0 at the tail to 1 at the head.
varying float along_line;

void vertex() {
	along_line = UV.x;
	if (!billboard) {
		// The mesh runs along x from -0.5 to 0.5, which the particle's transform stretches along the
		// wind, and z runs across it at world scale. Moved back half its length, so the particle is the
		// line's head. The bend depends only on where along the wind the vertex lies on the ground,
		// plus the particle's phase from INSTANCE_CUSTOM.x.
		VERTEX.x -= 0.5;
		float stretch = max(length(MODEL_MATRIX[0].xyz), 0.0001);
		float along = dot(MODEL_MATRIX[3].xyz, MODEL_MATRIX[0].xyz / stretch) + VERTEX.x * stretch;
		// A line shorter than a wavelength, as it grows in and shrinks out, bends less, or it curled
		// into a hook.
		float bend = wave_amplitude * clamp(stretch / wavelength, 0.0, 1.0);
		VERTEX.z += sin(along * TAU / wavelength + INSTANCE_CUSTOM.x) * bend;
		// The head keeps its height above the ground, so each vertex rises or sinks by how much the
		// ground under it lies above or below the ground under the head.
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y += ground_at(world.xz) - ground_at(MODEL_MATRIX[3].xz);
	} else {
		// The particle's position with the camera's axes, scaled as the particle is.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec2 pixel = screen_pixel((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	float threshold = dither(pixel);
	// A wind line dithers out toward both ends, so it tapers instead of ending in a cut.
	float shown = billboard ? COLOR.a : COLOR.a * smoothstep(0.0, 0.3, min(along_line, 1.0 - along_line));
	if (shown <= threshold) {
		discard;
	}
	ALPHA = 1.0;
	ALBEDO = glows ? COLOR.rgb * glow_source : COLOR.rgb * light_tint(threshold);
}
