class_name RoadBend
extends RefCounted
## Puts the scenery on the highway's bends (RoadCurve). The scenery is built straight; every mesh of it gets a material
## that bends it in its vertex shader (shaders/bend.gdshaderinc): the scenery's own shaders include it, and its plain
## StandardMaterial3Ds are swapped for a ShaderMaterial made here that draws the same (colour, texture, roughness,
## metal, glow, transparency, vertex colour, distance fade) and bends. Long straight pieces (the rails, the ground) are
## cut into short ones so they can follow a curve. What cannot be bent in a shader (a car, whose many shaders are its
## own, and text) is moved whole each frame instead (`rigid`, used by game.gd with RoadCurve.xform).

const MAX_EDGE := 20.0   # m: a triangle with an edge longer than this along the road is cut until it has none (across the
                         # road the bend is a straight line, so width needs no cutting; a 20 m chord of the tightest bend
                         # is 9 cm off the curve)

static var _mats := {}       # StandardMaterial3D (by instance id) -> [the StandardMaterial3D, its bending ShaderMaterial]
static var _shaders := {}    # feature key -> Shader
static var _meshes := {}     # Mesh (by instance id) -> the cut-up ArrayMesh (or the same mesh, if nothing was long)
static var _tex: ImageTexture
static var _img: Image


