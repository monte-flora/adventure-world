// The dark over the world (B3): ink0 at `darkness` alpha, cut by light pools as a soft glow: each pool
// is clear to `soft_from` of its radius, then a smoothstep out to its edge. Pools multiply, so
// overlaps blend with no seam. The lit part gets a faint `warm` wash (`warm_alpha` at the centre).
// Same rule as GloomLight.darkness_at() and warm_at(). GLSL ES 3.0 only, so it runs in the web export.
shader_type canvas_item;

const int MAX_POOLS = 16;
uniform vec4 ink : source_color = vec4(0.043, 0.039, 0.071, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.773, 0.416, 1.0);
uniform float warm_alpha = 0.16;
uniform float soft_from = 0.3;
uniform float darkness = 0.0;
uniform vec2 rect_size = vec2(960.0, 540.0);
uniform int count = 0;
uniform vec2 pools[MAX_POOLS];
uniform float radii[MAX_POOLS];

void fragment() {
	vec2 p = UV * rect_size;
	float k = 1.0;
	for (int i = 0; i < MAX_POOLS; i++) {
		if (i >= count) {
			break;
		}
		k *= smoothstep(soft_from, 1.0, distance(p, pools[i]) / max(radii[i], 0.001));
	}
	float a = darkness * k;
	float g = warm_alpha * (1.0 - k);
	COLOR = vec4((ink.rgb * a + warm.rgb * g) / max(a + g, 0.0001), a + g);
}
