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
## - a third brake light inside the rear window shows its unlit housing, drawn after the glass, whenever it is not lit;
## - the lamps read the same just either side of every hand-over (the body's, the detailed lamps', the far quads', the
##   third brake light's), seen from behind and from the rear three-quarters, in the middle of the view and off to its side
##   (a car in another lane), lit and braking, by day and at night: what of
##   them is lit on screen, drawn as the renderer draws it (_check_handover_area), neither loses more than a third nor gains
##   more than half (the light body's own lamps are a tenth of the detailed ones' triangles, and of most cars a few scraps:
##   the lamps of every car once shrank by up to 97% where they handed over, and its third brake light went behind the
##   light body's opaque glass; and a car off to the side of the view lost two thirds of its lamps where its detailed ones
##   went, as the far quads grew in by depth and not by the distance Godot hands over by).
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
## the light body's own there, at one distance. The quads (and their glow) grow in by the distance to that centre, as the
## hand-over is measured: by depth, a car off to the side of the view still had them part grown where its detailed lamps went.
func _check_handover(id: String, m: CarModel) -> void:
	if m._lamp_far and (m._lamp_far.global_transform * m._lamp_box_c).distance_to(_range_centre(m._lamp_far)) > 0.001:
		_fail("%s: its far quads grow in by the distance to %s, not to the centre they hand over from, %s" % [id,
			m._lamp_far.global_transform * m._lamp_box_c, _range_centre(m._lamp_far)])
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

## What is lit of a car's tail lamps on screen just inside and just outside each of its hand-overs: every instance of the
## car drawn as the renderer would at that distance (by the centre of its box, _range_centre), its triangles rasterized
## into a depth buffer (HO_SS samples a pixel each way, a 1280x720 view with a 62 degree field) from one eye half a metre
## past the hand-over, once with what is drawn half a metre inside it and once with what is drawn there (so the two differ
## only in what is drawn, not in how far off it is); the far quads as their shader spreads
## them (car_lamp_far.gdshader: grown in by smoothstep(near, near + 6, the distance to the lamps' box), at least min_px
## across, culled from behind);
## the light body's lens lit only where its vertex alpha is not CarModel.LENS_DARK; the glass, see-through, left out. Each
## lit sample counts as bright as it is (the lamps, the lens, the far quads, the third brake light: by day and at night,
## lit and braking).
## The views: [where the eye is round the car (180: straight behind; 150 and 210: a rear three-quarter), how far the car is
## from the middle of the view, degrees, to the right when more than 0]. Off to the side, as a car two or three lanes over
## is when the road runs straight on ahead (it is seen from the side it is on): there depth and distance differ most.
const HO_VIEWS := [[150.0, 0.0], [165.0, 0.0], [180.0, 0.0], [195.0, 0.0], [210.0, 0.0], [153.0, -27.0], [180.0, 27.0], [207.0, 27.0]]
const HO_PITCH := 5.0
const HO_FOV := 62.0
const HO_H := 720.0
const HO_SS := 3.0
const HO_TILE := 8      # (samples a side of the tiles that say where anything lit is: what is drawn elsewhere hides nothing lit)
const HO_CELL := 0.2    # (metres a side of the cubes what is not lit is kept in, by where each triangle's middle is)
const HO_LOSE := 0.65   # what is lit outside, against inside: no less than this...
const HO_GAIN := 1.5    # ...and no more
const HO_OCC := 0       # (what a sample is of)
const HO_TAIL := 1
const HO_KEEP := 2
const HO_LENS := 3
const HO_CHMSL := 4
const HO_FQ := 5
const HO_MARK := 6
const HO_FQ_CHMSL := 7


static func _ho_see_through(mat: Material) -> bool:
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var code := (mat as ShaderMaterial).shader.code
		return code.contains("blend_") or code.contains("ALPHA =")
	return false


