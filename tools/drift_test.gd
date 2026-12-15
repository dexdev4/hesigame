extends SceneTree
## The drift tune's car (DriftModel), no window needed:
##   godot --headless --path . --script tools/drift_test.gd
## Drives it with scripted hands and feet at 60 Hz and checks that it behaves like a real rear-drive car on its tyres,
## with the drift assist (a driver's hands on the wheel and foot on the throttle, nothing else) at full, light and off:
## straight and true on the grip, no slide from a phone's ordinary hands and feet, a slide that bends the car's path the
## way it turns (no glide down the road), a car that turns about its centre of mass, transitions that swing it over with
## its weight in a time and at a yaw rate the tyres allow, entries thrown with the handbrake, a feint, the brakes, a
## clutch kick or the power, the assist levels, the engine, clutch and gearbox, the body on its springs, the cars'
## differences, steady numbers at any frame time and after knocks, and its cost. Exits non-zero if a check fails.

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


## The game's own test driver's hand on the grip: steer the line back down the road and to the middle (the course read
## the short way round: after a spin it is a whole turn on).
static func _player(c: Car) -> float:
	return clampf(-wrapf(c.course, -PI, PI) - 0.3 * c.yaw_rate - 0.08 * c.x, -0.6, 0.6)


## Runs `secs` seconds; `inputs(t, car, s) -> [cmd, gas, brk, hb]`. The car's centre of mass moves along its course here
## (the model moves nothing). Options: a (the assist, 1), dt (1/60 s), t0 (when the measuring starts, 0), pre (seconds
## on the gas in a straight line first, not measured, as the bench does: 0.6), knock (rad/s added to the yaw rate at
## 2.5 s, the way that swings the drift wider), a2 and a2_at (the assist changed to a2 at a2_at s). Returns what
## happened, step by step from t0.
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
		"rpm_max": 0.0, "rpm_min": 1.0e9, "gears": {}, "changes": 0, "lim": 0.0, "flare": 0.0, "pitch": [], "roll": [], "lat": [], "r": [], "crs": [], "xs": [],
		"max_yacc": 0.0, "upshifts": [], "clutch_hb": 1.0, "redline": float(s.redline), "idle": float(row.get("engine", {}).get("idle", 0)), "v": [], "mz": 0.0,
		"steer": [], "b": DriftModel.cg_b(s), "dt": dt}
	var gear := int(s.gear)
	var r_prev := 0.0
	while t < secs - dt * 0.5:
		var inp: Array = inputs.call(t, c, s)
		var rpm0 := float(s.rpm)
		if opt.has("a2_at") and t >= float(opt.a2_at) - dt * 0.5:
			assist = float(opt.a2)
		DriftModel.drive(c, dt, st, wb, float(inp[0]), bool(inp[1]), bool(inp[2]), bool(inp[3]), assist, s)
		if knock != 0.0 and absf(t - 2.5) < dt * 0.5:
			c.yaw_rate += -signf(DriftModel.angle(c)) * knock
		c.x += c.v * sin(c.course) * dt
		c.z += c.v * cos(c.course) * dt
		t += dt
		out.mz = maxf(out.mz, absf(float(s.assist_mz)))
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
		out.r.append(c.yaw_rate)
		out.crs.append(c.course)
		out.xs.append(c.x)
		out.steer.append(c.steer)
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
static func _first(r: Dictionary, deg: float, sgn: float, from := 0.0) -> float:
	var b: Array = r.beta
	var dt: float = r.dt
	for i in b.size():
		if float(i + 1) * dt >= from and float(b[i]) * sgn >= deg:
			return float(i + 1) * dt
	return -1.0


## The mean of a series between t0 and t1 (s from the start of the measuring): the angle (deg, signed) by default.
static func _seg(r: Dictionary, t0: float, t1: float, key := "beta") -> float:
	var a: Array = r[key]
	var dt: float = r.dt
	return _mean(a.slice(int(t0 / dt), int(t1 / dt)))


## A drift thrown with the handbrake: pulled for 0.35 s with the wheel at 0.75 to the right (GAS held), then `hold`.
static func _thrown(hold: Callable) -> Callable:
	return func(t: float, c: Car, s: Dictionary) -> Array:
		if t < 0.35:
			return [0.75, true, false, true]
		return hold.call(t, c, s)


## Hands off the wheel, on the gas (with the full assist, the way to hold a drift).
static func _off(_t: float, _c: Car, _s: Dictionary) -> Array:
	return [0.0, true, false, false]


