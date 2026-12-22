shader_type spatial;
// Draws the terrain from grid-sized height and material textures. Every pixel is a step of a ramp
// from world/ramps.gd: light picks a position along the material's ramp, and ordered dithering
// snaps it to one of the two nearest steps instead of blending them. The sea is part of the same
// mesh, flat at sea level, and the height map's negative sea floor gives its depth.
//
// Fog covers the land and sea the player doesn't know yet. It takes the land's shading in the fog
// ramp, so a fogged mountain reads as a mountain in mist instead of a flat grey wall. It draws at the land's real depth and casts the land's shadow, so it
// hides what lies behind it and every shadow has a source on screen. Once seen, the fog clears over
// clear_seconds.
//
// Ambient light would add color on top of the ramp step, so it is off. The sun alone lights the
// terrain, and light() replaces Godot's lighting with the ramp lookup.
render_mode ambient_light_disabled;

#include "res://world/ground.gdshaderinc"

// Cells one tile of `noise` covers for the grain inside a material. Lower is finer grain.
uniform float grain_scale = 6.0;
// How many ramp steps the grain shifts the light up or down. 0 gives flat dithering, above about
// 1 the grain drowns out the shape of the land.
uniform float grain_steps = 0.6;
// Ramp steps land gains from sea level to the summit, half below the middle height and half above,
// so high land reads lighter than a valley in the same light. 0 lights all heights the same.
uniform float height_steps = 1.0;
// Depth below sea level, in height-map units, where the sea reaches its darkest step. The summit is
// 1.0, and the sea floor drops about 0.012 per cell from the coast. Raising it widens the light
// shallows, lowering it makes the sea dark close to land.
uniform float deep_water = 0.6;
// Cells one tile of `noise` covers for the ripples. Lower gives smaller, denser ripples.
uniform float ripple_scale = 20.0;
// Noise tiles per second the two ripple layers drift. Raising it makes the sea busier. Godot wraps
// TIME every hour, and the crests jump at the wrap unless each layer has moved a whole number of
// tiles. The drift directions are in tenths, so keep 360 * speed a whole number. 1/60 gives 6.
uniform float ripple_speed = 0.016666667;
// How close the two ripple layers must be, in noise values, to draw a crest. Raising it gives
// thicker crests that cover more of the sea.
uniform float ripple_width = 0.04;
// Ramp steps a crest lifts the water. Raising it makes crests brighter, 0 hides them.
uniform float ripple_steps = 1.0;
// Cells from each fresh water cell to dry land, 1 along the banks. See IslandData.water_depth.
uniform sampler2D water_depth_map : filter_linear, repeat_disable;
// The way each river cell's water runs, x east and y south, from -1 at 0 to +1 at 254. See
// IslandData.river_flow.
uniform sampler2D river_flow_map : filter_linear, repeat_disable;
// Cells from the bank where a river or lake reaches its darkest step. Raising it keeps wide rivers
// light for longer, lowering it darkens the middle of narrow ones.
uniform float river_deep = 5.0;
// The share of the ramp the deepest fresh water loses, as the sea's depth takes it. 0 shades every
// river like a shallow stream.
uniform float river_dark = 0.5;
// The height, in height-map units, under which a river's dark middle fades to the light shallows of
// the sea it runs into. At 0 the dark water of a wide mouth ends in a hard edge along the coast.
// Raising it starts the fade further up the river.
uniform float river_mouth = 0.0006;
// Cells a river's ripple moves downstream each second. Raising it makes the rivers run faster.
uniform float river_speed = 1.5;
// How much fresh water the map holds, blended between cells, at the outer edge of the bank, below
// ground.gdshaderinc's river_edge where the water starts. Lowering it draws a wider bank, up to about
// half a cell.
uniform float bank_edge = 0.06;
// Ramp steps the bank draws darker than its ground, as wet earth cut by the water. The banks are too
// low to shade much on their own. At 0 the water reads as painted on the ground.
uniform float bank_steps = 1.5;
// Cells along the flow that a river's noise averages over. Raising it draws longer streaks, at 0
// the crests are round blobs like the sea's.
uniform float river_streak = 8.0;
// How close the averaged noise must be to its middle to draw a river crest. Averaging flattens the
// noise, so the sea's ripple_width drew wide patches. Raising it gives thicker crests.
uniform float river_ripple_width = 0.012;
// Times a second each of the two ripple layers starts over upstream. A layer stretches as it moves
// through a bend, and starting over undoes that. Raising it shortens the stretch but makes the
// crests pulse. Keep 3600 * cycles a whole number, so the hourly wrap of TIME doesn't jump.
uniform float river_cycles = 0.5;
// Cells from the coast out to which foam reaches. Raising it carries the bands farther out to sea.
uniform float foam_reach = 6.0;
// Cells between two bands of foam rolling in. Lower gives more, closer bands.
uniform float foam_spacing = 2.5;
// Bands per second that roll in toward the shore. Raising it makes the surf faster. Keep
// 3600 * speed a whole number, so the hourly wrap of TIME doesn't jump.
uniform float foam_speed = 0.25;
// Share of the spacing a band covers at the shoreline. Bands thin out to nothing at foam_reach.
uniform float foam_width = 0.45;
// Cells out from the coast that the unbroken line of foam covers. Raising it widens the line.
uniform float foam_edge = 0.7;
// World units on screen that one tile of `noise` covers for the light and dark patches in the fog.
// Lower gives smaller patches. At 40 the tile's repeats showed as a grid at zoom 160.
uniform float fog_scale = 90.0;
// Noise tiles per second the fog's patches drift. Keep 3600 * speed * 0.6 and * 0.8 whole numbers,
// so the hourly wrap of TIME doesn't jump. 1/120 drifts about 0.75 world units a second.
uniform float fog_speed = 0.008333333;
// How many ramp steps the patches move the fog's light up or down. 0 gives an even, dithered grey.
uniform float fog_steps = 1.5;

