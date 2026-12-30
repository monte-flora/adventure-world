shader_type canvas_item;
// The realm's painted ground (RealmGround): TEXTURE is the material map, one texel per square
// (r: 0 = none: the tiles underneath show, 1..n = a ground texture in `atlas`, 256 px each, a row per
// texture with its 3 variants side by side, mixed in big soft patches so no repeat shows; g: a cliff top).
// Under a cliff's south edge the rock drops as a shaded face with a lit lip: walls join up as one cliff.
// Textures from water_first on are water: they ripple (each pixel row and column sways a pixel or two).
// Each pixel blends the 4 nearest squares' textures, with the square edges pushed about by value
// noise so a road's edge wobbles like trodden earth. One quad covers the whole realm: no screen seams.

#include "res://light/painted_gloom.gdshaderinc"

uniform int stage = 0;           // the gloom stage (GloomLight.track keeps it up to date)
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform int count = 1;            // textures in the atlas
uniform float vary = 150.0;       // px across a patch of one variant
uniform float face = 0.8;         // how tall a cliff's south face is, in squares
uniform int water_first = 999;    // the first water texture
uniform float ripple = 1.5;       // px the water sways
uniform float tex_size = 256.0;
uniform float tile = 32.0;
uniform float wobble = 0.35;      // how far (in squares) the noise moves an edge
uniform float soft = 0.3;         // half-width of the blend between two squares (0..0.5 of a square)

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
	float na = noise(px / vary + float(m) * 7.1);
	float nb = noise(px / vary + float(m) * 3.7 + 40.0);
	float a = smoothstep(0.42, 0.58, na), b = smoothstep(0.55, 0.7, nb);
	vec4 col = vec4(0.0);
	for (int v = 0; v < 3; v++) {
		float w = v == 0 ? (1.0 - a) * (1.0 - b) : (v == 1 ? a * (1.0 - b) : b);
		ivec2 t = ivec2(mod(px + vec2(float(v) * 97.0, float(v) * 53.0), tex_size));
		col += texelFetch(atlas, t + ivec2(v, m - 1) * int(tex_size), 0) * w;
	}
	return col;
}

bool cliff_at(sampler2D map, ivec2 c, ivec2 cells) {
	return texelFetch(map, clamp(c, ivec2(0), cells - 1), 0).g > 0.5;
}

void fragment() {
	ivec2 cells = textureSize(TEXTURE, 0);
	vec2 px = floor(UV * vec2(cells) * tile);           // this game pixel
	vec2 n = vec2(noise(px / 23.0), noise(px / 23.0 + 17.3)) - 0.5;
	vec2 n2 = vec2(noise(px / 7.0 + 3.1), noise(px / 7.0 + 9.7)) - 0.5;
	vec2 q = px / tile + (n * 2.0 + n2 * 0.6) * wobble - 0.5;
	ivec2 b = ivec2(floor(q));
	vec2 f = smoothstep(vec2(0.5 - soft), vec2(0.5 + soft), fract(q));
	vec4 col = vec4(0.0);
	for (int j = 0; j < 2; j++) {
		for (int i = 0; i < 2; i++) {
			ivec2 c = clamp(b + ivec2(i, j), ivec2(0), cells - 1);
			int m = int(round(texelFetch(TEXTURE, c, 0).r * 255.0));
			float w = (i == 0 ? 1.0 - f.x : f.x) * (j == 0 ? 1.0 - f.y : f.y);
			col += tex_at(m, px, TIME) * w;
		}
	}
	// the cliff's south face: from the middle of the lowest cliff square down into the square below it
	vec2 qc = q + 0.5;
	ivec2 oc = ivec2(floor(qc));
	float fy = fract(qc.y);
	bool here = cliff_at(TEXTURE, oc, cells);
	float depth = -1.0;                                  // 0 at the lip .. 1 at the foot of the face
	if (here && !cliff_at(TEXTURE, oc + ivec2(0, 1), cells) && fy > 0.5) depth = (fy - 0.5) / face;
	if (!here && cliff_at(TEXTURE, oc - ivec2(0, 1), cells) && fy < face - 0.5) depth = (fy + 0.5) / face;
	if (depth >= 0.0) {
		ivec2 top = here ? oc : oc - ivec2(0, 1);
		int m = int(round(texelFetch(TEXTURE, clamp(top, ivec2(0), cells - 1), 0).r * 255.0));
		vec3 rock = tex_at(m, vec2(px.x, px.y * 2.5), 0.0).rgb;               // the same rock, stretched into strata
		float crack = step(0.86, hash(vec2(floor(px.x / 2.0) * 2.0 + floor(depth * 3.0) * 31.0, float(top.y))));    // a few upright cracks
		col = vec4(depth < 0.09 ? rock * 1.25 : rock * (0.7 - 0.22 * depth - 0.12 * crack), 1.0);
	}
	else if (here) {                                     // the top's other edges: a dark line, then a lit rim
		float fx = fract(qc.x);
		float d = 1.0;
		if (!cliff_at(TEXTURE, oc - ivec2(0, 1), cells)) d = min(d, fy);
		if (!cliff_at(TEXTURE, oc - ivec2(1, 0), cells)) d = min(d, fx);
		if (!cliff_at(TEXTURE, oc + ivec2(1, 0), cells)) d = min(d, 1.0 - fx);
		if (d < 0.26) {
			int m = int(round(texelFetch(TEXTURE, oc, 0).r * 255.0));
			col = vec4(tex_at(m, px, 0.0).rgb * (d < 0.08 ? 0.55 : 1.16), 1.0);
		}
	}
	col.rgb = gloom_grade(col.rgb, stage);
	COLOR = col;
}
