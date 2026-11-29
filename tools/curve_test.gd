extends SceneTree
## The highway's bends (RoadCurve) and driving round them, no window needed:
##   godot --headless --path . --script tools/curve_test.gd
## Checks the bends' shape on every highway (straight start, radius 550 m to 1.5 km, eased in and out, the curvature
## continuous), that the bend table matches a fine integration of the road and that a point and a car land on the same
## spot, and drives SteerModel round a bend the way game.gd does (the road's curvature turns the car's heading against
## the road): hands off it runs wide, the steering assist follows the bend, and a driver holding a steady steer keeps
## its lane.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL: ", what)


class Car:
	var v := 35.0
	var x := 0.0
	var steer := 0.0
	var yaw := 0.0
	var yaw_rate := 0.0
	var course := 0.0
	var vx := 0.0
	var l := 4.25


func _init() -> void:
	print("== the bends of every highway")
	for r in 14:
		var length := 75000.0 if r >= 9 else 40000.0
		var rc := RoadCurve.build(r, length)
		var kmax := 0.0
		var jump := 0.0
		var bends := 0
		var prev := 0.0
		var s := 0.0
		var straight_start := true
		while s < length:
			var k := rc.curvature(s)
			kmax = maxf(kmax, absf(k))
			jump = maxf(jump, absf(k - prev))
			if prev == 0.0 and k != 0.0:
				bends += 1
			if s < RoadCurve.START_STRAIGHT and k != 0.0:
				straight_start = false
			prev = k
			s += 5.0
		var ok := kmax <= 1.0 / RoadCurve.R_MIN + 1e-6 and kmax >= 1.0 / RoadCurve.R_MAX - 1e-6
		print("  highway %2d: %d bends in %.0f km, tightest radius %.0f m, curvature never jumps more than %.6f per 5 m" % [r + 1, bends, length / 1000.0, 1.0 / kmax, jump])
		check(ok, "highway %d's bends are 550 m to 1.5 km in radius" % (r + 1))
		check(straight_start, "highway %d starts straight" % (r + 1))
		check(jump < 0.0001, "highway %d's curvature eases in and out (no step)" % (r + 1))
		check(bends >= int(length / 4000.0), "highway %d has a bend every few km (%d)" % [r + 1, bends])

	print("== the bend table")
	var rc0 := RoadCurve.build(0, 40000.0)
	var tab := PackedFloat32Array()
	var worst := 0.0
	for s0: float in [2000.0, 3300.0, 3700.0, 6000.0, 12345.0]:
		rc0.table(s0, tab)
		var x := 0.0
		var z := 0.0
		var h0 := rc0.heading(s0)
		var ss := s0
		while ss < s0 + 1000.0:
			var hm := rc0.heading(ss + 0.25) - h0
			x += 0.5 * sin(hm)
			z -= 0.5 * cos(hm)
			ss += 0.5
			var b: Array = RoadCurve.bend_point(tab, Vector3(0, 0, -(ss - s0)))
			worst = maxf(worst, Vector2(x, z).distance_to(Vector2((b[0] as Vector3).x, (b[0] as Vector3).z)))
	print("  1 km ahead of five places: the table is at most %.3f m from a fine integration of the road" % worst)
	check(worst < 0.1, "the bend table follows the road to within 10 cm")
	# a car's transform and a point of the road at the same place agree
	rc0.table(3700.0, tab)
	var t := Transform3D(Basis(), Vector3(5.4, 0.0, -250.0))
	var moved := RoadCurve.xform(tab, t)
	var pt: Array = RoadCurve.bend_point(tab, Vector3(5.4, 0.0, -250.0))
	check(moved.origin.distance_to(pt[0]) < 0.001, "a car lands where the road under it does")
	var fwd := -moved.basis.z
	var h := float(pt[1])
	check(absf(fwd.x - sin(h)) < 0.001 and absf(fwd.z + cos(h)) < 0.001, "a car is turned along the road")
	var st := RoadCurve.straight()
	st.table(1234.0, tab)
	var p2: Array = RoadCurve.bend_point(tab, Vector3(3.0, 1.0, -400.0))
	check((p2[0] as Vector3).distance_to(Vector3(3.0, 1.0, -400.0)) < 0.001, "a straight road leaves everything where it is")
	var t0 := Time.get_ticks_usec()
	for i in 200:
		rc0.table(3300.0 + i, tab)
	var cost := (Time.get_ticks_usec() - t0) / 200000.0
	print("  making the table in a bend: %.3f ms" % cost)
	check(cost < 0.5, "the table is cheap to make every frame")

	print("== driving round a bend (R 600 m at 35 m/s)")
	var k := 1.0 / 600.0
	for mode: String in ["hands off", "assist", "driver"]:
		var c := Car.new()
		var dt := 1.0 / 60.0
		var worst_x := 0.0
		var tt := 0.0
		while tt < 12.0:
			var kk := k * clampf(tt / 3.0, 0.0, 1.0)   # (eased in over 3 s, as the bends are)
			var cmd := 0.0
			if mode == "driver":
				# a driver: steer for the bend, and back towards the lane
				cmd = clampf(kk * c.v * c.v / 9.0 * 1.0 + (-c.x * 0.08 - c.course * 1.5), -1.0, 1.0)
			SteerModel.drive(c, dt, c.v, 9.0, 1.0, c.l * 0.6, cmd, mode == "assist", 1.0, 1.0, kk * c.v)
			c.yaw -= kk * c.v * dt
			c.course -= kk * c.v * dt
			c.vx = c.v * sin(c.course)
			c.x += c.vx * dt
			worst_x = maxf(worst_x, absf(c.x))
			tt += dt
		print("  %s: the car is %.1f m from its lane after 12 s (at most %.1f m)" % [mode, c.x, worst_x])
		match mode:
			"hands off":
				check(c.x < -6.0, "hands off, the car runs wide out of the bend (to the outside, left of a right-hand bend)")
			"assist":
				check(worst_x < 6.0, "the steering assist takes the car round the bend")
			"driver":
				check(worst_x < 2.0, "a driver steering for the bend keeps the lane")
	print("== %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
