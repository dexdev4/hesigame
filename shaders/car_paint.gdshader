shader_type spatial;
// Car paint, gloss-black trim, chrome and alloy rims in one shader.
// The sun and the lamps light it as Godot 4.3 lit it (light() at the end: see
// light_43.gdshaderinc), with a clear coat for a tight highlight; the soft sky
// light and its reflection are the engine's own. On top, a sharp reflection of the surroundings
// (car_env.gdshaderinc) is added with Fresnel, so panels show the horizon
// line, sky and road the way real car paint does. Metallic flake glints in
// the sun up close. Vertex colour carries the baked ambient occlusion.

#include "res://shaders/car_env.gdshaderinc"
#include "res://shaders/light_43.gdshaderinc"

// (Colour defaults are sRGB: Godot 4.4 and newer turn them into linear, as they do a colour set from a script. Godot 4.3, which these were set on, used them as written, so they are the sRGB forms of the numbers set then.)
uniform vec4 base_color : source_color = vec4(0.8543, 0.3492, 0.3492, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.3;
uniform float roughness : hint_range(0.0, 1.0) = 0.38;
uniform float coat : hint_range(0.0, 1.0) = 0.6;
uniform float coat_roughness : hint_range(0.0, 1.0) = 0.05;
uniform float reflect_amount : hint_range(0.0, 2.0) = 1.0;
uniform float reflect_f0 : hint_range(0.0, 1.0) = 0.04;  // reflectance head-on: 0.04 clear coat, ~0.9 chrome
uniform float metal_tint : hint_range(0.0, 1.0) = 0.0;   // reflections take the base colour (chrome, gold rims)
uniform float flake : hint_range(0.0, 2.0) = 0.0;        // metallic flake glints
uniform float flake_scale = 190.0;                       // flakes per metre
uniform float flake_far = 3.2;                           // how far away the flakes still show (metres)
uniform float flake_tint : hint_range(0.0, 1.0) = 0.55;  // how much of the paint colour the flakes take (0 white, 1 the colour itself)
uniform vec4 pearl_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);  // pearlescent: the colour it turns to at a glancing view
uniform float pearl : hint_range(0.0, 1.0) = 0.0;
uniform float pearl_from = 0.0;   // ...only this far out across the body and beyond (|x|, m; 0 all of it): CarModel._glass_far
uniform float candy : hint_range(0.0, 1.0) = 0.0;        // candy: a deep tinted lacquer over bright metal
uniform float sheen : hint_range(0.0, 1.0) = 0.0;        // matte and satin: a soft glow at glancing angles instead of reflections
// Chrome and bright metal (CarModel sets it): the surroundings they mirror are taken as near, a sphere 4 m round a
// point 0.6 m over the road (the roads are flat, at y 0), rather than at infinity. A flat trim then shows the horizon
// crossing it (the lower part of a bumper the dark trees and road, the upper the sky) instead of one flat tone, and the
// bright haze right on the horizon gives way to the trees and hills that stand on it, so a side trim shows a dark band
// and brightwork reads as chrome rather than as cream paint.
uniform float env_near : hint_range(0.0, 1.0) = 0.0;
// Racing stripes (CarModel.STRIPES): two bands along the car either side of its centre line, over the bonnet, roof and
// boot and down the nose and tail, under the clear coat. Their colour (alpha 1 draws them) and each one's width and the
// gap between them (metres).
uniform vec4 stripe_color : source_color = vec4(0.0);
uniform vec2 stripe_size = vec2(0.2, 0.07);
uniform vec3 lamp_glow = vec3(0.0);                      // a lamp's own light behind its glass (linear, may pass 1): tail lenses, headlamps (CarModel)
// The inside of a model's body and greenhouse, seen through the glass: a material drawn from both sides (render_mode
// cull_disabled, see CarModel._car_shader_mat) shows its back faces in this colour when its alpha is set.
uniform vec4 back_color : source_color = vec4(0.0);
// The patterns the garage designer draws on a part, worked out here from where the part is in the car (see _pattern_uv):
// 1 a hexagon mesh grille, 2 slats, 3 carbon weave, 4 a tyre (see tyre), 5 louvred vent, 9 quilting, 10 tartan, 11 pleats,
// 12 wood grain. When
// they get too fine for the pixels (far away) they fade to their average, so they never shimmer.
uniform int pattern = 0;
// A tyre (pattern 4, CarModel._tyre_mat), in the wheel's own space (the axle along x, the tyre centred on x = 0): its half
// width, the radius of its bead (the rim) and of its tread (metres), and whether to draw two grooves round the tread (a
// tyre with none modelled). Its side wall gets a satin band where it bulges, a darker bead and a moulded line by the
// shoulder; the shoulders of the tread are cut across into blocks.
uniform vec4 tyre = vec4(0.0);
// Shut lines (tools/body_lines.py): the panel gaps of the body, drawn here rather than as triangles, so each is a crisp
// dark gap up close, with the panels' rolled edges either side catching the light, and fades evenly with distance
// instead of breaking into dashes. Every body's lines are a row of the global texture car_lines (CarModel._line_atlas);
// a car's body says which row with line_row, and only paint draws them (panel_lines). A row: texels 0-16 the first line
// of each sixteenth of the car's length (and the end), 17 (z where that starts, sixteenths per metre, -, has a flap),
// 18-19 the fuel flap (centre, radius; plane normal), from 24 the lines as pairs of ends (right half of the car).
global uniform sampler2D car_lines : filter_nearest;
instance uniform float line_row = -1.0;
uniform bool panel_lines = false;
const float GAP_HALF = 0.0024;   // a shut line is 5 mm across
const float GAP_LIP = 0.0045;    // and the panel's edge rolls into it over 4.5 mm either side

