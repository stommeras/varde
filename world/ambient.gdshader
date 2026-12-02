shader_type particles;
// Spawns and moves one Ambient.Kind of particle in the area around the camera. A spawn tries random
// cells until it finds one of the kind's ground that the fog has cleared from, and stays empty if
// none comes up, so the particles gather where their ground is. A particle that drifts over fog
// dies. Every kind moves with the wind that Wind sets.
//
// CUSTOM holds x: the particle's random phase, y: its age in seconds, z: its ramp position from 0 to 1.

#include "res://world/ground.gdshaderinc"

global uniform vec2 wind_direction;
global uniform float wind_gust;

// The Ambient.Kind this material spawns.
uniform int kind = 0;
// The share of spawns that try to find a cell at all, from Ambient.rate().
uniform float rate = 1.0;
// The middle of the spawn area and how far it reaches each way, in cells.
uniform vec2 area_center = vec2(0.0);
uniform float area_reach = 40.0;
// World units from sea level to the summit, IslandTerrain's height.
uniform float summit = 1.0;
// One byte per cell, tenths of a world unit from a leafy tree's foot to its crown, 0 without one.
uniform sampler2D crown_map : filter_nearest, repeat_disable;
// The kind's ramp as linear colors, darkest first, color_count of them.
uniform vec3 colors[5];
uniform int color_count = 1;

// Random cells a spawn tries. Raising it fills sparse ground, such as lone birches, more fully.
const int TRIES = 24;
// World units of a wind line at the middle of its life. It grows from nothing and shrinks back.
const float LINE_LENGTH = 1.6;
// Seconds of fade in and out at the ends of a particle's life, on the dither.
const float FADE_IN = 0.2;
const float FADE_OUT = 0.4;

const int WIND_LINE = 0;
const int LEAF = 1;
const int SPINDRIFT = 2;
const int SPRAY = 3;
const int FIREFLY = 4;
const int FLUFF = 5;

// A PCG hash step that returns the next random value from 0 to 1.
float next_random(inout uint state) {
	state = state * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	word = (word >> 22u) ^ word;
	return float(word) / 4294967295.0;
}

float ground_at(vec2 point) {
	return max(texture(height_map, point / vec2(textureSize(height_map, 0))).r, 0.0) * summit;
}

int ground_kind(ivec2 cell) {
	return int(round(texelFetch(material_map, cell, 0).r * 255.0));
}

bool near_land(vec2 point) {
	for (int i = 0; i < 4; i++) {
		vec2 offset = vec2(float(i == 0) - float(i == 1), float(i == 2) - float(i == 3)) * 2.0;
		if (texture(height_map, (point + offset) / vec2(textureSize(height_map, 0))).r > 0.0) {
			return true;
		}
	}
	return false;
}

// The world units above the ground at which kind spawns on point, or below 0 where it doesn't.
float spawn_height(vec2 point, float random) {
	ivec2 cell = ivec2(floor(point));
	ivec2 size = textureSize(material_map, 0);
	if (any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, size)) || clear_of(cell) < 1.0) {
		return -1.0;
	}
	float height = texelFetch(height_map, cell, 0).r;
	int ground = ground_kind(cell);
	if (kind == WIND_LINE) {
		return 0.6 + random;
	} else if (kind == LEAF) {
		float crown = texelFetch(crown_map, cell, 0).r * 25.5;
		return crown > 0.0 ? crown + random * 0.4 - 0.2 : -1.0;
	} else if (kind == SPINDRIFT) {
		return height > 0.0 && ground == 6 ? 0.05 : -1.0;  // Ramps.Terrain.SNOW
	} else if (kind == SPRAY) {
		return height <= 0.0 && near_land(point) ? 0.05 : -1.0;
	} else if (kind == FIREFLY) {
		bool wet = ground == 4 || texelFetch(fresh_water_map, cell, 0).r > 0.0;  // Ramps.Terrain.MARSH
		return height > 0.0 && wet ? 0.3 + random * 0.8 : -1.0;
	} else if (kind == FLUFF) {
		return height > 0.0 && ground == 2 ? 0.2 + random * 0.4 : -1.0;  // Ramps.Terrain.GRASS
	}
	return -1.0;
}