// Ramp steps of ripple above which a water pixel lies on a crest that can catch the light. Raising
// it toward ripple_steps keeps glints to the middle of the crests.
uniform float glint_crest = 0.5;
// The share of crest pixels that glint at any moment when the camera looks toward the sun or moon,
// where its reflection lies. At 0.12 the open sea read as a starfield. Raising it fills the crests
// with glints.
uniform float glint_water = 0.06;
// The share of glint_water left when the camera looks away from the sun or moon. Raising it toward 1
// makes the sea glint the same from every heading, 0 leaves it dull with the light behind the camera.
uniform float glint_away = 0.25;
// The share of sunlit snow pixels that sparkle at any moment. At 0.004 a sunlit snowfield looked
// like falling snow.
uniform float glint_snow = 0.002;
// Times a second each pixel draws again whether it glints. Raising it makes glints flicker faster.
uniform float glint_twinkle = 3.0;
// Pixels along each side of the square a glint covers. Glow's first blur works at half resolution
// and drops a single bright pixel, so a glint 1 pixel across never bloomed at any brightness.
// Raising it gives larger, blockier glints with wider halos.
uniform float glint_size = 2.0;
// World units of view over 540 pixels of height, zoom times the cosine of the tilt, past which the
// glints thin out with the square of the zoom, so the sea keeps as many glints per cell as at this
// view and far zooms don't fill with them. 66 is the farthest game step, 80 cells at 35°. Raising it
// lets far views keep more glints.
uniform float glint_reach = 66.0;

// The Ramps.Terrain values the glints read.
const int WATER = 0;
const int SNOW = 6;
const int FOAM = 7;

