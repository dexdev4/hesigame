// The direct light of the sun and the lamps on the glossy surfaces (car paint, glass, the sea), worked out as Godot 4.3
// worked it out for every material: its default Burley diffuse and GGX highlight, with a clear coat's own sharp
// highlight added on top. A shader that includes this has a light() that calls these two, so Godot uses them instead of
// its own. Two things changed since 4.3 that these keep from the game:
// - Godot 4.5 and newer work their own light out in 16-bit floats on most phones, and the highlight of a very smooth
//   surface overflows them, which shows as black specks; light() is worked out in full 32-bit floats, so the surfaces
//   keep the smoothness they had (no need for the 0.089 roughness the engine itself holds them to from 4.9). The
//   directions it is handed have been through 16-bit floats on those phones, though, and are a little off unit length
//   (by up to about 0.001), which is far more than a glint as narrow as glass's can take (its GGX works with 1 - cos²
//   of a few millionths): so they are made unit length again here, in 32 bits. And the result is held under 64 (the
//   screen shows nothing above about 6), as the engine keeps the sum of the lights in 16-bit floats, which a glint seen
//   at a glancing angle could overflow.
// - Godot 4.7 and newer dim the paint under a clear coat by what the coat reflects (at a glancing angle, most of it),
//   and take the paint's own reflectance away under it, which lost the broad sheen of the sun along the cars.
// - The diffuse is Burley's, or Lambert's where Godot uses that for every material: on phones, where the project
//   setting rendering/shading/overrides/force_lambert_over_burley is on by default (Godot 4.3 and 4.8 alike). Game sets
//   lit_lambert from it as it starts.
// n, l, v: the normal and the ways to the light and to the eye (view space); r, m: ROUGHNESS and METALLIC. The light's
// colour comes in already times its attenuation (and its specular amount for the highlight).

global uniform float lit_lambert;

float lit43_schlick(float u) {
	float k = 1.0 - u;
	float k2 = k * k;
	return k2 * k2 * k;
}

float lit43_ggx(float cos_h, float alpha) {
	float a = cos_h * alpha;
	float k = alpha / (1.0 - cos_h * cos_h + a * a);
	return k * k * (1.0 / PI);
}

// The diffuse light (the engine multiplies it by the albedo, the AO and 1 - METALLIC afterwards).
vec3 lit43_diffuse(vec3 n_in, vec3 l_in, vec3 v_in, float r, float m, vec3 light) {
	vec3 n = normalize(n_in);
	vec3 l = normalize(l_in);
	vec3 v = normalize(v_in);
	float ndl = min(dot(n, l), 1.0);
	if (m >= 1.0 || ndl <= 0.0) {
		return vec3(0.0);
	}
	if (lit_lambert > 0.5) {
		return light * (ndl * (1.0 / PI));
	}
	float ndv = max(dot(n, v), 1.0e-4);
	float ldh = clamp(dot(l, normalize(v + l)), 0.0, 1.0);
	float fd90_less_1 = 2.0 * ldh * ldh * r - 0.5;
	return light * ((1.0 + fd90_less_1 * lit43_schlick(ndv)) * (1.0 + fd90_less_1 * lit43_schlick(ndl)) * ndl * (1.0 / PI));
}

// The highlight. f0: the reflectance head-on (0.16 SPECULAR² for a non-metal, the albedo for a metal); coat, coat_r,
// coat_n: CLEARCOAT, CLEARCOAT_ROUGHNESS and the surface's own normal, which the coat follows (coat 0: none; in view
// space, as NORMAL is, from fragment(); made unit length here, as in 4.3).
vec3 lit43_specular(vec3 n_in, vec3 l_in, vec3 v_in, float r, float m, vec3 f0, float coat, float coat_r, vec3 coat_n, vec3 light) {
	vec3 n = normalize(n_in);
	vec3 l = normalize(l_in);
	vec3 v = normalize(v_in);
	float ndl = min(dot(n, l), 1.0);
	if (r <= 0.0 || ndl <= 0.0) {   // (4.3 left out the highlight of a roughness of 0 altogether)
		return vec3(0.0);
	}
	float ndv = max(dot(n, v), 1.0e-4);
	vec3 h = normalize(v + l);
	float ldh = clamp(dot(l, h), 0.0, 1.0);
	float ldh5 = lit43_schlick(ldh);
	float alpha = r * r;
	float d = lit43_ggx(clamp(dot(n, h), 0.0, 1.0), alpha);
	float g = 0.5 / mix(2.0 * ndl * ndv, ndl + ndv, alpha);
	float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), m, 1.0);
	vec3 s = (f0 + (f90 - f0) * ldh5) * (d * g * ndl);
	if (coat > 0.0) {
		float dr = lit43_ggx(clamp(dot(normalize(coat_n), h), 0.0, 1.0), mix(0.001, 0.1, coat_r));
		s += vec3(coat * 0.25 / max(ldh * ldh, 1.0e-4) * mix(0.04, 1.0, ldh5) * dr * ndl);
	}
	return min(s * light, vec3(64.0));
}
