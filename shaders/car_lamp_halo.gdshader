shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
// The glow round a car's lit tail lamps after dark (CarModel._lamp_halo_mat): on the far lamps' quads (CarModel._lamp_quads),
// each spread out by `reach` all round and facing the eye, and drawn added to what is behind it, so a lamp in the dark
// has the haze of its light about it, brighter when the car brakes. The screen's own glow (game.gd) works by soft light,
// which adds next to nothing over a dark road and sky: this is what makes a braking car ahead read at night.
// Only drawn after dark (set_night shows it); at any distance, as a lamp's glow is.
// Each vertex: VERTEX the lamp's centre, UV which corner (-1/1), UV2 the lamp's half size (m), COLOR.a 1 for a lamp
// lit only while braking (the third brake light).

uniform vec3 lamp_color = vec3(1.0, 0.0, 0.015);
uniform float level_tail = 0.0;    // how strong the glow is round a tail lamp (CarModel.set_night: 0 by day)
uniform float level_brake = 0.0;   // ...and round a braking one
uniform float reach = 0.16;        // how far the glow reaches beyond the lamp, metres...
uniform float reach_px = 5.0;      // ...and at least this many pixels (a far lamp's glow)
instance uniform float lit = 0.0;  // 0 the tail lamps, 1 braking, -1 smashed (CarModel.set_brake, break_lamps)

varying vec2 v_p;      // where in the glow, metres from the lamp's centre
varying vec2 v_half;   // the lamp's half size, metres
varying float v_reach;
varying float v_level;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = max(-c.z, 0.01);
	float px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);   // a pixel, in metres at that distance
	vec3 right = mat3(MODELVIEW_MATRIX) * vec3(1.0, 0.0, 0.0);
	vec3 up = mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	float s = max(length(right), 1e-4);
	v_half = max(UV2, vec2(0.8 * px / s));   // (the far lamps are never less than a pixel and a half: car_lamp_far)
	v_reach = max(reach, reach_px * px / s);
	vec2 h = v_half + v_reach;
	v_p = UV * h;
	// (in front of the lamp by its reach, so the lens and the body round it do not cut the glow off)
	vec3 toward = -normalize(c) * min(v_reach, 0.4) * s;
	VERTEX = c + right * v_p.x + up * v_p.y + toward;
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	bool brake_only = COLOR.a > 0.5;
	v_level = lit < -0.5 ? 0.0 : (lit > 0.5 ? level_brake : (brake_only ? 0.0 : level_tail));
	// (a lamp's light goes out behind the car: little of it from the side; and it fades into the haze far off, which
	// does not touch what is drawn added, fog_disabled)
	v_level *= smoothstep(0.0, 0.5, dot(NORMAL, -normalize(c))) * (1.0 - smoothstep(120.0, 360.0, d));
	if (v_level <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 1.0);   // (nothing to draw: behind the eye)
	}
}

void fragment() {
	// how far outside the lamp's rectangle, in reaches: falling away round it, and less on the lamp itself, which is bright
	// enough (more there and tone mapping turns its red orange)
	float k = length(max(abs(v_p) - v_half, vec2(0.0))) / v_reach;
	float g = 1.0 - clamp(k, 0.0, 1.0);
	ALBEDO = lamp_color * v_level * g * g * (0.6 + 0.4 * g) * mix(0.4, 1.0, smoothstep(0.0, 0.3, k));
}