varying vec3 world_position;
// The Ramps.Terrain value whose ramp this pixel uses. Floats, because light() reads it.
varying float terrain;
// Ramp steps added to the light's position along the ramp, from grain, cliffs and ripples.
varying float step_offset;
// The share of the ramp full sun reaches. 1 on land and foam, and less in deeper water.
varying float ramp_reach;
// This pixel's position in screen pixels, measured from the world origin instead of the screen corner.
varying vec2 world_pixel;

// Ramp steps that the drifting ripple crests lift the water at cell. Two layers of the noise drift
// in different directions, and a crest is drawn where their values meet. That traces thin,
// wandering lines that change shape as the layers slide.
float ripple(vec2 cell) {
	vec2 ripple_uv = cell / ripple_scale;
	float a = texture(noise, ripple_uv + TIME * ripple_speed * vec2(0.6, 0.8)).r;
	float b = texture(noise, ripple_uv * 1.3 + vec2(0.41, 0.07) - TIME * ripple_speed * vec2(0.8, -0.3)).r;
	return ripple_steps * (1.0 - smoothstep(0.0, ripple_width, abs(a - b)));
}

// Ramp steps that a river's ripple crests lift the water at cell, where it runs along flow, a unit
// vector in cells. Averaging the noise along the flow smears it into streaks that lie along the
// river, and the crests are lines through those streaks, moved downstream. A noise layer moved by a
// direction that changes from cell to cell tears apart over time, so two layers half a cycle apart
// each start over in turn, and the one nearer its start shows more.
float river_ripple(vec2 cell, vec2 flow) {
	float crest = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float phase = fract(TIME * river_cycles + float(layer) * 0.5);
		vec2 moved = cell - flow * phase * river_speed / river_cycles + float(layer) * vec2(7.3, 12.1);
		float n = 0.0;
		for (int k = 0; k < 4; k++) {
			n += texture(noise, (moved - flow * (float(k) - 1.5) * river_streak / 3.0) / ripple_scale).r;
		}
		n *= 0.25;
		float line = 1.0 - smoothstep(0.0, river_ripple_width, abs(n - 0.5));
		crest += line * (1.0 - abs(2.0 * phase - 1.0));
	}
	return ripple_steps * crest;
}

// A random value from 0 to 1 for the glint_size square holding the pixel at pixel, drawn again
// glint_twinkle times a second. Each square keeps its own beat, so glints come and go one by one
// instead of all at once. An integer hash, because a sin() hash loses its randomness at the pixel
// counts far from the world origin.
float twinkle(vec2 pixel) {
	uvec2 p = uvec2(ivec2(floor(pixel / glint_size)));
	uint h = p.x * 1664525u ^ p.y * 1013904223u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	float beat = floor(TIME * glint_twinkle + float(h & 1023u) / 1024.0);
	h += uint(beat) * 3266489917u;
	h ^= h >> 15u;
	h *= 668265263u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65536.0;
}