varying vec3 obj_p;
varying vec3 obj_n;
varying float world_y;
// for light(): SPECULAR, CLEARCOAT and CLEARCOAT_ROUGHNESS as the paint has them (the engine is given others for the
// sky's reflection: see the end of fragment()), and the surface's own normal, which the coat's highlight follows
varying float lit_spec;
varying float lit_coat;
varying float lit_coat_r;
varying vec3 lit_coat_n;
varying float lit_keep;   // how much fragment() scaled the albedo by for the sky's light, which light() takes back off

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	obj_p = VERTEX;
	obj_n = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}


// The flat coordinates a pattern is laid out in (metres), as the designer lays its decals: on the side of the car, along it
// and up; on the front or back, across and up; on top, along and across. (x is across the car, y up, z along it.)
vec2 _pattern_uv(vec3 p, vec3 n) {
	vec3 an = abs(n);
	if (an.y > 0.6) {
		return vec2(p.z, -p.x);
	}
	if (an.z > 0.6) {
		return vec2(-p.x, p.y);
	}
	return vec2(p.z, p.y);
}

// ---------------------------------------------------------------- details: liveries (CarModel.police_paint)
// A livery paints part of the body in a second colour, by where the pixel is on the body (its own space: x across, y up,
// z along, the tail at 0 and the nose at -length). livery 1, the police black-and-white: the paint colour stays on the
// doors (from z livery_door.x back to livery_door.y, or to livery_door.z below the height livery_door.w, where the rear
// door meets its wheel arch) and on the roof and pillars (above the height livery_roof.x, from z livery_roof.y to
// livery_roof.z); the rest is livery_color (by default a real black paint, the game's #16181c: a blacker black has no
// form left in it). The edge is a pixel soft, so it never crawls.
uniform int livery = 0;
uniform vec4 livery_color : source_color = vec4(0.3246, 0.3389, 0.3656, 1.0);
uniform vec4 livery_door = vec4(0.0);
uniform vec3 livery_roof = vec3(0.0);

// How much of the paint colour a pixel keeps (1) against the livery's second colour (0).
float _livery_keep(vec3 p, float px) {
	float rear = p.y > livery_door.w ? livery_door.y : livery_door.z;
	float door = min(min(p.z - livery_door.x, rear - p.z), livery_roof.x - p.y);
	float roof = min(min(p.y - livery_roof.x, p.z - livery_roof.y), livery_roof.z - p.z);
	return clamp(max(door, roof) / px + 0.5, 0.0, 1.0);
}
// ---------------------------------------------------------------- end of the liveries

// ---------------------------------------------------------------- details: a box trailer's panelling (CarModel.trailer_paint)
// The lorry's box is a plain box of a few triangles: its panelling is drawn here, by where the pixel is on the box (its own
// space; the box from trailer_lo to trailer_hi). On the sides: the seams between its panels, an aluminium rail along the top
// and the bottom, and red and white reflective tape along the bottom rail. On the back: the door frame (corner posts, header,
// sill), two doors with the split between them, four hinges each, two lock rods each with their keepers and a handle, the
// tape along the sill and white corners at the top. Every line is drawn as much of the pixel as it covers, so far off it
// thins and dims instead of flickering.
uniform bool trailer = false;
uniform vec3 trailer_lo = vec3(-1.25, 1.15, -8.5);
uniform vec3 trailer_hi = vec3(1.25, 3.9, 0.0);

// How much of the pixel (px m across) a band half `hw` m wide covers, `d` m from its middle.
float _tr_band(float d, float hw, float px) {
	return clamp((hw + 0.5 * px - abs(d)) / px, 0.0, 1.0) * min(1.0, 2.0 * hw / px);
}

// Inside the rectangle from lo to hi (antialiased).
float _tr_box(vec2 p, vec2 lo, vec2 hi, float px) {
	vec2 c = (lo + hi) * 0.5;
	vec2 h = (hi - lo) * 0.5;
	return _tr_band(p.x - c.x, h.x, px) * _tr_band(p.y - c.y, h.y, px);
}

