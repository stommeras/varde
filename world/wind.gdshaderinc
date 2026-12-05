// The wind that Wind.apply() sets: its heading in world x and z, and the gusts as a ring of samples
// over time. A gust rolls downwind, so each point reads the ring further back the further downwind
// it lies.
global uniform vec2 wind_direction;
global uniform sampler2D wind_gusts;
global uniform float wind_gust_slot;
global uniform float wind_gust_lag;

// The gust's strength over point, in world x and z, from 0 in calm air to 1 in a full gust, as
// Wind.gust_at() gives it.
float wind_gust_at(vec2 point) {
	float size = float(textureSize(wind_gusts, 0).x);
	float slot = mod(wind_gust_slot - dot(point, wind_direction) * wind_gust_lag, size);
	int before = int(floor(slot));
	float a = texelFetch(wind_gusts, ivec2(before, 0), 0).r;
	float b = texelFetch(wind_gusts, ivec2(int(mod(float(before + 1), size)), 0), 0).r;
	return mix(a, b, fract(slot));
}
