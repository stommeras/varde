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

// The camera's center sits on a whole pixel count. Along an even side of the picture it lies on a
// border between pixels, so pixel centers fall halfway between counts, but along an odd side it lies
// on a pixel's center, and so do the counts. A browser window gives the web build odd sides. There
// floor() flipped between neighbors from frame to frame, so the dither flashed as the camera moved,
// and sprites snapped to whole pixels drew smeared into one row. This is the half pixel that moves
// odd sides back to the even case.
vec2 odd_half(vec2 viewport_size) {
	return 0.5 * mod(viewport_size, 2.0);
}

// A dither pattern fixed to the screen stays still while the land slides under it, so panning
// shimmers. Counting pixels along the camera's right and up axes from the world origin moves the
// pattern with the land. An orthographic projection[1][1] is 2 / the view's height in world units.
// The camera moves in whole pixels, so each pixel's count stays put as it pans.
vec2 screen_pixel(vec3 world_position, mat4 inv_view, mat4 projection, vec2 viewport_size) {
	float pixel_size = 2.0 / (projection[1][1] * viewport_size.y);
	vec2 count = vec2(dot(world_position, inv_view[0].xyz), dot(world_position, inv_view[1].xyz)) / pixel_size;
	return count + odd_half(viewport_size);
}

// The light's tint and strength, which Sun sets for the hour. The tint steps from light_tint_from to
// light_tint_to on the share light_tint_weight of pixels, in the same ordered pattern, instead of
// blending, so every pixel stays a ramp step times one tint from Ramps.LIGHT.
global uniform vec3 light_tint_from;
global uniform vec3 light_tint_to;
global uniform float light_tint_weight;
// 1 in full sun or moonlight, 0 at the swap between them, where nothing is lit or casts a shadow.
global uniform float light_energy;

// The unit vector from the ground toward the sun or moon, in world space. The lamp's pass reads it to
// work out what the sun's pass drew under it. See lamp_share().
global uniform vec3 light_direction;

// How far past full brightness light sources and glints draw, so the WorldEnvironment's glow blooms
// them and nothing else. Glow sets them. Both are 1.0, no glow, where no Glow node runs.
global uniform float glow_source;
global uniform float glow_glint;

vec3 light_tint(float threshold) {
	return threshold < light_tint_weight ? light_tint_to : light_tint_from;
}

// The lamp's light from Ramps.LAMP, dimmest first, which Lamp sets. The shaders light a pixel by the
// lamp in the pixel's own ramp and multiply it by one of these, so the lamp's pool falls off in
// three dithered rings of warm light instead of a smooth gradient.
global uniform vec3 lamp_tint_dim;
global uniform vec3 lamp_tint_mid;
global uniform vec3 lamp_tint_bright;

// The share of the way between two of the lamp's rings over which they dither, centered on halfway.
// At 1 the rings blend into each other and the pool fades into the night. At 0.4 the rings had hard
// edges and the pool read as a spotlight. Lowering it gives crisper rings.
const float LAMP_DITHER_BAND = 1.0;

// The lamp's tint for a pixel whose share of the lamp's full light is level, from 0 to 1, snapped to
// one of the three steps of Ramps.LAMP with the pixel's dither threshold. Below the dimmest step the
// lamp adds nothing, so the pool has an edge.
vec3 lamp_tint(float level, float threshold) {
	float position = clamp(level, 0.0, 1.0) * 3.0 + (threshold - 0.5) * LAMP_DITHER_BAND;
	int lamp_step = int(round(position));
	return lamp_step <= 0 ? vec3(0.0) : lamp_step == 1 ? lamp_tint_dim : lamp_step == 2 ? lamp_tint_mid : lamp_tint_bright;
}

vec3 to_srgb(vec3 color) {
	return mix(color * 12.92, 1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), color));
}

vec3 to_linear(vec3 color) {
	return mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), color));
}

// What the lamp's light() adds for a pixel that the sun or moon lit to base and the lamp adds lamp
// to. Forward+ sums every light in linear color, so that is lamp. The Compatibility renderer of the
// web build draws the lamp in a pass of its own and adds it to the sun's pass after both are in
// sRGB, which drew the pool half again as wide and bright. There it adds the difference in sRGB
// between base with the lamp and base alone. base comes from the sun's light without its shadow,
// which the lamp's pass can't read, so in a cast shadow the lamp draws a little dimmer on the web.
vec3 lamp_share(vec3 base, vec3 lamp) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return to_linear(to_srgb(base + lamp) - to_srgb(base));
#else
	return lamp;
#endif
}

// The step of row in ramp_rows, which holds steps steps, for a face turned facing toward a light of
// strength energy whose shadow is attenuation. It lights like the terrain: shade_position is the ramp
// position of faces turned away from the light, cast_steps the steps a cast shadow takes off, and
// darken more steps off on top. The two nearest steps dither over the share band of the gap between
// them, centered on halfway, so a round part a dozen pixels wide shows flat steps with a thin
// dithered seam instead of a checkerboard. The parameters differ from the shaders' uniform names,
// which Godot doesn't let them shadow.
vec3 figure_step(float facing, float attenuation, float energy, sampler2D ramp_rows, int row, int steps, float shade_position, float cast_steps, float darken, float band, float threshold) {
	float lit = facing * attenuation * energy;
	float cast = (1.0 - attenuation) * smoothstep(0.0, 0.05, facing) * energy;
	float position = mix(shade_position, 1.0, lit) * float(steps - 1) - cast_steps * cast - darken;
	float lower = floor(position);
	float between = clamp((position - lower - 0.5) / max(band, 0.001) + 0.5, 0.0, 1.0);
	int ramp_step = clamp(int(lower) + int(between > threshold), 0, steps - 1);
	return texelFetch(ramp_rows, ivec2(ramp_step, row), 0).rgb;
}

// What one light adds to a pixel on the figure, a varde or a tree, for light() to add to
// DIFFUSE_LIGHT. directional is LIGHT_IS_DIRECTIONAL, lamp_level the share of the lamp's full light
// here, and view the VIEW_MATRIX. The sun or moon lights by figure_step(). The lamp lights every face
// at the lit step, as lamp_color() does on the ground.
vec3 figure_light(vec3 normal, vec3 light, float attenuation, bool directional, float lamp_level, mat4 view, sampler2D ramp_rows, int row, int steps, float shade_position, float cast_steps, float darken, float band, vec2 pixel) {
	float threshold = dither(pixel);
	if (directional) {
		float facing = clamp(dot(normal, light), 0.0, 1.0);
		return figure_step(facing, attenuation, light_energy, ramp_rows, row, steps, shade_position, cast_steps, darken, band, threshold) * light_tint(threshold);
	}
	vec3 lamp = figure_step(1.0, 1.0, 1.0, ramp_rows, row, steps, shade_position, cast_steps, darken, band, threshold) * lamp_tint(lamp_level, threshold);
	float sun_facing = clamp(dot(normal, normalize((view * vec4(light_direction, 0.0)).xyz)), 0.0, 1.0);
	vec3 base = figure_step(sun_facing, 1.0, light_energy, ramp_rows, row, steps, shade_position, cast_steps, darken, band, threshold) * light_tint(threshold);
	return lamp_share(base, lamp);
}