## The car's instances and their triangles (car space), each surface's with what it is of, and what is not lit in cubes of
## HO_CELL with the corners of each one's box (a view draws only those whose box may fall on something lit):
## [instance, kinds, triangles, [corners, [triangles of each cube]]]. (Only what stands behind the most forward lit point
## can hide a lamp from behind: the rest is left out.)
static func _ho_parts(m: CarModel) -> Array:
	var out: Array = []
	var zmin := INF
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi == m._lamp_halo or mi == m._sig_l or mi == m._sig_r:
			continue
		if mi == m._lamp_far:
			out.append([mi, [], []])
			continue
		var kinds: Array = []
		var tris: Array = []
		for s in mi.mesh.get_surface_count():
			var k := HO_OCC
			if mi == m._tails:
				k = HO_LENS if s == m._tail_lens_i else (HO_KEEP if s == m._tail_keep_i else HO_TAIL)
			elif mi == m._tails_far:
				k = HO_TAIL
			elif mi == m._brake_mi or mi == m._brake_far:
				k = HO_CHMSL
			elif mi == m._far_mi and s == m._far_lens_i:
				k = HO_LENS
			elif mi != m._brake_off and _ho_see_through(mi.get_active_material(s)):
				continue
			var a: Array = CarModel.pristine(mi.mesh as ArrayMesh)[s][1] if mi.mesh is ArrayMesh else mi.mesh.surface_get_arrays(s)
			var P: PackedVector3Array = mi.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
			var C: Variant = a[Mesh.ARRAY_COLOR]
			var lit := PackedVector3Array()
			var dark := PackedVector3Array()
			for t in range(0, I.size(), 3):
				var to := lit
				if k == HO_LENS and mi == m._far_mi and C != null:
					var CA: PackedColorArray = C
					if (CA[I[t]].a + CA[I[t + 1]].a + CA[I[t + 2]].a) / 3.0 < 0.375:
						to = dark
				to.append_array([P[I[t]], P[I[t + 1]], P[I[t + 2]]])
			if k != HO_OCC:
				for p in lit:
					zmin = minf(zmin, p.z)
			kinds.append(k)
			tris.append(lit)
			if not dark.is_empty():
				kinds.append(HO_OCC)
				tris.append(dark)
		out.append([mi, kinds, tris])
	if m._lamp_far:
		var V: PackedVector3Array = (m._lamp_far.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in V:
			zmin = minf(zmin, v.z - 0.3)
	for e in out:
		var cells := {}
		for s in (e[2] as Array).size():
			if e[1][s] != HO_OCC:
				continue
			var T: PackedVector3Array = e[2][s]
			for t in range(0, T.size(), 3):
				if maxf(T[t].z, maxf(T[t + 1].z, T[t + 2].z)) >= zmin - 0.05:
					var key := Vector3i(((T[t] + T[t + 1] + T[t + 2]) / (3.0 * HO_CELL)).floor())
					var K: PackedVector3Array = cells.get(key, PackedVector3Array())
					K.append_array([T[t], T[t + 1], T[t + 2]])
					cells[key] = K
			e[2][s] = PackedVector3Array()
		var corners := PackedVector3Array()
		var cubes: Array = []
		for key: Vector3i in cells:
			var K: PackedVector3Array = cells[key]
			var b := AABB(K[0], Vector3.ZERO)
			for p in K:
				b = b.expand(p)
			for i in 8:
				corners.append(b.get_endpoint(i))
			cubes.append(K)
		e.append([corners, cubes])
	return out


static func _ho_drawn(gi: GeometryInstance3D, eye: Vector3) -> bool:
	if not gi.is_visible_in_tree():
		return false
	var d := eye.distance_to(_range_centre(gi))
	return not (gi.visibility_range_end > 0.0 and d > gi.visibility_range_end) and not (gi.visibility_range_begin > 0.0 and d < gi.visibility_range_begin)


## The far quads' triangles as car_lamp_far.gdshader spreads them for an eye at `eye` (`view`: car space to the eye's), and
## what each is of (braking: the third brake light's is drawn).
static func _ho_quads(m: CarModel, view: Transform3D, eye: Vector3, braking: bool) -> Array:
	var fa := (m._lamp_far.mesh as ArrayMesh).surface_get_arrays(0)
	var V: PackedVector3Array = fa[Mesh.ARRAY_VERTEX]
	var NN: PackedVector3Array = fa[Mesh.ARRAY_NORMAL]
	var UV: PackedVector2Array = fa[Mesh.ARRAY_TEX_UV]
	var UV2: PackedVector2Array = fa[Mesh.ARRAY_TEX_UV2]
	var C: PackedColorArray = fa[Mesh.ARRAY_COLOR]
	# (where they grow in from, as build() sets it: the instance parameter is not kept by a headless renderer)
	var lnear := _lod_near(m)
	var near := lnear if m._tails_far else lnear - CarModel.LAMP_GROW
	var lf := m._lamp_far.get_active_material(0) as ShaderMaterial
	var mp: Variant = lf.get_shader_parameter("min_px")
	if mp == null:
		mp = RenderingServer.shader_get_parameter_default(lf.shader.get_rid(), "min_px")
	var min_px: float = mp if mp != null else 1.5
	var tanh := tan(deg_to_rad(HO_FOV) / 2.0)
	# (grown in by the distance to the centre of the box the lamps hand over by, as the renderer measures it: CarModel._lamp_box_c)
	var grow := smoothstep(near, near + CarModel.LAMP_GROW, eye.distance_to(m._lamp_far.global_transform * m._lamp_box_c))
	var tris := PackedVector3Array()
	var kinds := PackedByteArray()
	for i in range(0, V.size(), 3):
		var marker := C[i].g < 0.5
		var brake_only := C[i].a > 0.5
		if (brake_only and not braking) or NN[i].dot(eye - (V[i] + V[i + 1] + V[i + 2]) / 3.0) <= 0.0:
			continue   # (not lit; or seen from behind: cull_back)
		for j in range(i, i + 3):
			var d := maxf(-(view * V[j]).z, 0.01)
			var h := UV2[j].max(Vector2.ONE * (min_px * 0.5 * 2.0 * d * tanh / HO_H))
			if not marker:
				h *= grow
			var r := Vector3(NN[j].z, 0.0, -NN[j].x).normalized()
			tris.append(eye + (V[j] + r * UV[j].x * h.x + Vector3.UP * UV[j].y * h.y - eye) * 0.998)
		kinds.append(HO_FQ_CHMSL if brake_only else (HO_MARK if marker else HO_FQ))
	return [tris, kinds]


## Points in the eye's space (`view`: car space to the eye's) on the screen, in samples (the depth: 1 / z).
static func _ho_project(view: Transform3D, P: PackedVector3Array, f: float) -> PackedVector3Array:
	var vp: PackedVector3Array = view * P
	for k in vp.size():
		var z := maxf(-vp[k].z, 0.05)
		vp[k] = Vector3(vp[k].x / z * f, -vp[k].y / z * f, 1.0 / z)
	return vp


## Draws triangles on the screen (sp: _ho_project'ed, the window's corner at o) into the depth buffer zb and what each sample
## is of, kb (kind, or each triangle's own kinds: the far quads). What is lit is drawn first, marking the tiles of HO_TILE
## samples a side it falls in (lm); what is not lit then (lit false) only where it may hide something lit: in a tile with
## anything lit in it (lt: lm summed, so that whether a box of them holds any is four looks), on a sample that is lit.
static func _ho_fill(sp: PackedVector3Array, kind0: int, each: PackedByteArray, o: Vector2, w: int, h: int, zb: PackedFloat32Array,
		kb: PackedByteArray, lm: PackedByteArray, lt: PackedInt32Array, tw: int, lit: bool) -> void:
	for t in range(0, sp.size(), 3):
		var a := sp[t]
		var b := sp[t + 1]
		var c := sp[t + 2]
		var ax := a.x - o.x
		var ay := a.y - o.y
		var bx := b.x - o.x
		var by := b.y - o.y
		var cx := c.x - o.x
		var cy := c.y - o.y
		var ix0 := maxi(int(floorf(minf(ax, minf(bx, cx)) - 0.5)), 0)
		var ix1 := mini(int(ceilf(maxf(ax, maxf(bx, cx)) - 0.5)), w - 1)
		var iy0 := maxi(int(floorf(minf(ay, minf(by, cy)) - 0.5)), 0)
		var iy1 := mini(int(ceilf(maxf(ay, maxf(by, cy)) - 0.5)), h - 1)
		var area := (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
		if ix0 > ix1 or iy0 > iy1 or absf(area) < 1e-9:
			continue
		if not lit:
			var t0 := iy0 / HO_TILE * (tw + 1) + ix0 / HO_TILE
			var t1 := (iy1 / HO_TILE + 1) * (tw + 1) + ix1 / HO_TILE + 1
			var n := ix1 / HO_TILE + 1 - ix0 / HO_TILE
			if lt[t1] - lt[t1 - n] - lt[t0 + n] + lt[t0] == 0:
				continue
		var kind: int = kind0 if kind0 >= 0 else each[t / 3]
		var inv := 1.0 / area
		var k0 := -(cy - by) * inv   # (each weight, along a row, is c + k * px)
		var k1 := -(ay - cy) * inv
		var k2 := -k0 - k1
		for iy in range(iy0, iy1 + 1):
			var py := iy + 0.5
			# (only where along the row no weight is below 0, give or take a sample: a long thin triangle's box is mostly
			# empty)
			var c0 := ((cx - bx) * (py - by) + (cy - by) * bx) * inv
			var c1 := ((ax - cx) * (py - cy) + (ay - cy) * cx) * inv
			var c2 := 1.0 - c0 - c1
			var xl := ix0 + 0.5
			var xr := ix1 + 0.5
			if k0 > 0.0:
				xl = maxf(xl, -c0 / k0)
			elif k0 < 0.0:
				xr = minf(xr, -c0 / k0)
			if k1 > 0.0:
				xl = maxf(xl, -c1 / k1)
			elif k1 < 0.0:
				xr = minf(xr, -c1 / k1)
			if k2 > 0.0:
				xl = maxf(xl, -c2 / k2)
			elif k2 < 0.0:
				xr = minf(xr, -c2 / k2)
			var row := iy * w
			var trow := iy / HO_TILE * tw
			for ix in range(maxi(ix0, int(ceilf(xl - 0.5)) - 1), mini(ix1, int(floorf(xr - 0.5)) + 1) + 1):
				var pi := row + ix
				if not lit and kb[pi] == HO_OCC:
					continue   # (nothing lit here to hide)
				var px := ix + 0.5
				var w0 := ((cx - bx) * (py - by) - (cy - by) * (px - bx)) * inv
				var w1 := ((ax - cx) * (py - cy) - (ay - cy) * (px - cx)) * inv
				if w0 < 0.0 or w1 < 0.0 or w0 + w1 > 1.0:
					continue
				var iz := w0 * a.z + w1 * b.z + (1.0 - w0 - w1) * c.z
				if iz > zb[pi]:
					zb[pi] = iz
					kb[pi] = kind
					if lit:
						lm[trow + ix / HO_TILE] = 1


## The lit samples of each kind (in pixels) seen from `eye` looking at `at`, of what is drawn at `vis` from the car.
static func _ho_view(m: CarModel, parts: Array, eye: Vector3, at: Vector3, vis: Vector3) -> PackedFloat32Array:
	var view := Transform3D(Basis(), eye).looking_at(at, Vector3.UP).affine_inverse()
	var f := (HO_H / 2.0) / tan(deg_to_rad(HO_FOV) / 2.0) * HO_SS
	var lists: Array = []   # what is lit: [triangles on the screen, kind, kinds of each (the far quads)]
	var occl: Array = []    # what is not, in cubes ([corners, triangles of each])
	var lo := Vector2(INF, INF)
	var hi := -lo
	for e in parts:
		var gi: MeshInstance3D = e[0]
		if not _ho_drawn(gi, vis):
			continue
		var add: Array = []
		if gi == m._lamp_far:
			var q := _ho_quads(m, view, eye, true)
			add.append([q[0], -1, q[1]])
		else:
			occl.append(e[3])
			for s in (e[2] as Array).size():
				if not (e[2][s] as PackedVector3Array).is_empty():
					add.append([e[2][s], e[1][s], PackedByteArray()])
		for L in add:
			var sp := _ho_project(view, L[0], f)
			lists.append([sp, L[1], L[2]])
			for p in sp:
				lo = lo.min(Vector2(p.x, p.y))
				hi = hi.max(Vector2(p.x, p.y))
	var counts := PackedFloat32Array()
	counts.resize(8)
	if lo.x == INF:
		return counts
	var o := lo.floor() - Vector2(2, 2)
	var w := int(ceilf(hi.x) - o.x) + 3
	var h := int(ceilf(hi.y) - o.y) + 3
	var zb := PackedFloat32Array()
	zb.resize(w * h)
	var kb := PackedByteArray()
	kb.resize(w * h)
	var tw := (w - 1) / HO_TILE + 1
	var lm := PackedByteArray()
	lm.resize(tw * ((h - 1) / HO_TILE + 1))
	var lt := PackedInt32Array()
	for L in lists:
		_ho_fill(L[0], L[1], L[2], o, w, h, zb, kb, lm, lt, tw, true)
	lt.resize((tw + 1) * ((h - 1) / HO_TILE + 2))
	for i in lm.size():
		var q := (i / tw + 1) * (tw + 1) + i % tw + 1
		lt[q] = lm[i] + lt[q - 1] + lt[q - tw - 1] - lt[q - tw - 2]
	for cubes: Array in occl:
		var cp := _ho_project(view, cubes[0], f)
		for g in (cubes[1] as Array).size():
			var bl := Vector2(INF, INF)
			var bh := -bl
			for i in range(g * 8, g * 8 + 8):
				bl = bl.min(Vector2(cp[i].x, cp[i].y))
				bh = bh.max(Vector2(cp[i].x, cp[i].y))
			var ix0 := maxi(int(floorf(bl.x - o.x - 0.5)), 0)
			var ix1 := mini(int(ceilf(bh.x - o.x - 0.5)), w - 1)
			var iy0 := maxi(int(floorf(bl.y - o.y - 0.5)), 0)
			var iy1 := mini(int(ceilf(bh.y - o.y - 0.5)), h - 1)
			if ix0 > ix1 or iy0 > iy1:
				continue
			var t0 := iy0 / HO_TILE * (tw + 1) + ix0 / HO_TILE
			var t1 := (iy1 / HO_TILE + 1) * (tw + 1) + ix1 / HO_TILE + 1
			var n := ix1 / HO_TILE + 1 - ix0 / HO_TILE
			if lt[t1] - lt[t1 - n] - lt[t0 + n] + lt[t0] == 0:
				continue   # (nothing lit where this cube may fall)
			_ho_fill(_ho_project(view, cubes[1][g], f), HO_OCC, PackedByteArray(), o, w, h, zb, kb, lm, lt, tw, false)
	for k in kb:
		counts[k] += 1.0 / (HO_SS * HO_SS)
	return counts


## How bright what is lit adds up to ([by day, at night][lit, braking]), as the lamps' materials have it.
static func _ho_weigh(c: PackedFloat32Array, night: float, brake: bool) -> float:
	var tail: float = lerpf(CarModel.TAIL_GLOW[0], CarModel.TAIL_GLOW[1], night)
	var lens: Array = CarModel.LENS_GLOW["brake" if brake else "lit"]
	var far: Array = CarModel.FAR_GLOW[1 if brake else 0]
	var s := c[HO_TAIL] * (lerpf(CarModel.BRAKE_GLOW[0], CarModel.BRAKE_GLOW[1], night) if brake else tail) + c[HO_KEEP] * tail \
		+ c[HO_LENS] * lerpf(lens[0], lens[1], night) + c[HO_FQ] * lerpf(far[0], far[1], night) \
		+ c[HO_MARK] * lerpf(CarModel.FAR_GLOW[0][0], CarModel.FAR_GLOW[0][1], night)
	if brake:
		s += c[HO_CHMSL] * lerpf(CarModel.BRAKE_GLOW[0], CarModel.BRAKE_GLOW[1], night) + c[HO_FQ_CHMSL] * lerpf(far[0], far[1], night)
	return s


## Every hand-over of the car's lamps and body, from HO_VIEWS: what is lit of the lamps neither loses more than a third nor
## gains more than half; and braking, its third brake light, counted from all of them together, keeps at least two thirds
## of itself.
func _check_handover_area(id: String, m: CarModel) -> String:
	m.set_brake(true)   # (one view serves both: the third brake light's samples count only braking)
	var parts := _ho_parts(m)
	var events: Array = []   # [what, centre, distance]
	for ev in [["body", m._body_mi, true], ["detailed lamps", m._tails, true], ["light body's lamps", m._tails_far, false],
			["far quads", m._lamp_far, false], ["third brake light", m._brake_mi, true], ["its far copy", m._brake_far, false]]:
		var gi: GeometryInstance3D = ev[1]
		if gi == null:
			continue
		var d: float = gi.visibility_range_end if ev[2] else gi.visibility_range_begin
		if d <= 0.0 or d >= CarModel.DRAW_DISTANCE:
			continue
		var c := _range_centre(gi)
		var dup := false
		for e in events:
			if (e[1] as Vector3).distance_to(c) < 0.001 and absf(float(e[2]) - d) < 0.001:
				e[0] += ", " + String(ev[0])
				dup = true
		if not dup:
			events.append([ev[0], c, d])
	var at := _range_centre(m._tails)
	var worst := INF
	var best := -INF
	var ch_worst := INF
	for e in events:
		var ch := Vector2.ZERO   # (the third brake light's lit pixels from all the views, in and out: a strip a pixel or two high
		                         # from there, its count from any one view is as much where its edge falls as how much is seen)
		for v: Array in HO_VIEWS:
			var yaw: float = v[0]
			var dir := Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(HO_PITCH)), sin(deg_to_rad(HO_PITCH)), -cos(deg_to_rad(yaw)) * cos(deg_to_rad(HO_PITCH)))
			var eye: Vector3 = e[1] + dir * (float(e[2]) + 0.5)
			var look: Vector3 = eye + (at - eye).rotated(Vector3.UP, deg_to_rad(v[1]))   # (turned left, the car is to the right)
			var cin := _ho_view(m, parts, eye, look, e[1] + dir * (float(e[2]) - 0.5))
			var cout := _ho_view(m, parts, eye, look, eye)
			for night in [0.0, 1.0]:
				for brake in [false, true]:
					var wi := _ho_weigh(cin, night, brake)
					if wi < 1.0:
						continue   # (nothing much to see: a pixel)
					var r := _ho_weigh(cout, night, brake) / wi
					worst = minf(worst, r)
					best = maxf(best, r)
					if r < HO_LOSE or r > HO_GAIN:
						_fail("%s: its tail lamps %s %.0f%% of what is lit of them where its %s hand over at %.0f m (yaw %.0f%s, %s%s)" % [
							id, "lose" if r < 1.0 else "gain", absf(1.0 - r) * 100.0, e[0], e[2], yaw,
							", %.0f degrees %s of the middle of the view" % [absf(v[1]), "right" if v[1] > 0.0 else "left"] if v[1] != 0.0 else "",
							"at night" if night > 0.5 else "by day", ", braking" if brake else ""])
			ch += Vector2(cin[HO_CHMSL] + cin[HO_FQ_CHMSL], cout[HO_CHMSL] + cout[HO_FQ_CHMSL])
		if ch.x >= HO_VIEWS.size():
			ch_worst = minf(ch_worst, ch.y / ch.x)
		if ch.x >= HO_VIEWS.size() and ch.y < HO_LOSE * ch.x:
			_fail("%s: its third brake light goes from %.1f to %.1f lit pixels (from %d views) where its %s hand over at %.0f m" % [
				id, ch.x, ch.y, HO_VIEWS.size(), e[0], e[2]])
	m.set_brake(false)
	return "lit lamps across %d hand-overs %.2f-%.2f%s" % [events.size(), worst, best,
		" (third brake light %.2f at least)" % ch_worst if ch_worst < INF else ""]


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


