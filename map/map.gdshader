shader_type canvas_item;
// Draws the map screen as ink on paper from the island's grids and the player's knowledge. It runs
// at screen resolution, and the lines follow curves through the cells instead of their edges. Unknown
// cells stay blank paper. Seen cells get the coast, rivers, lakes, a wash over the sea, faint outlines
// of forest and snow, and contour lines on land.
//
// The colors come from Ramps.MAP as plain vec4 uniforms. The 2D renderer works in sRGB with HDR 2D
// off, so the values go out as they are, with no source_color decoding.

uniform sampler2D height_map : filter_nearest;
uniform sampler2D material_map : filter_nearest;
uniform sampler2D fresh_water_map : filter_nearest;
uniform sampler2D knowledge_map : filter_nearest;
// True while god mode shows the whole island, drawn as seen without marking any cell known.
uniform bool show_all = false;
// Screen pixels per cell, set as the map zooms, so a line keeps its width in pixels at every zoom.
uniform float zoom = 1.0;

uniform vec4 paper_stain;
uniform vec4 paper;
uniform vec4 paper_land;
uniform vec4 ink;
uniform vec4 ink_faded;
uniform vec4 water_ink;
uniform vec4 sea_wash;
// The middle step of each Ramps.Terrain ramp, in the enum's order.
uniform vec4 ground[10];
// How far known land takes its ground's color over the paper. 0 leaves plain paper, 1 paints the
// ground's own color, and between gives a watercolor wash.
uniform float land_tint = 0.0;

// Height-map units between two contour lines, where the summit is 1.0. Lowering it draws more lines.
// At 0.04 a line runs every 4 world units, 40 m, and every fifth, the dark one, every 20. At 0.02 the
// sides of the massifs turned into solid bands of ink.
uniform float contour_interval = 0.04;
// Width in screen pixels of the thin contours and the outlines.
uniform float thin_width = 1.0;
// Width in screen pixels of the coast and every fifth contour at zoom 1. It grows with the zoom, but
// slower, so the lines stay slim close up.
uniform float thick_width = 1.0;
// Share of paper pixels stained one step darker, the grain of the aged paper. 0 gives a clean sheet.
uniform float grain = 0.06;
// Distance from the middle of the sheet, in halves of its width, at which the edges start to yellow.
// Raising it pushes the stained edge outward.
uniform float stain_start = 0.85;

// The Ramps.Terrain values the shader outlines, set from world/ramps.gd.
uniform int forest;
uniform int snow;
const int SIZE = 1024;

// Each cell's value at the far edge of the grid repeats, so the edge draws no coast or contour.
ivec2 clamped(ivec2 cell) {
	return clamp(cell, ivec2(0), ivec2(SIZE - 1));
}

float height_at(ivec2 cell) {
	return texelFetch(height_map, clamped(cell), 0).r;
}

int material_at(ivec2 cell) {
	return int(round(texelFetch(material_map, clamped(cell), 0).r * 255.0));
}

bool water_at(ivec2 cell) {
	return texelFetch(fresh_water_map, clamped(cell), 0).r > 0.0;
}

int level_at(ivec2 cell) {
	if (show_all) {
		return 1;  // Knowledge.Level.SEEN
	}
	return int(round(texelFetch(knowledge_map, clamped(cell), 0).r * 255.0));
}

// A value from 0 to 1 per cell and salt, from an integer hash. The usual fract(sin()) hash lost
// precision at cell coordinates in the hundreds and drew the grain as diagonal hatching.
float hash(ivec2 cell, uint salt) {
	uint h = uint(cell.x) * 374761393u + uint(cell.y) * 668265263u + salt * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float(h ^ (h >> 16u)) / 4294967295.0;
}

// True when a line of width runs over a pixel, distance pixels from the line's middle. Lines are cut
// at whole pixels and never blended, to match the game's pixel art. Below a width of 1 they get gaps.
bool on_line(float distance, float width) {
	return distance <= width * 0.5;
}

// Pixels from the point to where a field, its value in x and its slope per cell in yz, crosses value.
// Negative below it.
float pixels_past(vec3 field, float value) {
	return (field.x - value) / max(length(field.yz), 1e-6) * zoom;
}

// True on the outline of an area whose field, summed over land cells with a weight of land in all, is
// 0 at its edge and half of land on either side.
bool on_outline(vec3 area, float land) {
	if (zoom < 1.0) {
		// The field levels out a cell from the edge, which is less than a pixel here, so the line takes
		// half its width from each side. The reach, in cells, stops just short of the level part.
		float reach = min(0.5 * thin_width / zoom, 0.99);
		return abs(area.x) < (reach - 0.5 * reach * reach) * land;
	}
	// On the inner side of the edge only. A straight edge runs between two rows of pixels, and a line
	// centered on it reached neither.
	float inside = pixels_past(area, 0.0);
	return inside >= 0.0 && inside < thin_width;
}

