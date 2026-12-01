shader_type spatial;
// The plants along the highway (scripts/flora.gd): their colours are in the vertices (written as sRGB) times each
// plant's own tint (the multimesh's instance colour). On top of that:
//  - leaves: clumps of leaves worked into the crown from the noise texture (darker hollows between them, lighter
//    tips, and the surface tilted with them so the sun picks them out), fading out with distance so they never shimmer;
//  - the sun shining through the leaves from behind (BACKLIGHT), so a crown against a low sun glows at its edges;
//  - wind: crowns and fronds sway a little, more at the top, each plant on its own beat;
//  - the road's bends (bend.gdshaderinc).
#include "res://shaders/bend.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wind = 1.0;       // 0 still .. 1 a breeze
uniform float leaf = 1.0;       // 0 plain .. 1 the leaf clumps (High graphics)

varying vec3 lp;        // the point on the plant, in the plant's own space (scaled by the instance)
varying float leafy;    // 1 on leaves and fronds, 0 on bark and stone (by the colour)
varying float seed;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	COLOR.rgb = srgb_to_linear(COLOR.rgb);
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	lp = VERTEX + vec3(seed * 17.0, 0.0, seed * 31.0);
	// leaves are greener (or redder, in autumn) than they are grey: bark and stone have little colour
	float mx = max(COLOR.r, max(COLOR.g, COLOR.b));
	float mn = min(COLOR.r, min(COLOR.g, COLOR.b));
	leafy = smoothstep(0.25, 0.5, (mx - mn) / max(mx, 0.001));
	// sway: a slow lean and a quicker flutter, growing with height, each plant on its own phase
	float h = max(VERTEX.y, 0.0);
	float t = TIME * 1.3 + seed * 6.2831;
	float lean = sin(t) * 0.6 + sin(t * 2.3 + 1.7) * 0.3;
	float flutter = sin(TIME * 7.0 + dot(VERTEX, vec3(2.1, 1.3, 1.7)) + seed * 20.0) * leafy;
	vec3 sway = vec3(lean, 0.0, lean * 0.4) * 0.012 * h * h / (h + 4.0) + vec3(flutter * 0.03, flutter * 0.02, flutter * 0.03) * min(h * 0.25, 1.0);
	VERTEX += sway * wind;
	bend_road(VERTEX, NORMAL, TANGENT, MODEL_MATRIX);
}

void fragment() {
	vec3 alb = COLOR.rgb;
	// leaves a shade deeper and less acid than the painted colours (they read as plastic in full sun otherwise)
	float lum = dot(alb, vec3(0.3, 0.59, 0.11));
	alb = mix(alb, mix(vec3(lum), alb, 0.85) * 0.82, leafy);
	float dist = length(VERTEX);
	float near = (1.0 - smoothstep(60.0, 160.0, dist)) * leaf * leafy;
	if (near > 0.0) {
		// clumps of leaves: noise on the plant's own surface, projected along its strongest axis
		vec3 an = abs(NORMAL);
		vec3 p = lp * 0.55;
		vec2 uv = an.y > max(an.x, an.z) ? p.xz : (an.x > an.z ? p.zy : p.xy);
		float c = texture(noise, uv * 0.5).g;
		float f = texture(noise, uv * 1.7 + 0.31).r;
		float clump = c * 0.65 + f * 0.35;
		alb *= mix(1.0, 0.62 + 0.62 * clump, near);
		// tilt the surface with the clumps (in view space)
		float e = 0.06;
		float cx = texture(noise, (uv + vec2(e, 0.0)) * 0.5).g;
		float cy = texture(noise, (uv + vec2(0.0, e)) * 0.5).g;
		vec3 g = vec3(cx - c, 0.0, cy - c) * 2.2 * near;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g.x, 0.0, g.z, 0.0)).xyz);
	}
	ALBEDO = alb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25 + 0.1 * leafy;
	BACKLIGHT = alb * 0.55 * leafy;
}