## The bend table's texture, set as the global shader uniform road_bend (call once the tree exists).
static func setup() -> void:
	if _tex:
		return
	var flat := PackedFloat32Array()
	RoadCurve.straight().table(0.0, flat)
	_img = Image.create_from_data(RoadCurve.COUNT, 1, false, Image.FORMAT_RGBAF, flat.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("road_bend", _tex)   # (declared in the project settings, shader_globals)


## Upload a new bend table (RoadCurve.table).
static func upload(tab: PackedFloat32Array) -> void:
	if _tex == null:
		setup()
	_img.set_data(RoadCurve.COUNT, 1, false, Image.FORMAT_RGBAF, tab.to_byte_array())
	_tex.update(_img)


## Make everything under `n` bend. Cars (CarModel) and text (Label3D) are not changed: they are returned to be moved
## whole (`rigid`). Safe to call again on the same nodes.
static func convert_tree(n: Node, rigid: Array) -> void:
	if n.has_meta("no_bend"):
		return
	if n is CarModel:
		rigid.append(n)
		return
	if n is Label3D:
		rigid.append(n)
		return
	if n is MeshInstance3D:
		_convert_mi(n as MeshInstance3D)
	elif n is MultiMeshInstance3D:
		_convert_mmi(n as MultiMeshInstance3D)
	for c in n.get_children():
		convert_tree(c, rigid)


static func _convert_mi(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	if mi.has_meta("bent") and mi.get_meta("bent") == mi.mesh.get_instance_id():
		# (done already, but a material may have been put on it since)
		_swap_materials(mi)
		return
	var cut := _cut(mi.mesh)
	if cut != mi.mesh:
		# keep the surface materials the old mesh had (they are copied onto the cut one), and any overrides
		var overrides := []
		for i in mi.get_surface_override_material_count():
			overrides.append(mi.get_surface_override_material(i))
		mi.mesh = cut
		for i in mini(overrides.size(), mi.get_surface_override_material_count()):
			mi.set_surface_override_material(i, overrides[i])
	mi.set_meta("bent", mi.mesh.get_instance_id())
	_swap_materials(mi)


static func _swap_materials(mi: MeshInstance3D) -> void:
	if mi.material_override is BaseMaterial3D:
		mi.material_override = material(mi.material_override)
	for i in mi.get_surface_override_material_count():
		var m := mi.get_surface_override_material(i)
		if m == null:
			m = mi.mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			mi.set_surface_override_material(i, material(m))


static func _convert_mmi(mmi: MultiMeshInstance3D) -> void:
	if mmi.material_override is BaseMaterial3D:
		mmi.material_override = material(mmi.material_override)
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null:
		return
	for i in mm.mesh.get_surface_count():
		var m := mm.mesh.surface_get_material(i)
		if m is BaseMaterial3D:
			mm.mesh.surface_set_material(i, material(m))


## The bending stand-in for a StandardMaterial3D (made once per material, and kept in step by `sync`).
static func material(m: BaseMaterial3D) -> ShaderMaterial:
	var id := m.get_instance_id()
	if _mats.has(id):
		return _mats[id][1]
	var key := _key(m)
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = _code(m)
		_shaders[key] = sh
	var sm := ShaderMaterial.new()
	sm.shader = _shaders[key]
	sm.render_priority = m.render_priority
	_mats[id] = [m, sm]
	_copy(m, sm)
	return sm


## Copy the StandardMaterial3Ds' settings that the game changes as it runs (night, the country's colours, a fuel brand)
## onto their stand-ins.
static func sync_all() -> void:
	for id in _mats:
		var pair: Array = _mats[id]
		if is_instance_valid(pair[0]):
			_copy(pair[0], pair[1])


static func _copy(m: BaseMaterial3D, sm: ShaderMaterial) -> void:
	sm.set_shader_parameter("albedo", m.albedo_color)
	sm.set_shader_parameter("roughness", m.roughness)
	sm.set_shader_parameter("metallic", m.metallic)
	sm.set_shader_parameter("specular", m.metallic_specular)
	if m.albedo_texture:
		sm.set_shader_parameter("texture_albedo", m.albedo_texture)
	if m.emission_enabled:
		sm.set_shader_parameter("emission", m.emission)
		sm.set_shader_parameter("emission_energy", m.emission_energy_multiplier)
		if m.emission_texture:
			sm.set_shader_parameter("texture_emission", m.emission_texture)
	sm.set_shader_parameter("uv1_scale", Vector2(m.uv1_scale.x, m.uv1_scale.y))
	sm.set_shader_parameter("uv1_offset", Vector2(m.uv1_offset.x, m.uv1_offset.y))
	sm.set_shader_parameter("fade_min", m.distance_fade_min_distance)
	sm.set_shader_parameter("fade_max", m.distance_fade_max_distance)
	sm.set_shader_parameter("alpha_scissor", m.alpha_scissor_threshold)


static func _key(m: BaseMaterial3D) -> String:
	return "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [m.transparency, m.blend_mode, m.shading_mode, m.cull_mode, m.depth_draw_mode,
		int(m.no_depth_test), int(m.vertex_color_use_as_albedo), int(m.vertex_color_is_srgb), m.distance_fade_mode,
		int(m.emission_enabled), int(m.emission_texture != null), m.emission_operator, int(m.albedo_texture != null),
		m.texture_filter * 2 + int(m.disable_receive_shadows)]


const FILTERS := ["filter_nearest", "filter_linear", "filter_nearest_mipmap", "filter_linear_mipmap", "filter_nearest_mipmap_anisotropic", "filter_linear_mipmap_anisotropic"]


static func _code(m: BaseMaterial3D) -> String:
	var modes := PackedStringArray()
	modes.append(["blend_mix", "blend_add", "blend_sub", "blend_mul", "blend_premul_alpha"][clampi(m.blend_mode, 0, 4)])
	modes.append(["depth_draw_opaque", "depth_draw_always", "depth_draw_never"][clampi(m.depth_draw_mode, 0, 2)])
	modes.append(["cull_back", "cull_front", "cull_disabled"][clampi(m.cull_mode, 0, 2)])
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		modes.append("unshaded")
	elif m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX:
		modes.append("vertex_lighting")
	if m.no_depth_test:
		modes.append("depth_test_disabled")
	if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		modes.append("depth_prepass_alpha")
	if m.disable_receive_shadows:
		modes.append("shadows_disabled")
	var filt: String = FILTERS[clampi(m.texture_filter, 0, 5)] if m.texture_filter <= 5 else "filter_linear_mipmap"
	var c := "shader_type spatial;\nrender_mode %s;\n#include \"res://shaders/bend.gdshaderinc\"\n" % ", ".join(modes)
	c += "uniform vec4 albedo : source_color = vec4(1.0);\nuniform float roughness = 1.0;\nuniform float metallic = 0.0;\nuniform float specular = 0.5;\n"
	c += "uniform vec2 uv1_scale = vec2(1.0);\nuniform vec2 uv1_offset = vec2(0.0);\nuniform float fade_min = 0.0;\nuniform float fade_max = 10.0;\nuniform float alpha_scissor = 0.5;\n"
	if m.albedo_texture:
		c += "uniform sampler2D texture_albedo : source_color, %s, repeat_enable;\n" % filt
	if m.emission_enabled:
		c += "uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);\nuniform float emission_energy = 1.0;\n"
		if m.emission_texture:
			c += "uniform sampler2D texture_emission : source_color, hint_default_black, %s, repeat_enable;\n" % filt
	c += "void vertex() {\n\tUV = UV * uv1_scale + uv1_offset;\n"
	if m.vertex_color_use_as_albedo and m.vertex_color_is_srgb:
		c += "\tCOLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));\n"
	c += "\tbend_road(VERTEX, NORMAL, TANGENT, MODEL_MATRIX);\n}\n"
	c += "void fragment() {\n\tvec4 a = albedo;\n"
	if m.albedo_texture:
		c += "\ta *= texture(texture_albedo, UV);\n"
	if m.vertex_color_use_as_albedo:
		c += "\ta *= COLOR;\n"
	c += "\tALBEDO = a.rgb;\n\tROUGHNESS = roughness;\n\tMETALLIC = metallic;\n\tSPECULAR = specular;\n"
	if m.emission_enabled:
		if m.emission_texture:
			if m.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY:
				c += "\tEMISSION = emission.rgb * texture(texture_emission, UV).rgb * emission_energy;\n"
			else:
				c += "\tEMISSION = (emission.rgb + texture(texture_emission, UV).rgb) * emission_energy;\n"
		else:
			c += "\tEMISSION = emission.rgb * emission_energy;\n"
	var alpha := m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if alpha:
		c += "\tALPHA = a.a;\n"
	elif m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		c += "\tALPHA = a.a;\n\tALPHA_SCISSOR_THRESHOLD = alpha_scissor;\n"
	elif m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		c += "\tALPHA = a.a;\n\tALPHA_HASH_SCALE = 1.0;\n"
	if m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA:
		c += "\tALPHA *= clamp(smoothstep(fade_min, fade_max, length(VERTEX)), 0.0, 1.0);\n"
	elif m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
		var dist := "length(VERTEX)" if m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER else "length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz)"
		c += "\t{\n\t\tconst vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);\n"
		c += "\t\tfloat fade = clamp(smoothstep(fade_min, fade_max, %s), 0.0, 1.0);\n" % dist
		c += "\t\tif (fade < 0.001 || fade < fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)))) {\n\t\t\tdiscard;\n\t\t}\n\t}\n"
	c += "}\n"
	return c


## A copy of the mesh with its triangles sliced every MAX_EDGE along the road (z), only if the mesh is that long at all
## (otherwise the mesh itself). Every attribute is interpolated along the cuts.
static func _cut(mesh: Mesh) -> Mesh:
	var id := mesh.get_instance_id()
	if _meshes.has(id):
		return _meshes[id]
	var aabb := mesh.get_aabb()
	if mesh.get_surface_count() == 0 or aabb.size.z <= MAX_EDGE:
		_meshes[id] = mesh
		return mesh
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		var prim := (mesh as ArrayMesh).surface_get_primitive_type(si) if mesh is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			arrays = _cut_arrays(arrays)
		out.add_surface_from_arrays(prim, arrays)
		if mat:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	_meshes[id] = out
	if OS.get_environment("BEND_DEBUG") != "":
		var before := 0
		var after := 0
		for si in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(si)
			before += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var b: Array = out.surface_get_arrays(si)
			after += (b[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("[bend] cut %s (%.0f x %.0f m): %d -> %d triangles" % [mesh.get_class(), aabb.size.x, aabb.size.z, before, after])
	return out


## (a small helper object, so the cut can grow its arrays in place)
class _Cut:
	var v: PackedVector3Array
	var n: PackedVector3Array
	var t: PackedFloat32Array
	var c: PackedColorArray
	var u: PackedVector2Array
	var w: PackedVector2Array
	var at := {}   # [edge's two vertices, plane] -> the vertex where the plane crosses it (shared, so no cracks)

	## The vertex where plane z = pz crosses the edge a-b.
	func cross(a: int, b: int, pz: float, plane: int) -> int:
		var key := Vector3i(mini(a, b), maxi(a, b), plane)
		if at.has(key):
			return at[key]
		var f := (pz - v[a].z) / (v[b].z - v[a].z)
		v.append(v[a].lerp(v[b], f))
		if not n.is_empty():
			var s := n[a].lerp(n[b], f)
			n.append(s.normalized() if s.length() > 0.0001 else n[a])
		if not t.is_empty():
			for j in 4:
				t.append(t[a * 4 + j] if j == 3 else lerpf(t[a * 4 + j], t[b * 4 + j], f))
		if not c.is_empty():
			c.append(c[a].lerp(c[b], f))
		if not u.is_empty():
			u.append(u[a].lerp(u[b], f))
		if not w.is_empty():
			w.append(w[a].lerp(w[b], f))
		at[key] = v.size() - 1
		return v.size() - 1


## Slice every triangle by the planes z = k x MAX_EDGE (in the mesh's own space): each piece between two planes is a
## convex polygon, laid down as a fan. The cut points on an edge are shared by the triangles either side of it.
static func _cut_arrays(src: Array) -> Array:
	var k := _Cut.new()
	k.v = src[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(k.v.size())
		for i in k.v.size():
			idx[i] = i
	if src[Mesh.ARRAY_NORMAL] != null:
		k.n = src[Mesh.ARRAY_NORMAL]
	if src[Mesh.ARRAY_TANGENT] != null:
		k.t = src[Mesh.ARRAY_TANGENT]
	if src[Mesh.ARRAY_COLOR] != null:
		k.c = src[Mesh.ARRAY_COLOR]
	if src[Mesh.ARRAY_TEX_UV] != null:
		k.u = src[Mesh.ARRAY_TEX_UV]
	if src[Mesh.ARRAY_TEX_UV2] != null:
		k.w = src[Mesh.ARRAY_TEX_UV2]
	var done := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		var tri := [idx[i], idx[i + 1], idx[i + 2]]
		var zmin := minf(k.v[tri[0]].z, minf(k.v[tri[1]].z, k.v[tri[2]].z))
		var zmax := maxf(k.v[tri[0]].z, maxf(k.v[tri[1]].z, k.v[tri[2]].z))
		var p0 := int(floorf(zmin / MAX_EDGE)) + 1
		var p1 := int(ceilf(zmax / MAX_EDGE)) - 1
		if p1 < p0 or zmax - zmin <= MAX_EDGE:   # (short enough already)
			done.append(tri[0])
			done.append(tri[1])
			done.append(tri[2])
			continue
		var poly: Array = tri
		for plane in range(p0, p1 + 1):
			var pz := plane * MAX_EDGE
			var below: Array = []
			var above: Array = []
			for j in poly.size():
				var a: int = poly[j]
				var b: int = poly[(j + 1) % poly.size()]
				var za := k.v[a].z
				var zb := k.v[b].z
				if za <= pz:
					below.append(a)
				if za >= pz:
					above.append(a)
				if (za < pz and zb > pz) or (za > pz and zb < pz):
					var m := k.cross(a, b, pz, plane)
					below.append(m)
					above.append(m)
			for j in range(1, below.size() - 1):
				done.append(below[0])
				done.append(below[j])
				done.append(below[j + 1])
			poly = above
			if poly.size() < 3:
				break
		for j in range(1, poly.size() - 1):
			done.append(poly[0])
			done.append(poly[j])
			done.append(poly[j + 1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = k.v
	if not k.n.is_empty():
		out[Mesh.ARRAY_NORMAL] = k.n
	if not k.t.is_empty():
		out[Mesh.ARRAY_TANGENT] = k.t
	if not k.c.is_empty():
		out[Mesh.ARRAY_COLOR] = k.c
	if not k.u.is_empty():
		out[Mesh.ARRAY_TEX_UV] = k.u
	if not k.w.is_empty():
		out[Mesh.ARRAY_TEX_UV2] = k.w
	out[Mesh.ARRAY_INDEX] = done
	return out
