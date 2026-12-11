extends Node
## What building a car's body kit costs, and a fingerprint of what it builds (so that a change that is meant to make it
## quicker can be shown not to have changed a vertex):
##   godot --headless --path . tools/kit_test.tscn            (times, and one fingerprint for every kit)
##   godot --headless --path . tools/kit_test.tscn -- --print  (one line for each kit and mesh: to diff two builds)
##   godot --headless --path . tools/kit_test.tscn -- --verify (are the baked shells, and the far lorry's window surround,
##                                                               what measuring now gives?)
##   godot --headless --path . tools/kit_test.tscn -- --plates  (only the plate check below; with --plate-mesh=SHAPE:PATH
##                                                               it reads that body's near mesh from PATH instead)
##   godot --headless --path . tools/kit_test.tscn -- --wheels  (only the wheel check below)
## Every kit the game uses is built for the first time, in the order the game meets them: each of the cars (its own style:
## the flags that shape its body), then the traffic's body types and the police car. A kit is built once a session and
## kept, so the first time is the one that hitches. Prints the time for the body and for its distant light version, and a
## hash of every mesh in it (the surfaces' vertices, normals, colours, UVs and indices, the cabin and the lamps).
## Then the plate check (_check_plates), which fails the run (exit code 1) if a model's number plate would be a blank slab,
## and the wheel check (_check_wheels), which fails it if a workshop wheel's far version is not the same wheel.

