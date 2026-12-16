shader_type spatial;
#include "res://shaders/bend.gdshaderinc"
// Four-lane carriageway surface. Everything is computed from world position so
// the mesh can stay under the player while the road scrolls by. All noise is
// periodic over the scroll period so the surface never jumps when it wraps.

uniform float scroll = 0.0;        // player distance modulo PERIOD
uniform float center_x = 0.0;      // carriageway centre line (world x)
uniform float road_half = 7.2;
uniform float median_side = -1.0;  // which side of this carriageway the median is on (-1: left of its centre, +1: right): its edge line is yellow
// (Colour defaults are sRGB: Godot 4.4 and newer turn them into linear, as they do a colour set from a script. Godot 4.3, which these were set on, used them as written, so they are the sRGB forms of the numbers set then.)
uniform vec3 asphalt : source_color = vec3(0.4236, 0.4302, 0.443);
uniform vec3 shoulder : source_color = vec3(0.5838, 0.5838, 0.5926);
uniform vec3 paint : source_color = vec3(0.9593, 0.95, 0.9212);
uniform vec3 paint_yellow : source_color = vec3(0.9777, 0.8756, 0.41);
uniform float stud_glow = 0.5;  // road studs shine brighter at night
uniform float detail = 1.0;        // 1: asphalt grain bends the light (High graphics)

