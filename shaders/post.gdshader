shader_type canvas_item;
// Full-screen finish for the High graphics setting: contrast-adaptive sharpening (crisp edges after the anti-aliasing,
// without halos), a radial speed blur towards the screen edges (jittered per pixel, so it is a smooth streak and not
// a row of ghost copies), a filmic grade and a vignette. The centre of the screen (the road ahead) stays sharp.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float speed = 0.0;      // 0 standing still .. 1 flat out
uniform float vignette = 0.3;
uniform float sharpen = 0.55;   // 0 none .. 1 strong
uniform vec2 focus = vec2(0.5, 0.42);
uniform vec2 sun_uv = vec2(0.5, -1.0);   // where the sun is on the screen (game.gd _post_speed)
uniform float sun_k = 0.0;               // 0 no glare (night, sun off screen) .. 1
uniform vec3 sun_col : source_color = vec3(1.0, 0.92, 0.8);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - focus;
	float r = length(d * vec2(1.0, 0.8));
	vec3 col = texture(screen_tex, uv).rgb;
	float amt = speed * speed * smoothstep(0.18, 0.66, r) * 0.042;
	// the sky is at infinity: driving does not move it, so the upper part of the screen (mostly sky) does not blur
	// (it smeared the clouds into streaks)
	amt *= smoothstep(0.2, 0.5, uv.y);
	if (amt > 0.0006) {
		// the speed blur: eight taps along the line to the focus, each pixel starting at its own offset
		float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec3 acc = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			acc += texture(screen_tex, uv - d * amt * (float(i) + j) / 8.0).rgb;
		}
		col = mix(col, acc / 8.0, smoothstep(0.0006, 0.004, amt));
	} else if (sharpen > 0.0) {
		// contrast-adaptive sharpening (as AMD's CAS): stronger where the neighbourhood is flat, gentle on hard edges
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 n = texture(screen_tex, uv + vec2(0.0, -px.y)).rgb;
		vec3 s = texture(screen_tex, uv + vec2(0.0, px.y)).rgb;
		vec3 e = texture(screen_tex, uv + vec2(px.x, 0.0)).rgb;
		vec3 w = texture(screen_tex, uv + vec2(-px.x, 0.0)).rgb;
		vec3 mn = min(col, min(min(n, s), min(e, w)));
		vec3 mx = max(col, max(max(n, s), max(e, w)));
		vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
		vec3 wt = -amp / mix(8.0, 5.0, sharpen);
		col = clamp((col + (n + s + e + w) * wt) / (1.0 + 4.0 * wt), 0.0, 1.0);
	}
	// the sun in the lens: a soft glow round it and faint ghosts across the screen, when it can be seen (the screen
	// is bright where it is: hidden behind a hill, a tree or a truck, it is not)
	if (sun_k > 0.001) {
		float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 o = vec2(0.006 / aspect, 0.006);
		vec3 sv = texture(screen_tex, sun_uv).rgb + texture(screen_tex, sun_uv + o).rgb + texture(screen_tex, sun_uv - o).rgb
			+ texture(screen_tex, sun_uv + vec2(o.x, -o.y)).rgb + texture(screen_tex, sun_uv + vec2(-o.x, o.y)).rgb;
		float vis = smoothstep(0.78, 0.96, dot(sv / 5.0, vec3(0.3, 0.59, 0.11))) * sun_k;
		if (vis > 0.001) {
			vec2 dd = (uv - sun_uv) * vec2(aspect, 1.0);
			float ds = length(dd);
			float glare = exp(-ds * 5.0) * 0.22 + exp(-ds * 22.0) * 0.25;
			vec2 axis = vec2(0.5) - sun_uv;
			float ghosts = 0.0;
			for (int i = 0; i < 3; i++) {
				float t = 0.55 + float(i) * 0.5;
				float r = 0.035 + float(i) * 0.03;
				float gd = length((uv - (sun_uv + axis * t * 2.0)) * vec2(aspect, 1.0));
				ghosts += (1.0 - smoothstep(r * 0.55, r, gd)) * (0.05 - float(i) * 0.012);
			}
			col += sun_col * (glare + ghosts) * vis;
		}
	}
	// gentle S-curve, warm highlights and cool shadows
	vec3 graded = col * col * (3.0 - 2.0 * col);
	col = mix(col, graded, 0.16);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col += (vec3(1.0, 0.97, 0.92) - 1.0) * lum * 0.3 + (vec3(0.95, 0.98, 1.04) - 1.0) * (1.0 - lum) * 0.25;
	col *= 1.0 - vignette * smoothstep(0.4, 0.98, r);
	COLOR = vec4(col, 1.0);
}