var _lines: Array = []


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--verify"):
		_verify_shells()
		return
	if OS.get_cmdline_user_args().has("--plates"):
		var swap := {}
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--plate-mesh="):
				swap[a.substr(13).get_slice(":", 0)] = a.substr(13).substr(a.substr(13).find(":") + 1)
		get_tree().quit(1 if _check_plates(swap, {}) > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--wheels"):
		get_tree().quit(1 if _check_wheels() > 0 else 0)
		return
	var full := OS.get_cmdline_user_args().has("--print")
	var notes := OS.get_cmdline_user_args().has("--notes")  # (what each kit's time went on: the engine's PerfProbe notes)
	PerfProbe.on = notes
	var total := 0.0
	var all_h := 0
	var jobs: Array = []
	var built := {}
	for c in Data.CARS:
		jobs.append([String(c.id), String(c.shape), c.style])
	for sh in ["sedan", "hatch", "suv", "van", "truck"]:
		jobs.append(["traffic " + sh, sh, CarModel.traffic_style(sh)])
	jobs.append(["police", "sedan", {"rim": "steel", "badge": "POLICE", "plate": "PD 911"}])
	for job in jobs:
		var line := "%-16s" % job[0]
		for lq in [false, true]:
			var t0 := Time.get_ticks_usec()
			var kit: Dictionary = CarModel._kit(job[1], job[2], lq)
			if not built.has("%s|%s" % [job[1], lq]):
				built["%s|%s" % [job[1], lq]] = kit   # (for the plate check)
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			total += ms
			if notes:
				var parts := []
				for e in PerfProbe.events:
					parts.append("%s %.1f" % [String(e[0]).strip_edges(), e[1]])
				print("    ", "; ".join(parts))
				PerfProbe.events.clear()
			var h := _hash_kit(kit, full, "%s%s" % [job[0], " lq" if lq else ""])
			all_h = all_h ^ h
			line += "  %s %7.1f ms (hash %08x)" % ["far " if lq else "body", ms, h & 0xffffffff]
		print(line)
	print("== %d kits, %.0f ms in all, fingerprint %08x" % [jobs.size() * 2, total, all_h & 0xffffffff])
	for l in _lines:
		print(l)
	var bad := _check_plates({}, built)
	bad += _check_wheels()
	get_tree().quit(1 if bad > 0 else 0)


## Every number plate a model has of its own (the patches of its "plate" surfaces, at the front and at the back, in its
## near and its light mesh, the lorry's too) must pass the game's plate rules, CarModel._plate_fit: a patch they turn down
## gets no characters and no frame, and is drawn as a blank pale slab (as Old Flame's front plate was once). Each surface
## goes through _plate_fit as the game puts it through; and the kits built above ("shape|lq" -> kit) must have that plate
## (the lorry's front plate, which the game swaps for a flat one before fitting it, is checked there). `swap`: shape -> a
## mesh file to read for its near body instead (to see the check catch a bad one). Prints a line for each patch; returns
## how many failed.
func _check_plates(swap: Dictionary, kits: Dictionary) -> int:
	var bad := 0
	var n := 0
	var shapes: Array = CarModel.PROFILES.keys()
	shapes.sort()
	for id: String in shapes:
		var pr: Dictionary = CarModel.PROFILES[id]
		if not pr.has("mesh"):
			continue
		var l := float(Data.SHAPES[id].l)
		for lq in [false, true]:
			if lq and not pr.has("mesh_lq"):
				continue
			var path: String = pr.mesh_lq if lq else pr.mesh
			if not lq and swap.has(id):
				path = swap[id]
			var label := "%s%s" % [id, " lq" if lq else ""]
			var ends := {}   # "front" / "rear": [patch area, fitted by every surface it is on]
			for sf: Array in _mesh_surfaces(path):
				if String(sf[0]).get_slice("~", 0) != "plate":
					continue
				var P: PackedVector3Array = sf[1]
				var idx: PackedInt32Array = sf[3]
				var here := {}
				for t in range(0, idx.size(), 3):
					var a := P[idx[t]]
					var b := P[idx[t + 1]]
					var c := P[idx[t + 2]]
					var e := "front" if (a.z + b.z + c.z) / 3.0 < -l * 0.5 else "rear"
					here[e] = float(here.get(e, 0.0)) + (b - a).cross(c - a).length() * 0.5
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = (sf[1] as PackedVector3Array).duplicate()
				arr[Mesh.ARRAY_NORMAL] = sf[2]
				arr[Mesh.ARRAY_INDEX] = idx
				var fit := CarModel._plate_fit(arr, l)
				for e: String in here:
					var was: Array = ends.get(e, [0.0, true])
					ends[e] = [float(was[0]) + float(here[e]), bool(was[1]) and not (fit[e] as Dictionary).is_empty()]
			var kit: Dictionary = kits.get("%s|%s" % [id, lq], {}) if not (swap.has(id) and not lq) else {}
			for e: String in ["front", "rear"]:
				if not ends.has(e) or float(ends[e][0]) < 0.01:
					continue   # (no plate of its own there: the game puts its own plate on the back)
				n += 1
				var ok: bool = ends[e][1]
				var why := "" if ok else "  <- rejected by _plate_fit: a blank slab"
				if ok and not kit.is_empty() and not kit.has(e + "_plate"):
					ok = false
					why = "  <- the built kit has no %s plate" % e
				if not ok:
					bad += 1
				print("plate %-18s %-5s area %.4f %s%s" % [label, e, float(ends[e][0]), "ok" if ok else "FAIL", why])
	print("== plates: %d patches, %d rejected" % [n, bad])
	return bad


## Each of the workshop's wheel designs (Data.RIMS) must have a far wheel of its own (CarModel.WHEEL_FAR) that reads as
## the same wheel: both are drawn face on, at the designs' size (_wheel_face), and where the bright metal is (the face,
## the lip and the cap; not the dark gaps behind them) is compared. Within 0.9 of the rim, the far wheel's share of bright
## metal must be within WHEEL_SHARE_TOL of the near one's; and round three rings (0.45, 0.6 and 0.75 of the rim) the bright
## and dark must fall in the same places (the spokes: their count, their width, their sweep, where they are), correlating
## by at least WHEEL_RING_MIN (a ring that is all metal, or all gap, on the near wheel must be within 0.1 of that on the far).
## Prints a line for each design; returns how many failed.
const WHEEL_SHARE_TOL := 0.05
const WHEEL_RING_MIN := 0.3

func _check_wheels() -> int:
	var t0 := Time.get_ticks_usec()
	var sz := CarModel.wheel_kit_size()
	var r := float(sz.r)
	var rim := float(sz.rim)
	var bad := 0
	for rm: Array in Data.RIMS:
		var id: String = rm[0]
		var kit := CarModel.wheel_kit(id)
		var why := ""
		if kit.is_empty():
			why = "no design mesh"
		elif not CarModel.WHEEL_FAR.has(id):
			why = "no far wheel in CarModel.WHEEL_FAR"
		if why != "":
			bad += 1
			print("wheel %-12s FAIL  <- %s" % [id, why])
			continue
		var near: ArrayMesh = kit[0]
		var lit := []
		for nm in near.get_meta("names", []):
			lit.append(nm == "rim" or nm == "chrome")
		var far := CarModel._wheel_mesh_design_far(id, r, float(sz.width), rim / r)
		var res := _wheel_match(near, lit, far, [false, true, false, true], rim)
		if not bool(res.ok):
			bad += 1
		print("wheel %-12s share %.3f / %.3f  rings %s  %s" % [id, res.share[0], res.share[1], str(res.rings), "ok" if res.ok else "FAIL"])
	print("== wheels: %d designs, %d not matching their far wheel (%.0f ms)" % [Data.RIMS.size(), bad, (Time.get_ticks_usec() - t0) / 1000.0])
	return bad


## How alike two wheels look face on (see _check_wheels): {ok, share: [near, far], rings: a correlation for each ring, or
## "=" and the difference for a ring that is all one thing on the near wheel}. `lit_*`: for each surface, is it bright metal.
func _wheel_match(near: Mesh, lit_near: Array, far: Mesh, lit_far: Array, rim: float) -> Dictionary:
	var g := 112
	var e := rim * 0.9
	var a := _wheel_face(near, lit_near, g, e)
	var b := _wheel_face(far, lit_far, g, e)
	var k := g / (2.0 * e)
	var na := 0
	var nb := 0
	var cnt := 0
	for j in g:
		for i in g:
			if Vector2(i + 0.5 - g * 0.5, j + 0.5 - g * 0.5).length() < g * 0.5:
				cnt += 1
				na += a[j * g + i]
				nb += b[j * g + i]
	var share := [float(na) / cnt, float(nb) / cnt]
	var ok := absf(share[1] - share[0]) <= WHEEL_SHARE_TOL
	var rings := []
	for fr in [0.45, 0.6, 0.75]:
		var xa := PackedFloat32Array()
		var xb := PackedFloat32Array()
		for s in 180:
			var th := TAU * s / 180.0
			var o := clampi(int((e - sin(th) * fr * rim) * k), 0, g - 1) * g + clampi(int((cos(th) * fr * rim + e) * k), 0, g - 1)
			xa.append(a[o])
			xb.append(b[o])
		var ma := 0.0
		var mb := 0.0
		for s in 180:
			ma += xa[s] / 180.0
			mb += xb[s] / 180.0
		if ma * (1.0 - ma) < 0.0025:   # (all metal or all gap: under one sample in 400 the other)
			rings.append("=%.2f" % absf(mb - ma))
			ok = ok and absf(mb - ma) <= 0.1
			continue
		var sab := 0.0
		var sbb := 0.0
		for s in 180:
			sab += (xa[s] - ma) * (xb[s] - mb)
			sbb += (xb[s] - mb) * (xb[s] - mb)
		var c := sab / sqrt(ma * (1.0 - ma) * 180.0 * sbb) if sbb > 0.0 else 0.0
		rings.append(snappedf(c, 0.01))
		ok = ok and c >= WHEEL_RING_MIN
	return {"ok": ok, "share": share, "rings": rings}


## A wheel seen face on (from -x, which its face looks to), g x g cells over +-e (z across, y up), nearest surface first:
## 1 where that is bright metal, 0 where it is anything else or nothing.
func _wheel_face(mesh: Mesh, lit: Array, g: int, e: float) -> PackedByteArray:
	var zb := PackedFloat32Array()
	zb.resize(g * g)
	zb.fill(1e9)
	var out := PackedByteArray()
	out.resize(g * g)
	var k := g / (2.0 * e)
	var surfs := CarModel.pristine(mesh) if mesh is ArrayMesh else []
	for si in surfs.size():
		var arr: Array = surfs[si][1]
		var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
		var val := 1 if si < lit.size() and bool(lit[si]) else 0
		for t in range(0, I.size() - 2, 3):
			var p0 := P[I[t]]
			var p1 := P[I[t + 1]]
			var p2 := P[I[t + 2]]
			var x0 := (p0.z + e) * k
			var x1 := (p1.z + e) * k
			var x2 := (p2.z + e) * k
			var y0 := (e - p0.y) * k
			var y1 := (e - p1.y) * k
			var y2 := (e - p2.y) * k
			var i0 := maxi(0, ceili(minf(x0, minf(x1, x2)) - 0.5))
			var i1 := mini(g - 1, floori(maxf(x0, maxf(x1, x2)) - 0.5))
			var j0 := maxi(0, ceili(minf(y0, minf(y1, y2)) - 0.5))
			var j1 := mini(g - 1, floori(maxf(y0, maxf(y1, y2)) - 0.5))
			if i1 < i0 or j1 < j0:
				continue
			var den := (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
			if absf(den) < 1e-9:
				continue
			for j in range(j0, j1 + 1):
				var py := j + 0.5
				for i in range(i0, i1 + 1):
					var px := i + 0.5
					var u := ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) / den
					var v := ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) / den
					if u < 0.0 or v < 0.0 or u + v > 1.0:
						continue
					var z := u * p0.x + v * p1.x + (1.0 - u - v) * p2.x
					var o := j * g + i
					if z < zb[o]:
						zb[o] = z
						out[o] = val
	return out


