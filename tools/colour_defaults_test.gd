extends SceneTree
## The colours written as defaults in the 3D and sky shaders, no window needed:
##   godot --headless --path . --script tools/colour_defaults_test.gd
## Godot 4.4 and newer turn a `source_color` uniform's default into linear, as they do a colour set from a script; Godot
## 4.3, which the game's colours were set on, used the default as written. So the defaults are now written as the sRGB
## forms of the colours set then, and this checks each one: turned into linear, it must be the colour in the table below
## (to 0.0005). A default that is all 0s and 1s is the same either way and is let be; any other default that is not in the
## table fails, so a new one is added here, as the linear colour it is meant to be, and so does a `source_color` default
## written in a way this cannot read. It reads every shader file in the project (not tools/, which is never exported) and
## every script that writes a 3D or sky shader. 2D (canvas_item) shaders are left out: Godot converts nothing in them, on
## 4.3 or 4.8.

## file -> uniform -> the linear colour it was set to on Godot 4.3
const SET_ON_43 := {
	"res://shaders/car_glass.gdshader": {"tint": [0.025, 0.035, 0.045]},
	"res://shaders/car_glass_cracked.gdshader": {"tint": [0.025, 0.035, 0.045]},
	"res://shaders/car_paint.gdshader": {"base_color": [0.7, 0.1, 0.1], "livery_color": [0.086, 0.094, 0.11]},
	"res://shaders/far.gdshader": {"base_col": [0.42, 0.47, 0.55], "top_col": [0.6, 0.63, 0.68], "haze_col": [0.85, 0.82, 0.76]},
	"res://shaders/grass.gdshader": {"grass_a": [0.32, 0.45, 0.17], "grass_b": [0.28, 0.4, 0.15], "field": [0.56, 0.5, 0.26],
		"dirt": [0.42, 0.37, 0.28], "accent": [0.42, 0.32, 0.2]},
	"res://shaders/led_board.gdshader": {"lit_color": [1.0, 0.6, 0.06]},
	"res://shaders/road.gdshader": {"asphalt": [0.15, 0.155, 0.165], "shoulder": [0.3, 0.3, 0.31], "paint": [0.91, 0.89, 0.83],
		"paint_yellow": [0.95, 0.74, 0.14]},
	"res://shaders/roadside_cut.gdshader": {"albedo": [0.7, 0.7, 0.7]},
	"res://shaders/sea.gdshader": {"shallow": [0.17, 0.55, 0.6], "deep": [0.03, 0.2, 0.38]},
	"res://shaders/sky.gdshader": {"top_col": [0.17, 0.36, 0.59], "hor_col": [0.85, 0.82, 0.76], "ground_col": [0.23, 0.29, 0.17],
		"glow_col": [1.0, 0.94, 0.85], "cloud_lit": [1.0, 0.98, 0.95], "cloud_shade": [0.58, 0.63, 0.72]},
	"res://shaders/car_env.gdshaderinc": {"env_zenith": [0.16, 0.33, 0.58], "env_horizon": [0.93, 0.9, 0.84],
		"env_treeline": [0.07, 0.085, 0.06], "env_road": [0.25, 0.26, 0.28]},
	"res://scripts/car_model.gd": {"roof": [0.25, 0.25, 0.25], "wall": [0.12, 0.12, 0.12]},   # (the cabin's inner shell, made in code)
}

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL: ", what)


func _init() -> void:
	var re := RegEx.create_from_string("uniform\\s+(vec[34])\\s+(\\w+)\\s*:\\s*source_color(?:\\s*,\\s*\\w+(?:\\([^)]*\\))?)*\\s*=\\s*vec[34]\\(([^()]*)\\)\\s*;")
	# (any uniform declaration with `source_color` in it, to find the ones the line above cannot read)
	var any_decl := RegEx.create_from_string("uniform\\s[^;]*?source_color[^;]*;")
	var sources := PackedStringArray()
	_collect("res://", sources)
	var seen := {}
	var scanned := 0
	print("== the colour defaults of the 3D and sky shaders")
	for path in sources:
		var text := FileAccess.get_file_as_string(path)
		var kind := ""
		if path.ends_with(".gdshaderinc"):
			kind = "spatial"   # (included by 3D shaders only)
		elif path.ends_with(".gd"):
			kind = "spatial" if text.contains("shader_type spatial") or text.contains("shader_type sky") else ""
		else:
			var m_kind := RegEx.create_from_string("shader_type\\s+(\\w+)").search(text)
			kind = m_kind.get_string(1) if m_kind != null else ""
		if kind != "spatial" and kind != "sky":
			continue
		scanned += 1
		for d in any_decl.search_all(text):
			var decl := d.get_string()
			check(not decl.contains("=") or re.search(decl) != null, "%s: cannot read the default in `%s`" % [path, decl.replace("\n", " ")])
		for m in re.search_all(text):
			var name := m.get_string(2)
			var parts := m.get_string(3).split(",")
			var v: Array[float] = []
			for p in parts:
				v.append(float(p))
			while v.size() < 3:
				v.append(v[0])
			var plain := true
			for i in 3:
				plain = plain and (v[i] == 0.0 or v[i] == 1.0)
			var want: Variant = (SET_ON_43.get(path, {}) as Dictionary).get(name)
			if want == null:
				check(plain, "%s: %s defaults to (%s), which is not in the table: add the linear colour it is meant to be" % [path, name, m.get_string(3)])
				continue
			seen[path + ":" + name] = true
			var lin := Color(v[0], v[1], v[2]).srgb_to_linear()
			var err := maxf(absf(lin.r - want[0]), maxf(absf(lin.g - want[1]), absf(lin.b - want[2])))
			check(err < 0.0005, "%s: %s is (%.4f, %.4f, %.4f) in linear, set to (%s) on 4.3" % [path, name, lin.r, lin.g, lin.b, ", ".join(want.map(func(x): return str(x)))])
	var listed := 0
	for path in SET_ON_43:
		for name in SET_ON_43[path]:
			listed += 1
			check(seen.has(path + ":" + name), "%s: %s is in the table but not in the file" % [path, name])
	print("  %d shaders and scripts read, %d colour defaults in the table" % [scanned, listed])
	print("== %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Every shader file under `dir` and every script that writes a shader in code, leaving out what is never exported.
func _collect(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader") or f.ends_with(".gdshaderinc") or (f.ends_with(".gd") and FileAccess.get_file_as_string(dir + f).contains("shader_type")):
			out.append(dir + f)
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and not sub in ["android", "build", "tools", "addons"]:
			_collect(dir + sub + "/", out)
