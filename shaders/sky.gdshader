shader_type sky;
render_mode use_debanding;
// The sky over the highway. A gradient from the horizon to the zenith that brightens towards the sun (and glows warm
// round it at dawn and dusk), the sun's disc, clouds (billowing cumulus and thin cirrus, from a tiling noise texture,
// lit from the sun's side with bright edges against it), the stars (sharp points, worked out per pixel) and the moon.
// No TIME: the clouds drift by `wind`, set with the rest of the sky every 0.2 s, so the reflections (the radiance map)
// are only worked out again when the sky has changed. The clouds and stars turn as the road does (road_heading, a
// global, read per pixel: it does not make the radiance map be worked out again), like the mountains do.

global uniform float road_heading;

// (Colour defaults are sRGB: Godot 4.4 and newer turn them into linear, as they do a colour set from a script. Godot 4.3, which these were set on, used them as written, so they are the sRGB forms of the numbers set then.)
uniform vec3 top_col : source_color = vec3(0.4492, 0.6343, 0.7918);
uniform vec3 hor_col : source_color = vec3(0.9309, 0.9163, 0.886);
uniform vec3 ground_col : source_color = vec3(0.5169, 0.5749, 0.4492);
uniform vec3 glow_col : source_color = vec3(1.0, 0.9731, 0.9309);   // the light round the sun (the sun's colour)
uniform float energy = 1.0;
uniform float night = 0.0;         // 0 by day .. 1 at night (the light is the moon's)
uniform float cover = 0.45;        // how much of the sky the clouds cover
uniform vec2 wind = vec2(0.0);     // how far the clouds have drifted
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.9912, 0.9777);
uniform vec3 cloud_shade : source_color = vec3(0.7858, 0.8153, 0.865);
uniform float sun_disc = 1.0;      // (0 hides the sun's disc: the garage and menus)
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;   // (anisotropic: towards the horizon the layer is seen edge on, and plain mipmaps smear it into streaks)
uniform float star_k = 0.0;

vec3 turn(vec3 d) {
	// into the frame of the far mountains (they are turned by road_heading about the up axis)
	float c = cos(road_heading);
	float s = sin(road_heading);
	return vec3(d.x * c - d.z * s, d.y, d.x * s + d.z * c);
}

// the cloud texture's shape at a point: billowy shapes eaten into at the edges by the finer noise (puffs, not blobs)
// (gradients given, worked out outside any branch: the wrapped mapping jumps where it closes, and a texture's own
// gradients are not to be trusted inside a branch that differs from pixel to pixel)
float cloud_shape(vec2 uv, vec2 gx, vec2 gy, out float fine) {
	float big = textureGrad(noise, uv * 0.3, gx * 0.3, gy * 0.3).r;
	fine = textureGrad(noise, uv * 1.1 + vec2(0.37, 0.11), gx * 1.1, gy * 1.1).g;
	return big - (1.0 - fine) * 0.16;
}

