shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
// The glow round a car's lit tail lamps after dark (CarModel._lamp_halo_mat): on the far lamps' quads (CarModel._lamp_quads),
// each spread out round its lamp in the car's tail plane and drawn added to what is behind it, so a lamp in the dark has
// the haze of its light about it, more of it when the car brakes. The screen's own glow (game.gd) works by soft light,
// which adds next to nothing over a dark road and sky: this is what makes a braking car ahead read at night.
// Only drawn after dark (set_night shows it); at any distance, as a lamp's glow is.
// Each vertex: VERTEX the lamp's centre, UV which corner (-1/1), UV2 the lamp's half size (m), COLOR.a 1 for a lamp
// lit only while braking (the third brake light), COLOR.g 0 for a marker lamp, which braking does not brighten, COLOR.b 0
// for the part of a lamp that wraps round the tail's corner (it has no glow of its own: its lamp's glow covers it).
//
// Light, not a panel: it falls away smoothly from the lamp's middle line (its spine: the lamp's long side, less its short
// one) in every direction, brightest on the lamp and with no flat top or ring round it, and hardly at all beyond the lamp's
// outer end, toward the car's flank, so it does not hang past the body's side. It stands only a couple of centimetres in
// front of the lamp: what stands further back than the lamp (a bumper below it, the roof over a third brake light inside the
// rear window) hides it as it hides the lamp, and from afar the far lamp's own quad (0.2% of the way nearer) covers it
// over the lamp, which stays its own red.

uniform vec3 lamp_color = vec3(1.0, 0.0, 0.015);
uniform float level_tail = 0.0;    // how strong the glow is on a tail lamp (CarModel.set_night: 0 by day)
uniform float level_brake = 0.0;   // ...and on a braking one
uniform float reach_tail = 0.1;    // how far the glow reaches beyond the lamp, metres: round a tail lamp...
uniform float reach_brake = 0.25;  // ...a braking one
uniform float reach_chmsl = 0.045; // ...and the third brake light, a thin strip often just under the roof
uniform float chmsl_level = 0.6;   // the third brake light's glow, as a part of a braking tail lamp's
uniform float outer = 0.45;        // the reach beyond a lamp's outer end, toward the flank, as a part of the rest...
uniform float vert = 0.6;          // ...and above and below it (a lamp is a strip across the tail: so is its glow)
uniform float reach_px = 4.0;      // ...and at least this many pixels (a far lamp's glow)...
// ...and while braking, this many in towards the car's middle. Far off (30 to 60 m), a braking car with no third brake
// light hardly changed: its glow was a few pixels like the tail lamps'. Now a braking far lamp's glow reaches three times as far
// inwards (not up and down, so it never climbs over the boot onto the rear window, nor further out towards the flank),
// and is brighter by far_brake_boost; up close, where its own reach is wider than these, braking is as it was. Its core
// is the far lamp's quad (car_lamp_far), which covers the glow over the lamp: it stays as red as it was. So both come in
// only as that quad does, over the 6 m from `near`: nearer, the detailed lamp's own bright lens is the core, which the
// stronger glow turned orange (a wide view at 18 m, where the reach is already 12 pixels wide).
uniform float reach_px_brake = 12.0;
uniform float far_brake_boost = 0.8;
uniform float lift = 0.02;         // how far in front of its lamp the glow stands, metres
instance uniform float lit = 0.0;  // 0 the tail lamps, 1 braking, -1 smashed (CarModel.set_brake, break_lamps)
instance uniform float near = 22.0;   // where the far lamps' quads start to grow in (car_lamp_far's, set with it)...
instance uniform vec3 box = vec3(0.0);   // ...from the centre of this box (car_lamp_far's)

varying vec2 v_p;      // where in the glow, metres from the lamp's centre (x along the car's width)
varying vec2 v_half;   // the lamp's half size, metres
varying vec3 v_r;      // the reach: inward, outward, up and down (inward less than 0: the lamp goes on across the middle,
                       // a bar split in two, and the two halves' glows cross-fade over this much either side of it)