const float PERIOD = 3600.0;

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// value noise, periodic in y with `per` cells
float pnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float y0 = mod(i.y, per);
	float y1 = mod(i.y + 1.0, per);
	float a = hash(vec2(i.x, y0));
	float b = hash(vec2(i.x + 1.0, y0));
	float c = hash(vec2(i.x, y1));
	float d = hash(vec2(i.x + 1.0, y1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float line_mask(float d, float half_w, float aa) {
	return 1.0 - smoothstep(half_w - aa, half_w + aa, d);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bend_road(VERTEX, NORMAL, TANGENT, MODEL_MATRIX);
}

void fragment() {
	float x = wp.x - center_x;
	float z = mod(scroll - wp.z, PERIOD);
	float ax = abs(x);
	float aa = max(fwidth(x), 0.01);
	float on_road = step(ax, road_half);

	float n_big = pnoise(vec2(x * 0.15, z * 0.04), PERIOD * 0.04);
	float n_fine = pnoise(vec2(x * 3.0, z * 3.0), PERIOD * 3.0);
	float n_mid = pnoise(vec2(x * 0.6, z * 0.25), PERIOD * 0.25);

	float px = max(fwidth(z), aa);                               // metres a pixel covers along the road
	float fine = 1.0 - smoothstep(0.012, 0.05, px);               // grain only where it is bigger than a pixel
	vec3 col = asphalt * (0.86 + 0.18 * n_big + 0.06 * n_fine);
	// the aggregate: light stones and dark binder in the surface, up close
	float stone = hash(floor(vec2(x, z) * 34.0));
	col *= 1.0 + ((step(0.88, stone) * 0.3) - (step(stone, 0.12) * 0.15)) * fine * on_road;
	// resurfaced stretches: whole lanes a shade darker, with a seam where they begin
	float lane_i = floor((x + road_half) / 3.6);
	float resurf = step(0.62, pnoise(vec2(lane_i * 3.7, z * 0.006), PERIOD * 0.006)) * on_road;
	col *= 1.0 - 0.13 * resurf;
	// repaired patches: straight-edged rectangles of newer, darker asphalt within a lane, with a sealed seam round them
	// (cells of 15 m along the road: a whole number of them in the scroll period, so they never jump when it wraps)
	float lane_x = mod(x + road_half, 3.6) - 1.8;
	float pc = floor(z / 15.0);
	float ph = hash(vec2(lane_i * 7.13 + 1.7, pc));
	float patch = 0.0;
	float seam = 0.0;
	if (ph > 0.8) {
		float z0 = pc * 15.0 + hash(vec2(lane_i, pc + 0.37)) * 7.0;
		float z1 = z0 + 1.8 + hash(vec2(lane_i + 0.5, pc)) * 5.5;
		float xw = 0.9 + hash(vec2(pc, lane_i + 0.21)) * 1.4;
		float xc = (hash(vec2(pc + 0.6, lane_i)) - 0.5) * (3.2 - xw);
		vec2 dpt = vec2(abs(lane_x - xc) - xw * 0.5, abs(z - (z0 + z1) * 0.5) - (z1 - z0) * 0.5);
		float edge_d = max(dpt.x, dpt.y);
		patch = 1.0 - smoothstep(-aa, aa, edge_d);
		seam = 1.0 - smoothstep(0.0, 0.03 + aa, abs(edge_d));
	}
	col = mix(col, asphalt * (0.8 + 0.1 * n_fine), patch * 0.85 * on_road);
	// tyre wear: the wheel paths darker and polished
	float track = exp(-pow((abs(lane_x) - 0.8) / 0.32, 2.0)) * on_road;
	col *= 1.0 - 0.2 * track;
	// oil drip line down the middle of each lane
	col *= 1.0 - 0.1 * exp(-pow(lane_x / 0.24, 2.0)) * on_road;
	// crack sealant, as it runs on a real highway: along the joints between the lanes, and in cracks straight across a
	// lane every so often (a little wavy, and only part of the way), fading out where it is smaller than a pixel
	float joint_l = (1.0 - smoothstep(0.0, 0.025 + aa, abs(abs(lane_x) - 1.72 - 0.04 * sin(z * 0.37)))) * step(0.4, pnoise(vec2(x * 0.3, z * 0.2) + 3.0, PERIOD * 0.2));
	float tc = floor(z / 24.0);
	float th = hash(vec2(lane_i * 3.1, tc + 0.71));
	float zc = tc * 24.0 + 4.0 + th * 16.0 + 0.12 * sin(x * 1.9 + th * 30.0);
	float trans = (1.0 - smoothstep(0.0, 0.02 + px * 0.5, abs(z - zc))) * step(0.55, th) * step(abs(lane_x - (th - 0.5) * 2.0), 1.1 + th * 0.7);
	float tar = max(max(joint_l, trans), seam * 0.8);
	col = mix(col, vec3(0.05), tar * 0.4 * on_road * (1.0 - smoothstep(0.03, 0.1, px)));

	if (ax > road_half) {
		col = shoulder * (0.9 + 0.1 * n_fine + 0.06 * n_big);
		float joint = 1.0 - smoothstep(0.0, 0.035, abs(mod(z, 6.0) - 3.0));
		col *= 1.0 - 0.3 * joint;
		if (ax > road_half + 0.3 && ax < road_half + 0.75) {
			col *= 0.8 + 0.22 * step(0.5, fract(z / 0.6));  // rumble strip
		}
	}

	// markings, slightly worn
	// the edge lines: white on the outside, yellow on the median side
	float edge_w = line_mask(abs(x + median_side * (road_half - 0.07)), 0.09, aa);
	float edge_y = line_mask(abs(x - median_side * (road_half - 0.07)), 0.09, aa);
	float edge = max(edge_w, edge_y);
	float dash = step(mod(z, 12.0), 3.2);
	float lanes = max(line_mask(abs(x + 3.6), 0.08, aa), max(line_mask(abs(x), 0.08, aa), line_mask(abs(x - 3.6), 0.08, aa))) * dash;
	float wear = 0.8 + 0.2 * pnoise(vec2(x * 12.0, z * 1.5), PERIOD * 1.5);
	col = mix(col, paint * (0.85 + 0.15 * n_fine), max(edge_w, lanes) * wear);
	col = mix(col, paint_yellow * (0.82 + 0.15 * n_fine), edge_y * wear);

	// raised reflective markers between the dashes
	float mz = abs(mod(z, 12.0) - 7.6);
	float marker = 0.0;
	for (int i = -1; i <= 1; i++) {
		float dx = abs(x - float(i) * 3.6);
		marker = max(marker, (1.0 - smoothstep(0.05, 0.08, dx)) * (1.0 - smoothstep(0.06, 0.09, mz)));
	}
	col = mix(col, vec3(1.0, 0.86, 0.45), marker);

	// asphalt grain: tilt the surface normal with fine noise so low sun
	// glints off the aggregate. Fades out with distance so it never shimmers.
	if (detail > 0.5) {
		float fade = 1.0 - smoothstep(6.0, 30.0, length(VERTEX));
		if (fade > 0.0) {
			float e = 0.015;
			float g0 = pnoise(vec2(x * 16.0, z * 16.0), PERIOD * 16.0);
			float gx = pnoise(vec2((x + e) * 16.0, z * 16.0), PERIOD * 16.0);
			float gz = pnoise(vec2(x * 16.0, (z + e) * 16.0), PERIOD * 16.0);
			vec3 bump = vec3(g0 - gx, 0.0, gz - g0) / e * 0.0035 * fade * (1.0 - 0.7 * max(edge, lanes));
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
		}
	}
	ALBEDO = col;
	EMISSION = vec3(1.0, 0.75, 0.3) * marker * stud_glow;
	ROUGHNESS = 0.96 - 0.22 * track - 0.3 * max(edge, lanes);
	SPECULAR = 0.3;
}
