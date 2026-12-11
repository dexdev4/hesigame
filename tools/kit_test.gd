extends Node
## What building a car's body kit costs, and a fingerprint of what it builds (so that a change that is meant to make it
## quicker can be shown not to have changed a vertex):
##   godot --headless --path . tools/kit_test.tscn            (times, and one fingerprint for every kit)
##   godot --headless --path . tools/kit_test.tscn -- --print  (one line for each kit and mesh: to diff two builds)
##   godot --headless --path . tools/kit_test.tscn -- --verify (are the baked shells, and the far lorry's window surround,
##                                                               what measuring now gives?)
##   godot --headless --path . tools/kit_test.tscn -- --plates  (only the plate check below; with --plate-mesh=SHAPE:PATH
##                                                               it reads that body's near mesh from PATH instead)
## Every kit the game uses is built for the first time, in the order the game meets them: each of the cars (its own style:
## the flags that shape its body), then the traffic's body types and the police car. A kit is built once a session and
## kept, so the first time is the one that hitches. Prints the time for the body and for its distant light version, and a
## hash of every mesh in it (the surfaces' vertices, normals, colours, UVs and indices, the cabin and the lamps).
## Then the plate check (_check_plates), which fails the run (exit code 1) if a model's number plate would be a blank slab.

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
	get_tree().quit(1 if _check_plates({}, built) > 0 else 0)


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
