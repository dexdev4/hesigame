extends Node
## The model cars' own lamps behave as a real car's do:
##   godot --headless --path . tools/lamp_test.tscn
## - the lamps lit with the headlights (the projectors, bulbs and amber parking lamps: tagged in their surface's name) glow
##   only faintly by day and fully at dusk (CarModel.set_night);
## - the tail lamps are red (no green in their light, which tone mapping turns orange and peach), brighter while braking,
##   their red lens lights with them, and a crash's smashed lamps stay dark when the car brakes after it;
## - every car with tail lamps has their far-away stand-ins (_lamp_far), standing where the lamps are, and the detailed
##   lamps hand over to them;
## - the third brake light (its surface "brake~...") is there, dark, and lights only while the car brakes, and not at all once
##   a crash has put the lamps out;
## - every tail lamp surface of the model is drawn (none is dropped when a model has more than one).
## Exits 1 if anything is wrong.

var _bad := 0


func _fail(msg: String) -> void:
	_bad += 1
	print("FAIL  ", msg)


## The surface names of a CPE2 mesh file.
static func _names(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	var out: Array = []
	if f == null or f.get_buffer(4).get_string_from_ascii() != "CPE2":
		return out
	var n := f.get_32()
	for _i in n:
		out.append(f.get_buffer(f.get_32()).get_string_from_utf8())
		var nv := f.get_32()
		f.seek(f.get_position() + nv * 24)
		var ni := f.get_32()
		f.seek(f.get_position() + ni * 4)
	return out


## The tail lamps of a built car: red, brighter braking, the lens lit with them, the far lamps there, smashed lamps dark.
func _check_tails(id: String, m: CarModel, names: Array) -> void:
	var lit := m._tails.get_surface_override_material(0) as StandardMaterial3D
	if lit == null or lit.emission.g > 0.0 or lit.emission.r < 0.9:
		_fail("%s: its tail lamps are not a pure red" % id)
	var has_lens := false
	for nm in names:
		has_lens = has_lens or String(nm).begins_with(CarModel.TAIL_LENS)
	if has_lens and m._tail_lens_i < 0:
		_fail("%s: has a tail lamp lens, but none of it lights" % id)
	if has_lens and m._tails.visibility_range_end <= 0.0:
		_fail("%s: its detailed tail lamps are drawn at any distance" % id)
	if m._tail_lens_i >= 0 and m._tails_lq != null and m._tails_far == null:
		_fail("%s: its light body's own tail lamps are not drawn past the hand-over" % id)
	if m._lamp_far == null:
		_fail("%s: no far-away tail lamps" % id)
	else:
		_check_far(id, m)
	m.set_brake(true)
	var on := m._tails.get_surface_override_material(0) as StandardMaterial3D
	if on == null or on.emission_energy_multiplier <= lit.emission_energy_multiplier:
		_fail("%s: its tail lamps are no brighter braking" % id)
	if m._tail_lens_i >= 0 and m._tails.get_surface_override_material(m._tail_lens_i) != CarModel._tail_lens("brake"):
		_fail("%s: its tail lamp lens does not light up braking" % id)
	m.set_brake(false)
	m.break_lamps()
	m.set_brake(true)
	m.set_brake(false)
	var dull := m._tails.material_override as StandardMaterial3D
	if dull == null or dull.emission_enabled:
		_fail("%s: smashed tail lamps light again when it brakes" % id)
	if m._tails_far and (m._tails_far.material_override as StandardMaterial3D).emission_enabled:
		_fail("%s: its smashed tail lamps still light from afar" % id)


## The far lamps stand where the lamps are: no higher or lower than what of the tail lamps faces back (a side marker's
## faces, which turn back a little, once pulled the traffic sedan's down over its bumper as two big red squares).
func _check_far(id: String, m: CarModel) -> void:
	var lo := [INF, INF]
	var hi := [-INF, -INF]
	var tm: Mesh = m._tails.mesh
	for s in tm.get_surface_count():
		var a := tm.surface_get_arrays(s)
		var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in P.size():
			if N[i].z > 0.6 and P[i].y >= 0.5:
				var sd := 0 if P[i].x < 0.0 else 1
				lo[sd] = minf(lo[sd], P[i].y)
				hi[sd] = maxf(hi[sd], P[i].y)
	var fa := (m._lamp_far.mesh as ArrayMesh).surface_get_arrays(0)
	var V: PackedVector3Array = fa[Mesh.ARRAY_VERTEX]
	var H: PackedVector2Array = fa[Mesh.ARRAY_TEX_UV2]
	var C: PackedColorArray = fa[Mesh.ARRAY_COLOR]
	for i in range(0, V.size(), 6):
		if C[i].a > 0.5:
			continue   # (the third brake light's)
		var sd := 0 if V[i].x < 0.0 else 1
		if V[i].y - H[i].y < float(lo[sd]) - 0.04 or V[i].y + H[i].y > float(hi[sd]) + 0.04:
			_fail("%s: a far tail lamp spans y %.2f-%.2f, its lamps %.2f-%.2f" % [id, V[i].y - H[i].y, V[i].y + H[i].y, lo[sd], hi[sd]])


func _ready() -> void:
	var jobs: Array = []
	for c in Data.CARS:
		jobs.append([String(c.id), String(c.shape), Color(c.color), c.style])
	for sh in ["sedan", "hatch", "suv", "van"]:
		jobs.append(["traffic " + sh, sh, Color("#2f5d8c"), CarModel.traffic_style(sh)])
	var beams := 0
	var brakes := 0
	for job in jobs:
		var shape_id: String = job[1]
		var pr: Dictionary = CarModel.PROFILES.get(shape_id, {})
		if not pr.has("mesh"):
			continue
		var names := _names(String(pr.mesh))
		var n_beam := 0
		var n_tail := 0
		var has_brake := false
		for nm in names:
			var p := String(nm).split("~")
			if p[0] == "head" and p.size() > 9 and p[9] == "1":
				n_beam += 1
			if p[0] == "tail":
				n_tail += 1
			if p[0] == "brake":
				has_brake = true
		var before := CarModel._beam_lamps.size()
		var m := CarModel.new()
		add_child(m)
		m.build(shape_id, job[2], Color("#b5322a"), job[3])
		# (a car built a second time shares its materials with the first: count only the first)
		var added := CarModel._beam_lamps.size() - before
		if n_beam > 0 and added == 0 and before == 0:
			_fail("%s: %d lamps lit with the headlights in its mesh, none taken up by the game" % [job[0], n_beam])
		var tails: Mesh = m._tails.mesh
		var n_lens := 1 if m._tail_lens_i >= 0 else 0   # (the lit part of the lamps' lens is the last surface)
		if n_tail > 0 and (tails == null or tails.get_surface_count() - n_lens != n_tail):
			_fail("%s: %d tail lamp surfaces in its mesh, %d drawn" % [job[0], n_tail, tails.get_surface_count() - n_lens if tails else 0])
		if has_brake:
			brakes += 1
			if m._brake_mi == null:
				_fail("%s: has a third brake light, but the game made none" % job[0])
			else:
				if m._brake_mi.visible:
					_fail("%s: third brake light lit while not braking" % job[0])
				m.set_brake(true)
				if not m._brake_mi.visible:
					_fail("%s: third brake light not lit while braking" % job[0])
				m.set_brake(false)
				if m._brake_mi.visible:
					_fail("%s: third brake light still lit after braking" % job[0])
				m.break_lamps()
				m.set_brake(true)
				if m._brake_mi.visible:
					_fail("%s: third brake light lit with the lamps smashed" % job[0])
		if n_tail > 0:   # (on a car of its own: the checks above have smashed this one's lamps)
			var m2 := CarModel.new()
			add_child(m2)
			m2.build(shape_id, job[2], Color("#b5322a"), job[3])
			_check_tails(String(job[0]), m2, names)
			m2.queue_free()
		print("%-16s beam lamps %d, tail surfaces %d, third brake light %s" % [job[0], n_beam, n_tail, "yes" if has_brake else "no"])
		beams += n_beam
		m.queue_free()
	# by day a glint, at dusk the lamp's full glow
	CarModel.set_night(0.0, Vector3(0, 1, 0))
	for bl in CarModel._beam_lamps:
		var e: Vector3 = (bl[0] as ShaderMaterial).get_shader_parameter("lamp_glow")
		var want: Vector3 = (bl[1] as Vector3) * float(bl[2])
		if e.distance_to(want) > 1e-4 or float(bl[2]) > CarModel.BEAM_DAY:
			_fail("a beam lamp glows %s by day (want a glint, %s)" % [e, want])
	CarModel.set_night(1.0, Vector3(0, -1, 0))
	for bl in CarModel._beam_lamps:
		var e: Vector3 = (bl[0] as ShaderMaterial).get_shader_parameter("lamp_glow")
		if e.distance_to(bl[1]) > 1e-4 or e.length() < 0.5:
			_fail("a beam lamp glows %s at night (want %s)" % [e, bl[1]])
	CarModel.set_night(0.0, Vector3(0, 1, 0))
	if beams == 0:
		_fail("no car has a lamp lit with the headlights")
	if brakes == 0:
		_fail("no car has a third brake light")
	print("== %d cars, %d beam lamp materials, %d third brake lights: %s" % [jobs.size(), CarModel._beam_lamps.size(), brakes, "all as they should be" if _bad == 0 else "%d wrong" % _bad])
	get_tree().quit(1 if _bad > 0 else 0)
