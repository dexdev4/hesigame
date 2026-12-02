shader_type spatial;
render_mode cull_disabled, shadows_disabled;   // (no shadow maps: a leaf sits in its own crown, which would shadow it black; it is shaded by the crown's normals instead)
// The leaves over the crowns of the trees and bushes, and the needle fronds on the spruces (scripts/flora.gd
// Flora.cards): small leaf-shaped polygons in the plant's colours, lit as the crown under them is (their normals point out
// from the crown's middle, whichever side is seen), swaying with the crown in the wind and fluttering, with the sun
// shining through them from behind, bent with the road. Each sprig keeps its centre in CUSTOM0 and shrinks away into the
// crown between fade.x and fade.y metres, so there is no edge where the leaves stop being drawn. No textures and no
// cut-outs: plain opaque triangles.
#include "res://shaders/bend.gdshaderinc"

uniform vec2 fade = vec2(120.0, 165.0);
uniform float wind = 1.0;

varying float seed;
varying vec3 crown_n;   // (the crown's normal, in view space: a varying of its own, which the engine does not turn round on a back face)

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	// shrink into the crown with distance
	vec3 c = CUSTOM0.xyz;
	float dist = length((MODELVIEW_MATRIX * vec4(c, 1.0)).xyz);
	float k = 1.0 - smoothstep(fade.x, fade.y, dist);
	VERTEX = mix(c, VERTEX, k);
	// the same lean as the crown's (shaders/foliage.gdshader), and a flutter of each sprig's own
	float h = max(VERTEX.y, 0.0);
	float t = TIME * 1.3 + seed * 6.2831;
	float lean = sin(t) * 0.6 + sin(t * 2.3 + 1.7) * 0.3;
	float flutter = sin(TIME * 6.0 + dot(c, vec3(2.1, 1.3, 1.7)) + seed * 20.0);
	vec3 sway = vec3(lean, 0.0, lean * 0.4) * 0.012 * h * h / (h + 4.0) + vec3(flutter * 0.04, flutter * 0.03, flutter * 0.04) * min(h * 0.25, 1.0);
	VERTEX += sway * wind;
	bend_road(VERTEX, NORMAL, TANGENT, MODEL_MATRIX);
	crown_n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 alb = COLOR.rgb;
	float lum = dot(alb, vec3(0.3, 0.59, 0.11));
	alb = mix(vec3(lum), alb, 0.85) * 0.82;      // (as the crown's leaves: shaders/foliage.gdshader)
	ALBEDO = alb;
	NORMAL = normalize(crown_n);   // (lit as the crown is, whichever side of the leaf is seen)
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	BACKLIGHT = alb * 0.6;
}
