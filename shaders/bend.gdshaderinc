// The highway's bends (RoadCurve). The world is laid out straight, the player's spot at the origin and the road along
// -z; this moves a point onto the bent road: road_bend holds, every 16 m from 400 m behind, the centre line's place
// (x, z) and heading in the view. A point's distance ahead picks the sample, its x is measured across from the centre
// line there, and normals turn with the road. Call it last in vertex(), on world coordinates.
global uniform sampler2D road_bend : filter_nearest;

vec3 road_bend_at(float d, out float h) {
	float f = (d + 400.0) / 16.0;
	float fi = clamp(floor(f), 0.0, 124.0);
	float t = f - fi;
	vec3 a = texelFetch(road_bend, ivec2(int(fi), 0), 0).xyz;
	vec3 b = texelFetch(road_bend, ivec2(int(fi) + 1, 0), 0).xyz;
	if (f < 0.0 || f > 125.0) {
		// past the table: carry on straight along its last heading
		vec3 e = f < 0.0 ? a : b;
		float de = (f - (f < 0.0 ? 0.0 : 125.0)) * 16.0;
		h = e.z;
		return vec3(e.x + de * sin(h), 0.0, e.y - de * cos(h));
	}
	vec3 m = mix(a, b, t);
	h = m.z;
	return vec3(m.x, 0.0, m.y);
}

// world position and normal (and tangent) in, bent out
void road_bend_world(inout vec3 wp, inout vec3 wn, inout vec3 wt) {
	float h;
	vec3 c = road_bend_at(-wp.z, h);
	float ch = cos(h);
	float sh = sin(h);
	wp = vec3(c.x + wp.x * ch, wp.y, c.z + wp.x * sh);
	wn = vec3(wn.x * ch - wn.z * sh, wn.y, wn.x * sh + wn.z * ch);
	wt = vec3(wt.x * ch - wt.z * sh, wt.y, wt.x * sh + wt.z * ch);
}

// for shaders whose VERTEX is in the model's space: call bend_road(VERTEX, NORMAL, TANGENT, MODEL_MATRIX) last in vertex()
void bend_road(inout vec3 v, inout vec3 n, inout vec3 t, mat4 model) {
	vec3 w = (model * vec4(v, 1.0)).xyz;
	vec3 wn = mat3(model) * n;
	vec3 wt = mat3(model) * t;
	road_bend_world(w, wn, wt);
	mat4 inv = inverse(model);
	v = (inv * vec4(w, 1.0)).xyz;
	n = mat3(inv) * wn;
	t = mat3(inv) * wt;
}
