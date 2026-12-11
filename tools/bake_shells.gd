extends Node
## Measures the shell of every imported car body (CarModel._shell_of: for each spot on the floor plan the lowest roof, and
## for each height how far out the walls are, which keeps the cockpit and the cabin inside the bodywork) and writes the
## lot to assets/models/car_shells.shells, which the game reads instead of measuring (that took 60 to 150 ms for each body,
## in the middle of a race for a boss's), and the far lorry's window surround with them (CarModel._truck_gaskets: 16 ms of
## script, for the same triangles every time), what of each body's bodywork hides some of its tail lamps
## (CarModel._buried_lamps: a second of script) and how far its third brake light's far copy stands out of the light
## body's glass (CarModel._chmsl_lift: a few milliseconds). Run it again whenever a car mesh (assets/models/*.mesh), a
## car's size or the measuring (or the lorry's surround, the lamps' covers or the brake lights' lifts) changes (the game
## ignores a baked shell whose mesh file is not the size it was measured for, and measures that body itself, which is the
## slow way; `tools/kit_test.tscn -- --verify` says whether the baked ones are right):
##   godot --headless --path . tools/bake_shells.tscn

func _ready() -> void:
	var n := measure_all()
	var f := FileAccess.open_compressed(CarModel.SHELLS_FILE, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_error("cannot write %s" % CarModel.SHELLS_FILE)
		get_tree().quit(1)
		return
	f.store_var({"version": CarModel.SHELLS_VERSION, "shells": CarModel.baked_now})
	f.close()
	var parts := CarModel.baked_now.keys().filter(func(k: String) -> bool: return k.ends_with("|gaskets")).size()
	var covers := CarModel.baked_now.keys().filter(func(k: String) -> bool: return k.ends_with("|buried")).size()
	var lifts := CarModel.baked_now.keys().filter(func(k: String) -> bool: return k.ends_with("|lift")).size()
	print("baked %d shells, %d surrounds, %d lamp covers and %d third brake light lifts for %d meshes into %s (%d bytes)" % [
		CarModel.baked_now.size() - parts - covers - lifts, parts, covers, lifts, n, CarModel.SHELLS_FILE, FileAccess.get_file_as_bytes(CarModel.SHELLS_FILE).size()])
	get_tree().quit()


## Measure every imported body's shell (and the light lorry's surround) afresh, into CarModel.baked_now: how many meshes
## it went through. Used by tools/kit_test.gd's --verify too.
static func measure_all() -> int:
	CarModel.bake_mode = true
	CarModel.baked_now = {}
	var n := 0
	for id in CarModel.PROFILES:
		var pr: Dictionary = CarModel.PROFILES[id]
		if not pr.has("mesh") or not Data.SHAPES.has(id):
			continue
		CarModel._kit(id, {}, false)
		n += 1
		if pr.has("mesh_lq"):
			CarModel._kit(id, {}, true)
			n += 1
	return n