void _trailer(vec3 p, vec3 n, float px, inout vec3 albedo, inout float rough, inout float metal, inout float dark) {
	vec3 alu = vec3(0.56, 0.58, 0.6);   // the aluminium of the frame and rails
	vec3 steel = vec3(0.3, 0.31, 0.33); // hinges and keepers
	vec3 tape_r = vec3(0.62, 0.03, 0.02);
	vec3 tape_w = vec3(0.86, 0.87, 0.85);
	float al = 0.0;    // how much of the pixel is aluminium
	float st = 0.0;    // ...steel
	float sh = 0.0;    // ...shadow (a seam, the edge of a part)
	float tr = 0.0;    // ...red tape
	float tw = 0.0;    // ...white tape
	if (abs(n.x) > 0.6) {   // a side
		float len = trailer_hi.z - trailer_lo.z;
		float period = len / max(round(len / 1.2), 1.0);   // (panels about 1.2 m wide, a whole number of them)
		float zs = (fract((p.z - trailer_lo.z) / period + 0.5) - 0.5) * period;
		sh = _tr_band(zs, 0.004, px) * 0.9;
		al = max(_tr_band(p.y - (trailer_hi.y - 0.07), 0.07, px), _tr_band(p.y - (trailer_lo.y + 0.08), 0.08, px));
		sh = max(sh * (1.0 - al), max(_tr_band(p.y - (trailer_hi.y - 0.142), 0.004, px), _tr_band(p.y - (trailer_lo.y + 0.162), 0.004, px)));
		float tape = _tr_band(p.y - (trailer_lo.y + 0.075), 0.025, px);
		float red = step(0.5, fract((p.z - trailer_lo.z) / 0.46));   // (red 23 cm, white 23 cm)
		tr = tape * red;
		tw = tape * (1.0 - red);
	} else if (n.z > 0.6) {   // the back: the doors
		float post = 0.09;
		float x = abs(p.x);
		float in_x = trailer_hi.x - post;
		float y0 = trailer_lo.y + 0.16;   // the sill's top
		float y1 = trailer_hi.y - 0.14;   // the header's underside
		float frame = 1.0 - _tr_box(vec2(x, p.y), vec2(-1.0, y0), vec2(in_x, y1), px);
		al = frame;
		// the doors' edges and the split between them
		sh = max(_tr_band(x, 0.005, px), max(_tr_band(x - in_x, 0.005, px), max(_tr_band(p.y - y0, 0.005, px), _tr_band(p.y - y1, 0.005, px))));
		sh *= step(p.y, y1 + 0.01) * step(y0 - 0.01, p.y) * step(x, in_x + 0.01);
		float h = y1 - y0;
		for (int i = 0; i < 4; i++) {   // hinges, on the outer edge of each door
			float hy = y0 + h * (0.08 + 0.28 * float(i));
			st = max(st, _tr_box(vec2(x, p.y), vec2(in_x - 0.17, hy - 0.025), vec2(in_x + 0.03, hy + 0.025), px));
		}
		for (int i = 0; i < 2; i++) {   // lock rods, their keepers top and bottom, and the handles
			float rx = in_x * (i == 0 ? 0.28 : 0.72);
			float rod = _tr_band(x - rx, 0.013, px) * step(y0 + 0.03, p.y) * step(p.y, y1 - 0.03);
			al = max(al, rod);
			sh = max(sh, _tr_band(x - rx - 0.02, 0.005, px) * step(y0 + 0.03, p.y) * step(p.y, y1 - 0.03) * 0.6);
			st = max(st, max(_tr_box(vec2(x, p.y), vec2(rx - 0.035, y0 + 0.02), vec2(rx + 0.035, y0 + 0.11), px),
				_tr_box(vec2(x, p.y), vec2(rx - 0.035, y1 - 0.11), vec2(rx + 0.035, y1 - 0.02), px)));
			st = max(st, _tr_box(vec2(x, p.y), vec2(rx - 0.02, y0 + 0.95), vec2(rx + 0.2, y0 + 0.98), px));
		}
		// the tape: red and white along the sill, white round the top corners
		float tape = _tr_band(p.y - (trailer_lo.y + 0.075), 0.025, px);
		float red = step(0.5, fract((p.x - trailer_lo.x) / 0.46));
		tr = tape * red;
		tw = max(tape * (1.0 - red), max(_tr_box(vec2(x, p.y), vec2(trailer_hi.x - 0.075, trailer_hi.y - 0.32), vec2(trailer_hi.x - 0.025, trailer_hi.y - 0.04), px),
			_tr_box(vec2(x, p.y), vec2(trailer_hi.x - 0.32, trailer_hi.y - 0.09), vec2(trailer_hi.x - 0.025, trailer_hi.y - 0.04), px)));
	}
	albedo = mix(albedo, alu, al);
	rough = mix(rough, 0.32, al);
	metal = mix(metal, 0.85, al);
	albedo = mix(albedo, steel, st);
	rough = mix(rough, 0.45, st);
	metal = mix(metal, 0.7, st);
	albedo = mix(albedo, tape_r, tr);
	albedo = mix(albedo, tape_w, tw);
	rough = mix(rough, 0.6, tr + tw);
	metal = mix(metal, 0.0, tr + tw);
	albedo *= 1.0 - sh * 0.8;
	dark = max(dark, sh * 0.7);
}
// ---------------------------------------------------------------- end of the trailer

