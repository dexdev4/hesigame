shader_type spatial;
// Distant mountains. Scene fog would hide them completely, so they skip it and blend into the horizon haze
// themselves. They are a ribbon standing round the horizon, so their look is painted on: forest on the lower
// slopes, bare rock above in gullies and ridges (from the sky's noise texture, along the bearing and up the height),
// snow on the high tops where the country has it, the side facing the sun lighter, and haze that thickens downwards.
render_mode unshaded, fog_disabled, cull_disabled;

// (Colour defaults are sRGB: Godot 4.4 and newer turn them into linear, as they do a colour set from a script. Godot 4.3, which these were set on, used them as written, so they are the sRGB forms of the numbers set then.)
uniform vec3 base_col : source_color = vec3(0.68, 0.7152, 0.7674);
uniform vec3 top_col : source_color = vec3(0.7977, 0.8153, 0.8434);
uniform vec3 haze_col : source_color = vec3(0.9309, 0.9163, 0.886);
uniform float haze = 0.55;
uniform float max_h = 240.0;
uniform float snow = 0.0;          // how far down the snow comes (0 none .. 1 most of the way)
uniform vec3 tint : source_color = vec3(1.0);  // the time of day (scenery.gd set_sky_tint)
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying float h;
varying float bearing;

void vertex() {
	h = VERTEX.y;
	bearing = atan(VERTEX.x, -VERTEX.z);
}

void fragment() {
	float t = clamp(h / max_h, 0.0, 1.0);
	vec2 uv = vec2(bearing * 2.6, t * 0.55);
	float gully = texture(noise, uv * vec2(1.0, 1.6)).g;
	float rock = texture(noise, uv * 0.45 + vec2(0.3, 0.0)).r;
	// lower slopes wooded and darker, the rock above lighter and streaked down its gullies
	float tree_line = 0.35 + 0.2 * rock;
	vec3 c = mix(base_col, top_col, t * t);
	c *= mix(0.78, 1.0, smoothstep(tree_line - 0.12, tree_line + 0.12, t));
	c *= 0.86 + 0.26 * gully;
	// the faces turned to the light (a slow wave round the horizon) brighter than those in shadow
	float face = 0.5 + 0.5 * sin(bearing * 9.0 + rock * 5.0);
	c *= 0.9 + 0.18 * face;
	// snow on the tops
	float sn = smoothstep(1.0 - snow - 0.05, 1.0 - snow + 0.08, t + (gully - 0.5) * 0.18) * step(0.001, snow);
	c = mix(c, vec3(0.95, 0.96, 0.98) * (0.88 + 0.16 * face), sn);
	// haze, thicker towards the foot (more air between)
	ALBEDO = mix(c, haze_col, haze * (1.0 - 0.55 * t)) * tint;
}