void start() {
	uint state = NUMBER * 2654435761u ^ RANDOM_SEED;
	ACTIVE = false;
	CUSTOM = vec4(next_random(state) * 100.0, 0.0, next_random(state), 0.0);
	VELOCITY = vec3(0.0);
	if (next_random(state) < rate) {
		for (int i = 0; i < TRIES; i++) {
			vec2 point = area_center + (vec2(next_random(state), next_random(state)) * 2.0 - 1.0) * area_reach;
			float above = spawn_height(point, next_random(state));
			if (above >= 0.0) {
				TRANSFORM = mat4(1.0);
				TRANSFORM[3].xyz = vec3(point.x, ground_at(point) + above, point.y);
				ACTIVE = true;
				break;
			}
		}
	}
	if (kind == SPRAY) {
		VELOCITY = vec3(wind_direction.x, 0.0, wind_direction.y) * (0.5 + wind_gust) + vec3(0.0, 1.8 + CUSTOM.z, 0.0);
	}
}

void process() {
	float phase = CUSTOM.x;
	float age = CUSTOM.y + DELTA;
	CUSTOM.y = age;
	vec3 wind = vec3(wind_direction.x, 0.0, wind_direction.y);
	vec3 across = vec3(-wind_direction.y, 0.0, wind_direction.x);
	vec3 position = TRANSFORM[3].xyz;
	float ground = ground_at(position.xz);
	if (kind == WIND_LINE) {
		VELOCITY = wind * (4.0 + 6.0 * wind_gust);
	} else if (kind == LEAF) {
		// A leaf flutters across the wind as it falls, and lies still once it lands.
		VELOCITY = position.y > ground + 0.02
			? wind * (0.3 + 3.0 * wind_gust) + across * sin(age * 3.0 + phase) * 0.5 + vec3(0.0, -0.45, 0.0)
			: vec3(0.0);
	} else if (kind == SPINDRIFT) {
		VELOCITY = wind * (2.0 + 5.0 * wind_gust) + vec3(0.0, 0.4 * (1.0 - age / LIFETIME), 0.0);
	} else if (kind == SPRAY) {
		VELOCITY.y -= 5.0 * DELTA;
	} else if (kind == FIREFLY) {
		VELOCITY = vec3(sin(age * 0.7 + phase), sin(age * 1.3 + phase) * 0.3, cos(age * 0.9 + phase)) * 0.3 + wind * 0.1;
	} else if (kind == FLUFF) {
		VELOCITY = wind * (0.4 + 1.5 * wind_gust) + vec3(0.0, sin(age * 1.1 + phase) * 0.1, 0.0);
	}
	// Nothing sinks into the ground, and nothing stays over land the fog still hides.
	TRANSFORM[3].y = max(position.y, ground + 0.01);
	if (clear_of(ivec2(floor(position.xz))) < 1.0) {
		ACTIVE = false;
	}

	float shown = clamp(min(age / FADE_IN, (LIFETIME - age) / FADE_OUT), 0.0, 1.0);
	float position_on_ramp = mix(0.4, 1.0, CUSTOM.z);
	if (kind == WIND_LINE) {
		// Faint: at most half the line's pixels draw, in the ramp's lightest steps.
		shown *= 0.5;
		float stretch = LINE_LENGTH * sin(3.14159 * clamp(age / LIFETIME, 0.0, 1.0));
		TRANSFORM[0].xyz = wind * stretch;
		TRANSFORM[1].xyz = vec3(0.0, 1.0, 0.0);
		TRANSFORM[2].xyz = across;
		position_on_ramp = mix(0.7, 1.0, CUSTOM.z);
	} else if (kind == SPRAY) {
		// Only the foam's lightest step, which stands out against the foam bands below.
		position_on_ramp = 1.0;
	} else if (kind == LEAF) {
		// A turning leaf shows its light and dark side in turn.
		position_on_ramp = sin(age * 6.0 + phase) > 0.0 ? 1.0 : 0.4;
	} else if (kind == FIREFLY) {
		// A firefly glows for a moment every few seconds.
		float glow = smoothstep(0.6, 1.0, sin(age * 1.6 + phase));
		shown *= glow;
		position_on_ramp = glow;
	}
	// The ramp step dims toward the darkest as the light fades at the swap between sun and moon, as
	// the terrain falls to its shade step. Fireflies glow on their own.
	float light = kind == FIREFLY ? 1.0 : mix(0.4, 1.0, light_energy);
	int ramp_step = clamp(int(position_on_ramp * light * float(color_count - 1) + 0.5), 0, color_count - 1);
	COLOR = vec4(colors[ramp_step], shown);
}
