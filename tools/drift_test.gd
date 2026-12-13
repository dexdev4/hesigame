extends SceneTree
## The drift tune's car (DriftModel), no window needed:
##   godot --headless --path . --script tools/drift_test.gd
## Drives it with scripted hands and feet at 60 Hz and checks that it behaves like a real rear-drive drift car with
## the drift assist at full, light and off: straight and true at speed, drifts thrown in with the handbrake, a feint,
## the brakes or a clutch kick, the gas setting the angle, the hand steering the line, flicks from one side to the
## other, recovery, the engine, clutch and gearbox, the body on its springs, the cars' differences, steady numbers at
## any frame time and after knocks, and its cost. Exits non-zero if a check fails.

var _fails := 0
var _checks := 0


class Car:
	var v := 0.0
	var yaw := 0.0
	var course := 0.0
	var yaw_rate := 0.0
	var steer := 0.0
	var l := 4.37
	var w := 1.84
	var x := 0.0
	var z := 0.0


## Where each car's axles are, as its model has them (CarModel.PROFILES "wheel": the hubs' distance forward of the rear
## bumper; tools/drift_game_test.gd checks this table against the models): [the rear axle's distance from the rear
## bumper, the wheelbase], m. The game gives the drift car its model's own (CarModel.axles()).
const AXLES := {"hot_hatch": [0.796, 2.65], "sport_sedan": [0.905, 2.65], "compact": [0.682, 2.3], "coupe": [0.861, 2.575],
	"kestrel": [0.741, 2.47], "vanta": [1.05, 2.85], "bruiser": [1.13, 2.96], "halcyon": [0.889, 2.65], "copperhead": [1.111, 2.75],
	"marshal": [1.091, 3.04], "static": [1.005, 2.76], "lastexit": [1.079, 2.73], "overdrive": [1.06, 2.55], "blackice": [1.132, 2.928],
	"risingsun": [1.04, 2.78], "kingpin": [1.119, 3.003], "knightfall": [1.027, 2.805], "silverarrow": [1.066, 2.63],
	"widowmaker": [1.185, 2.457], "sidewinder": [0.972, 2.722], "oldflame": [0.947, 2.45], "apex": [0.858, 2.711]}


## The wheelbase of a car (its row in Data.CARS).
static func _wb(row: Dictionary) -> float:
	return float(AXLES.get(String(row.get("shape", "")), [0.9, 2.6])[1])


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("  FAIL: ", what)


func _car(id: String) -> Dictionary:
	for c in Data.CARS:
		if c.id == id:
			return c
	return Data.CARS[0]


## The game's own test driver's hand: steer the line back down the road and to the middle.
static func _player(c: Car) -> float:
	return clampf(-c.course - 0.3 * c.yaw_rate - 0.08 * c.x, -0.6, 0.6)