varying float v_side;  // which way along x is outward (0: a lamp across the middle, the same all round)
varying float v_cx;    // where the lamp's centre is across the car
varying float v_level;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = max(-c.z, 0.01);
	// (a pixel, in metres at that distance: the renderer flips the projection's y, so its [1][1] is less than 0 here, which
	// made this less than 0 and every least size in pixels below did nothing)
	float px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 right = mat3(MODELVIEW_MATRIX) * vec3(1.0, 0.0, 0.0);
	vec3 up = mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	float s = max(length(right), 1e-4);
	float pxm = px / s;   // (a pixel in the car's own metres: it is drawn smaller as it fades into the haze)
	bool brake_only = COLOR.a > 0.5;
	bool braking = lit > 0.5 && COLOR.g > 0.5;
	v_half = max(UV2, vec2(0.75 * pxm));   // (the far lamps are never less than a pixel and a half, min_px: car_lamp_far)
	float r0 = brake_only ? reach_chmsl : (braking ? reach_brake : reach_tail);
	float r = max(r0, reach_px * pxm);   // (inwards)
	float far_b = 0.0;   // (how far the braking glow is pinned at its least size: 0 up close, 1 far off)
	if (braking && !brake_only) {
		float dr = length((MODELVIEW_MATRIX * vec4(box, 1.0)).xyz);
		float quad = smoothstep(near, near + 6.0, dr);   // (how far the far lamp's quad has grown in)
		far_b = smoothstep(1.0, 1.6, reach_px_brake * pxm / r0) * quad;
		r = max(r, mix(r0, reach_px_brake * pxm, quad));
	}
	float inner = abs(VERTEX.x) - UV2.x;   // (how far the lamp's inner end is from the middle)
	v_side = inner > -0.005 ? sign(VERTEX.x) : 0.0;
	float fade = max(0.03, 2.0 * pxm);
	float r_t = max(r0, reach_px * pxm);   // (outwards, up and down: as the tail lamps' least reach allows)
	v_r = vec3(inner < 0.015 ? -fade : r, max(r_t * outer, 1.5 * pxm), max(r_t * vert, 1.5 * pxm));
	v_cx = VERTEX.x;
	float x_out = v_half.x + (v_side == 0.0 ? r_t : v_r.y);   // (a lamp across the middle: no further either way)
	float x_in = v_side == 0.0 ? v_half.x + r_t : (v_r.x < 0.0 ? abs(VERTEX.x) + fade : v_half.x + v_r.x);
	v_p = vec2(UV.x * v_side < 0.0 ? x_in : x_out, v_half.y + v_r.z) * UV;
	VERTEX = c + right * v_p.x + up * v_p.y - normalize(c) * lift * s;
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	v_level = lit < -0.5 ? 0.0 : (brake_only ? (lit > 0.5 ? level_brake * chmsl_level : 0.0) : (braking ? level_brake * (1.0 + far_brake_boost * far_b) : level_tail));
	// (a lamp's light goes out behind the car: the glow fades as the car turns side on, sooner round the third brake
	// light, which the roof and the rear window's frame hide; and it fades into the haze far off, which does not touch what
	// is drawn added, fog_disabled)
	float facing = dot(NORMAL, -normalize(c));
	v_level *= smoothstep(brake_only ? 0.75 : 0.5, brake_only ? 0.97 : 0.95, facing) * (1.0 - smoothstep(120.0, 360.0, d)) * step(0.5, COLOR.b);
	if (v_level <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 1.0);   // (nothing to draw: behind the eye)
	}
}

void fragment() {
	bool outward = v_p.x * v_side > 0.0;
	float rx = v_side == 0.0 ? v_r.z / vert : (outward ? v_r.y : v_r.x);
	float m = min(v_half.x, v_half.y);
	vec2 dd = max(abs(v_p) - (v_half - m), vec2(0.0));   // (from the lamp's spine)
	float w = 1.0;
	if (v_side != 0.0 && !outward && v_r.x < 0.0) {
		// (the bar goes on across the middle: the glow does too, handing over to the other half's, so the two add up to one
		// and leave no seam)
		dd.x = 0.0;
		w = clamp(0.5 + v_side * (v_cx + v_p.x) / (-2.0 * v_r.x), 0.0, 1.0);
	}
	vec2 q = dd / max(m + vec2(rx, v_r.z), vec2(1e-4));
	float r2 = dot(q, q);
	float g = 1.0 - min(r2, 1.0);
	ALBEDO = lamp_color * v_level * w * g * g * exp(-2.0 * r2);
}
