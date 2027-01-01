shader_type canvas_item;
// The realm's painted ground (RealmGround): TEXTURE is the material map, one texel per square
// (r: 0 = none: the tiles underneath show, 1..n = a ground texture in `atlas`, 256 px each, a row per
// texture with its 3 variants side by side, laid in big crisp-edged patches so no repeat shows; g: a cliff top;
// g under 0.5: a land border;
// b: how high the ground lies (RealmGround.RANK): the lower of two grounds gets a thin dark rim).
// Each game pixel shows ONE square's texture: the square is picked with the pixel's place pushed about
// by value noise, snapped to `chunk`-px blocks, so a road's edge is crisp, chunky and irregular (no blur).
// A cliff (wall) reads as raised from every side: a lit rim on its north and west edges, a shaded face
// under its south edge, a darker side face on its east edge, and a cast shadow on the ground beside them.
// Textures from water_first on are water: they ripple (each pixel row and column sways a pixel or two).
// One quad covers the whole realm: no screen seams.

#include "res://light/painted_gloom.gdshaderinc"

uniform int stage = 0;           // the gloom stage (GloomLight.track keeps it up to date)
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform int count = 1;            // textures in the atlas
uniform vec3 earth[48];           // each texture's colour shift (RealmGround.EARTH), white = as painted
uniform float chunk = 2.0;        // px: an edge is made of blocks this size
uniform float vary = 150.0;       // px across a patch of one variant
uniform float face = 0.8;         // how tall a cliff's south face is, in squares
uniform int water_first = 999;    // the first water texture
uniform float ripple = 1.5;       // px the water sways
uniform float tex_size = 256.0;
uniform float tile = 32.0;
uniform float wobble = 0.35;      // how far (in squares) the noise moves an edge
uniform float rim = 0.74;         // the lower ground's brightness in the 1-block rim along an edge
uniform float side = 0.2;         // how wide a cliff's east side face is, in squares
uniform float near = 0.14;        // how wide the dark foot along a cliff's north and west edges is, in squares
uniform float shade = 0.26;       // how far a cliff's shadow reaches over the ground, in squares

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

vec4 tex_at(int m, vec2 px, float time) {
	if (m <= 0 || m > count) return vec4(0.0);
	if (m >= water_first) {
		px += floor(vec2(sin(time * 1.3 + px.y * 0.19), cos(time * 1.1 + px.x * 0.15)) * ripple + 0.5);
	}
	vec2 pb = floor(px / chunk) * chunk;                 // patches of ONE variant each, with a crisp ragged edge
	float rag = (noise(pb / 5.0 + 5.3) - 0.5) * 0.1;
	float na = noise(pb / vary + float(m) * 7.1) + rag;
	float nb = noise(pb / vary + float(m) * 3.7 + 40.0) + rag;
	int v = nb > 0.62 ? 2 : (na > 0.5 ? 1 : 0);
	ivec2 t = ivec2(mod(px + vec2(float(v) * 97.0, float(v) * 53.0), tex_size));
	vec4 col = texelFetch(atlas, t + ivec2(v, m - 1) * int(tex_size), 0);
	return vec4(col.rgb * earth[m - 1], col.a);
}

// How far (in squares) the noise pushes pixel block pb.
vec2 warp(vec2 pb) {
	vec2 n = vec2(noise(pb / 23.0), noise(pb / 23.0 + 17.3)) - 0.5;
	vec2 n2 = vec2(noise(pb / 7.0 + 3.1), noise(pb / 7.0 + 9.7)) - 0.5;
	return (n * 2.0 + n2 * 0.6) * wobble;
}

// (Macros: TEXTURE can't be handed to a function.) The map texel of square c, of the square pixel
// block pb shows, and: is square c a cliff top?
#define map_at(c) texelFetch(TEXTURE, clamp(c, ivec2(0), cells - 1), 0)
#define map_of(pb) map_at(ivec2(floor((pb) / tile + warp(pb))))
#define mark_at(c) int(round(map_at(c).g * 255.0))
#define cliff_at(c) (map_at(c).g > 0.5)