## A phone's link: thrown to the right, held hands off for `hold` s, then the hand hard over to the left for 0.45 s with
## the gas lifted for `lift` s (and the handbrake touched for `tap` s), then hands off on the gas again.
static func _link(hold: float, lift := 0.2, tap := 0.0) -> Callable:
	return func(t: float, _c: Car, _s: Dictionary) -> Array:
		if t < 0.35:
			return [0.75, true, false, true]
		if t < 0.35 + hold:
			return [0.0, true, false, false]
		var k := t - 0.35 - hold
		if k < 0.45:
			return [-1.0, k > lift, false, k < tap]
		return [0.0, true, false, false]


## A settled drift (thrown to the right with the handbrake, hands off on the gas), then at 2 s the hand the other way by
## `m` for `d` s, GAS held all along: at once (a swipe or the stick) or eased in at 7/s and out at 14/s (the game's steering
## buttons). Then hands off again.
static func _away(m: float, d: float, ramp := false) -> Callable:
	var st := {"h": 0.0}
	return func(t: float, _c: Car, _s: Dictionary) -> Array:
		if t < 0.35:
			return [0.75, true, false, true]
		if t < 2.0:
			return [0.0, true, false, false]
		var want := -m if t < 2.0 + d else 0.0
		st.h = move_toward(float(st.h), want, (7.0 if want != 0.0 else 14.0) / 60.0) if ramp else want
		return [float(st.h), true, false, false]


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
	var ra := _run("pulse", 28.0, 4.0, _link(1.2))
	var rb := _run("pulse", 28.0, 4.0, _link(1.2))
	_check(ra.beta == rb.beta, "a run repeats exactly")
	# (the assist is a driver's hands and foot: it turns the wheel and works the throttle, it never turns the car itself)
	var mz := 0.0
	for a in [1.0, 0.5, 0.0]:
		for rr in [_run("pulse", 28.0, 4.0, _link(1.2), {"a": a}), _run("pulse", 25.0, 3.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [1.0, true, false, t < 0.3], {"a": a})]:
			mz = maxf(mz, float(rr.mz))
	print("  the largest yaw moment the assist put on the car in entries and links at every level: %.3f" % mz)
	_check(mz == 0.0, "the assist turns the car through the tyres only (s.assist_mz is 0 at every step, every level)")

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
	# (and at highway speeds, every car, the full and the light assist, GAS held all along: cruising, and just after a
	# knock (the speed cut by a quarter and the nose swung 0.6 rad/s), a slide nobody asked for is caught, not held)
	var hw_peak := [0.0, 0.0]
	var hw_worst := ["", ""]
	var hw_n := 0
	var hw_down := 0   # (cruising runs in which the box changed down: a hand flicked over on held gas is no power-over)
	for a in [1.0, 0.5]:
		for row in Data.CARS:
			for v0 in [35.0, 48.0]:
				for pat in [[0.2, 0.2, 0.15], [0.7, 0.3, 0.6]]:
					for knock in [false, true]:
						if knock and pat[0] < 0.5:
							continue
						var btn := {"v": 0.0, "g0": -1, "gmin": 99}
						var hr := _run(String(row.id), v0, 2.6, func(t: float, c: Car, s: Dictionary) -> Array:
							if btn.g0 < 0:
								btn.g0 = int(s.gear)
							btn.gmin = mini(btn.gmin, int(s.gear))
							if knock and absf(t - 0.3) < 0.5 / 60.0:
								c.v *= 0.75
								c.yaw_rate += 0.6
							var want := 0.0
							if t > 0.4 and t < 0.4 + pat[0]:
								want = 1.0
							elif t > 0.4 + pat[0] + pat[1] and t < 0.4 + pat[0] + pat[1] + pat[2]:
								want = -1.0
							btn.v = move_toward(btn.v, want, (7.0 if want != 0.0 else 14.0) / 60.0)
							return [btn.v, true, false, false], {"a": a, "pre": 0.8})
						hw_n += 1
						if not knock and btn.gmin < btn.g0:
							hw_down += 1
						var ki := 1 if knock else 0
						if hr.max_beta > hw_peak[ki]:
							hw_peak[ki] = hr.max_beta
							hw_worst[ki] = "%s at %.0f m/s, assist %.1f, %s" % [row.id, v0, a, str(pat)]
	print("  %d lane changes at 35 and 48 m/s on the buttons with GAS held (every car, full and light): the biggest slide cruising %.1f deg (%s), just after a knock %.1f deg (%s)" % [hw_n, rad_to_deg(hw_peak[0]), hw_worst[0], rad_to_deg(hw_peak[1]), hw_worst[1]])
	_check(hw_peak[0] < deg_to_rad(10.0), "lane changes at highway speeds with GAS held stay on the grip at the full and light assist, every car (no slide nobody asked for)")
	_check(hw_peak[1] < deg_to_rad(15.0), "a lane change just after a knock at highway speeds with GAS held: the slide the knock starts is caught, not held as a drift")
	_check(hw_down == 0, "and the gearbox holds its gear through them (%d of the cruising ones changed down: a lane change is no power-over)" % hw_down)
	# (a novice at the full assist from 6 m/s: GAS held all the time, the hand hard one way, then the other or off at
	# random every 0.3 to 1.5 s, the handbrake tapped every 1 to 3 s (its own seeded dice). Below CRAWL_HI the driver lets
	# the drift go and drives off, rather than crawl along sideways)
	var crawl_worst := 0.0
	var crawl_id := ""
	for id in ["pulse", "bruiser", "kingpin"]:
		var dice := RandomNumberGenerator.new()
		dice.seed = 7
		var nv := {"t": 0.0, "hand": 1.0, "hb": 0.0, "slow": 0.0}
		_run(id, 6.0, 30.0, func(_t: float, c: Car, _s: Dictionary) -> Array:
			nv.t -= 1.0 / 60.0
			if nv.t <= 0.0:
				nv.t = dice.randf_range(0.3, 1.5)
				nv.hand = [-1.0, 0.0, 1.0][dice.randi() % 3]
			nv.hb -= 1.0 / 60.0
			if nv.hb <= 0.0:
				nv.hb = dice.randf_range(1.0, 3.0)
			if c.v < 9.0 and absf(DriftModel.angle(c)) > deg_to_rad(20.0):
				nv.slow += 1.0 / 60.0
			return [nv.hand, true, false, nv.hb < 0.15], {"pre": 0.0})
		if nv.slow >= crawl_worst:
			crawl_worst = nv.slow
			crawl_id = id
	print("  a novice mashing the hand and the handbrake on the gas for 30 s from 6 m/s (full assist): sideways (over 20 deg) under 9 m/s for %.1f s at most (%s)" % [crawl_worst, crawl_id])
	_check(crawl_worst < 3.0, "at a crawl the full assist lets the drift go and drives off, not crawling along sideways")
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
	# (a tight turn at a crawl on the gas, the hand hard over: the car's own angle there is only the turn's geometry)
	var crawl := _run("pulse", 6.0, 3.0, func(_t: float, _c: Car, _s: Dictionary) -> Array: return [1.0, true, false, false], {"pre": 0.0})
	print("  the hand hard over on the gas from 6 m/s: %.1f m/s after 3 s, the yaw rate %.2f rad/s, the angle %.1f deg" % [crawl.v_end, crawl.yaw_rate, crawl.end])
	_check(crawl.v_end > 8.0 and absf(crawl.end) < 20.0, "a tight turn from a crawl on the gas pulls away (the assist does not take it for a slide and hold the car in a circle)")

	print("== the path: a slide turns the car's path (full assist, hands off on the gas)")
	# (a slide is held by the rear tyres pushing the car sideways: its path bends the way it turns at a good part of a g,
	# it does not glide straight on with the nose turned)
	for id in ["pulse", "bruiser", "kingpin"]:
		var r := _run(id, 28.0, 4.0, _thrown(_off))
		var g := absf(_seg(r, 1.0, 3.0, "lat")) / 9.81
		var turned := rad_to_deg(absf(float(r.crs[r.crs.size() - 1]) - float(r.crs[int(0.5 / r.dt)])))
		print("  %s: thrown, hands off on the gas: %.0f deg from 1 to 3 s, the path pulled %.2f g sideways and turned %.0f deg in 3.5 s" % [id, -_seg(r, 1.0, 3.0), g, turned])
		_check(-_seg(r, 1.0, 3.0) >= 15.0 and g >= 0.4 and g <= 1.1 and turned >= 20.0, "%s: a held drift bends its path at 0.4 to 1.1 g (no straight glide with the nose turned)" % id)
	# (the front tyres in a held drift: the hands keep them near the line the front of the car takes)
	var hd := _run("pulse", 28.0, 4.0, _thrown(_off))
	var fslip := 0.0
	for i in range(int(1.5 / hd.dt), hd.beta.size()):
		# (where the front axle goes against the nose: the CG's angle and the turn of the car about it, a r / v)
		var row := _car("pulse")
		var a_f: float = _wb(row) - float(hd.b)
		var front := deg_to_rad(float(hd.beta[i])) + a_f * float(hd.r[i]) / float(hd.v[i])
		fslip = maxf(fslip, absf(rad_to_deg(float(hd.steer[i]) - front)))
	print("  ... the front tyres at most %.1f deg off the line the front takes (counter-steer %.0f deg at %.0f deg of angle)" % [fslip, rad_to_deg(float(hd.steer[hd.steer.size() - 1])), -float(hd.beta[hd.beta.size() - 1])])
	_check(fslip <= 12.0, "the hands keep the front tyres within 12 degrees of the line the front of the car takes")
	# (6 m across the road: a slide carries the car across in a second or two, not in half a second nor never)
	var t6 := -1.0
	var xs: Array = hd.xs
	for i in xs.size():
		if absf(float(xs[i])) >= 6.0:
			t6 = float(i + 1) * hd.dt
			break
	print("  ... 6 m across the road after %.2f s" % t6)
	_check(t6 >= 0.9 and t6 <= 3.0, "a slide carries the car 6 m across in 0.9 to 3 s")

	print("== transitions (a phone's link: the hand hard the other way and a lift)")
	var swing := {}
	for a in [1.0, 0.5]:
		var lk := _run("pulse", 28.0, 5.0, _link(1.2, 0.2 if a >= 0.75 else 0.35, 0.0 if a >= 0.75 else 0.15), {"a": a})
		var tl := 0.35 + 1.2
		var bb: Array = lk.beta
		# (the 30-to-30 swing time, from the last moment 15 deg on the old side to the first 15 deg on the new; the
		# yaw rate and acceleration at their peaks; the roll before and after; the speed lost)
		var i_old := -1
		var i_new := -1
		for i in bb.size():
			if float(i) * lk.dt >= tl and float(bb[i]) <= -15.0:
				i_old = i
			if i_old >= 0 and i_new < 0 and float(bb[i]) >= 15.0:
				i_new = i
		var sw: float = float(i_new - i_old) * lk.dt if i_old >= 0 and i_new >= 0 else 99.0
		# (and 30 to 30: the swing as a whole, the arrival in the new slide included)
		var j_old := -1
		var j_new := -1
		for i in bb.size():
			if float(i) * lk.dt >= tl and float(bb[i]) <= -30.0 and j_new < 0:
				j_old = i
			if j_old >= 0 and j_new < 0 and float(bb[i]) >= 30.0:
				j_new = i
		var sw30: float = float(j_new - j_old) * lk.dt if j_old >= 0 and j_new >= 0 else 99.0
		var held := _seg(lk, tl + 2.0, 5.0)
		var pr := 0.0
		for i in range(int(tl / lk.dt), bb.size()):
			pr = maxf(pr, absf(float(lk.r[i])))
		var roll0 := _seg(lk, tl - 0.3, tl, "roll")
		var roll1 := _seg(lk, tl + 1.7, tl + 2.0, "roll")
		var dv := _seg(lk, tl - 0.2, tl, "v") - _seg(lk, tl + 1.8, tl + 2.0, "v")
		swing[a] = {"sw": sw, "sw30": sw30, "held": held, "pr": pr, "acc": lk.max_yacc, "roll": [roll0, roll1], "dv": dv, "spun": lk.spun}
		print("  assist %.1f: from %.0f deg: 15 deg the other way %.2f s after leaving 15 deg (30 to 30 in %.2f s), held at %.0f deg; peak yaw rate %.2f rad/s, acceleration %.1f rad/s²; roll %.1f -> %.1f deg; %.2f m/s lost; spun %s" % [
			a, -_seg(lk, tl - 0.3, tl), sw, sw30, held, pr, lk.max_yacc, roll0, roll1, dv, lk.spun])
		if a >= 0.75:
			_check(sw30 >= 0.4 and sw30 <= 1.0, "full assist: the swing carries its momentum into the new slide (30 degrees one way to 30 the other in 0.4 to 1.0 s, not eased in)")
		_check(sw >= 0.25 and sw <= 1.3 and held >= 15.0 and not lk.spun, "assist %.1f: the link swings it into the other drift with its weight (15 to 15 degrees in 0.25 to 1.3 s) and holds it" % a)
		_check(pr >= 1.2 and pr <= 3.5 and lk.max_yacc <= 10.0, "assist %.1f: the swing is the tyres' (peak yaw rate 1.2 to 3.5 rad/s, yaw acceleration at most 10 rad/s²)" % a)
		_check(roll0 * roll1 < 0.0, "assist %.1f: the body rolls over to the other side with it" % a)
		_check(dv >= -1.0 and dv <= 4.0, "assist %.1f: a transition does not gain speed (at most 1 m/s) nor lose more than 4 m/s" % a)
	# (the car turns about its centre of mass: as the angle crosses zero it is turning fast while its path barely bends)
	var lk2 := _run("pulse", 28.0, 4.0, _link(1.2))
	var cross := {}
	for i in range(int(1.55 / lk2.dt), lk2.beta.size() - 1):
		if float(lk2.beta[i]) <= 0.0 and float(lk2.beta[i + 1]) > 0.0:
			cross = {"r": absf(float(lk2.r[i])), "path": absf(float(lk2.lat[i])) / float(lk2.v[i])}
			break
	print("  where the angle crosses zero in the link: the car turns at %.2f rad/s, its path at %.2f rad/s" % [cross.get("r", 0.0), cross.get("path", 9.0)])
	_check(not cross.is_empty() and cross.r >= 1.0 and cross.path <= 0.25 * cross.r, "the swing turns the car about its centre of mass (as it goes straight it turns 4 times faster than its path)")
	# (letting go: off the gas the hands straighten it without a snap the other way)
	for a in [1.0, 0.5]:
		var rc := _run("pulse", 28.0, 5.0, _thrown(func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.0, t < 2.5, false, false]), {"a": a})
		var under := -1.0
		var bb: Array = rc.beta
		for i in range(bb.size() - 1, -1, -1):
			if absf(float(bb[i])) >= 5.0:
				under = float(i + 1) * rc.dt - 2.5
				break
		var opp := 0.0
		for i in range(int(2.5 / rc.dt), bb.size()):
			opp = maxf(opp, float(bb[i]))
		print("  assist %.1f: off the gas, hands off, from %.0f deg: under 5 deg for good after %.2f s, %.1f deg the other way" % [a, -_seg(rc, 2.0, 2.5), under, opp])
		_check(under <= 2.0 and opp <= 15.0 and not rc.spun, "assist %.1f: off the gas it straightens within 2 s, without a snap the other way past 15 degrees" % a)
	# (no assist: the full assist's driver holds the drift for 1.5 s, then the raw car is left with the hand frozen where
	# the driver had it: with the gas held too, the drift does not hold itself; with the gas lifted, the counter-steer
	# swings it through to the other side, a pendulum)
	for id in ["pulse", "kestrel", "bruiser", "kingpin"]:
		var res := {}
		for lift in [false, true]:
			var k := {"hand": 0.0}
			var pe := _run(id, 28.0, 4.5, _thrown(func(t: float, c: Car, _s: Dictionary) -> Array:
				if t < 1.85:
					k.hand = c.steer / DriftModel.HAND_LOCK
					return [0.0, true, false, false]
				return [k.hand, not lift, false, false]), {"a2": 0.0, "a2_at": 1.85})
			var bb: Array = pe.beta
			var i0 := int(1.85 / pe.dt)
			var other := 0.0
			var dev := 0.0
			for i in range(i0, bb.size()):
				other = maxf(other, float(bb[i]))
				dev = maxf(dev, absf(float(bb[i]) - float(bb[i0])))
			res[lift] = {"other": other, "dev": dev, "spun": pe.spun, "at": float(bb[i0])}
		print("  %s, no assist from %.0f deg, the hand frozen: with the gas held the angle moves %.0f deg (spun %s); lifted, it swings %.0f deg the other way (spun %s)" % [
			id, -float(res[true].at), res[false].dev, res[false].spun, res[true].other, res[true].spun])
		_check(res[false].dev >= 15.0, "%s, no assist: a drift with the hand and the gas frozen does not hold itself" % id)
		_check(res[true].other >= 10.0 and not res[true].spun, "%s, no assist: a lift with the counter-steer held swings it through to the other side (a pendulum)" % id)

	print("== how much hand a swing over takes (full assist): a deliberate turn to the other lock, held")
	# (a real driver swings a car over by turning the wheel right through to the other lock; a correction the other way,
	# or a flick of the finger, only opens the counter-steer: the slide narrows and comes back)
	var away_ok := true
	var away_bad := ""
	for id in ["pulse", "kestrel", "bruiser", "kingpin"]:
		var held0: Dictionary = _run(id, 28.0, 4.5, _away(0.0, 0.0))
		var small: Dictionary = _run(id, 28.0, 4.5, _away(0.5, 1.5))
		var big: Dictionary = _run(id, 28.0, 4.5, _away(0.8, 1.0))
		var flick: Dictionary = _run(id, 28.0, 4.5, _away(1.0, 0.12))
		var tap: Dictionary = _run(id, 28.0, 4.5, _away(1.0, 0.25, true))
		var lock: Dictionary = _run(id, 28.0, 4.5, _away(1.0, 0.35))
		var press: Dictionary = _run(id, 28.0, 4.5, _away(1.0, 0.5, true))
		var sb: Array = small.beta
		var narrow := 0.0
		for i in sb.size():
			if float(i) * float(small.dt) > 2.6 and float(i) * float(small.dt) < 3.4:
				narrow = maxf(narrow, float(sb[i]))
		print("  %s: settled %.0f deg; the hand 0.5 the other way for 1.5 s: %.0f deg at its narrowest, %.0f after; 0.8 for 1 s: %.0f; full lock flicked 0.12 s: %.0f; a 0.25 s tap of the button: %.0f; full lock 0.35 s: %.0f; the button held 0.5 s: %.0f" % [
			id, held0.end, narrow, small.end, big.end, flick.end, tap.end, lock.end, press.end])
		var stays := func(r: Dictionary) -> bool: return float(r.end) < -15.0
		if not (stays.call(small) and stays.call(big) and stays.call(flick) and stays.call(tap) and float(lock.end) > 15.0 and float(press.end) > 15.0 and narrow > float(held0.end) + 4.0):
			away_ok = false
			away_bad += " " + id
	_check(away_ok, "a correction the other way (0.5 or 0.8 held), a flick of full lock or a short tap of the button only narrows the slide; full lock held 0.35 s, or the button held 0.5 s, swings the car over into a slide the other way, carried through once the hand lets go" + ("" if away_ok else " (not:%s)" % away_bad))

	print("== entries at 20 m/s (full assist and none), then hands off on the gas")
	# (each with the time its hands and feet start the entry: the clutch kick's dip comes after 0.6 s turning on the gas)
	var entries := {
		"handbrake": [0.0, func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.75, true, false, true] if t < 0.35 else [0.0, true, false, false]],
		"feint": [0.0, func(t: float, _c: Car, _s: Dictionary) -> Array:
			if t < 0.4:
				return [-0.7, false, false, false]
			return [1.0, true, false, false] if t < 0.9 else [0.0, true, false, false]],
		"braking": [0.0, func(t: float, _c: Car, _s: Dictionary) -> Array:
			if t < 0.6:
				return [0.7, false, true, false]
			return [0.8, true, false, false] if t < 0.9 else [0.0, true, false, false]],
		"clutch kick": [0.6, func(t: float, _c: Car, _s: Dictionary) -> Array:
			if t < 1.35:
				return [0.6 if t < 0.6 else 0.8, not (t >= 0.6 and t < 0.75), false, false]
			return [0.0, true, false, false]],
	}
	var off_in := 0
	for kind in entries:
		var t_go: float = entries[kind][0]
		var r := _run("pulse", 20.0, 3.5, entries[kind][1])
		var t15 := _first(r, 15.0, -1.0)
		var r0 := _run("pulse", 20.0, 1.6 + t_go, entries[kind][1], {"a": 0.0})
		var t0 := _first(r0, 15.0, -1.0)
		off_in += 1 if t0 > 0.0 and t0 - t_go <= 1.5 else 0
		print("  %s: full assist 15 deg %.2f s after it starts, mean %.0f deg from 2 to 3.5 s, spun %s; no assist 15 deg after %.2f s" % [kind, t15 - t_go, -_seg(r, 2.0, 3.5), r.spun, t0 - t_go])
		_check(t15 > 0.0 and t15 - t_go <= 1.5 and -_seg(r, 2.0, 3.5) >= 15.0 and not r.spun, "full assist: a %s entry at 20 m/s slides it on the side steered for within 1.5 s and holds it" % kind)
	_check(off_in == entries.size(), "no assist: the same hands and feet throw the raw car the side steered for within 1.5 s (%d of %d)" % [off_in, entries.size()])
	# (the pulse is the weakest car: at 25 m/s its feint is not enough to unstick the rear with the full assist; shown, not checked)
	var fe25 := _run("pulse", 25.0, 3.0, entries["feint"][1])
	print("  (the feint at 25 m/s, full assist: %.0f deg at most)" % rad_to_deg(fe25.max_beta))
	# (a power-over, no assist: the wheel hard over on full gas; a strong car steps out at 20 m/s, a weak one at 30 m/s less)
	var po := func(_t: float, _c: Car, _s: Dictionary) -> Array: return [0.8, true, false, false]
	var po_s := _run("bruiser", 20.0, 1.5, po, {"a": 0.0})
	var po_w := _run("pulse", 30.0, 1.5, po, {"a": 0.0})
	print("  power-over, no assist: bruiser at 20 m/s %.0f deg in 1.5 s; pulse at 30 m/s %.0f deg" % [rad_to_deg(po_s.max_beta), rad_to_deg(po_w.max_beta)])
	_check(po_s.max_beta >= deg_to_rad(15.0) and po_w.max_beta < po_s.max_beta, "no assist: full gas with the wheel over steps a strong car's tail out, a weak one's less")

	print("== the assist levels")
	var lock := func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.75, true, false, t < 0.35] if t < 0.35 else [-1.0, true, false, false]
	var sp := {}
	for a in [1.0, 0.5, 0.0]:
		var r := _run("pulse", 25.0, 5.0, lock, {"a": a})
		var ts := -1.0
		var bb: Array = r.beta
		for i in bb.size():
			if absf(float(bb[i])) > 90.0:
				ts = float(i + 1) * r.dt
				break
		sp[a] = ts
	print("  thrown, then the hand hard over the other way on full gas: spins after %.2f s (full), %.2f (light), %.2f (off) (-1: never)" % [sp[1.0], sp[0.5], sp[0.0]])
	_check(sp[1.0] < 0.0, "full assist: the hand hard over on full gas does not spin it (the driver catches it)")
	_check(sp[0.0] > 0.0, "no assist: the same spins the raw car")
	_check(sp[0.5] > 0.0, "light assist: its weaker hands and foot do not save the hand hard over on full gas (the player drives it)")
	var share := {}
	for a in [1.0, 0.5]:
		var r := _run("pulse", 28.0, 8.35, _thrown(_off), {"a": a, "t0": 1.5})
		share[a] = r.drift_t / r.time
	print("  thrown, then hands off on the gas for 7 s: drifting %.0f%% of the time (full), %.0f%% (light)" % [share[1.0] * 100.0, share[0.5] * 100.0])
	_check(share[1.0] >= 0.9 and share[0.5] >= 0.8, "full and light assist: hands off on the gas, the driver holds the drift")

	print("== the engine, clutch and gearbox")
	for id in ["pulse", "bruiser", "halcyon"]:
		var la := _run(id, 4.5, 20.0, func(_t: float, c: Car, _s: Dictionary) -> Array: return [clampf(-c.course - 0.3 * c.yaw_rate - 0.05 * c.x, -0.3, 0.3), true, false, false], {"a": 0.0, "pre": 0.0})
		var ups: Array = la.upshifts
		var ok_up := ups.size() >= 2 and ups.all(func(x) -> bool: return float(x) >= 0.85)
		print("  %s, full gas from 4.5 m/s (no assist): %d upshifts at %s of the redline, revs %.0f..%.0f (idle %.0f, redline %.0f), %.0f m/s after 20 s" % [id, ups.size(), str(ups.map(func(x): return snappedf(float(x), 0.01))), la.rpm_min, la.rpm_max, la.idle, la.redline, la.v_end])
		_check(ok_up and la.rpm_max <= 1.03 * la.redline and la.rpm_min >= 0.9 * la.idle, "%s: it changes up near the redline and the revs stay between idle and the limiter" % id)
	var sd := _run("pulse", 28.0, 8.35, _thrown(_off), {"t0": 1.5})
	print("  a held drift: gears %s, %d changes, on the limiter %.0f%% of the time, wheels flaring %.0f%%, %.1f -> %.1f m/s" % [str(sd.gears.keys()), sd.changes, sd.lim / sd.time * 100.0, sd.flare / sd.time * 100.0, float(sd.v[0]), sd.v_end])
	_check(sd.changes == 0 and sd.gears.size() == 1, "the gear is held through a drift")
	_check(sd.v_end >= float(sd.v[0]) - 4.0 and sd.v_end <= float(sd.v[0]) + 4.0, "a held drift on the gas keeps about its speed (within 4 m/s over 7 s)")
	# (a phone's gas in a held drift: tapped on and off at 5 Hz, on 70% of the time; that is the gas, not a clutch kick)
	var seen := {"cl": 1.0}
	var tp := _run("pulse", 28.0, 7.0, _thrown(func(t: float, _c: Car, s: Dictionary) -> Array:
		if t > 2.0:
			seen.cl = minf(seen.cl, float(s.clutch))
		return [0.0, t < 2.0 or fmod(t, 0.2) < 0.14, false, false]), {"t0": 1.0})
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
		var fl := _run(id, 28.0, 4.0, _link(1.2), {"t0": 1.55})
		fl_acc[id] = fl.max_yacc
	print("  peak yaw acceleration in a link: pulse %.1f, kestrel %.1f, bruiser %.1f, kingpin %.1f rad/s²" % [fl_acc.pulse, fl_acc.kestrel, fl_acc.bruiser, fl_acc.kingpin])
	_check(maxf(fl_acc.bruiser, fl_acc.kingpin) < minf(fl_acc.pulse, fl_acc.kestrel), "the heavy cars swing over slower than the light ones")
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
	for d in [1.0 / 240.0, 1.0 / 60.0, 1.0 / 20.0, 0.25]:
		var r := _run("pulse", 28.0, 6.0, _thrown(_off), {"dt": d})
		by_dt[d] = -_seg(r, 4.0, 6.0)
	print("  a held drift at 1/240, 1/60, 1/20, 1/4 s steps: %.1f, %.1f, %.1f, %.1f deg" % [by_dt[1.0 / 240.0], by_dt[1.0 / 60.0], by_dt[1.0 / 20.0], by_dt[0.25]])
	_check(absf(by_dt[1.0 / 240.0] - by_dt[1.0 / 60.0]) <= 3.0 and absf(by_dt[1.0 / 20.0] - by_dt[1.0 / 60.0]) <= 3.0, "the frame time does not change the drift (within 3 degrees)")
	# (and thrown in with the handbrake, then a hand holding the line, as the bench does it: the angle 1.5 s in, at
	# 1/120 s frames and at 0.25 s ones; the hands' quick rates are for a swing the player asked for, not every catch, or
	# a long frame overshoots)
	var dt_worst := 0.0
	var dt_txt := []
	for id in ["pulse", "bruiser", "kingpin", "static"]:
		var at := []
		for d in [1.0 / 120.0, 0.25]:
			var r := _run(id, 25.0, 1.5, _thrown(func(_t: float, c: Car, _s: Dictionary) -> Array: return [_player(c), true, false, false]), {"dt": d, "pre": 0.5})
			at.append(float(r.beta[r.beta.size() - 1]))
		dt_worst = maxf(dt_worst, absf(at[1] - at[0]))
		dt_txt.append("%s %.1f/%.1f" % [id, at[0], at[1]])
	print("  thrown in, the line held: the angle 1.5 s in at 1/120 s and 0.25 s frames: %s deg" % ", ".join(dt_txt))
	_check(dt_worst <= 6.0, "a 0.25 s frame barely changes an entry (within 6 degrees: %.1f)" % dt_worst)
	var big := _run("pulse", 28.0, 20.0, _thrown(func(t: float, _c: Car, _s: Dictionary) -> Array: return [sin(t * 1.3) * 0.8, fmod(t, 1.7) < 1.1, fmod(t, 5.0) > 4.6, fmod(t, 7.0) < 0.3]), {"dt": 0.25})
	print("  0.25 s steps for 20 s of random-ish driving: NaN %s, yaw rate %.2f rad/s at the end" % [big.nan, big.yaw_rate])
	_check(not big.nan and absf(big.yaw_rate) < 8.0, "0.25 s steps stay finite and sane")
	for k in [2.0, -2.0]:
		var kn := _run("pulse", 28.0, 6.0, _thrown(_off), {"knock": k})
		var t1: float = kn.get("t_r1", 99.0)
		print("  a 2 rad/s knock in a drift (%s): the yaw rate under 1 rad/s after %.2f s, %.2f rad/s at the end, spun %s" % ["swinging it wider" if k > 0.0 else "back", t1, kn.yaw_rate, kn.spun])
		_check(not kn.nan and not kn.spun and t1 <= 1.0 and absf(kn.yaw_rate) <= 0.5, "full assist: a 2 rad/s knock in a drift (%s) is caught within 1 s" % ("wider" if k > 0.0 else "back"))
	# (6 rad/s at 30 m/s on the grip: that spins any car; the full assist's driver gathers it up afterwards)
	# (it spins round twice: the driver lets it, off the power, with the wheel where the front goes, and drives on)
	for id in ["pulse", "bruiser", "kingpin", "copperhead", "marshal"]:
		var sk := _run(id, 30.0, 7.0, func(t: float, c: Car, _s: Dictionary) -> Array:
			if absf(t - 0.5) < 0.5 / 60.0:
				c.yaw_rate += 6.0
			return [_player(c), true, false, false])
		print("  %s: a 6 rad/s knock at 30 m/s on the grip: spun %s, %.2f rad/s, %.1f deg and %.1f m/s at the end" % [id, sk.spun, sk.yaw_rate, sk.end, sk.v_end])
		_check(not sk.nan and absf(sk.yaw_rate) <= 1.0 and absf(sk.end) <= 10.0 and sk.v_end > 10.0, "full assist, %s: after a 6 rad/s knock the driver gathers it up and drives on" % id)
	for a in [1.0, 0.0]:
		var bd := _run("pulse", 28.0, 4.0, _thrown(func(t: float, _c: Car, _s: Dictionary) -> Array: return [0.0 if a > 0.0 else -0.3, t < 2.0, t >= 2.0, false]), {"a": a, "t0": 2.0})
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
	var budget := 100.0 * cal / 4.4   # (100 us a call, two calls a 60 fps frame, on the 2.1 GHz machine the budget was set on, whose loop takes 4.4 ms)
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