## Runs `secs` seconds; `inputs(t, car, s) -> [cmd, gas, brk, hb]`. The car moves along its course here (the model
## moves nothing). Options: a (the assist, 1), dt (1/60 s), t0 (when the measuring starts, 0), pre (seconds on the gas
## in a straight line first, not measured, as the bench does: 0.6), knock (rad/s added to the yaw rate at 2.5 s, the
## way that swings the drift wider). Returns what happened.
func _run(id: String, v0: float, secs: float, inputs: Callable, opt := {}) -> Dictionary:
	var assist: float = opt.get("a", 1.0)
	var dt: float = opt.get("dt", 1.0 / 60.0)
	var t0: float = opt.get("t0", 0.0)
	var knock: float = opt.get("knock", 0.0)
	var pre: float = opt.get("pre", 0.6)
	var row := _car(id)
	var st := CarStats.compute(row)
	var wb := _wb(row)
	var sh: Dictionary = Data.SHAPES[row.shape]
	var c := Car.new()
	c.v = v0
	c.l = sh.l
	c.w = sh.w
	var s := DriftModel.state(st, row)
	var tp := 0.0
	while tp < pre - dt * 0.5:
		DriftModel.drive(c, dt, st, wb, clampf(-c.course - 0.3 * c.yaw_rate, -0.3, 0.3), true, false, false, assist, s)
		tp += dt
	c.x = 0.0
	c.z = 0.0
	var t := 0.0
	var out := {"course0": rad_to_deg(c.course), "max_beta": 0.0, "drift_t": 0.0, "time": 0.0, "spun": false, "nan": false, "beta": [], "max_course": 0.0, "max_x": 0.0,
		"rpm_max": 0.0, "rpm_min": 1.0e9, "gears": {}, "changes": 0, "lim": 0.0, "flare": 0.0, "pitch": [], "roll": [], "lat": [],
		"max_yacc": 0.0, "upshifts": [], "clutch_hb": 1.0, "redline": float(s.redline), "idle": float(row.get("engine", {}).get("idle", 0)), "v": []}
	var gear := int(s.gear)
	var r_prev := 0.0
	var n := 0
	while t < secs - dt * 0.5:
		var inp: Array = inputs.call(t, c, s)
		var rpm0 := float(s.rpm)
		DriftModel.drive(c, dt, st, wb, float(inp[0]), bool(inp[1]), bool(inp[2]), bool(inp[3]), assist, s)
		if knock != 0.0 and absf(t - 2.5) < dt * 0.5:
			c.yaw_rate += -signf(DriftModel.angle(c)) * knock
		c.x += c.v * sin(c.course) * dt
		c.z += c.v * cos(c.course) * dt
		t += dt
		n += 1
		if is_nan(c.v) or is_nan(c.yaw) or is_nan(c.course) or is_nan(c.yaw_rate) or is_nan(float(s.rpm)):
			out.nan = true
			break
		var b := absf(DriftModel.angle(c))
		if b > deg_to_rad(90.0):
			out.spun = true
		if int(s.gear) != gear:
			if int(s.gear) > gear:
				out.upshifts.append(rpm0 / float(s.redline))
			if t >= t0:
				out.changes += 1
			gear = int(s.gear)
		if bool(inp[3]) and c.v > 5.0:
			out.clutch_hb = minf(out.clutch_hb, float(s.clutch)) if t > 0.1 else out.clutch_hb
		if t < t0:
			r_prev = c.yaw_rate
			continue
		out.time += dt
		out.beta.append(rad_to_deg(DriftModel.angle(c)))
		out.v.append(c.v)
		out.max_beta = maxf(out.max_beta, b)
		if b > deg_to_rad(15.0) and b < deg_to_rad(80.0):
			out.drift_t += dt
		out.max_course = maxf(out.max_course, absf(c.course))
		out.max_x = maxf(out.max_x, absf(c.x))
		out.rpm_max = maxf(out.rpm_max, float(s.rpm))
		out.rpm_min = minf(out.rpm_min, float(s.rpm))
		out.gears[int(s.gear)] = true
		out.lim += dt if bool(s.limiter) else 0.0
		out.flare += dt if float(s.wr) > 1.2 * c.v and float(s.rpm) > 0.85 * float(s.redline) else 0.0
		out.pitch.append(rad_to_deg(float(s.pitch)))
		out.roll.append(rad_to_deg(float(s.roll)))
		out.lat.append(float(s.lat))
		out.max_yacc = maxf(out.max_yacc, absf(c.yaw_rate - r_prev) / dt)
		r_prev = c.yaw_rate
		if knock != 0.0 and t > 2.6 and absf(c.yaw_rate) < 1.0 and not out.has("t_r1"):
			out.t_r1 = t - 2.5
		if absf(t - t0) < dt * 0.5:
			out.course0 = rad_to_deg(c.course)
	out.end = rad_to_deg(DriftModel.angle(c))
	out.v_end = c.v
	out.x = c.x
	out.course = rad_to_deg(c.course)
	out.yaw_rate = c.yaw_rate
	return out