void fragment() {
	vec2 at = UV * float(SIZE);
	ivec2 cell = ivec2(at);
	ivec2 pixel = ivec2(at * max(zoom, 1.0));
	vec2 from_middle = abs(UV - 0.5) * 2.0;
	bool stained = hash(pixel, 0u) < grain
		|| hash(pixel, 1u) < smoothstep(stain_start, 1.0, max(from_middle.x, from_middle.y));

	// Quadratic B-spline weights over the 3x3 cells around the point and their slopes. Blending the
	// cells with them turns the grid's steps into smooth curves. Linear filtering would leave corners
	// where a line crosses a cell, and WebGL can't filter the height map's 32-bit floats anyway.
	vec2 f = fract(at) - 0.5;
	vec2 weight[3] = vec2[](0.5 * (0.5 - f) * (0.5 - f), 0.75 - f * f, 0.5 * (0.5 + f) * (0.5 + f));
	vec2 slope[3] = vec2[](f - 0.5, -2.0 * f, f + 0.5);
	// Each field is its value in x and its slope per cell in yz. Fresh water, woods and snow have their
	// threshold taken off per land cell, so they cross 0 at their edge and the sea counts for neither
	// side. Without that, forest by the sea got an outline along the coast and rivers stopped short of it.
	vec3 height = vec3(0.0);
	vec3 known = vec3(0.0);
	vec3 fresh = vec3(0.0);
	vec3 woods = vec3(0.0);
	vec3 white = vec3(0.0);
	vec4 wash = vec4(0.0);
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			ivec2 near = cell + ivec2(x - 1, y - 1);
			vec3 w = vec3(weight[x].x * weight[y].y, slope[x].x * weight[y].y, weight[x].x * slope[y].y);
			float h = height_at(near);
			height += w * h;
			known += w * float(level_at(near) > 0);
			if (h > 0.0) {
				int terrain = material_at(near);
				// Below a half, so a river one cell wide stays whole where it runs diagonally.
				fresh += w * (float(water_at(near)) - 0.42);
				woods += w * (float(terrain == forest) - 0.5);
				white += w * (float(terrain == snow) - 0.5);
				wash += vec4(ground[terrain].rgb, 1.0) * w.x;
			}
		}
	}
	// How far below its threshold fresh is half a pixel from the middle of a river one cell wide. Such a
	// river comes out 1.1 cells wide, which below zoom 1 can fall between two pixels. Drawn out to here
	// it is a whole pixel wide and has no gaps.
	float past_middle = max(1.5 - 0.5 / zoom, 0.0);
	float bank = min(0.5 * past_middle * past_middle - 0.42, 0.0);
	COLOR = stained ? paper_stain : paper;
	if (pixels_past(known, 0.5) >= 0.0) {
		float shore = pixels_past(height, 0.0);
		float thick_line = max(thick_width * pow(zoom, 0.3), 1.0);
		if (on_line(abs(shore), thick_line)) {
			COLOR = ink;
		} else if (shore < 0.0) {
			// The sea the player has seen under a pale wash, so the coast reads from both sides. A
			// checkered wash blended back into the paper at zoom 1 and below.
			COLOR = sea_wash;
		} else if (fresh.x >= bank * wash.a) {
			COLOR = water_ink;
		} else {
			COLOR = mix(paper_land, vec4(wash.rgb / max(wash.a, 1e-6), 1.0), land_tint);
			float band = round(height.x / contour_interval);
			bool outline = on_outline(woods, wash.a) || on_outline(white, wash.a);
			// Dashes of a cell or two, or of as many pixels below zoom 1, where whole cells gave uneven gaps.
			// A checkerboard would draw a diagonal edge solid or not at all.
			ivec2 dash = ivec2(at * min(zoom, 1.0));
			bool thick = int(band) % 5 == 0;
			if (band > 0.0 && on_line(abs(pixels_past(height, band * contour_interval)), thick ? thick_line : thin_width)) {
				// Where the contours stand closer than a few pixels the thin ones fade, or a cliff
				// would turn into a solid band of ink. Below zoom 1 the thick ones fade, since a line
				// can't get thinner than a pixel and they crowded the whole island.
				float gap = contour_interval / max(length(height.yz), 1e-6) * zoom;
				float strength = thick ? min(zoom * 1.3, 1.0) : mix(0.4, 1.0, smoothstep(1.0, 3.0, gap));
				COLOR = mix(COLOR, thick ? ink : ink_faded, strength);
			} else if (outline && (dash.x + 2 * dash.y) % 4 < 2) {
				COLOR = ink_faded;
			}
		}
	}
}