## A model's mesh file (the CPE2 format CarModel._mesh_kit reads): [name, vertices, normals, indices] for each surface.
func _mesh_surfaces(path: String) -> Array:
	var out: Array = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "CPE2":
		push_error("car mesh missing: %s" % path)
		return out
	for si in f.get_32():
		var full := f.get_buffer(f.get_32()).get_string_from_utf8()
		var nv := f.get_32()
		var P := CarModel._vec3s(f.get_buffer(nv * 12), nv)
		var N := CarModel._vec3s(f.get_buffer(nv * 12), nv)
		var idx := f.get_buffer(f.get_32() * 4).to_int32_array()
		out.append([full, P, N, idx])
	return out


## Is every baked shell (assets/models/car_shells.shells) what measuring the body now gives, and the far lorry's window
## surround baked with them what CarModel._truck_gaskets gives? (Run it after changing a car mesh, a car's size,
## CarModel._shell_of or the lorry's surround; if it says no, run tools/bake_shells.tscn.)
func _verify_shells() -> void:
	var f := FileAccess.open_compressed(CarModel.SHELLS_FILE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var baked := {}
	if f != null:
		var d: Variant = f.get_var()
		if d is Dictionary and int((d as Dictionary).get("version", 0)) == CarModel.SHELLS_VERSION:
			baked = (d as Dictionary).get("shells", {})
	var n := preload("res://tools/bake_shells.gd").measure_all()
	var fresh: Dictionary = CarModel.baked_now
	var bad := 0
	for k in fresh:
		if not baked.has(k):
			print("MISSING  %s" % k)
			bad += 1
		elif baked[k] != fresh[k]:
			print("DIFFERS  %s" % k)
			bad += 1
	for k in baked:
		if not fresh.has(k):
			print("UNUSED   %s" % k)
			bad += 1
	print("== %d meshes, %d shells (and surrounds) measured now, %d baked: %s" % [n, fresh.size(), baked.size(), "all the same" if bad == 0 else "%d wrong: run tools/bake_shells.tscn" % bad])
	get_tree().quit(1 if bad > 0 else 0)


func _hash_mesh(m: Mesh) -> int:
	var h := 17
	if m == null:
		return h
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			if a[k] != null:
				h = (h * 31) ^ hash(a[k])
		h = (h * 31) ^ m.surface_get_primitive_type(si)
	return h


## A value of a kit by what is in it: a mesh by its arrays, a dictionary (the shell, the model's own parts) and an array
## by their contents in order, anything else by its value (never an object by its identity, which differs from run to run).
func _hash_value(v: Variant) -> int:
	if v is Mesh:
		return _hash_mesh(v)
	if v is Dictionary:
		var hv := 0
		var ks := (v as Dictionary).keys()
		ks.sort()
		for kk in ks:
			hv = (hv * 31) ^ _hash_value((v as Dictionary)[kk]) ^ int(hash(str(kk)))
		return hv
	if v is Array:
		var ha := 5
		for e in v:
			ha = (ha * 31) ^ _hash_value(e)
		return ha
	if v is Object:
		return 0
	return int(hash(v))


func _hash_kit(kit: Dictionary, full: bool, label: String) -> int:
	var h := 7
	var keys := kit.keys()
	keys.sort()
	for k in keys:
		var hv := _hash_value(kit[k])
		h = (h * 131) ^ hv ^ int(hash(str(k)))
		if full:
			_lines.append("%s %s %08x" % [label, k, hv & 0xffffffff])
	return h
