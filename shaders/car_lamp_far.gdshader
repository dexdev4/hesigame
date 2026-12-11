shader_type spatial;
render_mode unshaded, cull_back, skip_vertex_transform, shadows_disabled;
// A car's tail lamps seen from afar (CarModel._lamp_quads): one quad per lamp, set just proud of it and facing back.
// The real lamps are a few centimetres tall, less than a pixel beyond 30 m or so; this keeps each one at least a
// pixel and a half on screen, so the cars ahead keep their red lamps out to the haze, brighter when they brake.
// Up close it shrinks away to nothing (the real lamp is drawn there).
// Each vertex: VERTEX the lamp's centre, UV which corner (-1/1), UV2 the lamp's half size (m), COLOR.a 1 for a lamp
// lit only while braking (the third brake light), COLOR.g 0 for a marker lamp (a lorry's clearance markers: lit with the
// tail lamps, no brighter braking, and whole from the hand-over, as the light body has no marker of its own).
// NORMAL is which way the quad faces: back, or for the part of a lamp that wraps round the tail's corner, back and out
// (its quad slants forward along the corner: across it, the quad runs at right angles to its normal).

uniform vec3 lamp_color = vec3(1.0, 0.0, 0.015);
uniform float level_tail = 0.4;    // how bright the tail lamps are (CarModel.set_night: day .. night)
uniform float level_brake = 1.6;   // ...and braking
// the least a lamp is across on screen, pixels: half pixels, as the 2x anti-aliasing samples them, so that a lamp at its
// least covers as much at every position (1.6 grew a thin bar 150 m off to two or three rows, a smear; 1.0 left it faint)
uniform float min_px = 1.5;
instance uniform float lit = 0.0;          // 0 the tail lamps, 1 braking, -1 smashed (CarModel.set_brake, break_lamps)
instance uniform float near = 22.0;        // from here it grows in, over 6 m (where the car's detailed lamps hand over)...
// ...measured as Godot measures where the lamps hand over: from the camera to the centre of the box they share
// (CarModel._share_lamp_box), in the car's own space. By depth, a car off to the side of the view (nearer in depth than in
// distance) still had its quads part grown where its detailed lamps went: a car two lanes over lost two thirds of its lamps.
instance uniform vec3 box = vec3(0.0);

varying float v_level;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = max(-c.z, 0.01);
	// (a pixel, in metres at that distance: the renderer flips the projection's y, so its [1][1] is less than 0 here, which
	// made this less than 0 and the least size below did nothing; car_lamp_halo does the same)
	float px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 right = mat3(MODELVIEW_MATRIX) * normalize(vec3(NORMAL.z, 0.0, -NORMAL.x));
	vec3 up = mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	float s = length(right);   // (the car is drawn smaller as it fades into the haze: so is this)
	vec2 h = max(UV2, vec2(min_px * 0.5 * px / max(s, 1e-4)));
	bool marker = COLOR.g < 0.5;
	float dr = length((MODELVIEW_MATRIX * vec4(box, 1.0)).xyz);
	h *= marker ? 1.0 : smoothstep(near, near + 6.0, dr);
	// (a hair towards the eye, so it never fights the lens it lies on)
	VERTEX = (c + right * UV.x * h.x + up * UV.y * h.y) * 0.998;
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	bool brake_only = COLOR.a > 0.5;
	v_level = lit < -0.5 ? 0.0 : (lit > 0.5 && !marker ? level_brake : (brake_only ? 0.0 : level_tail));
	if (v_level <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 1.0);   // (nothing to draw: behind the eye)
	}
}

void fragment() {
	ALBEDO = lamp_color * v_level;
}