## The far quads' shader and their glow's grow in as _ho_quads has them: by the distance to the box the lamps hand over by
## (the `box` CarModel._share_lamp_box gives them), not by depth.
func _check_grow() -> void:
	for path in ["res://shaders/car_lamp_far.gdshader", "res://shaders/car_lamp_halo.gdshader"]:
		var code := (load(path) as Shader).code
		if not code.contains("instance uniform vec3 box") or not code.contains("float dr = length((MODELVIEW_MATRIX * vec4(box, 1.0)).xyz);") \
				or not code.contains("smoothstep(near, near + 6.0, dr)") or code.contains("smoothstep(near, near + 6.0, d)"):
			_fail("%s: does not grow in by the distance to the lamps' box, smoothstep(near, near + 6.0, dr)" % path)


func _ready() -> void:
	_check_grow()
	var jobs: Array = []
	for c in Data.CARS:
		jobs.append([String(c.id), String(c.shape), Color(c.color), c.style])
	for sh in ["sedan", "hatch", "suv", "van"]:
		jobs.append(["traffic " + sh, sh, Color("#2f5d8c"), CarModel.traffic_style(sh)])
	jobs.append(["police", "sedan", Color("#f2f3f5"), {"rim": "hubcap", "badge": "POLICE", "plate": "PD 911", "livery": "police"}])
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
		var area := ""
		if n_tail > 0:   # (on a car of its own: the checks above have smashed this one's lamps)
			var m2 := CarModel.new()
			add_child(m2)
			m2.build(shape_id, job[2], Color("#b5322a"), job[3])
			area = ", " + _check_handover_area(String(job[0]), m2)
			_check_tails(String(job[0]), m2, names)
			m2.queue_free()
		print("%-16s beam lamps %d, tail surfaces %d, third brake light %s%s" % [job[0], n_beam, n_tail,
			("yes, inside the rear window" if m._brake_off else "yes") if has_brake else "no", area])
		beams += n_beam
		m.queue_free()
	# the lorry's lamps are its own (_truck_lamps): they hand over as any car's
	var lorry := CarModel.new()
	add_child(lorry)
	lorry.build("truck", Color("#2f5d8c"), Color("#b5322a"), CarModel.traffic_style("truck"))
	if lorry._lamp_far == null:
		_fail("traffic truck: no far-away tail lamps")
	_check_handover("traffic truck", lorry)
	print("%-16s %s" % ["traffic truck", _check_handover_area("traffic truck", lorry)])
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