// The share of pixels that glint here, for a pixel of ramp kind lit at lit, the facing times the
// shadow, and lifted offset steps by ripples. Water glints on its ripple crests, more where its
// mirror image of the light faces the camera. normal, light and view are view-space unit vectors.
float glint_share(int kind, float lit, float offset, vec3 normal, vec3 light, vec3 view) {
	if (kind == WATER && offset > glint_crest) {
		float toward = dot(reflect(-light, normal), view) * 0.5 + 0.5;
		return glint_water * mix(glint_away, 1.0, toward) * step(0.5, lit);
	}
	if (kind == SNOW) {
		return glint_snow * step(0.5, lit);
	}
	return 0.0;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// A cell's center sits at (column + 0.5, row + 0.5) in the world, which is its texel center.
	vec2 cell = world_position.xz;
	vec2 uv = cell / vec2(textureSize(height_map, 0));
	// The mesh's y scale is the summit height in world units.
	float summit = length(MODEL_MATRIX[1].xyz);

	float height = texture(height_map, uv).r;

	// The normal comes from the height texture instead of the mesh, so the shading keeps its detail on
	// coarse meshes far from the camera.
	vec3 world_normal = ground_normal(uv, height, summit);

	vec2 warp = warp_at(cell);
	int kind = material_at(cell, warp, height);

	float grain = texture(noise, cell / grain_scale + vec2(0.17, 0.73)).r - 0.5;
	step_offset = grain * 2.0 * grain_steps;
	// Only on land, so the foam drawn over the sea keeps its own light.
	if (height > 0.0) {
		step_offset += (min(height, 1.0) - 0.5) * height_steps;
	}
	// Cliffs draw in their own ramp, in rock's hue but darker, so a wall reads apart from walkable rock
	// in a cast shadow. Rock one step darker matched the shadow step. Strata every 5 world units, every
	// other one a step darker, broke into dark blotches on mountainsides near the walk limit, and streaks
	// down the fall line didn't show in the cliff's dark steps.
	if (kind != 0 && is_cliff(cell, warp)) {
		kind = 9;  // Ramps.Terrain.CLIFF
	}
	ramp_reach = 1.0;
	if (kind == 0) {
		float depth = -height;
		// Foam follows the distance from the coast, which is the depth over the sea floor's slope where
		// the floor slopes evenly. Measured in depth alone, a wide shallow whose floor stays near sea
		// level turned to foam all over, in blocks that showed the cells. A flat floor gives a long
		// distance, so foam only lines its coast. The slope is a central difference across two cells,
		// which, unlike the slope of the bilinear height, doesn't jump at cell borders.
		vec2 texel = 1.0 / vec2(textureSize(height_map, 0));
		vec2 slope = vec2(
			texture(height_map, uv + vec2(texel.x, 0.0)).r - texture(height_map, uv - vec2(texel.x, 0.0)).r,
			texture(height_map, uv + vec2(0.0, texel.y)).r - texture(height_map, uv - vec2(0.0, texel.y)).r) * 0.5;
		float coast = depth / max(length(slope), 1e-6);
		// Bands of foam lie along lines of equal distance, which follow the coast. Adding time to the
		// phase moves each band toward the shore, so they roll in and thin out as they near foam_reach.
		// The warp noise bends them, so they don't trace the coast exactly.
		float shore = 1.0 - coast / foam_reach;
		float phase = coast / foam_spacing + TIME * foam_speed + warp.x;
		// A river's current runs on into the sea in front of its mouth, and its flow's length fades
		// from 1 at the mouth to 0. The surf thins out where the current runs, so the coast's foam
		// doesn't close the mouth, and the river's ripples carry on and blend into the sea's.
		vec2 flow = texture(river_flow_map, uv).rg * (255.0 / 127.0) - 1.0;
		float current = smoothstep(0.1, 0.5, length(flow));
		float surf = 1.0 - current;
		if (coast < foam_edge * (1.0 + warp.y * 2.0) * surf || fract(phase) < foam_width * shore * surf) {
			kind = 7;  // Ramps.Terrain.FOAM, which keeps the grain and the full ramp.
		} else {
			ramp_reach = 1.0 - smoothstep(0.0, deep_water, depth);
			step_offset = mix(ripple(cell), river_ripple(cell, normalize(flow + vec2(1e-6))), current);
		}
	}
	// A river runs over cliffs too, as a waterfall. It keeps the slope's normal and the ramp's full
	// reach, so it shades like shallow water on the slope, and a lake is flat.
	if (height > 0.0 && is_fresh_water(cell, warp)) {
		kind = 0;  // Ramps.Terrain.WATER
		float cells_in = texture(water_depth_map, uv).r * 255.0;
		vec2 flow = texture(river_flow_map, uv).rg * (255.0 / 127.0) - 1.0;
		// Lakes are still and keep the sea's ripple. The flow fades to still where a river meets a
		// lake, so the two ripples blend there.
		float running = smoothstep(0.2, 0.6, length(flow));
		float inland = mix(1.0, smoothstep(0.0, river_mouth, height), running);
		ramp_reach = 1.0 - river_dark * inland * smoothstep(1.0, river_deep, cells_in);
		step_offset = mix(ripple(cell), river_ripple(cell, normalize(flow + vec2(1e-6))), running);
	}
	else if (height > 0.0 && fresh_water_at(cell, warp) > bank_edge) {
		step_offset -= bank_steps;
	}
	world_pixel = screen_pixel(world_position, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);

	// The fog covers unknown sea too, or the coast's outline would give the island's shape away.
	// It dithers out as it clears.
	if (is_fogged(cell, warp, dither(world_pixel))) {
		kind = 8;  // Ramps.Terrain.FOG
		ramp_reach = 1.0;
		// On a flat layer at sea level: each pixel samples where its view ray meets the sea, so the
		// patches lie flat over the land under the fog. Sampled by ground position, they ran down its
		// slopes in streaks. Laid out along the screen's axes instead, they slid across the screen
		// whenever the camera tilted or turned, since the island lies hundreds of units from the
		// origin those axes are measured from.
		vec3 back = INV_VIEW_MATRIX[2].xyz;
		vec2 layer = world_position.xz - back.xz * (world_position.y / max(back.y, 0.01));
		vec2 fog_uv = layer / fog_scale + TIME * fog_speed * vec2(0.6, 0.8);
		step_offset = (texture(noise, fog_uv).r - 0.5) * 2.0 * fog_steps;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	terrain = float(kind);
	ALBEDO = vec3(1.0);
}

void light() {
	float threshold = dither(world_pixel);
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Each light adds its own share, the sun or moon first and then the lamp. The web build's
	// Compatibility renderer can draw a shadowed lamp in a pass of its own, which can only add to what
	// the sun's pass drew, so neither share may depend on the other.
	if (LIGHT_IS_DIRECTIONAL) {
		// ATTENUATION is the sun's shadow, 0 in full shadow. The albedo is white, so this is the pixel's
		// color in sun or moonlight, tinted for the hour.
		// Fog takes no cast shadows, so fogged land shows only its slopes, and its shadows fall on known land.
		float attenuation = int(terrain) == 8 ? 1.0 : ATTENUATION;
		vec3 color = ramp_color(facing, attenuation, int(terrain), ramp_reach, step_offset, threshold, light_energy);
		// A glint draws the top step of foam on water, or of snow, past full brightness, so it blooms.
		float glints = glint_share(int(terrain), facing * attenuation * light_energy, step_offset, NORMAL, LIGHT, VIEW);
		float reach = 2.0 / PROJECTION_MATRIX[1][1] / VIEWPORT_SIZE.y * 540.0;
		glints *= min(1.0, pow(glint_reach / reach, 2.0));
		if (twinkle(world_pixel) < glints) {
			int ramp_row = int(terrain) == WATER ? FOAM : SNOW;
			color = texelFetch(ramps, ivec2(ramp_sizes[ramp_row] - 1, ramp_row), 0).rgb * glow_glint;
		}
		DIFFUSE_LIGHT += color * light_tint(threshold);
	} else if (int(terrain) != 8) {
		// ATTENUATION is the lamp's falloff with distance times its shadows, and Godot passes
		// LIGHT_COLOR as color times energy times π, so the two give the share of its full light here.
		vec3 lamp = lamp_color(int(terrain), ramp_reach, step_offset, threshold, ATTENUATION * LIGHT_COLOR.r / PI);
		float sun_facing = clamp(dot(NORMAL, normalize((VIEW_MATRIX * vec4(light_direction, 0.0)).xyz)), 0.0, 1.0);
		vec3 base = ramp_color(sun_facing, 1.0, int(terrain), ramp_reach, step_offset, threshold, light_energy) * light_tint(threshold);
		DIFFUSE_LIGHT += lamp_share(base, lamp);
	}
}
