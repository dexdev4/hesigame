extends Node
## The model cars' own lamps behave as a real car's do:
##   godot --headless --path . tools/lamp_test.tscn
## - the lamps lit with the headlights (the projectors, bulbs and amber parking lamps: tagged in their surface's name) glow
##   only faintly by day and fully at dusk (CarModel.set_night);
## - the tail lamps are red (no green in their light, which tone mapping turns orange and peach), brighter while braking,
##   their red lens lights with them, and a crash's smashed lamps stay dark when the car brakes after it;
## - every car with tail lamps has their far-away stand-ins (_lamp_far), standing where the lamps are, and the detailed
##   lamps hand over to them, the detailed lamps, the light body's and the far quads all at one distance (no band where
##   none is drawn: each is measured from the centre of its box, and the boxes must be one);
## - the third brake light (its surface "brake~...") is there, dark, and lights only while the car brakes, and not at all once
##   a crash has put the lamps out;
## - every tail lamp surface of the model is drawn (none is dropped when a model has more than one);
## - the lorry's clearance markers stay lit at the tail lamps' level when it brakes, near and far;
## - a third brake light inside the rear window shows its unlit housing, drawn after the glass, whenever it is not lit.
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
	_check_handover(id, m)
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


## Where the car hands over to its light body (its kit's lod_near: where its detailed body is drawn to).
static func _lod_near(m: CarModel) -> float:
	return m._body_mi.visibility_range_end if m._body_mi.visibility_range_end > 0.0 else CarModel.LOD_NEAR


## Where Godot measures an instance's visibility range from: the centre of its box (its own custom_aabb, else its mesh's),
## in world space.
static func _range_centre(gi: GeometryInstance3D) -> Vector3:
	var m: Mesh = (gi as MeshInstance3D).mesh
	var b: AABB = gi.custom_aabb
	if not b.has_volume():
		b = (m as ArrayMesh).custom_aabb if m is ArrayMesh and (m as ArrayMesh).custom_aabb.has_volume() else m.get_aabb()
	return gi.global_transform * b.get_center()


## The detailed tail lamps, the light body's and the far quads hand over from one centre: no band where none of them is
## drawn (the detailed lamps' box once reached up to the third brake light, half a metre forward of the far ones', and
## every car's lamps went dim for a moment at 23-25 m), and none culled early by a box that does not hold it. The far quads
## come in at the car's hand-over and grow in over CarModel.LAMP_GROW; the detailed lamps stay till then, and hand over to
## the light body's own there, at one distance.
func _check_handover(id: String, m: CarModel) -> void:
	var near_lod := m._tails.visibility_range_end > 0.0
	var gis: Array[GeometryInstance3D] = []
	var what := {m._tails: "its detailed tail lamps", m._tails_far: "its light body's tail lamps", m._lamp_far: "its far quads"}
	if near_lod:
		gis.append(m._tails)
	for gi in [m._tails_far, m._lamp_far]:
		if gi != null:
			gis.append(gi)
	if gis.size() < 2:
		return
	var c0 := _range_centre(gis[0])
	var lnear := _lod_near(m)
	var past := lnear + CarModel.LAMP_GROW if m._tails_far else lnear   # (where the detailed lamps hand over)
	for gi in gis:
		var c := _range_centre(gi)
		if c.distance_to(c0) > 0.001:
			_fail("%s: %s hand over from %s, %.2f m from the other tail lamps' centre %s" % [id, what[gi], c, c.distance_to(c0), c0])
		var sw: float = gi.visibility_range_end if gi == m._tails and near_lod else gi.visibility_range_begin
		var want := lnear if gi == m._lamp_far else past
		if absf(sw - want) > 0.001 or gi.visibility_range_begin_margin != 0.0 or gi.visibility_range_end_margin != 0.0:
			_fail("%s: %s switch at %.2f m (margins %.2f/%.2f), want %.2f m" % [id, what[gi], sw,
				gi.visibility_range_begin_margin, gi.visibility_range_end_margin, want])
		var mesh: Mesh = (gi as MeshInstance3D).mesh
		var own: AABB = (mesh as ArrayMesh).custom_aabb if mesh is ArrayMesh and (mesh as ArrayMesh).custom_aabb.has_volume() else mesh.get_aabb()
		if gi.custom_aabb.has_volume() and not gi.custom_aabb.grow(0.001).encloses(own):
			_fail("%s: the box of %s %s does not hold their mesh %s (culled early)" % [id, what[gi], gi.custom_aabb, own])