// The SPECULAR for which the engine's reflectance of the paint (its green) comes out at f, under a clear coat c, for a
// METALLIC m and the albedo's green a. Since Godot 4.7 the engine takes paint under a coat to meet the lacquer rather
// than the air and turns its reflectance x down to match: mix(x, max(x (x (0.941892 - 0.263008 x) + 0.346479)
// - 0.0285998, 0), c), which takes 0.04 (a SPECULAR of 0.5) to nothing under a full coat. That is solved for x by
// Newton's method from above (six steps: as near as a float gets), and SPECULAR is what gives x (0.16 SPECULAR² for the
// part that is not metal; one number cannot match a coloured metal in all three colours, so its green is matched).
float specular_for(float f, float c, float m, float a) {
	if (m > 0.99) {
		return 0.5;
	}
	float x = f;
	if (c > 0.0) {
		x = 1.0;
		for (int i = 0; i < 6; i++) {
			float k = x * (x * (0.941892 - 0.263008 * x) + 0.346479) - 0.0285998;
			float got = mix(x, max(k, 0.0), c);
			float slope = mix(1.0, k > 0.0 ? 0.346479 + x * (1.883784 - 0.789024 * x) : 0.0, c);
			x -= (got - f) / max(slope, 1.0e-4);
		}
	}
	float y = (x - m * a) / (1.0 - m);
	return sqrt(clamp(y, 0.0, 1.0) / 0.16);
}