void fragment() {
	ivec2 cells = textureSize(TEXTURE, 0);
	vec2 px = floor(UV * vec2(cells) * tile);           // this game pixel
	vec2 pb = floor(px / chunk) * chunk + chunk * 0.5;  // its block
	vec2 q = pb / tile + warp(pb);
	ivec2 c = ivec2(floor(q));
	vec2 fr = fract(q);
	vec4 t = map_at(c);
	int m = int(round(t.r * 255.0));
	vec4 col = tex_at(m, px, TIME);
	bool here = t.g > 0.5;
	int mark = here ? 0 : int(round(t.g * 255.0));       // a land border (RealmBorders.MARK): 50 forest, 75 the fall, 100 a gorge
	float drop = -1.0;                                   // px below a gorge's far lip
	if (mark == 100) {
		drop = fr.y * tile;
		for (int k = 1; k < 8 && mark_at(c - ivec2(0, k)) == 100; k++) drop += tile;
	}
	else if (mark == 0 && !here && fr.y < 0.28 && mark_at(c - ivec2(0, 1)) == 100) drop = 76.0;      // the near bank is undercut
	if (drop >= 0.0 || mark == 75) {                     // the river, running west
		int mr = mark > 0 ? m : int(round(map_at(c - ivec2(0, 1)).r * 255.0));
		float fast = mark == 75 ? 60.0 : 26.0;
		vec2 f = vec2(px.x + floor(TIME * fast), px.y);
		float foam = noise(vec2(f.x / 17.0, f.y / 2.6));
		col = tex_at(mr, f, 0.0);
		col.rgb *= mark == 75 ? 1.1 : 0.58;                // deep and dark between its walls
		bool pours = mark == 75 && mark_at(c - ivec2(1, 0)) == 100;                     // over the edge, into the gorge
		if (pours) foam = noise(vec2(px.x / 2.6, (px.y - floor(TIME * 70.0)) / 15.0)) + (mark_at(c + ivec2(0, 1)) != 75 && fr.y > 0.55 ? 0.3 : 0.0);
		float top = pours ? 0.45 : mark == 75 ? 0.6 : 0.68;
		if (foam > top) col.rgb = mix(col.rgb, vec3(0.66, 0.74, 0.78), mark == 75 ? 0.75 : 0.34);
		if (drop >= 0.0 && drop < 62.0) col.rgb = tex_at(mr, vec2(px.x * 2.0, px.y), 0.0).rgb * 0.32;       // the dark under the rock face
		else if (drop >= 0.0) {                          // a little mist at its foot
			float mist = noise(vec2((px.x + TIME * 5.0) / 31.0, px.y / 9.0));
			float thick = drop < 100.0 ? 1.1 : 0.5;
			col.rgb = mix(col.rgb, vec3(0.5, 0.56, 0.6), floor(clamp(mist - 0.4, 0.0, 0.5) * 8.0) / 8.0 * thick);
		}
	}
	ivec2 flat_c = ivec2(floor(pb / tile));
	if (mark == 100 && drop < 24.0 && mark_at(flat_c) == 0 && flat_c.y < c.y + 1) {     // the edge wobbled up past the lip: still land
		col = tex_at(int(round(map_at(flat_c).r * 255.0)), px, 0.0);
	}
	else if (!here && mark == 0 && fr.y > 0.9 && mark_at(c + ivec2(0, 1)) == 100) col.rgb *= 1.25;      // the lit lip
	else if (mark == 50) col.rgb *= 0.45;                // dark under the trees
	bool lower = false;                                  // a higher ground right beside this block?
	for (int k = 0; k < 4; k++) {
		vec2 d = k == 0 ? vec2(1, 0) : (k == 1 ? vec2(-1, 0) : (k == 2 ? vec2(0, 1) : vec2(0, -1)));
		lower = lower || map_of(pb + d * chunk).b > t.b + 0.01;
	}
	if (lower && drop < 0.0) col.rgb *= rim;
	bool cn = cliff_at(c - ivec2(0, 1)), cs = cliff_at(c + ivec2(0, 1));
	bool cw = cliff_at(c - ivec2(1, 0)), ce = cliff_at(c + ivec2(1, 0));
	bool cnw = cliff_at(c - ivec2(1, 1));
	float foot = face - 0.5;                             // how far the south face reaches into the square below
	float depth = -1.0;                                  // the south face: 0 at the lip .. 1 at its foot
	if (here && !cs && fr.y > 0.5) depth = (fr.y - 0.5) / face;
	if (!here && cn && fr.y < foot) depth = (fr.y + 0.5) / face;
	if (depth >= 0.0) {
		int mt = int(round(map_at(here ? c : c - ivec2(0, 1)).r * 255.0));
		vec3 rock = tex_at(mt, vec2(px.x, px.y * 2.5), 0.0).rgb;              // the same rock, stretched into strata
		float crack = step(0.86, hash(vec2(floor(px.x / 2.0) * 2.0 + floor(depth * 3.0) * 31.0, float(c.y))));    // a few upright cracks
		col = vec4(depth < 0.09 ? rock * 1.35 : rock * (0.6 - 0.24 * depth - 0.14 * crack), 1.0);
	}
	else if (here) {                                     // the top's other edges: a dark line; north and west also a lit rim
		float d = 1.0;
		if (!cn) d = min(d, fr.y);
		if (!cw) d = min(d, fr.x);
		float e = ce ? 1.0 : 1.0 - fr.x;
		if (e < 0.08) col.rgb *= 0.55;
		else if (d < 0.26) col.rgb *= d < 0.08 ? 0.55 : 1.16;
	}
	else if ((cw && fr.x < side) || (cnw && !cn && fr.x < side && fr.y < foot)) {      // the east side face, in shade
		int mt = int(round(map_at(c - ivec2(1, cw ? 0 : 1)).r * 255.0));
		vec3 rock = tex_at(mt, vec2(px.x * 2.5, px.y), 0.0).rgb;
		col = vec4(rock * (fr.x < 0.04 ? 0.4 : 0.52), 1.0);
	}
	else if (m > 0) {                                    // the cliff's shadow on the ground: south and east (the light is top left)
		bool dark = (cn && fr.y < foot + shade) || (cw && fr.x < side + shade)
			|| (cnw && fr.x < side + shade && fr.y < foot + shade);
		if (dark) col.rgb *= 0.6;
		else if ((cs && fr.y > 1.0 - near) || (ce && fr.x > 1.0 - near)) col.rgb *= 0.84;     // north and west: a thin dark foot
	}
	col.rgb = gloom_grade(col.rgb, stage);
	COLOR = col;
}
