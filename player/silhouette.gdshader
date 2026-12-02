shader_type spatial;
// Draws the parts of the figure that terrain hides as a flat silhouette. It is the next pass of every
// part's material, so it draws each part again after the opaque pass, over everything. Every part
// writes 1 to the stencil buffer where it shows, and this pass draws only where the stencil isn't 1.
// So a part hidden behind another part of the figure, such as the pack behind the torso, draws
// nothing, and only terrain or ground details in front leave the silhouette.
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

// Figure sets it from Ramps.FIGURE.
uniform vec3 color : source_color;
// World height of the water's surface while the figure wades, set by Figure.wade(). The part below
// it is under the water, not behind a hill, so it draws no silhouette.
uniform float waterline = -1e9;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < waterline) {
		discard;
	}
	ALBEDO = color;
}