## A third brake light inside the rear window has its housing, unlit, drawn after the glass (or the glass tints it mauve):
## shown whenever the lamp is not lit (braking or not, smashed), and never with it, and it hands over with the body.
func _check_brake_off(id: String, m: CarModel, lit: bool) -> void:
	if m._brake_off == null:
		return
	if m._brake_off.visible == lit:
		_fail("%s: the third brake light's unlit housing is %s while the lamp is %s" % [id, "shown" if lit else "hidden", "lit" if lit else "not lit"])
	if m._brake_off.visibility_range_end <= 0.0 or not m._brake_off.custom_aabb.has_volume():
		_fail("%s: the third brake light's unlit housing has no hand-over of its own" % id)


## The lorry's clearance markers on the top corners of its box are position lamps: lit with the tail lamps, and no
## brighter when it brakes (they pulsed with every brake), near and from afar.
func _check_markers(m: CarModel) -> void:
	if m._tail_keep_i < 0:
		_fail("traffic truck: its clearance markers are not a surface of their own")
		return
	var n_mark := 0
	if m._lamp_far:
		var C: PackedColorArray = (m._lamp_far.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for i in range(0, C.size(), 6):
			n_mark += 1 if C[i].g < 0.5 else 0
	if n_mark != 2:
		_fail("traffic truck: %d far marker lamps (want 2, which braking leaves alone)" % n_mark)
	m.set_brake(true)
	if m._tails.get_surface_override_material(m._tail_keep_i) != CarModel._tail_mat(false):
		_fail("traffic truck: its clearance markers brighten when it brakes")
	if m._tails.get_surface_override_material(0) != CarModel._tail_mat(true):
		_fail("traffic truck: its tail lamps do not brighten when it brakes")
	m.set_brake(false)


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
				_check_brake_off(String(job[0]), m, false)
				m.set_brake(true)
				if not m._brake_mi.visible:
					_fail("%s: third brake light not lit while braking" % job[0])
				if m._brake_far and (not m._brake_far.visible or m._brake_far.visibility_range_begin != m._brake_mi.visibility_range_end
						or _range_centre(m._brake_far).distance_to(_range_centre(m._brake_mi)) > 0.001):
					_fail("%s: the far copy of its third brake light is not lit braking, or does not hand over with it" % job[0])
				_check_brake_off(String(job[0]), m, true)
				m.set_brake(false)
				if m._brake_mi.visible:
					_fail("%s: third brake light still lit after braking" % job[0])
				_check_brake_off(String(job[0]), m, false)
				m.break_lamps()
				m.set_brake(true)
				if m._brake_mi.visible or (m._brake_far and m._brake_far.visible):
					_fail("%s: third brake light lit with the lamps smashed" % job[0])
				_check_brake_off(String(job[0]), m, false)
		if n_tail > 0:   # (on a car of its own: the checks above have smashed this one's lamps)
			var m2 := CarModel.new()
			add_child(m2)
			m2.build(shape_id, job[2], Color("#b5322a"), job[3])
			_check_tails(String(job[0]), m2, names)
			m2.queue_free()
		print("%-16s beam lamps %d, tail surfaces %d, third brake light %s" % [job[0], n_beam, n_tail,
			("yes, inside the rear window" if m._brake_off else "yes") if has_brake else "no"])
		beams += n_beam
		m.queue_free()
	# the lorry's lamps are its own (_truck_lamps): they hand over as any car's
	var lorry := CarModel.new()
	add_child(lorry)
	lorry.build("truck", Color("#2f5d8c"), Color("#b5322a"), CarModel.traffic_style("truck"))
	if lorry._lamp_far == null:
		_fail("traffic truck: no far-away tail lamps")
	_check_handover("traffic truck", lorry)
	_check_markers(lorry)
	lorry.queue_free()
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
