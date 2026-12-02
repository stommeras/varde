// Ordered dithering and the light's tint, shared by the terrain, the ground details and the figure, so
// they all snap light to their ramps with the same pattern.

// A 4×4 Bayer matrix. Each pixel in a 4×4 block gets a different threshold, so a light level between
// two steps shows as an even pattern of both.
const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

// The dither threshold, between 0 and 1, of the pixel at pixel, counted as by screen_pixel().
float dither(vec2 pixel) {
	// Float mod, because the count is negative left of and below the origin, where % on ints is undefined.
	ivec2 cell = ivec2(mod(floor(pixel), 4.0));
	return (BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0;
}

// A dither pattern fixed to the screen stays still while the land slides under it, so panning
// shimmers. Counting pixels along the camera's right and up axes from the world origin moves the
// pattern with the land. An orthographic projection[1][1] is 2 / the view's height in world units.
// The camera moves in whole pixels, so each pixel's count stays put as it pans.
vec2 screen_pixel(vec3 world_position, mat4 inv_view, mat4 projection, vec2 viewport_size) {
	float pixel_size = 2.0 / (projection[1][1] * viewport_size.y);
	return vec2(dot(world_position, inv_view[0].xyz), dot(world_position, inv_view[1].xyz)) / pixel_size;
}

// The light's tint and strength, which Sun sets for the hour. The tint steps from light_tint_from to
// light_tint_to on the share light_tint_weight of pixels, in the same ordered pattern, instead of
// blending, so every pixel stays a ramp step times one tint from Ramps.LIGHT.
global uniform vec3 light_tint_from;
global uniform vec3 light_tint_to;
global uniform float light_tint_weight;
// 1 in full sun or moonlight, 0 at the swap between them, where nothing is lit or casts a shadow.
global uniform float light_energy;

vec3 light_tint(float threshold) {
	return threshold < light_tint_weight ? light_tint_to : light_tint_from;
}

// The lit color of a pixel on the figure, a varde or a tree, from row of ramp_rows, which holds steps
// steps. It lights like the terrain: shade_position is the ramp position of faces turned away from
// the sun, cast_steps the steps a cast shadow takes off, and darken more steps off on top. The two
// nearest steps dither over the share band of the gap between them, centered on halfway, so a round
// part a dozen pixels wide shows flat steps with a thin dithered seam instead of a checkerboard.
// The parameters differ from the shaders' uniform names, which Godot doesn't let them shadow.
vec3 figure_light(vec3 normal, vec3 light, float attenuation, sampler2D ramp_rows, int row, int steps, float shade_position, float cast_steps, float darken, float band, vec2 pixel) {
	float facing = clamp(dot(normal, light), 0.0, 1.0);
	float lit = facing * attenuation * light_energy;
	float cast = (1.0 - attenuation) * smoothstep(0.0, 0.05, facing) * light_energy;
	float position = mix(shade_position, 1.0, lit) * float(steps - 1) - cast_steps * cast - darken;
	float lower = floor(position);
	float between = clamp((position - lower - 0.5) / max(band, 0.001) + 0.5, 0.0, 1.0);
	float threshold = dither(pixel);
	int ramp_step = clamp(int(lower) + int(between > threshold), 0, steps - 1);
	return texelFetch(ramp_rows, ivec2(ramp_step, row), 0).rgb * light_tint(threshold);
}