static func _mean(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(a.size(), 1)


## The first time (after `from`, s) the angle is at least `deg` on the side `sgn` (-1: beta < 0), or -1.
static func _first(r: Dictionary, deg: float, sgn: float, from := 0.0, dt := 1.0 / 60.0) -> float:
	var b: Array = r.beta
	for i in b.size():
		if float(i + 1) * dt >= from and float(b[i]) * sgn >= deg:
			return float(i + 1) * dt
	return -1.0


## The mean angle (deg, signed) between t0 and t1 (s from the start of the measuring).
static func _seg(r: Dictionary, t0: float, t1: float, dt := 1.0 / 60.0) -> float:
	var b: Array = r.beta
	return _mean(b.slice(int(t0 / dt), int(t1 / dt)))


## A held drift's hands and feet: the handbrake pulled for 0.35 s with the wheel at 0.75 (GAS held), then `hold`.
static func _thrown(hold: Callable) -> Callable:
	return func(t: float, c: Car, s: Dictionary) -> Array:
		if t < 0.35:
			return [0.75, true, false, true]
		return hold.call(t, c, s)


func _initialize() -> void:
	var t_start := Time.get_ticks_msec()
	var pl := func(_t: float, c: Car, _s: Dictionary) -> Array: return [_player(c), true, false, false]

	print("== the contract")
	var c0 := Car.new()
	c0.v = 20.0
	var s0 := DriftModel.state({}, {})
	var req := {"slide": TYPE_FLOAT, "spin": TYPE_FLOAT, "lat": TYPE_FLOAT, "handbrake": TYPE_BOOL, "beta": TYPE_FLOAT, "wr": TYPE_FLOAT, "rpm": TYPE_FLOAT,
		"gear": TYPE_INT, "redline": TYPE_FLOAT, "limiter": TYPE_BOOL, "throttle": TYPE_FLOAT, "clutch": TYPE_FLOAT, "roll": TYPE_FLOAT, "pitch": TYPE_FLOAT,
		"assist_mz": TYPE_FLOAT}
	seed(4242)
	var expect := randi()
	seed(4242)
	for i in 120:
		DriftModel.drive(c0, 1.0 / 60.0, {}, 2.6, 0.7 if i < 30 else -0.3, true, false, i < 20, 1.0, s0)
	_check(randi() == expect, "it never touches the global random numbers")
	var types_ok := true
	for k in req:
		if not s0.has(k) or typeof(s0[k]) != req[k]:
			types_ok = false
			print("    field %s: %s" % [k, type_string(typeof(s0.get(k)))])
	_check(types_ok, "every field the game reads is there, with its type")
	_check(c0.x == 0.0 and c0.z == 0.0, "drive() moves nothing (the game moves the car)")
	_check(absf(float(s0.beta) - DriftModel.angle(c0)) < 1e-9, "s.beta is the drift angle")
	# (the centre of mass: ahead of the rear axle by the front's share of the weight times the wheelbase given)
	var cgs := []
	for id in ["pulse", "sidewinder", "widowmaker"]:
		var crow := _car(id)
		var cst := CarStats.compute(crow)
		var cc := Car.new()
		cc.v = 20.0
		var cs := DriftModel.state(cst, crow)
		DriftModel.drive(cc, 1.0 / 60.0, cst, _wb(crow), 0.0, true, false, false, 1.0, cs)
		cgs.append(DriftModel.cg_b(cs) / _wb(crow))
	print("  the centre of mass ahead of the rear axle, as a share of the wheelbase: pulse %.2f, sidewinder (mid-engined) %.2f, widowmaker (rear-engined) %.2f" % cgs)
	_check(cgs.all(func(k) -> bool: return float(k) > 0.35 and float(k) < 0.6) and cgs[0] > cgs[1] and cgs[1] > cgs[2], "cg_b: the centre of mass between the axles, further back in a mid- or rear-engined car")
	var ra := _run("pulse", 28.0, 4.0, _thrown(pl))
	var rb := _run("pulse", 28.0, 4.0, _thrown(pl))
	_check(ra.beta == rb.beta, "a run repeats exactly")

	print("== on the tyres' grip (every assist level)")
	for a in [1.0, 0.5, 0.0]:
		var r := _run("pulse", 40.0, 8.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.04 if t < 0.15 else 0.0, true, false, false], {"a": a})
		var lc := _run("pulse", 35.0, 4.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.5 if t < 0.5 else (-0.5 if t < 1.0 else 0.0), true, false, false], {"a": a})
		print("  assist %.1f: a nudge at 40 m/s: biggest slide %.2f deg, ends %.2f; a lane change at 35 m/s: %.1f deg, %.1f m across" % [a, rad_to_deg(r.max_beta), r.end, rad_to_deg(lc.max_beta), lc.x])
		_check(r.max_beta < deg_to_rad(2.0) and absf(r.end) < 0.5, "assist %.1f: it runs straight at 40 m/s and a nudge dies away" % a)
		_check(lc.max_beta < deg_to_rad(5.0) and absf(lc.x) > 1.0, "assist %.1f: a lane change at 35 m/s stays on the grip and moves it across" % a)
	# (holding a speed on a phone's pedal: the gas on and off every few frames, running straight and in a gentle lane change)
	var taps := _run("pulse", 28.0, 4.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.25 if t > 1.0 and t < 1.6 else 0.0, fmod(t, 0.2) < 0.1, false, false])
	print("  gas taps every 0.1 s at 28 m/s: biggest slide %.2f deg" % rad_to_deg(taps.max_beta))
	_check(taps.max_beta < deg_to_rad(3.0), "taps on the gas without the wheel turned are not a clutch kick (it stays on the grip)")

	print("== a phone's hands and feet that do not ask for a drift (full assist)")
	# (lane changes on a phone's steering buttons, the game's ramp: 7/s in, 14/s back; right, a pause, left, on the gas)
	var lane_peak := 0.0
	var lane_worst := ""
	for id in ["kestrel", "bruiser", "halcyon", "kingpin"]:
		for v0 in [20.0, 27.0, 35.0]:
			for pat in [[0.12, 0.15, 0.12], [0.2, 0.2, 0.15], [0.3, 0.1, 0.2], [0.12, 0.6, 0.12]]:
				var btn := {"v": 0.0}
				var lr := _run(id, v0, 3.5, func(t: float, _c: Car, _s: Dictionary) -> Array:
					var want := 0.0
					if t > 0.5 and t < 0.5 + pat[0]:
						want = 1.0
					elif t > 0.5 + pat[0] + pat[1] and t < 0.5 + pat[0] + pat[1] + pat[2]:
						want = -1.0
					btn.v = move_toward(btn.v, want, (7.0 if want != 0.0 else 14.0) / 60.0)
					return [btn.v, true, false, false])
				if lr.max_beta > lane_peak:
					lane_peak = lr.max_beta
					lane_worst = "%s at %.0f m/s, %s" % [id, v0, str(pat)]
	print("  48 lane changes on the buttons on the gas: the biggest slide %.1f deg (%s)" % [rad_to_deg(lane_peak), lane_worst])
	_check(lane_peak < deg_to_rad(10.0), "lane changes on a phone's buttons on the gas stay on the grip (no feint, no power-over)")
	# (coasting to lose speed, then a swerve one way and back with the gas pressed again as it comes back: not a feint)
	var cs := _run("pulse", 28.0, 4.0, func(t: float, _c: Car, _s: Dictionary) -> Array:
		if t < 2.5:
			return [-1.0 if t > 2.2 else 0.0, false, false, false]
		return [1.0 if t < 2.8 else 0.0, true, false, false])
	print("  a coast of 2.5 s, then the hand hard one way and back with the gas: biggest slide %.1f deg" % rad_to_deg(cs.max_beta))
	_check(cs.max_beta < deg_to_rad(10.0), "a swerve back on the gas after a long coast is not a feint")
	# (braking round traffic with the wheel turned, then the gas with the wheel straight; and a dab of the brake in a turn
	# taken on the gas: neither is a braking entry)
	var bs := _run("pulse", 27.0, 4.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.8, false, true, false] if t < 0.5 else [0.0, true, false, false])
	var bdab := _run("pulse", 27.0, 4.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.8 if t < 1.2 else 0.0, true, t > 0.4 and t < 0.5, false])
	print("  braking with the wheel turned, then the gas with it straight: %.1f deg; a 0.1 s dab of the brake in a turn on the gas: %.1f deg" % [rad_to_deg(bs.max_beta), rad_to_deg(bdab.max_beta)])
	_check(bs.max_beta < deg_to_rad(10.0) and bdab.max_beta < deg_to_rad(10.0), "braking round traffic, or a dab of the brake in a turn, is not a braking entry")
	# (a bend taken on the grip, the gas tapped to hold the speed as a phone's pedal does; then the gas held with a little
	# wheel: nothing left over from the bend throws the car)
	var gc := _run("pulse", 30.0, 6.0, func(t: float, c: Car, _s: Dictionary) -> Array:
		if t < 4.0:
			return [0.6, c.v < 30.0, false, false]
		return [0.2, true, false, false])
	print("  a bend on the grip with the gas tapped, then the gas held: biggest slide %.1f deg" % rad_to_deg(gc.max_beta))
	_check(gc.max_beta < deg_to_rad(8.0), "gas taps through a bend on the grip are not a drift, and nothing is left over to throw it later")
	# (a drift braked right down on the footbrake, then pulled away from on the gas with the wheel at 0.2; below MIN_V the
	# game drives the car as an ordinary one and does not call drive(), as here)
	var crawl := 0.0
	for id in ["kingpin", "static"]:
		var crow := _car(id)
		var cst := CarStats.compute(crow)
		var ccar_wb := _wb(crow)
		var ccar := Car.new()
		ccar.v = 20.0
		var cs_s := DriftModel.state(cst, crow)
		var ct := 0.0
		var slow := false
		while ct < 9.0:
			var cin := [0.75, true, false, true] if ct < 0.35 else ([_player(ccar), true, false, false] if ct < 1.5 else [0.0, false, true, false])
			slow = slow or (ct >= 1.5 and ccar.v < 6.0)
			if slow:
				cin = [0.2, true, false, false]
			if ccar.v < DriftModel.MIN_V:
				ccar.course = ccar.yaw
				ccar.yaw_rate = 0.0
				ccar.v += (3.0 if cin[1] else -8.0) / 60.0
			else:
				DriftModel.drive(ccar, 1.0 / 60.0, cst, ccar_wb, cin[0], cin[1], cin[2], cin[3], 1.0, cs_s)
			if slow:
				crawl = maxf(crawl, absf(DriftModel.angle(ccar)))
			ct += 1.0 / 60.0
	print("  a drift braked down to 6 m/s, then pulling away with the wheel at 0.2 (kingpin, static): biggest slide %.1f deg" % rad_to_deg(crawl))
	_check(crawl < deg_to_rad(10.0), "a drift braked right down is over: pulling away does not throw it again")
	# (the hand chasing the line from lock to lock in a drift, the gas tapped: flicks, but not one every swing)
	var pd := _run("pulse", 22.0, 7.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array:
		if t < 2.0:
			return [_player(c), true, false, false]
		return [1.0 if fmod(t - 2.0, 1.6) < 0.8 else -1.0, fmod(t, 0.2) < 0.1, false, false]), {"t0": 2.0})
	var sides := 0
	var last_side := 0.0
	var t_side := -9.0
	var gap := 99.0
	var bb0: Array = pd.beta
	for i in bb0.size():
		var b := float(bb0[i])
		if absf(b) > 15.0 and signf(b) != last_side:
			if last_side != 0.0:
				sides += 1
				gap = minf(gap, float(i) / 60.0 - t_side)
			last_side = signf(b)
			t_side = float(i) / 60.0
	print("  the hand lock to lock every 0.8 s for 5 s in a drift, the gas tapped at 5 Hz: %d changes of side past 15 degrees, at least %.2f s apart" % [sides, gap])
	_check(gap >= 1.1, "a hand rocking from lock to lock does not swing the car from side to side every time (a flick at most every 1.3 s)")

	print("== entries (full assist, then the hand holding the line)")
	var entries := {
		"handbrake": func(t: float, c: Car, _s: Dictionary) -> Array: return [0.75, true, false, true] if t < 0.35 else [_player(c), true, false, false],
		"handbrake, off the gas": func(t: float, c: Car, _s: Dictionary) -> Array: return [0.75, false, false, true] if t < 0.35 else [_player(c), true, false, false],
		"feint": func(t: float, c: Car, _s: Dictionary) -> Array:
			if t < 0.35:
				return [-0.6, false, false, false]
			return [0.9, true, false, false] if t < 0.75 else [_player(c), true, false, false],
		"braking": func(t: float, c: Car, _s: Dictionary) -> Array:
			if t < 0.6:
				return [0.7, false, true, false]
			return [0.7, true, false, false] if t < 0.9 else [_player(c), true, false, false],
		"clutch kick": func(t: float, c: Car, _s: Dictionary) -> Array:
			if t < 1.1:
				return [0.6, not (t >= 0.6 and t < 0.72), false, false]
			return [_player(c), true, false, false],
	}
	for kind in entries:
		var r := _run("pulse", 25.0, 3.5, entries[kind])
		var t20 := _first(r, 20.0, -1.0)
		print("  %s at 25 m/s: 20 degrees after %.2f s, mean %.0f deg from 2 to 3.5 s, spun %s" % [kind, t20, -_seg(r, 2.0, 3.5), r.spun])
		_check(t20 > 0.0 and t20 <= 1.5 and -_seg(r, 2.0, 3.5) >= 15.0 and not r.spun, "a %s entry slides it 20 degrees within 1.5 s on the side steered for and holds it" % kind)
	# (a power-over: the wheel hard over on full gas for 1 s; the box finds a gear with room for the wheels to flare)
	var po := func(t: float, c: Car, _s: Dictionary) -> Array: return [0.8, true, false, false] if t < 1.0 else [_player(c), true, false, false]
	var po_s := _run("bruiser", 20.0, 3.5, po)
	var po_w := _run("pulse", 30.0, 3.5, po)
	var po_st := _first(po_s, 20.0, -1.0)
	print("  power-over: bruiser at 20 m/s 20 degrees after %.2f s (mean %.0f from 2 to 3.5 s); pulse at 30 m/s at most %.0f deg" % [po_st, -_seg(po_s, 2.0, 3.5), rad_to_deg(po_w.max_beta)])
	_check(po_st > 0.0 and po_st <= 1.5 and -_seg(po_s, 2.0, 3.5) >= 15.0 and not po_s.spun and po_w.max_beta < deg_to_rad(20.0),
		"the wheel hard over on full gas powers a strong car into a drift at 20 m/s, and not a weak one at 30 m/s")

	print("== the gas sets the angle (full assist, the hand holding the line)")
	var duty := {}
	for d in [1.0, 0.5, 0.0]:
		var dd: float = d
		var r := _run("pulse", 28.0, 7.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array:
			var on := t < 3.0 or fmod(t, 0.2) < 0.2 * dd
			return [_player(c), on, false, false]))
		duty[d] = -_seg(r, 5.0, 7.0)
	print("  angle at 100%% gas %.0f deg, tapped at 50%% %.0f, off %.0f" % [duty[1.0], duty[0.5], duty[0.0]])
	_check(duty[1.0] > duty[0.5] + 8.0 and duty[0.5] >= 15.0, "more gas, more angle (and it still drifts at half)")
	_check(duty[0.0] < 5.0, "off the gas the drift ends")
	# (with the light assist too: the gas tapped half the time keeps the drift going, each tap after a real lift a kick)
	var lt := {}
	for id in ["pulse", "kestrel", "bruiser"]:
		var r := _run(id, 28.0, 7.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array:
			return [_player(c), t < 3.0 or fmod(t, 0.2) < 0.1, false, false]), {"a": 0.5})
		lt[id] = -_seg(r, 5.0, 7.0)
	print("  light assist, the gas tapped at 50%%: %s deg" % [lt.values().map(func(a): return "%.0f" % a)])
	_check(lt.values().all(func(a): return a >= 10.0), "and with the light assist the gas tapped half the time still holds a drift (at least 10 deg)")
	var lift := _run("pulse", 28.0, 5.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array: return [_player(c), t < 3.0, false, false]))
	var half := _first({"beta": lift.beta.map(func(b): return -absf(float(b)))}, -0.5 * absf(_seg(lift, 2.8, 3.0)), 1.0, 3.0) - 3.0
	print("  a lift from %.0f deg: halved after %.2f s" % [absf(_seg(lift, 2.8, 3.0)), half])
	_check(half >= 0.25 and half <= 1.2, "lifting halves the angle in 0.25 to 1.2 s (the tail tucks in with its weight)")

	print("== the hand steers the line (full assist)")
	var line := {}
	for into in [0.35, -0.35]:   # (the drift slides the car with beta < 0: its nose right of its line, turning right; into it is +)
		var hand: float = into
		var r := _run("pulse", 28.0, 4.5, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array: return [_player(c) if t < 3.0 else hand, true, false, false]), {"t0": 3.0})
		line[into] = {"turn": (r.course - r.course0) / 1.5, "angle": -_seg(r, 0.5, 1.5), "spun": r.spun, "v": _mean(r.v)}
	# (what the tyres must give to turn the line: the turn times the speed; on full gas the drift holds its speed, so the
	# same sideways pull is fewer degrees a second than in a drift that bleeds speed)
	var pull := absf(deg_to_rad(float(line[0.35].turn) - float(line[-0.35].turn))) * 0.5 * (float(line[0.35].v) + float(line[-0.35].v))
	print("  0.35 into the drift: the line turns %.1f deg/s at %.0f deg; 0.35 out: %.1f deg/s at %.0f deg; at %.1f m/s that is %.2f m/s² between them" % [line[0.35].turn, line[0.35].angle, line[-0.35].turn, line[-0.35].angle, line[0.35].v, pull])
	_check(pull >= 2.4, "the hand turns the line (at least 2.4 m/s² of sideways pull between in and out: 8 deg/s at 17 m/s)")
	_check(line[0.35].angle >= 15.0 and line[-0.35].angle >= 15.0 and absf(float(line[0.35].angle) - float(line[-0.35].angle)) <= 12.0, "...while it keeps drifting at much the same angle")

	print("== flicks and recovery")
	for a in [1.0, 0.5]:
		var fl := _run("pulse", 28.0, 6.0, func(t: float, c: Car, s: Dictionary) -> Array:
			if t < 0.35:
				return [0.75, true, false, true]
			if t < 2.5:
				return [_player(c), true, false, false]
			if t < 2.95:
				return [-1.0, false, false, false]
			return [_player(c), true, false, false], {"a": a})
		var tn := _first(fl, 20.0, 1.0, 2.5) - 2.5
		print("  assist %.1f: a flick from %.0f deg: 20 degrees the other way after %.2f s, peak yaw acceleration %.1f rad/s², spun %s" % [a, -_seg(fl, 2.0, 2.5), tn, fl.max_yacc, fl.spun])
		_check(tn >= 0.45 and tn <= 1.2 and not fl.spun and _seg(fl, 4.5, 6.0) >= 15.0, "assist %.1f: a flick swings it into the other drift with its weight (0.45 to 1.2 s) and holds it" % a)
		var rc := _run("pulse", 28.0, 5.0, _thrown(func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.0, t < 2.5, false, false] if t >= 2.5 else [_player(_c), true, false, false]), {"a": a})
		var under := -1.0
		var bb: Array = rc.beta
		for i in range(bb.size() - 1, -1, -1):
			if absf(float(bb[i])) >= 5.0:
				under = float(i + 1) / 60.0 - 2.5
				break
		var opp := 0.0
		for i in range(int(2.5 * 60.0), bb.size()):
			opp = maxf(opp, float(bb[i]))
		print("  assist %.1f: lift and straighten from %.0f deg: under 5 for good after %.2f s, %.1f deg the other way" % [a, -_seg(rc, 2.0, 2.5), under, opp])
		_check(under <= 1.5 and opp <= 6.0 and not rc.spun, "assist %.1f: lifting and straightening ends the drift within 1.5 s without a snap the other way" % a)

	print("== the assist levels")
	var lock := func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.75, true, false, t < 0.35] if t < 0.35 else [-1.0, true, false, false]
	var sp := {}
	for a in [1.0, 0.5, 0.0]:
		var r := _run("pulse", 25.0, 5.0, lock, {"a": a})
		var ts := -1.0
		var bb: Array = r.beta
		for i in bb.size():
			if absf(float(bb[i])) > 90.0:
				ts = float(i + 1) / 60.0
				break
		sp[a] = ts
	print("  full lock and full gas: spins after %s s (full), %s (light), %s (off)" % [sp[1.0], sp[0.5], sp[0.0]])
	_check(sp[1.0] < 0.0, "full assist: full lock and gas does not spin it")
	_check(sp[0.0] > 0.0, "assist off: full lock and gas spins it (a real car)")
	_check(sp[0.5] < 0.0 or sp[0.5] > sp[0.0], "light assist: it does not spin, or later than with none")
	var share := {}
	for a in [1.0, 0.5, 0.0]:
		var r := _run("pulse", 28.0, 10.35, _thrown(pl), {"a": a, "t0": 1.5})
		share[a] = r.drift_t / r.time
		if a == 1.0:
			var bb: Array = r.beta.duplicate()
			bb.sort()
			print("  full assist, 10 s on GAS with the player's hand: drifting %.0f%% of the time, angle %.0f..%.0f deg, the line strays %.0f deg, %.1f m from the middle at most" % [share[a] * 100.0, -float(bb[bb.size() - 1]), -float(bb[0]), rad_to_deg(r.max_course), r.max_x])
			_check(share[a] >= 0.8 and rad_to_deg(r.max_course) <= 25.0 and r.max_x <= 7.0, "full assist holds a drift down the road on GAS and the player's hand")
	print("  the player's hand drifts %.0f%% (full), %.0f%% (light), %.0f%% (off) of the time" % [share[1.0] * 100.0, share[0.5] * 100.0, share[0.0] * 100.0])
	_check(share[1.0] >= share[0.5] and share[0.5] >= 0.5, "the light assist still holds most of it, less than the full")

	print("== the engine, clutch and gearbox")
	for id in ["pulse", "bruiser", "halcyon"]:
		var la := _run(id, 4.5, 20.0, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf(-c.course - 0.3 * c.yaw_rate - 0.05 * c.x, -0.3, 0.3), true, false, false], {"a": 0.0, "pre": 0.0})
		var ups: Array = la.upshifts
		var ok_up := ups.size() >= 2 and ups.all(func(x) -> bool: return float(x) >= 0.85)
		print("  %s, full gas from 4.5 m/s (no assist): %d upshifts at %s of the redline, revs %.0f..%.0f (idle %.0f, redline %.0f), %.0f m/s after 20 s" % [id, ups.size(), str(ups.map(func(x): return snappedf(float(x), 0.01))), la.rpm_min, la.rpm_max, la.idle, la.redline, la.v_end])
		_check(ok_up and la.rpm_max <= 1.03 * la.redline and la.rpm_min >= 0.9 * la.idle, "%s: it changes up near the redline and the revs stay between idle and the limiter" % id)
	var sd := _run("pulse", 28.0, 10.35, _thrown(pl), {"t0": 1.5})
	print("  a held drift: gears %s, %d changes, on the limiter %.0f%% of the time, wheels flaring %.0f%%" % [str(sd.gears.keys()), sd.changes, sd.lim / sd.time * 100.0, sd.flare / sd.time * 100.0])
	_check(sd.changes == 0 and sd.gears.size() == 1, "the gear is held through a drift")
	_check(sd.lim / sd.time >= 0.05 or sd.flare / sd.time >= 0.05, "the revs bounce off the limiter or flare with wheelspin in a drift")
	print("  ... its speed %.1f m/s after the entry, %.1f m/s 9 s later" % [float(sd.v[0]), sd.v_end])
	_check(sd.v_end >= 0.9 * float(sd.v[0]), "a held drift on full gas keeps its speed (the gear has the power to hold it)")
	var sde := _run("static", 27.0, 10.35, _thrown(pl), {"t0": 1.5})
	print("  ... the electric car: %.1f m/s after the entry, %.1f m/s 9 s later" % [float(sde.v[0]), sde.v_end])
	_check(sde.v_end <= 1.2 * float(sde.v[0]) and sde.v_end >= 0.9 * float(sde.v[0]), "an electric car's held drift keeps its speed too (its motor capped where a held gear would be)")
	# (a phone's gas in a held drift: tapped on and off at 5 Hz, on 70% of the time; that is the gas, not a clutch kick, and
	# the gear stays put. A kick still comes if the angle falls below KICK_BETA: that is a re-kick, an entry again)
	var seen := {"cl": 1.0}
	var tp := _run("pulse", 28.0, 7.0, _thrown(func(t: float, c: Car, s: Dictionary) -> Array:
		if t > 2.0:
			seen.cl = minf(seen.cl, float(s.clutch))
		return [_player(c), t < 2.0 or fmod(t, 0.2) < 0.14, false, false]), {"t0": 1.0})
	print("  gas tapped at 5 Hz (70%% on) in a held drift: the clutch at least %.2f, %d gear changes, mean %.0f deg" % [seen.cl, tp.changes, -_seg(tp, 3.0, 6.0)])
	_check(seen.cl > 0.5 and tp.changes == 0 and -_seg(tp, 3.0, 6.0) >= 15.0, "gas taps in a held drift neither kick the clutch nor change gear, and it keeps drifting")
	var hb := _run("pulse", 25.0, 1.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.6, true, false, t < 0.5])
	print("  the handbrake: the clutch down to %.2f, revs %.0f..%.0f" % [hb.clutch_hb, hb.rpm_min, hb.rpm_max])
	_check(hb.clutch_hb < 0.1 and hb.rpm_min > hb.idle * 0.9, "the handbrake takes the clutch out (the engine revs free, it never stalls)")
	var ev := _run("static", 4.5, 10.0, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf(-c.course - 0.05 * c.x, -0.3, 0.3), true, false, false], {"pre": 0.0})
	_check(ev.gears.keys() == [1] and not ev.nan and ev.v_end > 30.0, "an electric car has one gear and pulls to speed")

	print("== the body on its springs")
	var br := _run("pulse", 30.0, 1.2, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf(-c.course, -0.3, 0.3), false, true, false])
	var pb := _mean(br.pitch.slice(12, 72))
	var lau := _run("pulse", 6.0, 1.0, func(_t: float, _c: Car, _s: Dictionary) -> Array: return [0.0, true, false, false], {"pre": 0.0})
	var pl0 := _mean(lau.pitch.slice(12, 60))
	var co := _run("pulse", 30.0, 2.5, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf((0.6 * 9.2 / 30.0 - c.yaw_rate) * 3.0 + 0.12, -1.0, 1.0), true, false, false], {"a": 0.0, "pre": 0.0})
	var lat := _mean(co.lat.slice(90, 150))
	var roll := _mean(co.roll.slice(90, 150))
	print("  braking from 30 m/s: nose down %.2f deg; launching: %.2f deg; a steady corner at %.1f m/s²: %.2f deg of roll (%.1f deg per g)" % [pb, pl0, lat, roll, roll / (lat / 9.81)])
	_check(pb >= 0.4 and pb <= 3.0, "braking pitches the nose down (0.4 to 3 degrees)")
	_check(pl0 <= -0.2 and pl0 >= -2.5, "launching squats it (0.2 to 2.5 degrees)")
	_check(absf(lat) > 3.0 and roll / (lat / 9.81) >= 1.0 and roll / (lat / 9.81) <= 6.0, "it rolls 1 to 6 degrees per g towards the outside of a corner")

	print("== the cars differ")
	var fl_acc := {}
	for id in ["pulse", "kestrel", "bruiser", "kingpin"]:
		var fl := _run(id, 28.0, 4.5, func(t: float, c: Car, _s: Dictionary) -> Array:
			if t < 0.35:
				return [0.75, true, false, true]
			if t < 2.5:
				return [_player(c), true, false, false]
			if t < 2.95:
				return [-1.0, false, false, false]
			return [_player(c), true, false, false], {"t0": 2.5})
		fl_acc[id] = fl.max_yacc
	print("  peak yaw acceleration in a flick: pulse %.1f, kestrel %.1f, bruiser %.1f, kingpin %.1f rad/s²" % [fl_acc.pulse, fl_acc.kestrel, fl_acc.bruiser, fl_acc.kingpin])
	_check(maxf(fl_acc.bruiser, fl_acc.kingpin) < minf(fl_acc.pulse, fl_acc.kestrel), "the heavy cars swing over slower than the light ones")
	_check(fl_acc.values().all(func(x) -> bool: return float(x) <= 12.0), "no flick jolts the car (yaw acceleration at most 12 rad/s²)")
	var t100 := {}
	for id in ["pulse", "bruiser", "halcyon"]:
		var la := _run(id, 4.5, 8.0, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf(-c.course - 0.05 * c.x, -0.3, 0.3), true, false, false], {"pre": 0.0})
		var vv: Array = la.v
		t100[id] = 99.0
		for i in vv.size():
			if float(vv[i]) >= 27.78:
				t100[id] = float(i + 1) / 60.0
				break
	print("  4.5 m/s to 100 km/h: pulse %.2f s, bruiser %.2f, halcyon %.2f" % [t100.pulse, t100.bruiser, t100.halcyon])
	_check(t100.halcyon < t100.bruiser and t100.bruiser < t100.pulse, "the stronger cars pull harder (halcyon, then bruiser, then pulse)")

	print("== numbers: frame times and knocks")
	var by_dt := {}
	for d in [1.0 / 240.0, 1.0 / 60.0, 1.0 / 20.0]:
		var r := _run("pulse", 28.0, 6.0, _thrown(pl), {"dt": d})
		by_dt[d] = -_seg(r, 4.0, 6.0, d)
	print("  a held drift at 1/240, 1/60, 1/20 s steps: %.1f, %.1f, %.1f deg" % [by_dt[1.0 / 240.0], by_dt[1.0 / 60.0], by_dt[1.0 / 20.0]])
	_check(absf(by_dt[1.0 / 240.0] - by_dt[1.0 / 60.0]) <= 5.0 and absf(by_dt[1.0 / 20.0] - by_dt[1.0 / 60.0]) <= 5.0, "the frame time does not change the drift (within 5 degrees)")
	var big := _run("pulse", 28.0, 20.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array: return [sin(t * 1.3) * 0.8, fmod(t, 1.7) < 1.1, fmod(t, 5.0) > 4.6, fmod(t, 7.0) < 0.3]), {"dt": 0.25})
	print("  0.25 s steps for 20 s of random-ish driving: NaN %s, yaw rate %.2f rad/s at the end" % [big.nan, big.yaw_rate])
	_check(not big.nan and absf(big.yaw_rate) < 8.0, "0.25 s steps stay finite and sane")
	for k in [6.0, -6.0]:
		var kn := _run("pulse", 28.0, 5.0, _thrown(pl), {"knock": k})
		var t1: float = kn.get("t_r1", 99.0)
		print("  a 6 rad/s knock in a drift (%s): the yaw rate under 1 rad/s after %.2f s, spun %s" % ["swinging it wider" if k > 0.0 else "back", t1, kn.spun])
		_check(not kn.nan and t1 <= 1.5, "a 6 rad/s knock (%s) settles within 1.5 s" % ("wider" if k > 0.0 else "back"))
	for a in [1.0, 0.0]:
		var bd := _run("pulse", 28.0, 4.0, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array: return [_player(c), t < 2.0, t >= 2.0, false]), {"a": a, "t0": 2.0})
		print("  assist %.1f: the footbrake in a drift: peak yaw acceleration %.1f rad/s², spun %s" % [a, bd.max_yacc, bd.spun])
		_check(bd.max_yacc <= 15.0, "assist %.1f: braking in a drift never snaps it round" % a)

	print("== cost")
	var row := _car("pulse")
	var st := CarStats.compute(row)
	var cc := Car.new()
	cc.v = 28.0
	var ss := DriftModel.state(st, row)
	var best := 1.0e9
	for rep in 3:
		var t0 := Time.get_ticks_usec()
		for i in 600:
			var tt := float(i) / 60.0
			DriftModel.drive(cc, 1.0 / 60.0, st, 2.6, sin(tt) * 0.7, fmod(tt, 3.0) < 2.4, false, fmod(tt, 3.0) < 0.3, 1.0, ss)
		best = minf(best, float(Time.get_ticks_usec() - t0) / 600.0)
	var cal := _cal()
	var budget := 200.0 * cal / 4.4   # (200 us a call on the 2.1 GHz machine the budget was set on, whose loop takes 4.4 ms)
	print("  %.1f us a call at 60 fps; the calibration loop takes %.2f ms here, so the budget is %.0f us" % [best, cal, budget])
	_check(best <= budget, "drive() costs under the phone budget")

	print("drift test: %d checks, %d failed (%.1f s)" % [_checks, _fails, (Time.get_ticks_msec() - t_start) / 1000.0])
	quit(1 if _fails > 0 else 0)


## A fixed loop of arithmetic, to scale the cost budget to the machine running the test (the bench's calibration).
func _cal() -> float:
	var a := PackedFloat32Array()
	a.resize(4096)
	var best := 1e9
	for _r in 5:
		var t := Time.get_ticks_usec()
		var s := 0.0
		for _k2 in 12:
			for i in 4096:
				s = s * 0.999 + sin(float(i) * 0.0123) * a[i]
				a[i] = s * 0.5 + 0.001
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	return best
