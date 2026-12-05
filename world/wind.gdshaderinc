// The wind that Wind.apply() sets: its heading in world x and z, and the gusts as a pattern that
// drifts downwind, with the bar the pattern must clear for a gust.
global uniform vec2 wind_direction;
global uniform sampler2D wind_gusts;
global uniform float wind_gust_texel;
global uniform vec2 wind_gust_drift;
global uniform vec2 wind_gust_bar;

// The gust's strength over point, in world x and z, from 0 in calm air to 1 in a full gust, as
// Wind.gust_at() gives it. The pattern repeats, so the four texels around the point wrap.
float wind_gust_at(vec2 point) {
	vec2 size = vec2(textureSize(wind_gusts, 0));
	vec2 at = point / wind_gust_texel - wind_gust_drift;
	vec2 cell = floor(at);
	vec2 f = at - cell;
	ivec2 a = ivec2(mod(cell, size));
	ivec2 b = ivec2(mod(cell + 1.0, size));
	float top = mix(texelFetch(wind_gusts, a, 0).r, texelFetch(wind_gusts, ivec2(b.x, a.y), 0).r, f.x);
	float bottom = mix(texelFetch(wind_gusts, ivec2(a.x, b.y), 0).r, texelFetch(wind_gusts, b, 0).r, f.x);
	return smoothstep(wind_gust_bar.x, wind_gust_bar.y, mix(top, bottom, f.y));
}