// round the horizon: twelve units for the whole way round, and up the sky by the log of the height (squeezed near
// the horizon, as distance squeezes it)
vec2 cyl_uv(vec3 v) {
	return vec2(atan(v.x, -v.z) * (12.0 / 6.2831853), 2.2 * log(max(v.y, 0.0) + 0.15));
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
	// stars (behind the clouds): one in some of the cells of a grid round the sky, each a sharp point a pixel or two
	// across wherever it falls in its cell, brighter or fainter, a few bluish or warm
	vec3 starlight = vec3(0.0);
	if (!AT_CUBEMAP_PASS && star_k > 0.003 && e > 0.0) {
		vec3 q = td * 260.0;
		vec3 cell = floor(q);
		float h = fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
		if (h > 0.984) {
			vec3 off = fract(vec3(h * 17.13, h * 31.71, h * 7.37)) * 0.6 + 0.2;
			float px = length(fwidth(q));                         // the size of a pixel, in cells
			float dd = length(fract(q) - off);
			float b = pow(fract(h * 93.7), 4.0);
			float star = 1.0 - smoothstep(px * (0.35 + 0.6 * b), px * (1.0 + 0.9 * b), dd);
			vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), fract(h * 51.3));
			starlight = tint * star * (0.35 + 1.6 * b) * star_k * smoothstep(0.0, 0.25, e);
		}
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
	col += starlight;

	// clouds
	if (e > 0.0) {
		// Two ways of laying the cloud texture on the sky, blended by height: overhead a flat layer (clouds thin out
		// and spread above you), and lower down one wrapped round the horizon (twelve tiles round, so no seam), which
		// flattens the clouds towards the horizon as distance does but never shears them sideways towards the corners
		// of a wide view the way a flat layer seen edge on does.
		vec3 Lt = turn(L);
		float w_top = smoothstep(0.3, 0.65, e);
		vec2 c_uv = cyl_uv(td) + wind;
		vec2 p_uv = td.xz / (td.y + 0.16) * 0.55 + wind;
		vec2 cgx = dFdx(c_uv);
		vec2 cgy = dFdy(c_uv);
		cgx.x -= 12.0 * round(cgx.x / 12.0);
		cgy.x -= 12.0 * round(cgy.x / 12.0);
		vec2 pgx = dFdx(p_uv);
		vec2 pgy = dFdy(p_uv);
		float shape = 0.0;
		float behind = 0.0;
		float fine = 0.0;
		if (w_top < 1.0) {
			vec2 uv = c_uv;
			vec2 su = cyl_uv(vec3(Lt.x, max(Lt.y, 0.02), Lt.z)) + wind;
			vec2 dv = su - uv;
			dv.x -= 12.0 * round(dv.x / 12.0);               // (the short way round)
			float f1;
			float s1 = cloud_shape(uv, cgx, cgy, f1);
			float f2;
			float b1 = cloud_shape(uv + normalize(dv + vec2(1e-4)) * 0.035, cgx, cgy, f2);
			shape = s1;
			behind = b1;
			fine = f1;
		}
		if (w_top > 0.0) {
			vec2 uv = p_uv;
			float f1;
			float s2 = cloud_shape(uv, pgx, pgy, f1);
			float f2;
			float b2 = cloud_shape(uv + normalize(Lt.xz + vec2(1e-4)) * 0.03, pgx, pgy, f2);
			shape = mix(shape, s2, w_top);
			behind = mix(behind, b2, w_top);
			fine = mix(fine, f1, w_top);
		}
		vec2 uv = p_uv;     // (for the cirrus)
		float lo = 0.88 - cover * (0.62 - 0.18 * night);     // (a little clearer at night: more stars)
		float dens = smoothstep(lo, lo + 0.16, shape);
		// a cumulus seen from underneath: its thick middle a soft grey, its thin edges bright, and brighter again on
		// the side towards the sun (where the layer above it thins: the sample nearer the sun is lower)
		float thick = smoothstep(lo + 0.03, lo + 0.26, shape);
		float sunward = clamp((shape - behind) * 7.0, -1.0, 1.0);
		float lit = clamp(1.0 - thick * 0.78 + sunward * 0.35, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		// the sun shining through a thin edge (a silver lining) and the warm light of a low sun on the cloud's face
		cc += glow_col * pow(sd, 5.0) * (1.0 - dens * 0.7) * 0.9 * sun_up * day;
		cc = mix(cc, cc * glow_col * 1.15, low_sun * sun_up * 0.45 * day);
		// at night: the moon silvers the edges of the clouds near it
		cc += glow_col * (pow(sd, 10.0) * 0.5 + pow(sd, 120.0) * 0.8) * (1.0 - dens * 0.6) * night;
		// cirrus: long thin streaks, higher up
		float ci = texture(noise, vec2(uv.x * 0.22, uv.y * 0.9) + vec2(0.5, 0.21)).b;
		float cir = smoothstep(0.66, 1.0, ci) * 0.2 * smoothstep(0.25, 0.9, cover + 0.3);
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