void fragment() {
	// The coat follows the surface's own normal as it is interpolated, made unit length (as 4.3 did before fragment(): 4.8
	// hands it over as interpolated), and on a two-sided surface's back without the engine's turning it towards the eye
	// (4.8 turns NORMAL before fragment(); 4.3 turned only its own copy, so a back face's coat faced away and drew no glint)
	lit_coat_n = normalize(NORMAL);
#ifdef TWO_SIDED
	if (!FRONT_FACING) {
		lit_coat_n = -lit_coat_n;
	}
	// A mirrored instance (a negative scale: the workshop wheels on the right of the car) has its winding reversed, so
	// the engine takes the outside of a two-sided surface for its back and turns the normal inwards: turn it back.
	if (determinant(mat3(MODEL_MATRIX)) < 0.0) {
		NORMAL = -NORMAL;
	}
#endif
	float gap = 0.0;        // how much of this pixel is the gap itself
	float gap_shade = 0.0;  // the shadow along it, on the panel edges
	if (panel_lines && line_row >= 0.0 && FRONT_FACING) {
		float px = max(length(fwidth(obj_p)), 1e-5);   // a pixel, in metres on the body
		if (px < 0.04) {
			int row = int(line_row + 0.5);
			float sx = obj_p.x < 0.0 ? -1.0 : 1.0;
			vec3 p = vec3(abs(obj_p.x), obj_p.y, obj_p.z);   // (the lines are kept for the right half)
			vec3 nm = normalize(obj_n) * vec3(sx, 1.0, 1.0);
			vec4 head = texelFetch(car_lines, ivec2(17, row), 0);
			float best = 1.0;
			vec3 away = vec3(0.0);   // from the nearest line towards this pixel, along the panel
			float fb = (p.z - head.x) * head.y;
			if (fb > -0.1 && fb < 16.1) {
				int b = clamp(int(floor(fb)), 0, 15);
				int i0 = int(texelFetch(car_lines, ivec2(b, row), 0).r + 0.5);
				int i1 = int(texelFetch(car_lines, ivec2(b + 1, row), 0).r + 0.5);
				for (int i = i0; i < i1; i++) {
					vec3 a = texelFetch(car_lines, ivec2(24 + 2 * i, row), 0).xyz;
					vec3 ab = texelFetch(car_lines, ivec2(25 + 2 * i, row), 0).xyz - a;
					float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
					vec3 d = p - a - ab * t;
					float dn = dot(d, nm);
					vec3 dt = d - nm * dn;   // (measured along the panel: a line across a curved panel still lies on it)
					float s = length(dt);
					if (abs(dn) < 0.015 && s < best) {
						best = s;
						away = dt / max(s, 1e-6);
					}
				}
			}
			if (head.w > 0.5) {   // the fuel flap: a ring, on its own side
				vec4 fl = texelFetch(car_lines, ivec2(18, row), 0);
				if (fl.x * obj_p.x > 0.0) {
					vec3 fn = texelFetch(car_lines, ivec2(19, row), 0).xyz;
					vec3 d = obj_p - fl.xyz;
					vec3 dt = d - fn * dot(d, fn);
					float rr = length(dt);
					float s = abs(rr - fl.w);
					if (abs(dot(d, fn)) < 0.02 && s < best) {
						best = s;
						away = (rr > fl.w ? 1.0 : -1.0) * dt / max(rr, 1e-6) * vec3(sx, 1.0, 1.0);
					}
				}
			}
			if (best < GAP_HALF + GAP_LIP + px) {
				float fade = 1.0 - smoothstep(0.022, 0.04, px);   // (far off it goes, rather than flicker)
				// how much of the pixel the gap covers: crisp up close; once the pixel outgrows it, a pixel-wide line, lighter
				// the wider the pixel (but never so faint the panels run together, as the eye still sees the gap)
				float hw = max(GAP_HALF, 0.5 * px);
				gap = clamp((hw + 0.5 * px - best) / px, 0.0, 1.0) * clamp(2.0 * GAP_HALF / px, 0.5, 1.0) * fade;
				gap_shade = (1.0 - smoothstep(hw, hw + GAP_LIP + px, best)) * 0.3 * fade;
				// the panel's edge rolls down into the gap: its normal leans towards it
				// (when the lip is narrower than a pixel it is drawn a pixel wide and gentler, so a gap still has its edges)
				float lip = max(GAP_LIP, px * 0.9);
				float k = 1.0 - clamp((best - hw) / lip, 0.0, 1.0);
				k *= k * step(hw, best) * (GAP_LIP / lip) * (1.0 - smoothstep(GAP_LIP, GAP_LIP * 4.0, px));
				vec3 off = -away * k * 0.9 * vec3(sx, 1.0, 1.0);
				NORMAL = normalize(NORMAL + normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (off + vec3(1e-7))) * length(off));
			}
		}
	}
	vec3 ao = COLOR.rgb;
	float occ = (ao.r + ao.g + ao.b) / 3.0;
	vec3 albedo = base_color.rgb;
	if (stripe_color.a > 0.5) {
		float sx = abs(obj_p.x) - stripe_size.y * 0.5;
		float sw = max(fwidth(obj_p.x), 1e-4);
		albedo = mix(albedo, stripe_color.rgb, smoothstep(-sw, sw, sx) * (1.0 - smoothstep(stripe_size.x - sw, stripe_size.x + sw, sx)));
	}
	float ndv0 = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (pearl > 0.0) {
		// a fine pearl layer in the paint: the colour turns towards the pearl hue as the panel turns away from the eye
		float turn = pow(1.0 - ndv0, 1.7);
		float out_x = pearl_from > 0.0 ? smoothstep(pearl_from - 0.02, pearl_from + 0.02, abs(obj_p.x)) : 1.0;
		albedo = mix(albedo, pearl_color.rgb, clamp(turn * 1.2, 0.0, 1.0) * pearl * out_x);
	}
	if (candy > 0.0) {
		albedo = mix(albedo, albedo * albedo * 1.7, candy);  // deeper and richer than the same colour in plain paint
	}
	if (livery > 0) {   // (a livery: see _livery_keep)
		albedo = mix(livery_color.rgb, albedo, _livery_keep(obj_p, max(length(fwidth(obj_p)), 1e-5)));
	}
	float rough_p = roughness;
	float coat_p = coat;
	float metal_p = metallic;
	float pat_dark = 0.0;   // how much of the surroundings' reflection the pattern takes away (the holes of a grille)
	if (pattern > 0) {
		vec2 uv = _pattern_uv(obj_p, obj_n);
		vec2 fw = fwidth(uv);
		float px = max(fw.x, fw.y);   // a pixel, in metres on the part
		float fine = 0.0;             // 0: the pattern as drawn, 1: too fine to draw, its average instead
		vec3 avg = albedo;
		if (pattern == 1) {   // hexagon mesh: holes 1.6 cm across
			vec2 q = uv / 0.016;
			const vec2 hs = vec2(1.0, 1.7320508);
			vec2 a = mod(q, hs) - hs * 0.5;
			vec2 b = mod(q - hs * 0.5, hs) - hs * 0.5;
			vec2 g = dot(a, a) < dot(b, b) ? a : b;
			vec2 ag = abs(g);
			float d = max(dot(ag, hs * 0.5), ag.x);
			float w = max(fwidth(d), 1e-4);
			float hole = 1.0 - smoothstep(0.36 - w, 0.36 + w, d);
			fine = smoothstep(0.004, 0.009, px);
			avg = albedo * 0.48;
			albedo = mix(albedo, vec3(0.0015), hole);
			rough_p = mix(rough_p, 0.95, hole);
			coat_p *= 1.0 - hole;
			metal_p *= 1.0 - hole;
			pat_dark = hole;
		} else if (pattern == 2 || pattern == 5) {   // slats across (3 cm), or a vent's louvres along (2.4 cm)
			float period = pattern == 2 ? 0.03 : 0.024;
			float c = (pattern == 2 ? uv.y : uv.x) / period;
			float w = max(fwidth(c), 1e-4);
			float f0 = fract(c);
			float lo = pattern == 2 ? 0.1 : 0.15;
			float hi = pattern == 2 ? 0.55 : 0.6;
			float bar = smoothstep(lo - w, lo + w, f0) * (1.0 - smoothstep(hi - w, hi + w, f0));
			fine = smoothstep(period * 0.2, period * 0.45, px);
			avg = albedo * (pattern == 2 ? 0.63 : 0.585);
			albedo = mix(vec3(0.0015), albedo * (pattern == 2 ? 1.4 : 1.3), bar);
			rough_p = mix(0.95, rough_p, bar);
			coat_p *= bar;
			pat_dark = 1.0 - bar;
		} else if (pattern == 4 && tyre.z > tyre.y) {   // a tyre
			float rr = length(obj_p.yz);
			float pr = max(length(fwidth(obj_p)), 1e-5);   // a pixel, in metres
			float wall_h = tyre.z - tyre.y;
			float side = smoothstep(0.45, 0.7, abs(obj_n.x));   // 1 on the side wall, 0 on the tread
			float h = clamp((rr - tyre.y) / wall_h, 0.0, 1.0);  // up the wall: 0 at the rim, 1 at the tread
			float hp = pr / wall_h;
			float wall = 1.0 + 0.3 * smoothstep(0.2, 0.42, h) * (1.0 - smoothstep(0.6, 0.8, h));
			wall *= 1.0 - 0.4 * (1.0 - smoothstep(0.05, 0.1, h));
			wall *= 1.0 - 0.35 * (1.0 - smoothstep(0.012 + hp, 0.024 + hp, abs(h - 0.84)));
			wall = mix(wall, 1.05, smoothstep(0.08, 0.2, hp));   // (too small to draw: about its average)
			float t = abs(obj_p.x) / max(tyre.x, 0.01);   // across the tread: 0 on its centre line, 1 at its edge
			float groove = 0.0;
			if (tyre.w > 0.5) {
				float gd = min(abs(t - 0.3), abs(t - 0.7)) * tyre.x;   // metres from a groove's centre line
				groove = 1.0 - smoothstep(0.0045, 0.0045 + pr * 1.5, gd);
			}
			float sc = atan(obj_p.z, obj_p.y) * 11.459156;   // 72 blocks round the shoulders
			float sw = pr / max(rr, 0.05) * 11.459156;
			float cut = smoothstep(0.38 - sw, 0.38 + sw, abs(fract(sc) - 0.5)) * smoothstep(0.76, 0.8, t);
			float tread = max(groove, cut) * smoothstep(0.004, 0.0015, pr);
			tread *= (1.0 - side) * smoothstep(wall_h * 0.6, wall_h * 0.9, rr - tyre.y);
			albedo *= mix(1.0, wall, side) * (1.0 - 0.7 * tread);
			rough_p = mix(rough_p, 0.95, tread);
			pat_dark = tread * 0.85;
			avg = albedo;
		} else if (pattern == 3) {   // carbon weave, 5 mm tows
			vec2 c = floor(uv / 0.005);
			float t1 = mod(c.x + c.y, 4.0) < 2.0 ? 1.0 : 0.0;
			float t2 = mod(c.x - c.y + 400.0, 4.0) < 2.0 ? 1.0 : 0.0;
			fine = smoothstep(0.0012, 0.003, px);
			avg = albedo * 0.95;
			albedo *= mix(0.55, 1.35, mod(c.x, 2.0) < 1.0 ? t1 : t2);
		} else if (pattern == 9) {   // quilting: diamonds 5 cm across, stitched
			vec2 g = vec2(uv.x + uv.y, uv.x - uv.y) / 0.05;
			vec2 f2 = abs(fract(g) - 0.5);
			float st = 1.0 - smoothstep(0.0, 0.06, min(f2.x, f2.y));
			fine = smoothstep(0.006, 0.014, px);
			avg = albedo * 0.85;
			albedo *= mix(1.0, 0.45, st) * (0.85 + 0.3 * min(f2.x, f2.y));
		} else if (pattern == 10) {   // tartan cloth
			vec2 c = fract(uv / 0.07);
			float b1 = step(0.15, c.x) * step(c.x, 0.3) + step(0.15, c.y) * step(c.y, 0.3);
			float b2 = step(0.55, c.x) * step(c.x, 0.6) + step(0.55, c.y) * step(c.y, 0.6);
			fine = smoothstep(0.004, 0.01, px);
			avg = albedo * 0.8;
			albedo = mix(albedo, vec3(0.012), clamp(b1 * 0.6, 0.0, 1.0));
			albedo = mix(albedo, vec3(0.5, 0.5, 0.48), clamp(b2 * 0.5, 0.0, 1.0));
			rough_p = 0.95;
		} else if (pattern == 11) {   // horizontal pleats, 4.2 cm
			float v = abs(obj_n.y) > 0.6 ? obj_p.z : obj_p.y;
			float f0 = fract(v / 0.042);
			fine = smoothstep(0.006, 0.012, px);
			avg = albedo * 0.92;
			albedo *= 0.7 + 0.35 * smoothstep(0.0, 0.25, f0) * (1.0 - smoothstep(0.75, 1.0, f0));
		} else if (pattern == 12) {   // wood grain
			float g = sin(uv.x * 140.0 + sin(uv.y * 22.0) * 4.0 + sin(uv.x * 13.0) * 2.0);
			fine = smoothstep(0.003, 0.008, px);
			avg = albedo * 0.85;
			albedo *= 0.78 + 0.22 * g;
		}
		albedo = mix(albedo, avg, fine);
		pat_dark *= 1.0 - fine;
		rough_p = mix(rough_p, roughness, fine);   // (too fine to draw: the part's own finish all over)
		coat_p = mix(coat_p, coat, fine);
		metal_p = mix(metal_p, metallic, fine);
	}
	if (trailer) {   // (a box trailer's panelling: see _trailer)
		_trailer(obj_p, normalize(obj_n), max(length(fwidth(obj_p)), 1e-5), albedo, rough_p, metal_p, pat_dark);
	}
	if (gap + gap_shade > 0.0) {   // the gap: dark and dull, nothing of the surroundings in it
		albedo *= (1.0 - gap * 0.93) * (1.0 - gap_shade);
		rough_p = mix(rough_p, 0.9, gap);
		coat_p *= 1.0 - gap;
		metal_p *= 1.0 - gap;
		pat_dark = max(pat_dark, max(gap, gap_shade * 0.6));
	}
	METALLIC = metal_p;
	ROUGHNESS = rough_p;
	CLEARCOAT = coat_p;
	SPECULAR = 0.5;
	if (COLOR.a < 0.75) {
		// a model's body (CarModel._mesh_kit): its vertex colour is the shade of what faces the road, out of the sky and
		// under the car (where the sun's shadow misses its thin edges), so it takes the light of neither: a sill's roll-
		// under and the floor pan's edge do not shine in a low sun
		ALBEDO = albedo;
		AO = occ;
		AO_LIGHT_AFFECT = 0.0;
		SPECULAR = 0.5 * occ;
		CLEARCOAT = coat_p * occ;
	} else {
		ALBEDO = albedo * ao;
	}

	vec3 n_w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r_w = reflect(-v_w, n_w);
	float ndv = dot(NORMAL, VIEW);
	float f = car_fresnel(reflect_f0, ndv);
	float aa = clamp(fwidth(r_w.y) * 1.2, 0.002, 0.08) + roughness * roughness * 0.25;
	vec3 env;
	if (env_near > 0.0) {
		vec3 r_near = normalize(mix(r_w, normalize(r_w * 4.0 + vec3(0.0, clamp(world_y - 0.6, -0.6, 1.4), 0.0)), env_near));
		r_near.y -= 0.1 * env_near;   // the trees, hills and traffic that stand on the horizon
		env = car_environment_h(r_near, aa, 1.0 - env_near);
	} else {
		env = car_environment(r_w, aa);
	}
	vec3 tint = mix(vec3(1.0), albedo, metal_tint);
	if (env_near > 0.0) {
		// (the engine reflects its own sky in a metal too, tinted by the albedo: on top of this one, its near-white horizon
		// all round washed out the near surroundings' dark lower half, and chrome read as white plastic. The reflection
		// here carries the metal's colour instead; a little albedo is left for the sun's highlight, more of it on a
		// satin metal, a painted steel wheel, which the sky lights broadly)
		ALBEDO *= 1.0 - 0.85 * env_near * clamp(metal_p, 0.0, 1.0) * (1.0 - 0.45 * smoothstep(0.15, 0.35, rough_p));
	}
	// less of the surroundings reaches surfaces deep in the arches and low down
	EMISSION = env * tint * f * reflect_amount * mix(1.0, occ, COLOR.a < 0.75 ? 1.0 : 0.85) * (1.0 - pat_dark);
	if (candy > 0.0) {
		// the bright metal under the lacquer glows through it in the middle of each panel, in the lacquer's colour
		EMISSION += albedo * candy * 0.3 * pow(ndv0, 1.5) * occ;
	}
	if (sheen > 0.0) {
		EMISSION += mix(env, vec3(1.0), 0.4) * albedo * sheen * pow(1.0 - ndv0, 3.0) * 0.3 * occ;
	}

	if (flake > 0.0) {
		// Metal flake: tiny mirrors set at random angles in the paint. Each one shows a slightly different part of
		// the surroundings, and flashes when it lines up with the sun. They are small round dots scattered through
		// a lattice in the car's own space (a dot where the panel passes through one of the little spheres), and a
		// dot smaller than a pixel is spread over the pixel and dimmer for it, so the flake only ever shimmers, and
		// never crawls about as noise.
		float cell_m = 1.0 / flake_scale;
		float aa_c = clamp(max(length(fwidth(obj_p)), 1.0e-5) / cell_m * 0.6, 0.02, 1.5);   // a pixel, in flake cells
		float fade = 1.0 - smoothstep(flake_far * 0.6, flake_far, length(VERTEX));
		if (fade > 0.0) {
			vec3 q = obj_p * flake_scale;
			vec3 cell = floor(q);
			vec3 spot = vec3(hash13(cell + 1.3), hash13(cell + 5.7), hash13(cell + 9.1)) * 0.4 + 0.3;
			float radius = 0.17 + 0.12 * hash13(cell + 7.7);
			float d = length(fract(q) - spot);
			float dotm = smoothstep(radius + aa_c, max(radius - aa_c, 0.0), d) * (radius * radius) / (radius * radius + aa_c * aa_c);
			vec3 tilt = vec3(hash13(cell), hash13(cell + 19.19), hash13(cell + 47.7)) * 2.0 - 1.0;
			vec3 nf = normalize(n_w + tilt * 0.3);
			vec3 rf = reflect(-v_w, nf);
			float lit = clamp(dot(n_w, env_sun_dir) * 3.0, 0.0, 1.0);
			float glint = pow(max(dot(rf, env_sun_dir), 0.0), 60.0) * lit;
			vec3 seen = car_environment(rf, aa) * 0.25 + vec3(glint) * 0.7;
			EMISSION += seen * mix(vec3(1.0), base_color.rgb * 1.6, flake_tint) * dotm * flake * fade * 2.2 * occ;
		}
	}
	EMISSION *= 1.0 - gap;   // (no flake or candy glow in a gap either)
	EMISSION += lamp_glow * step(0.375, COLOR.a);   // (not where the vertex alpha is CarModel.LENS_DARK: a light body's lens left dark)
	if (back_color.a > 0.5 && !FRONT_FACING) {   // the lining of the cabin: matt, in the shade of the roof
		ALBEDO = back_color.rgb * ao * 0.7;
		METALLIC = 0.0;
		ROUGHNESS = 0.85;
		CLEARCOAT = 0.0;
		SPECULAR = 0.3;
		EMISSION = vec3(0.0);
	}
	lit_spec = SPECULAR;
	lit_coat = CLEARCOAT;
	lit_coat_r = coat_roughness;
	lit_keep = 1.0;
	// The normal as the engine has it for the sky's light (unit length, with the shut lines' lips turned), and the
	// roughness it uses for the sky's reflection: Godot (4.3 and 4.8) roughens a surface where its normal turns
	// quickly across the screen (the screen-space roughness limiter, at its defaults of 0.25 and 0.18). (Worked out
	// here, outside the branch below, as a change across the screen can only be taken where every pixel takes it.)
	vec3 n_now = normalize(NORMAL);
	vec3 dn_x = dFdx(n_now);
	vec3 dn_y = dFdy(n_now);
	float r_now = sqrt(min(1.0, ROUGHNESS * ROUGHNESS + min(0.5 * (dot(dn_x, dn_x) + dot(dn_y, dn_y)), 0.18)));
	if (env_studio > 0.5) {
		// the garage, which has no sky: Godot 4.3 left the coat out of the light of the room altogether (it worked the
		// coat into the sky's light only), where 4.8 dims the paint under it all the same. The coat's highlight from
		// the lamps is light()'s (lit_coat).
		CLEARCOAT = 0.0;
	}
	if (CLEARCOAT > 0.0) {
		// The light of the sky, which the engine works out, as Godot 4.3 had it under a clear coat. The paint's own
		// reflection of the sky is scaled by its reflectance for it (the engine's approximation: env.x f0 + env.y f90,
		// below), and the sky's light and its reflection reach the paint less by what the coat reflects (fv). Godot 4.3
		// added the coat's reflection of the sky before that scaling, so it was scaled too: 4.8 adds it after, which made
		// it up to several times as strong (a dark car's tail came out half as light again). So the engine is given the
		// coat times that scale, which gives its reflection as it was, and the albedo and the reflectance are set back for
		// the smaller dimming that comes with it (light() takes the albedo's share back off the sun's and the lamps').
		// What is left: one coat and one reflectance serve all three colours, so they are matched on green (a strongly
		// coloured paint's coat reflection is a little less tinted than on 4.3), and at a glancing angle a metallic
		// paint's own reflection cannot be taken down to 4.3's (its metal part alone is more): its rim comes out up to a
		// fifth brighter. On the Compatibility renderer, which has no sky light for a coat, this still dims the paint at
		// a glancing angle, which is nearer what 4.3's Mobile renderer showed than nothing.
		float c = CLEARCOAT;
		float m = METALLIC;
		// (fv: how much the coat reflects as 4.3 had it, by the normal before the lips are turned; fv_now: as 4.8 has it)
		float fv = mix(0.04, 1.0, pow(1.0 - clamp(dot(lit_coat_n, VIEW), 0.0001, 1.0), 5.0));
		float fv_now = mix(0.04, 1.0, pow(1.0 - clamp(dot(n_now, VIEW), 0.0001, 1.0), 5.0));
		vec4 rr = r_now * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
		float a004 = min(rr.x * rr.x, exp2(-9.28 * clamp(dot(n_now, VIEW), 0.0, 1.0))) * rr.x + rr.y;
		vec2 env = vec2(-1.04, 1.04) * a004 + rr.zw;
		float f0 = mix(0.16 * SPECULAR * SPECULAR, ALBEDO.g, m);
		float scale = env.x * f0 + env.y * clamp(50.0 * f0, m, 1.0);
		float c_now = min(c * scale * fv / fv_now, 1.0);
		lit_keep = max((1.0 - c * fv) / (1.0 - c_now * fv_now), 0.01);
		ALBEDO *= lit_keep;
		// the reflectance that gives the paint's reflection as it was: env.x f + env.y clamp(50 f, m, 1) = scale lit_keep
		float want = scale * lit_keep;
		float ex = max(env.x, 1.0e-3);
		float f = (want - env.y) / ex;                         // (where the engine's f90 is 1)
		if (f < 0.02) {
			f = want / (ex + 50.0 * env.y);
			if (50.0 * f < m) {
				f = (want - env.y * m) / ex;
			}
		}
		CLEARCOAT = c_now;
		SPECULAR = specular_for(clamp(f, 0.0, 1.0), c_now, m, ALBEDO.g);
	}
	// The coat's reflection of the sky as sharp as it was: Godot 4.3 blurred it to a level of mix(0.001, 0.1, sqrt(r)),
	// 4.8 sqrt(mix(0.001, 0.1, r)), which can come no nearer than r = 0 for the glossy coats.
	float coat_blur = mix(0.001, 0.1, sqrt(coat_roughness));
	CLEARCOAT_ROUGHNESS = max((coat_blur * coat_blur - 0.001) / 0.099, 0.0);
}

void light() {
	DIFFUSE_LIGHT += lit43_diffuse(NORMAL, LIGHT, VIEW, ROUGHNESS, METALLIC, LIGHT_COLOR * ATTENUATION) / lit_keep;
	vec3 f0 = mix(vec3(0.16 * lit_spec * lit_spec), ALBEDO / lit_keep, METALLIC);
	SPECULAR_LIGHT += lit43_specular(NORMAL, LIGHT, VIEW, ROUGHNESS, METALLIC, f0, lit_coat, lit_coat_r, lit_coat_n,
			LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT);
}
