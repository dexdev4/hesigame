shader_type sky;
render_mode use_debanding;
// The sky over the highway. A gradient from the horizon to the zenith that brightens towards the sun (and glows warm
// round it at dawn and dusk), the sun's disc, clouds (billowing cumulus and thin cirrus, from a tiling noise texture,
// lit from the sun's side with bright edges against it), the stars and the moon at night.
// No TIME: the clouds drift by `wind`, set with the rest of the sky every 0.2 s, so the reflections (the radiance map)
// are only worked out again when the sky has changed. The clouds and stars turn as the road does (road_heading, a
// global, read per pixel: it does not make the radiance map be worked out again), like the mountains do.

global uniform float road_heading;

uniform vec3 top_col : source_color = vec3(0.17, 0.36, 0.59);
uniform vec3 hor_col : source_color = vec3(0.85, 0.82, 0.76);
uniform vec3 ground_col : source_color = vec3(0.23, 0.29, 0.17);
uniform vec3 glow_col : source_color = vec3(1.0, 0.94, 0.85);   // the light round the sun (the sun's colour)
uniform float energy = 1.0;
uniform float night = 0.0;         // 0 by day .. 1 at night (the light is the moon's)
uniform float cover = 0.45;        // how much of the sky the clouds cover
uniform vec2 wind = vec2(0.0);     // how far the clouds have drifted
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.58, 0.63, 0.72);
uniform float sun_disc = 1.0;      // (0 hides the sun's disc: the garage and menus)
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D stars : filter_linear, source_color;
uniform float star_k = 0.0;

vec3 turn(vec3 d) {
	// into the frame of the far mountains (they are turned by road_heading about the up axis)
	float c = cos(road_heading);
	float s = sin(road_heading);
	return vec3(d.x * c - d.z * s, d.y, d.x * s + d.z * c);
}

void sky() {
	vec3 d = EYEDIR;
	float e = d.y;
	float up = max(e, 0.0);
	vec3 L = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float sd = max(dot(d, L), 0.0);
	float sun_up = smoothstep(-0.12, 0.08, L.y);
	float day = 1.0 - night;

	// the gradient: deep at the zenith, paler and brighter at the horizon (thin haze along it)
	float g = pow(up, 0.34);
	vec3 hor = mix(hor_col, top_col, 0.22);
	vec3 col = mix(hor, top_col, g);
	col += hor_col * 0.3 * exp(-up * 55.0);
	// towards the sun: brighter, and at a low sun the horizon round it glows with the sun's colour
	float low_sun = 1.0 - smoothstep(0.05, 0.45, L.y);
	col += glow_col * (pow(sd, 6.0) * (0.18 + 0.5 * low_sun) + pow(sd, 48.0) * 0.45) * sun_up * day;
	col = mix(col, col * 0.4 + glow_col * 0.75, pow(sd, 2.5) * exp(-up * 6.0) * low_sun * 0.55 * sun_up * day);

	vec3 td = turn(d);
	// stars (behind the clouds)
	float starlight = 0.0;
	if (!AT_CUBEMAP_PASS && star_k > 0.003 && e > 0.0) {
		vec2 suv = vec2(atan(td.x, -td.z) / 6.2831853 + 0.5, acos(clamp(td.y, -1.0, 1.0)) / 3.14159265);
		vec4 st = texture(stars, suv);
		starlight = st.a * star_k * smoothstep(0.0, 0.25, e);
	}

	// the moon at night: a small pale disc, mottled, with a soft halo
	if (night > 0.01 && LIGHT0_ENABLED) {
		float md = dot(d, L);
		float disc = smoothstep(0.99985, 0.99992, md);
		col += vec3(0.55, 0.62, 0.8) * pow(max(md, 0.0), 300.0) * 0.12 * night;
		if (disc > 0.0) {
			vec2 muv = vec2(dot(d, normalize(cross(L, vec3(0.0, 1.0, 0.0)))), d.y - L.y) * 60.0;
			float maria = texture(noise, muv * 0.5 + 0.3).g;
			col = mix(col, vec3(0.92, 0.94, 1.0) * (0.75 + 0.35 * maria) * (AT_CUBEMAP_PASS ? 1.0 : 2.2), disc * night);
		}
	}
	// the sun's disc (not in the reflections: a hot pinpoint there sparkles on the paint)
	if (!AT_CUBEMAP_PASS && night < 0.99 && LIGHT0_ENABLED) {
		float disc = smoothstep(0.99955, 0.99975, sd) * sun_disc;
		col += glow_col * disc * 14.0 * day * smoothstep(-0.02, 0.02, e);
	}
	col += vec3(0.9, 0.93, 1.0) * starlight;

	// clouds: on a high flat layer, so they crowd towards the horizon and thin out overhead
	if (e > 0.0) {
		vec2 p = td.xz / (td.y + 0.16);
		vec2 uv = p * 0.55 + wind;
		float big = texture(noise, uv * 0.3).r;
		float fine = texture(noise, uv * 1.1 + vec2(0.37, 0.11)).g;
		float shape = big - (1.0 - fine) * 0.16;            // the fine noise eats into the edges: puffs, not blobs
		float lo = 0.88 - cover * 0.62;
		float dens = smoothstep(lo, lo + 0.16, shape);
		// light: a cloud is thicker towards its middle, so lit on its sunward side and shaded under and behind
		vec2 toward = normalize(turn(L).xz + vec2(1e-4)) * 0.03;
		float behind = texture(noise, (uv + toward) * 0.3).r - (1.0 - fine) * 0.16;
		float lit = clamp(0.78 + (shape - behind) * 6.0 - smoothstep(lo, lo + 0.35, shape) * 0.3, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		// the sun shining through a thin edge (a silver lining) and the warm light of a low sun on the cloud's face
		cc += glow_col * pow(sd, 5.0) * (1.0 - dens * 0.7) * 0.9 * sun_up * day;
		cc = mix(cc, cc * glow_col * 1.15, low_sun * sun_up * 0.45 * day);
		// cirrus: long thin streaks, higher up
		float ci = texture(noise, vec2(uv.x * 0.22, uv.y * 0.9) + vec2(0.5, 0.21)).b;
		float cir = smoothstep(0.62, 0.95, ci) * 0.3 * smoothstep(0.25, 0.9, cover + 0.3);
		// far clouds fade into the horizon haze
		float fade = smoothstep(0.015, 0.2, e);
		vec3 far_c = mix(hor_col * 1.05, cc, smoothstep(0.0, 0.35, e) * 0.8 + 0.2);
		col = mix(col, mix(cloud_lit, glow_col, 0.3 * low_sun) * (0.9 + 0.2 * day), cir * fade * (1.0 - dens));
		col = mix(col, far_c, dens * fade * 0.94);
	} else {
		// below the horizon (hardly ever seen past the ground): the haze, darkening downwards
		col = mix(hor_col * 0.92, ground_col, smoothstep(0.0, 0.12, -e));
	}
	COLOR = col * energy;
}
