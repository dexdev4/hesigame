extends SceneTree
## Checks the engine sound: `godot --headless --path . --script tools/engine_sound_test.gd` (about 15 s)
##
## Every car's voice is made offline with EngineAudio.synth (the sound of its pipes, before the Engine bus) at steady
## revs and loads and measured in the crank's own terms, the energy at each half order of the crank speed:
##  - the firing order (cylinders / 2) is the strongest, or a V, flat or W engine's bank order (cylinders / 4);
##  - the layout shows: a crossplane V8 burbles (half orders and orders 1-3 strong), a flat-plane V8 does not (it is two
##    even fours), an inline-3 or -5 has its half orders, a straight six or a V12 hardly any;
##  - the resonances stay put in Hz: the harmonics' envelope at 40 % and at 80 % of the redline matches where the
##    frequencies are the same, not where the orders are (a sound stretched with the revs would match on the orders);
##  - on the throttle is louder and brighter than the overrun at the same revs; full load is loud within a band;
##  - nothing NaN or out of range, and no clicks through a whole drive: pull-away, shifts, the limiter, the overrun with
##    its pops, braking with blips, a garage switch;
##  - every car is apart from every other (its orders, its exhaust's resonance curve, its revs);
##  - a turbo spools up with its lag and blows off (or flutters) when the throttle shuts on boost; its whistle has one
##    tone per turbo and loops cleanly, its air is a darker whoosh than the electric car's hiss and never fizzes;
##  - the limiter cuts at a steady rate;
##  - the bus's EQ (the exhaust's resonances) does not move with the revs or the load, only a cam's intake band steps;
##  - a hot overrun pops at about the car's rate, each pop a bang; a car without pops never pops;
##  - a turbo's whistle is heard on boost at its pitch, rising with the boost; a car without a turbo has none;
##  - every loop (whistles, turbo air, wind, road) loops without a step or a kink, the noise ones seconds long, their
##    ends blended (a loop's first sample is the one its noise would have gone on to after its last);
##  - every loop, the tyres' too, stores the frame Godot's mixer plays at its end (its first again), and what the mixer
##    plays across its wrap is, to the sample, its frames laid end to end; no one-shot loops;
##  - the electric car has no firings; its motor's whine is heard, locked to its speed, and after a switch from another
##    car starts at its own revs.
## Then what it costs: synth's time per second of sound, drive() and _apply() per frame, set_car's time, against the
## budget; the cockpit view eased in and out on the EQ (no effect switched, no band stepping); and the rules: the
## sound's random numbers are its own (the game's are untouched), nothing is made while nobody hears it, the public
## surface is all there. Last, in real time through the mix: a 150 ms stalled frame does not run the engine's queue
## dry (the guard thread tops it up), with the sound off the guard makes nothing, and a stall past GUARD_MAX lets the
## engine die away and come back. Exits non-zero if a check fails.

const RATE := 22050.0
const BUDGET_MS := 13.0         # synth's time per second of sound at full load near the redline, worst car (ms; one
                                # car's timing is the noisiest: the mean below is the tight check)
const BUDGET_MEAN_MS := 9.0     # ...and averaged over the cars (alone on this machine: 6.8 to 7.0, the worst 7.4 to
                                # 8.6; the old synth took about 17 to 21 ms per second of sound, measured by the
                                # recording harness)
const APART := 0.3              # the nearest two cars at least this far apart (today 0.38: pulse and comet)
const SET_CAR_P95_MS := 6.4
const SET_CAR_MAX_MS := 10.0
const LOUD_DB := [-30.0, -10.0]  # RMS of the pipes' sound at full load, 70 % of the redline (dBFS, before the bus;
                                 # today -27 to -19; after the bus the cars sit at -18.7 to -22.6 LUFS, see the README)

const FRAME_US := 60.0          # drive() and _apply() together per frame, averaged over every car's whole drive (us;
                                # today 17: 5 and 12)
const HITCH_MS := 150           # a stalled frame the engine must ride through without the mix running dry
const CAL_REF_MS := 2.75        # a fixed GDScript loop's time (_cal, best of 5) on the machine the time budgets above were
                                # set on: a slower machine scales every time budget by how much slower it is (_k)

var _fails := 0
var _wav_dir := ""   # --wav=DIR: write each car's drive there (the pipes' sound, before the bus)
var _checks := 0
var _k := 1.0   # how much slower this machine is than the one the budgets were set on (never below 1)
var _frame_us := [0.0, 0, 0.0, 0]   # drive()'s time (us) and calls, _apply()'s time and calls, over every car's drive


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("  FAILED: ", what)


func _initialize() -> void:
	_run()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_k = maxf(1.0, _cal() / CAL_REF_MS)
	print("machine: the time budgets x%.2f (the calibration loop against the budgets' machine)" % _k)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wav="):
			_wav_dir = a.substr(6)
	EngineAudio.ensure_buses()
	var e := EngineAudio.new()
	root.add_child(e)
	await process_frame   # (the root joins the tree after _initialize: then e's _ready builds its bus, players, tables)
	e.set_process(false)   # (synth is driven by hand here...)
	e._guard_stop()        # (...and nothing else makes any: the guard thread is tried on its own, in _hitch)
	e._rng.seed = 12345
	var feats := {}
	var costs := []
	print("== each car")
	for c in Data.CARS:
		var v := EngineAudio.new()._voice(c.engine)
		e.set_car(c)
		e._audible = true
		e.quiet = false
		e._live = true
		if String(v.layout) == "ev":
			_electric(e, c)
			continue
		var f := _car(e, c, v)
		feats[c.id] = f
		costs.append(f.cost)
	print("== the drift tune's drivetrain on the limiter")
	_drift_limiter(e)
	print("== the loops")
	_turbo_loops(e)
	_loop_tails(e)
	_loop_wraps(e)
	print("== every car apart from the others")
	_apart(feats)
	print("== what it costs")
	costs.sort()
	var mean := 0.0
	for x in costs:
		mean += x
	mean /= maxf(1.0, costs.size())
	print("  synth at full load near the redline: %.2f ms per second of sound on average, %.2f the worst (once each; the budget is checked at the end)" % [mean, costs[-1]])
	var dus: float = _frame_us[0] / maxf(1.0, _frame_us[1])
	var aus: float = _frame_us[2] / maxf(1.0, _frame_us[3])
	print("  drive() %.1f us a frame, the players' update (_apply) %.1f us, on average over every car's drive (%d frames)" % [dus, aus, _frame_us[1]])
	check(dus + aus <= FRAME_US * _k, "drive and _apply %.1f us a frame within %.0f" % [dus + aus, FRAME_US * _k])
	_set_car_time(e)
	print("== the cockpit")
	_cockpit(e)
	print("== the rules")
	_rules(e)
	print("== a stalled frame (real time, through the mix)")
	await _hitch(e)
	print("== a car set before the node is in the tree")
	await _before_ready(e)
	print("== what the synth costs (the best of three for each car, last, so no other check sees the state it leaves)")
	_synth_cost(e)
	e.queue_free()
	print("%d checks, %d failed (%.1f s)" % [_checks, _fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if _fails > 0 else 0)


# --- one car --------------------------------------------------------------------------------------------------------

func _car(e: EngineAudio, c: Dictionary, v: Dictionary) -> Dictionary:
	var id := String(c.id)
	var lay := String(v.layout)
	var cyl := int(v.cyl)
	var fo := cyl / 2.0
	var red := float(v.redline)
	# the order spectrum at full load, a little over half the redline
	var r1 := red * 0.55
	var x := _render(e, r1, 1.0, 0.0, 2.0)
	var od := _heard(e, _orders(x, r1), r1)
	var dom := 0.5 * (1 + _argmax(od))
	var bank_ok := lay not in ["i3", "i4", "i5", "i6"]
	check(is_equal_approx(dom, fo) or (bank_ok and is_equal_approx(dom, fo / 2.0)),
		"%s: strongest order %.1f is the firing order %.1f%s" % [id, dom, fo, " (or the bank order)" if bank_ok else ""])
	var half := _ratio(od, func(o: float) -> bool: return fmod(o, 1.0) > 0.25, func(o: float) -> bool: return fmod(o, 1.0) < 0.25)
	var sub := _ratio(od, func(o: float) -> bool: return not is_zero_approx(fmod(o / fo + 1e-6, 1.0) - 1e-6), func(o: float) -> bool: return is_zero_approx(fmod(o / fo + 1e-6, 1.0) - 1e-6))
	match lay:
		"v8x":
			check(sub > -8.0 and half > -12.0, "%s: a crossplane V8 burbles (sub-firing %.1f dB > -8, half orders %.1f > -12)" % [id, sub, half])
		"v8f":
			check(sub < -12.0, "%s: a flat-plane V8 does not burble (sub-firing %.1f dB < -12)" % [id, sub])
		"i3", "i5":
			check(half > -3.0, "%s: an odd inline engine's half orders (%.1f dB > -3)" % [id, half])
		"i6", "v12":
			check(half < -18.0, "%s: a straight six or a V12 is smooth (half orders %.1f dB < -18)" % [id, half])
		_:
			check(half < 3.0 or lay == "b6", "%s: half orders %.1f dB" % [id, half])
	# resonances fixed in Hz: the harmonics' envelopes at 40 % and 80 % of the redline
	var ra := red * 0.4
	var rb := red * 0.8
	var fix := _fixedness(_render(e, ra, 1.0, 0.0, 1.2), ra, _render(e, rb, 1.0, 0.0, 1.2), rb, fo)
	check(fix > 0.0, "%s: the envelope stays put in Hz (fixedness %.2f > 0)" % [id, fix])
	# on and off the throttle at the same revs
	var r2 := red * 0.6
	var on := _render(e, r2, 1.0, 0.0, 1.0)
	var off := _render(e, r2, 0.0, 1.0, 1.0)
	var d_db := _db(on) - _db(off)
	var d_oct := log(_bright(on) / _bright(off)) / log(2.0)
	check(d_db > 5.0, "%s: on the throttle %.1f dB louder than the overrun (> 5)" % [id, d_db])
	check(d_oct > 0.15, "%s: on the throttle %.2f octave brighter than the overrun (> 0.15)" % [id, d_oct])
	# loud enough, not too loud, and nothing invalid
	var full := _render(e, red * 0.7, 1.0, 0.0, 1.0)
	var lv := _db(full)
	check(lv > LOUD_DB[0] and lv < LOUD_DB[1], "%s: full load at %.1f dBFS (in %s)" % [id, lv, str(LOUD_DB)])
	for buf in [x, on, off, full]:
		var bad := false
		var pk := 0.0
		for s in buf:
			if is_nan(s) or is_inf(s):
				bad = true
			pk = maxf(pk, absf(s))
		check(not bad and pk < 4.0, "%s: finite, peak %.2f under the bus limiter's reach" % [id, pk])
	# the limiter's cut at its rate
	_limiter(e, id, red)
	# the bus's resonances stay put too, and the overrun pops as the car should
	_bus_fixed(e, id, v)
	_pops(e, id, v)
	# a whole drive: no clicks
	_drive(e, c)
	if v.turbo is Array:
		_turbo(e, c, v.turbo)
	else:
		e._vol_s = 1.0
		e._apply([0.0, 1.0, red * 0.8, 1.0, 40.0, 0.0, 3])
		check(not (e._aux["whistle"] as AudioStreamPlayer).playing, "%s: no turbo, no whistle" % id)
	# the cost: full load near the redline
	e._rng.seed = 99
	var t := Time.get_ticks_usec()
	_render(e, red * 0.97, 1.0, 0.0, 1.0)
	var cost := (Time.get_ticks_usec() - t) / 1000.0
	var g := PackedFloat32Array()
	for b in EngineAudio.EQ_HZ.size():
		g.append(e._eq.get_band_gain_db(b))
	print("  %-11s %-4s order %4.1f  sub %6.1f  half %6.1f  fixed %5.2f  on/off %4.1f dB %4.2f oct  full %5.1f dBFS  synth %.1f ms/s" % [
		id, lay, dom, sub, half, fix, d_db, d_oct, lv, cost])
	return {"orders": od, "eq": g, "idle": log(float(v.idle) * fo / 60.0) / log(2.0), "red": log(red * fo / 60.0) / log(2.0),
		"loud": lv, "onoff": d_db, "bright": log(_bright(on)) / log(2.0), "cost": cost}


## n seconds of the pipes' sound (mono) at steady revs, load and overrun, after a moment to settle.
func _render(e: EngineAudio, rpm: float, load: float, decel: float, secs: float, heat := 0.0) -> PackedFloat32Array:
	e._rc = rpm
	e.rpm = rpm
	e._rpm_s = rpm
	e._hf = 1.0
	e._load = load
	e._decel = decel
	e._heat = heat
	e._boost = 0.0
	e._cut = false
	e._lim_on = false
	e._vol_s = 1.0
	e.synth(1024)
	var n := int(secs * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var k := 0
	while k < n:
		var m := mini(1024, n - k)
		var fr := e.synth(m)
		for i in m:
			out[k + i] = 0.5 * (fr[i].x + fr[i].y)
		k += m
	return out


## The orders as the Engine bus passes them on: the car's exhaust EQ (between its bands' centres, a straight line on
## the log-frequency scale) and the muffler's low-pass (12 dB an octave). (The pipe's echo is left out.)
func _heard(e: EngineAudio, od: PackedFloat32Array, rpm: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var fc: float = e._lp.cutoff_hz
	for k in od.size():
		var hz := 0.5 * (k + 1) * rpm / 60.0
		out.append(od[k] + _eq_db(e, hz) - 10.0 * log(1.0 + pow(hz / fc, 4.0)) / log(10.0))
	return out


func _eq_db(e: EngineAudio, hz: float) -> float:
	var bands := EngineAudio.EQ_HZ
	if hz <= bands[0]:
		return e._eq.get_band_gain_db(0)
	for b in range(1, bands.size()):
		if hz <= bands[b]:
			var t := log(hz / bands[b - 1]) / log(bands[b] / bands[b - 1])
			return lerpf(e._eq.get_band_gain_db(b - 1), e._eq.get_band_gain_db(b), t)
	return e._eq.get_band_gain_db(bands.size() - 1)


## Power at the half orders 0.5 .. 12 (dB), over a whole number of engine cycles, Hann-windowed.
func _orders(x: PackedFloat32Array, rpm: float) -> PackedFloat32Array:
	var cyc := 120.0 / rpm * RATE
	var n := int(floor(x.size() / cyc) * cyc)
	var y := _hann(x, n)
	var out := PackedFloat32Array()
	for k in 24:
		out.append(_goertzel_db(y, 0.5 * (k + 1) * rpm / 60.0))
	return out


func _hann(x: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var y := PackedFloat32Array()
	y.resize(n)
	for i in n:
		y[i] = x[i] * (0.5 - 0.5 * cos(TAU * i / n))
	return y


func _goertzel_db(y: PackedFloat32Array, hz: float) -> float:
	var c := 2.0 * cos(TAU * hz / RATE)
	var s1 := 0.0
	var s2 := 0.0
	for v in y:
		var s0 := v + c * s1 - s2
		s2 = s1
		s1 = s0
	return 10.0 * log(maxf(s1 * s1 + s2 * s2 - c * s1 * s2, 1e-20)) / log(10.0)


func _argmax(a: PackedFloat32Array) -> int:
	var b := 0
	for i in a.size():
		if a[i] > a[b]:
			b = i
	return b


## Energy at the orders `num` picks against those `den` picks (dB).
func _ratio(od: PackedFloat32Array, num: Callable, den: Callable) -> float:
	var a := 0.0
	var b := 0.0
	for k in od.size():
		var o := 0.5 * (k + 1)
		var p := pow(10.0, od[k] / 10.0)
		if num.call(o):
			a += p
		elif den.call(o):
			b += p
	return 10.0 * log(maxf(a, 1e-30) / maxf(b, 1e-30)) / log(10.0)


## Fixedness as the harness analyzer has it: the harmonics' envelopes (dB, a straight line taken off) at two revs,
## compared on the same Hz and on the same orders; > 0 when they match better on the Hz.
func _fixedness(xa: PackedFloat32Array, ra: float, xb: PackedFloat32Array, rb: float, fo: float) -> float:
	var ea := _harmonics(xa, ra, fo)
	var eb := _harmonics(xb, rb, fo)
	var lo := maxf(ea[0][0], eb[0][0])
	var hi := minf(ea[0][-1], eb[0][-1])
	var c_hz := _env_corr(ea, eb, lo, hi, 0.0, 0.0)
	var sa := log(ra / 60.0) / log(2.0)
	var sb := log(rb / 60.0) / log(2.0)
	var lo2 := maxf(ea[0][0] - sa, eb[0][0] - sb)
	var hi2 := minf(ea[0][-1] - sa, eb[0][-1] - sb)
	var c_or := _env_corr(ea, eb, lo2, hi2, sa, sb)
	return c_hz - c_or


## The firing harmonics' levels up to 6 kHz: [log2 Hz], [dB].
func _harmonics(x: PackedFloat32Array, rpm: float, fo: float) -> Array:
	var cyc := 120.0 / rpm * RATE
	var y := _hann(x, int(floor(x.size() / cyc) * cyc))
	var lf := []
	var db := []
	var k := 1
	while k * fo * rpm / 60.0 < 6000.0:
		var hz := k * fo * rpm / 60.0
		lf.append(log(hz) / log(2.0))
		db.append(_goertzel_db(y, hz))
		k += 1
	return [lf, db]


func _env_corr(ea: Array, eb: Array, lo: float, hi: float, sa: float, sb: float) -> float:
	if hi - lo < 0.5:
		return 0.0
	var xs := []
	var ya := []
	var yb := []
	for i in 48:
		var u := lo + (hi - lo) * i / 47.0
		xs.append(u)
		ya.append(_interp(ea, u + sa))
		yb.append(_interp(eb, u + sb))
	return _corr(_detrend(xs, ya), _detrend(xs, yb))


func _interp(e: Array, u: float) -> float:
	var lf: Array = e[0]
	var db: Array = e[1]
	if u <= lf[0]:
		return db[0]
	for i in range(1, lf.size()):
		if u <= lf[i]:
			var t := (u - float(lf[i - 1])) / (float(lf[i]) - float(lf[i - 1]))
			return lerpf(db[i - 1], db[i], t)
	return db[-1]


func _detrend(xs: Array, ys: Array) -> Array:
	var n := xs.size()
	var mx := 0.0
	var my := 0.0
	for i in n:
		mx += xs[i]
		my += ys[i]
	mx /= n
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	for i in n:
		sxy += (xs[i] - mx) * (ys[i] - my)
		sxx += (xs[i] - mx) * (xs[i] - mx)
	var b := sxy / maxf(sxx, 1e-12)
	var out := []
	for i in n:
		out.append(ys[i] - my - b * (xs[i] - mx))
	return out


func _corr(a: Array, b: Array) -> float:
	var sab := 0.0
	var saa := 0.0
	var sbb := 0.0
	for i in a.size():
		sab += a[i] * b[i]
		saa += a[i] * a[i]
		sbb += b[i] * b[i]
	return sab / sqrt(maxf(saa * sbb, 1e-20))


func _db(x: PackedFloat32Array) -> float:
	var s := 0.0
	for v in x:
		s += v * v
	return 10.0 * log(maxf(s / x.size(), 1e-20)) / log(10.0)


## The RMS frequency (Hz): how bright the sound is, from its slope against its level.
func _bright(x: PackedFloat32Array) -> float:
	var s := 0.0
	var d := 0.0
	for i in range(1, x.size()):
		s += x[i] * x[i]
		d += (x[i] - x[i - 1]) * (x[i] - x[i - 1])
	return sqrt(d / maxf(s, 1e-20)) * RATE / TAU


## The drift tune drives the engine by its drivetrain (drive_revs): held on the limiter, the drivetrain's revs bounce off
## it (on the limiter a few frames, then just under it a few more). The sound must stay on its limiter through that
## bounce (its own cut at its own steady rate, not on and off at the frame rate) with its revs held at the redline, and
## come off it soon after a lift.
func _drift_limiter(e: EngineAudio) -> void:
	var c: Dictionary = {}
	for row in Data.CARS:
		if String(EngineAudio.new()._voice(row.engine).layout) != "ev":
			c = row
			break
	e.set_car(c)
	e._live = true
	var red := e.redline
	var dt := 1.0 / 60.0
	var on := 0
	var frames := 0
	var rc_min := 1.0e9
	var rpm_max := 0.0
	for i in 150:
		var hit := i % 6 < 3   # (the drivetrain: on its limiter 3 frames, then 5% under the redline 3 frames)
		e.drive_revs(25.0, red if hit else red * 0.95, 3, 1.0, hit, true, dt)
		if i >= 30:   # (after the change into third that the first frame makes)
			frames += 1
			on += 1 if e._lim_on else 0
			rc_min = minf(rc_min, e._rc)
			rpm_max = maxf(rpm_max, e.rpm)
	var off_t := -1.0
	for i in 30:
		e.drive_revs(24.0, red * (0.9 - 0.01 * i), 3, 0.0, false, true, dt)
		if not e._lim_on and off_t < 0.0:
			off_t = float(i + 1) * dt
	print("  %s: on its limiter in %d of %d frames of the drivetrain's bounce, revs held at %.1f%% of the redline or more (at most %.1f%%); off it %.2f s after a lift" % [c.id, on, frames, rc_min / red * 100.0, rpm_max / red * 100.0, off_t])
	check(on == frames and rc_min >= red * 0.93 and rpm_max <= red * 1.001, "%s: held on the limiter by the drivetrain, the sound stays on its own limiter through the bounce, its revs at the redline" % c.id)
	check(off_t > 0.0 and off_t <= 0.2, "%s: and comes off it within 0.2 s of a lift" % c.id)


## On the limiter: the sound's 5 ms level rises and falls at the limiter's rate, and that rhythm is most of its
## movement (the analyzer's depth: the strongest line 3-40 Hz of the level's spectrum against its mean deviation).
func _limiter(e: EngineAudio, id: String, red: float) -> void:
	_render(e, red, 1.0, 0.0, 0.05)
	e._lim_on = true
	var w := int(0.005 * RATE)
	var env := PackedFloat32Array()
	while env.size() < 800:
		var fr := e.synth(w)
		var acc := 0.0
		for v in fr:
			acc += 0.25 * (v.x + v.y) * (v.x + v.y)
		env.append(sqrt(acc / w))
	e._lim_on = false
	var lim: Array = e._limiter()
	var want := 1.0 / float(lim[0])
	var n := env.size()
	var mean := 0.0
	for v in env:
		mean += v
	mean /= n
	var dev := 0.0
	for i in n:
		dev += absf(env[i] - mean)
		env[i] = (env[i] - mean) * (0.5 - 0.5 * cos(TAU * i / (n - 1)))
	var best := 0.0
	var best_hz := 0.0
	for k in range(1, n / 2):
		var hz := k / (n * 0.005)
		if hz <= 3.0 or hz >= 40.0:
			continue
		var re := 0.0
		var im := 0.0
		for i in n:
			re += env[i] * cos(TAU * k * i / n)
			im += env[i] * sin(TAU * k * i / n)
		var a := sqrt(re * re + im * im)
		if a > best:
			best = a
			best_hz = hz
	var depth := best * 2.0 / maxf(dev, 1e-12)
	check(absf(best_hz - want) <= 1.0, "%s: the limiter cuts at %.1f Hz (its %.1f)" % [id, best_hz, want])
	check(depth >= 0.3, "%s: the limiter's cut regular, %.2f deep (>= 0.3)" % [id, depth])


## A whole drive, as the game drives it (a frame at a time, the sound made as it is heard): no clicks anywhere.
func _drive(e: EngineAudio, c: Dictionary) -> void:
	var top := float(c.top)
	var dt := 1.0 / 60.0
	var per := int(RATE / 60.0)
	var x := PackedFloat32Array()
	var rpms := PackedFloat32Array()
	e.set_car(c)
	e._vol_s = 1.0
	var v := 0.0
	var plan := [[1.2, "idle"], [9.0, "pull"], [1.5, "limiter"], [3.0, "lift"], [3.0, "brake"], [1.5, "cruise"], [0.5, "switch"], [1.5, "pull"]]
	for p in plan:
		var t := 0.0
		if p[1] == "switch":
			e.set_car(c)   # (a garage switch mid-drive: the sound must start again cleanly)
		while t < float(p[0]):
			var gas: bool = p[1] in ["pull", "limiter", "cruise"]
			var brake: bool = p[1] == "brake"
			match p[1]:
				"pull":
					v = minf(v + top * 0.12 * dt, top)
				"limiter":
					v = top * 1.1 / 6.0 * 1.0   # (first gear's top and more: held on the limiter in first)
				"lift":
					v = maxf(v - top * 0.03 * dt, 0.0)
				"brake":
					v = maxf(v - top * 0.25 * dt, 2.0)
			if p[1] == "limiter":
				e.gear = 1
			var t0 := Time.get_ticks_usec()
			e.drive(v, top, gas, brake, true, dt)
			_frame_us[0] += Time.get_ticks_usec() - t0
			_frame_us[1] += 1
			if _frame_us[1] % 20 == 0:
				# (as _process does each frame, from the snapshot heard now; on every 20th frame only: each call queues the
				# players' new volumes for the mix, and with no real frames between them here they would pile up)
				t0 = Time.get_ticks_usec()
				e._apply(e._snaps[-1])
				_frame_us[2] += Time.get_ticks_usec() - t0
				_frame_us[3] += 1
			var fr := e.synth(per)
			for f in fr:
				x.append(0.5 * (f.x + f.y))
				rpms.append(e._rc)
			t += dt
	var clicks := _clicks(x, rpms)
	if _wav_dir != "":
		var w := AudioStreamWAV.new()
		var pcm := PackedByteArray()
		pcm.resize(x.size() * 2)
		for i in x.size():
			pcm.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32767.0))
		w.data = pcm
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = int(RATE)
		w.save_to_wav(_wav_dir.path_join("%s.wav" % c.id))
	check(clicks.is_empty(), "%s: no clicks through a whole drive (%s)" % [c.id, str(clicks.slice(0, 5))])


## Clicks as the harness's analyzer finds them: a second difference 8x the RMS of the 20 ms around it, above the
## 99.9th percentile, and 4x the most the same crank angle has a cycle before and after; and, as the verifier's analyzer
## has it, 4x the most anywhere else in the 60 ms either side. Returns their times (s).
func _clicks(x: PackedFloat32Array, rpms: PackedFloat32Array) -> Array:
	var n := x.size()
	var a := PackedFloat32Array()
	a.resize(n)
	for i in range(2, n):
		a[i] = absf(x[i] - 2.0 * x[i - 1] + x[i - 2])
	var sorted := a.duplicate()
	sorted.sort()
	var thr := sorted[int(0.999 * (n - 1))]
	var half := int(0.01 * RATE)
	var sq := PackedFloat64Array()
	sq.resize(n + 1)
	for i in n:
		sq[i + 1] = sq[i] + a[i] * a[i]
	var out := []
	var last := -1.0
	var wide := int(0.06 * RATE)
	var gap := int(0.001 * RATE)
	for i in n:
		if a[i] <= thr:
			continue
		var i0 := maxi(0, i - half)
		var i1 := mini(n, i + half)
		var loc := sqrt((sq[i1] - sq[i0]) / (i1 - i0)) + 1e-9
		if a[i] <= 8.0 * loc:
			continue
		var cyc := int(120.0 / maxf(rpms[i], 200.0) * RATE)
		var nb := 0.0
		for s in [-cyc, cyc]:
			for j in range(i + s - 11, i + s + 12):
				if j >= 0 and j < n:
					nb = maxf(nb, a[j])
		if a[i] <= 4.0 * nb:
			continue
		# (and 4 times anything else in the 60 ms around it, as the verifier's analyzer has it: a firing as the throttle
		# opens, the revs climbing fast, can miss its neighbour a cycle on and pass the test above)
		var near := 0.0
		for j in range(maxi(0, i - wide), mini(n, i + wide)):
			if absi(j - i) > gap:
				near = maxf(near, a[j])
		if a[i] <= 4.0 * near:
			continue
		var t := i / RATE
		if t - last > 0.005:
			out.append(snappedf(t, 0.001))
		last = t
	return out


## A turbo: full throttle in third from low revs: the boost comes after its lag; then the throttle shuts on boost and
## the lift-off sound is queued (the right one: a blow-off valve's, or the flutter).
func _turbo(e: EngineAudio, c: Dictionary, turbo: Array) -> void:
	var top := float(c.top)
	e.set_car(c)
	e._audible = true
	var dt := 1.0 / 60.0
	var v := top * 0.25
	var b_early := 0.0
	var t := 0.0
	while t < 3.0:
		e.drive(v, top, true, false, true, dt)
		v = minf(v + top * 0.03 * dt, top)
		t += dt
		if t < 0.15 + dt and t >= 0.15:
			b_early = e._boost
	var b_late := e._boost
	check(b_late > 0.5 and b_early < 0.6 * b_late, "%s: the turbo spools (boost %.2f after 0.15 s, %.2f after 3 s)" % [c.id, b_early, b_late])
	# (the aux players as _process would set them from the last moment of the drive, heard at full volume)
	var vs := e._vol_s
	e._vol_s = 1.0
	e._apply(e._snaps[-1])
	e._vol_s = vs
	var hp := (e._aux["hiss"] as AudioStreamPlayer).pitch_scale
	check(hp > 0.95 and hp <= 1.1 + 1e-4, "%s: the turbo's air played at most 1.1 times up on boost (%.2f)" % [c.id, hp])
	# the whistle heard on boost, near its level, at a pitch between the car's low and high whistle, rising with the boost
	var wp: AudioStreamPlayer = e._aux["whistle"]
	var hz := wp.pitch_scale * 1000.0
	check(wp.playing and wp.volume_db > linear_to_db(float(turbo[4])) - 6.0,
		"%s: the whistle heard on boost (%.1f dB, its level %.1f)" % [c.id, wp.volume_db if wp.playing else -99.0, linear_to_db(float(turbo[4]))])
	check(hz > float(turbo[2]) * 0.98 and hz < float(turbo[3]) * 1.02, "%s: the whistle at %.0f Hz (%s to %s)" % [c.id, hz, turbo[2], turbo[3]])
	var s_lo: Array = e._snaps[-1].duplicate()
	s_lo[3] = 0.3
	e._vol_s = 1.0
	e._apply(s_lo)
	check(wp.pitch_scale * 1000.0 < hz - 50.0, "%s: the whistle rises with the boost (%.0f Hz at 0.3, %.0f on boost)" % [c.id, wp.pitch_scale * 1000.0, hz])
	e._vol_s = vs
	e._due.clear()
	for i in 20:
		e.drive(v, top, false, false, true, dt)
	var kind := String(turbo[5]) if turbo.size() > 5 else "bov"
	var got := ""
	for d in e._due:
		got = String(d[1])
	check(got == ("flutter" if kind == "flutter" else "blowoff"), "%s: the throttle shut on boost makes its %s (got '%s')" % [c.id, kind, got])
	e._due.clear()


## The loops the players play: every one loops without a step or a kink at its seam (the seam's second difference no
## bigger than any other sample's: a whistle's tones each a whole number of Hz, the noise's ends blended), the noise
## loops a few seconds long and none the same length (so on a long straight no pattern in the noise repeats). One
## whistle per turbo (two or four beat against each other), and the compressor's air a whoosh, darker than the
## electric car's inverter hiss (and played at most 1.1 times up, so hardly any of it reaches above 11 kHz). Each car
## gets its own.
func _turbo_loops(e: EngineAudio) -> void:
	var lp: Dictionary = EngineAudio._loops
	for k in ["sine", "whistle2", "whistle4", "hiss", "wind", "road", "ehiss"]:
		var x := _pcm(lp[k])
		var n := x.size()
		var d2 := 0.0
		for i in range(2, n):
			d2 = maxf(d2, absf(x[i] - 2.0 * x[i - 1] + x[i - 2]))
		var seam := maxf(absf(x[0] - 2.0 * x[n - 1] + x[n - 2]), absf(x[1] - 2.0 * x[0] + x[n - 1]))
		check(seam <= d2 * 1.01 + 2.0 / 30000.0, "%s: loops without a step or a kink (the seam's second difference %.4f, the most elsewhere %.4f)" % [k, seam, d2])
	_noise_seams(e)
	var lens := []
	for k in ["hiss", "wind", "road"]:
		var s := (lp[k] as AudioStreamWAV).get_length()
		check(s >= 2.0 and s not in lens, "%s: a noise loop %.2f s long (2 s or more, its own length)" % [k, s])
		lens.append(s)
	for k in ["whistle2", "whistle4"]:
		check(_pcm(lp[k]).size() == int(RATE), "%s: a second of tones" % k)
	var bh := _bright(_pcm(lp["hiss"]))
	var be := _bright(_pcm(lp["ehiss"]))
	print("  the turbo's air %.0f Hz bright (RMS frequency), the electric car's hiss %.0f" % [bh, be])
	check(bh < 0.85 * be, "the turbo's air darker than the inverter hiss (%.0f against %.0f Hz)" % [bh, be])
	var wrong := []
	for c in Data.CARS:
		e.set_car(c)
		var tb = c.engine.get("turbo", 0)
		var nt := int(tb[0]) if tb is Array else 1
		var ev := String(c.engine.get("layout", "")) == "ev"
		if (e._aux["whistle"] as AudioStreamPlayer).stream != lp[{2: "whistle2", 4: "whistle4"}.get(nt, "sine")] \
				or (e._aux["hiss"] as AudioStreamPlayer).stream != lp["ehiss" if ev else "hiss"]:
			wrong.append(c.id)
	check(wrong.is_empty(), "every car's whistle has its turbos' tones and its own hiss (wrong: %s)" % [wrong])


## A noise loop's ends are blended: its first sample is the one its noise would have gone on to after its last, so
## the seam is as smooth as the noise anywhere (a step there would be heard in the wind's and the road's darker noise,
## and every 2 to 4 s). A 0.3 s loop against a 0.6 s one from the same seed: past the blend they are the same noise
## (to a scale), and the short one starts where the long one goes on at 0.3 s.
func _noise_seams(e: EngineAudio) -> void:
	for p in [["hiss", 0.8, 0.18, 3], ["wind", 0.35, 0.05, 2], ["road", 0.5, 0.06, 2], ["ehiss", 0.9, 0.18, 2]]:
		var r1 := RandomNumberGenerator.new()
		r1.seed = 5
		var r2 := RandomNumberGenerator.new()
		r2.seed = 5
		var a := _pcm(e._loop_noise(r1, p[1], p[2], p[3], 0.3))
		var b := _pcm(e._loop_noise(r2, p[1], p[2], p[3], 0.6))
		var n := a.size()
		var ab := 0.0
		var bb := 0.0
		for i in range(n / 2, n):
			ab += a[i] * b[i]
			bb += b[i] * b[i]
		var g := ab / bb
		var same := 0.0
		for i in range(n / 2, n):
			same = maxf(same, absf(a[i] - g * b[i]))
		var off := maxf(absf(a[0] - g * b[n]), absf(a[1] - g * b[n + 1]))
		check(same < 1e-3 and off < 2e-3, "%s's noise: the loop's start goes on from its end (off by %.4f; %.4f rms)"
				% [p[0], off, sqrt(bb / (n - n / 2))])


## Every looping sound: the tyres' two and the shared loops (whistles, turbo air, wind, road, inverter hiss).
func _all_loops(e: EngineAudio) -> Dictionary:
	var ws := {"squeal": e._squeal.stream, "scrub": e._scrub.stream}
	for k in EngineAudio._loops:
		ws[k] = EngineAudio._loops[k]
	return ws


## Every forward loop stores one frame after its last (its first again), and that is all its data: Godot's mixer plays
## the frame AT loop_end as the one after the loop's last, and since 4.5 it keeps nothing after the data (4.3 kept
## zeros there: a one-sample dip at each wrap), so with loop_end at the data's end every wrap read 2 bytes past the
## block: a click, and on Android, for the tyre squeal's 108,800 bytes and the scrub's 176,400, a guard page that closed
## the game in the first drift (see EngineAudio._wav). And no one-shot loops: a loop made without _wav's `loop` would
## not hold that frame.
func _loop_tails(e: EngineAudio) -> void:
	var ws := _all_loops(e)
	var bad := []
	for k in ws:
		var w := ws[k] as AudioStreamWAV
		if w == null or w.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			bad.append("%s (not a forward loop)" % k)
			continue
		var frames := w.data.size() / 2
		if w.format != AudioStreamWAV.FORMAT_16_BITS or w.stereo or w.loop_begin != 0 or frames != w.loop_end + 1 \
				or w.data.decode_s16(w.loop_end * 2) != w.data.decode_s16(0):
			bad.append("%s (%d frames, loop %d..%d)" % [k, frames, w.loop_begin, w.loop_end])
	check(ws.size() >= 9 and bad.is_empty(), "the %d loops each hold the frame the mixer reads at loop_end, their first again (wrong: %s)" % [ws.size(), bad])
	var loops := []
	for k in e._sfx:
		var w := e._sfx[k] as AudioStreamWAV
		if w == null or w.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			loops.append(k)
	check(e._sfx.size() >= 10 and loops.is_empty(), "the %d one-shots do not loop (looping: %s)" % [e._sfx.size(), loops])


## What Godot's own mixer plays across each loop's wrap (AudioStreamPlayback.mix_audio at pitch 1.13, from 0.05 s before
## the loop's end, or from its start if it is shorter), against the same stretch of the loop's frames laid end to end in
## a stream that does not loop: the same, to the sample. _loop_tails checks what the loops hold; this checks what the
## engine makes of it, so a Godot that plays a wrap any other way (a frame doubled, skipped or stray) fails here.
func _loop_wraps(e: EngineAudio) -> void:
	const PITCH := 1.13
	const CHUNKS := 16
	const CHUNK := 512
	var ws := _all_loops(e)
	var bad := []
	for k in ws:
		var w := ws[k] as AudioStreamWAV
		var n := w.loop_end
		var a0 := maxi(0, n - int(0.05 * w.mix_rate))   # the first frame played
		var read := CHUNKS * CHUNK * PITCH * w.mix_rate / AudioServer.get_mix_rate()   # (the frames the mix reads...)
		var span := int(read) + CHUNK   # (...and the resampler's own few, and a margin: the copy must not run out)
		var b := PackedByteArray()
		b.resize(span * 2)
		for j in span:
			b.encode_s16(j * 2, w.data.decode_s16(((a0 + j) % n) * 2))
		var t := AudioStreamWAV.new()
		t.format = AudioStreamWAV.FORMAT_16_BITS
		t.mix_rate = w.mix_rate
		t.stereo = false
		t.data = b
		var pa := w.instantiate_playback()
		var pt := t.instantiate_playback()
		pa.start((a0 + 0.5) / w.mix_rate)   # (the half frame: the start lands on frame a0, whatever the rounding)
		pt.start(0.5 / w.mix_rate)
		var d := 0.0
		for c in CHUNKS:
			var x := pa.mix_audio(PITCH, CHUNK)
			var y := pt.mix_audio(PITCH, CHUNK)
			if x.size() != CHUNK or y.size() != CHUNK:
				d = INF
				break
			for i in CHUNK:
				d = maxf(d, absf(x[i].x - y[i].x))
		var wraps := int((a0 + read) / n)
		if d > 0.0 or wraps < 1 or not pt.is_playing():
			bad.append("%s (off by %.4f, %d wraps)" % [k, d, wraps])
	check(ws.size() >= 9 and bad.is_empty(), "the %d loops wrap through the mixer exactly as their frames laid end to end, at pitch 1.13 (wrong: %s)" % [ws.size(), bad])


## A looping sound's samples (16-bit mono, as EngineAudio makes them): the loop's own, without the frame stored
## after it for the mixer (see _loop_tails).
func _pcm(w: AudioStreamWAV) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(w.loop_end if w.loop_mode != AudioStreamWAV.LOOP_DISABLED else w.data.size() / 2)
	for i in x.size():
		x[i] = w.data.decode_s16(i * 2) / 30000.0
	return x


## The electric car: no firings, silence from synth, a whine that follows the road speed.
func _electric(e: EngineAudio, c: Dictionary) -> void:
	check(e._slot_ang.is_empty(), "%s: no firings" % c.id)
	var x := _render(e, 3000.0, 1.0, 0.0, 0.3)
	var pk := 0.0
	for s in x:
		pk = maxf(pk, absf(s))
	check(pk == 0.0, "%s: synth is silent (the motors' whine is the aux players')" % c.id)
	for i in 30:
		e.drive(float(c.top) * 0.5, float(c.top), true, false, true, 1.0 / 60.0)
	check(e.rpm > 1000.0 and e.gear == 1, "%s: the motor turns with the road speed (%.0f rpm), one gear" % [c.id, e.rpm])
	# the motor's whine: heard, at 16 times the shaft's speed, following it (twice the speed, twice the pitch)
	var w1: AudioStreamPlayer = e._aux["ev1"]
	e._vol_s = 1.0
	e._apply(e._snaps[-1])
	var f_half := w1.pitch_scale * 1000.0
	var want := 16.0 * float(e._snaps[-1][2]) / 60.0
	var db_half := w1.volume_db if w1.playing else -99.0
	check(w1.playing and db_half > -40.0 and absf(f_half / want - 1.0) < 0.005,
		"%s: the motor's whine heard (%.1f dB) at 16 times the shaft (%.0f Hz, want %.0f)" % [c.id, db_half, f_half, want])
	for i in 60:
		e.drive(float(c.top), float(c.top), true, false, true, 1.0 / 60.0)
	e._apply(e._snaps[-1])
	var f_full := w1.pitch_scale * 1000.0
	check(absf(f_full / f_half - 2.0) < 0.1, "%s: the whine follows the speed (%.0f Hz at half speed, %.0f at full)" % [c.id, f_half, f_full])
	# switched to from another car: its whine starts at its own revs, never the last car's (their snapshots are gone)
	var other: Dictionary = Data.CARS[0]
	e.set_car(other)
	for i in 30:
		e.drive(float(other.top) * 0.7, float(other.top), true, false, true, 1.0 / 60.0)
	e.set_car(c)
	e.drive(float(c.top) * 0.25, float(c.top), true, false, true, 1.0 / 60.0)
	e._vol_s = 1.0
	e._apply(e._snap_at(Time.get_ticks_usec() / 1e6 - EngineAudio.QUEUE))
	var f_sw := w1.pitch_scale * 1000.0
	check(absf(f_sw - 16.0 * e._rc / 60.0) < 1.0, "%s: after a switch the whine is at its own revs (%.0f Hz, want %.0f)" % [c.id, f_sw, 16.0 * e._rc / 60.0])
	print("  %-11s ev   no firings, motor at %.0f rpm at half speed, whine %.0f Hz (%.1f dB), %.0f at full speed" % [c.id, e.rpm, f_half, db_half, f_full])


func _eq_gains(e: EngineAudio) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	for b in EngineAudio.EQ_HZ.size():
		g.append(e._eq.get_band_gain_db(b))
	return g


## The Engine bus's EQ (the exhaust's and the body's resonances) as _apply leaves it each frame: the same at any revs and
## load, outside; only a variable cam's intake band steps up, above its rpm, by its step (more with the load).
func _bus_fixed(e: EngineAudio, id: String, v: Dictionary) -> void:
	var red := float(v.redline)
	var ref := PackedFloat32Array()
	var moved := []
	var cam := int(v.cam)
	var cb: int = e._cam_band
	for st in [[0.3, 0.0], [0.3, 1.0], [0.9, 0.0], [0.9, 1.0], [0.6, 0.5], [0.45, 1.0]]:
		e._apply([0.0, st[1], red * st[0], 0.0, 30.0, 0.0, 3])
		var g := _eq_gains(e)
		if ref.is_empty():
			ref = g
		for b in g.size():
			var up := 0.0
			if b == cb and cam > 0 and red * float(st[0]) > cam:
				up = float(v.cam_db) * (0.3 + 0.7 * float(st[1]))
			if absf(g[b] - ref[b] - up) > 0.01:
				moved.append("%.0f Hz at %.0f%% of the redline, load %.1f: %+.1f dB" % [EngineAudio.EQ_HZ[b], 100.0 * float(st[0]), st[1], g[b] - ref[b]])
	check(moved.is_empty(), "%s: the bus's resonances stay put with the revs and the load (moved: %s)" % [id, str(moved.slice(0, 3))])
	if cam > 0:
		check(cb >= 0 and absf(EngineAudio.EQ_HZ[cb] / float(v.cam_hz) - 1.0) < 0.2, "%s: the cam's intake band at %s Hz" % [id, v.cam_hz])


## The overrun with a hot exhaust: a car with pops pops at about its rate (pops a second, at full heat and the revs'
## share), each one a bang well over the overrun's own pulses; a car without any never does.
func _pops(e: EngineAudio, id: String, v: Dictionary) -> void:
	var red := float(v.redline)
	var pops := float(v.pops)
	e._rng.seed = 321
	var cold := _render(e, red * 0.6, 0.0, 1.0, 1.0, 0.0)
	e._bark = 0.0
	var n0: int = e._npop
	var secs := 4.0
	var hot := _render(e, red * 0.6, 0.0, 1.0, secs, 1.0)
	var got: int = e._npop - n0
	var want := pops * (0.4 + 0.6 * 0.6) * secs
	var pk_c := 0.0
	for s in cold:
		pk_c = maxf(pk_c, absf(s))
	var pk_h := 0.0
	for s in hot:
		pk_h = maxf(pk_h, absf(s))
	if pops <= 0.0:
		check(got == 0, "%s: no pops on the overrun (got %d)" % [id, got])
	elif want >= 2.0:
		check(got >= int(want * 0.4) and got <= int(ceil(want * 2.0)), "%s: %d pops in %.0f s of a hot overrun (about %.1f)" % [id, got, secs, want])
		check(pk_h > 2.0 * pk_c, "%s: a pop is a bang over the overrun (peak %.3f against %.3f)" % [id, pk_h, pk_c])
	e._heat = 0.0


## The cockpit view: eased in over CAB_S (a few frames, no step on any band), then the cabin's gains on top of the car's,
## the low-pass down to LP_CAB of the muffler; and out again to the car's own. No effect on the bus is switched on or
## off (that clicks).
func _cockpit(e: EngineAudio) -> void:
	var bus := AudioServer.get_bus_index("Engine")
	var on := []
	for i in AudioServer.get_bus_effect_count(bus):
		on.append(AudioServer.is_bus_effect_enabled(bus, i))
	var same := true   # every effect as it was, at every step in and out
	for c in [Data.CARS[6], Data.CARS[0]]:
		e.set_car(c)
		e._audible = true
		e.set_interior(false)
		e._ease_cabin(1.0)
		var out := _eq_gains(e)
		var lp_out: float = e._lp.cutoff_hz
		e.set_interior(true)
		same = same and _fx_as(bus, on)
		var frames := 0
		var big := 0.0
		var prev := out
		while e._cab < 1.0 and frames < 100:
			e._ease_cabin(1.0 / 60.0)
			same = same and _fx_as(bus, on)
			var g := _eq_gains(e)
			for b in g.size():
				big = maxf(big, absf(g[b] - prev[b]))
			prev = g
			frames += 1
		var inside := _eq_gains(e)
		var off := 0.0
		for b in inside.size():
			off = maxf(off, absf(inside[b] - out[b] - e._cab_eq[b]))
		check(frames >= 6 and big <= 4.0, "%s: into the cockpit over %d frames, no band stepping more than %.1f dB a frame" % [c.id, frames, big])
		check(off < 0.01 and e._cab_eq[0] > -2.0 and e._cab_eq[19] < -20.0, "%s: in the cockpit the cabin's gains on top of the car's (off by %.3f dB)" % [c.id, off])
		check(absf(e._lp.cutoff_hz / lp_out - EngineAudio.LP_CAB / EngineAudio.LP_OUT) < 0.01 and EngineAudio.LP_CAB < 0.5 * EngineAudio.LP_OUT,
				"%s: the low-pass at %.2f of the muffler inside (%.0f Hz, outside %.0f)" % [c.id, EngineAudio.LP_CAB, e._lp.cutoff_hz, lp_out])
		e.set_interior(false)
		same = same and _fx_as(bus, on)
		for i in 30:
			e._ease_cabin(1.0 / 60.0)
			same = same and _fx_as(bus, on)
		var back := _eq_gains(e)
		var diff := 0.0
		for b in back.size():
			diff = maxf(diff, absf(back[b] - out[b]))
		check(diff < 0.01 and absf(e._lp.cutoff_hz - lp_out) < 1.0, "%s: out of the cockpit, the car's own sound again" % c.id)
	check(same, "the cockpit switches no effect on the Engine bus on or off, at any step in or out")


## Whether the bus has the effects `on` lists, each enabled as it says.
func _fx_as(bus: int, on: Array) -> bool:
	if AudioServer.get_bus_effect_count(bus) != on.size():
		return false
	for i in on.size():
		if AudioServer.is_bus_effect_enabled(bus, i) != on[i]:
			return false
	return true


## The game's frame stalls (a shader compiling, a load on a phone) while the engine is heard: the guard thread keeps the
## queue topped up, so the mix never runs dry (Godot counts an underrun as a skip) and the engine does not cut out. With
## the sound off it makes nothing. A stall past GUARD_MAX: the engine dies away, and comes back when the game does.
func _hitch(e: EngineAudio) -> void:
	var c: Dictionary = Data.CARS[6]
	var top := float(c.top)
	var fps := Engine.max_fps
	Engine.max_fps = 60
	EngineAudio.set_volumes(1.0, 1.0)
	e.set_enabled(true)
	e.set_car(c)
	e.quiet = false
	_drained(e)
	e.set_process(true)
	e._guard_start()
	var v := top * 0.3
	for i in 60:
		e.drive(v, top, true, false, true, 1.0 / 60.0)
		await process_frame
	var sk := e._pb.get_skips()
	var gn: int = e._guard_n
	OS.delay_msec(HITCH_MS)
	for i in 30:
		e.drive(v, top, true, false, true, 1.0 / 60.0)
		await process_frame
	var dsk := e._pb.get_skips() - sk
	print("  a %d ms stalled frame: the guard topped the queue up %d times; the mix ran dry %d times" % [HITCH_MS, e._guard_n - gn, dsk])
	check(e._guard_n > gn and dsk == 0, "a %d ms stalled frame: the guard topped the queue up %d times, the mix ran dry %d times (0)" % [HITCH_MS, e._guard_n - gn, dsk])
	# the sound off: nothing made, stalled or not
	e.set_enabled(false)
	await process_frame
	var ang: float = e._ang
	gn = e._guard_n
	OS.delay_msec(HITCH_MS)
	check(e._ang == ang and e._guard_n == gn, "the sound off: the guard makes nothing through a stalled frame")
	e.set_enabled(true)
	for i in 30:
		e.drive(v, top, true, false, true, 1.0 / 60.0)
		await process_frame
	# stalled past GUARD_MAX: the engine dies away (no endless last note); the game back, it fades in again
	OS.delay_msec(int(EngineAudio.GUARD_MAX * 1000.0) + 800)
	var vs: float = e._vol_s
	check(e._hold and vs < 0.01, "a long stall: the engine died away (volume %.3f)" % vs)
	for i in 20:
		e.drive(v, top, true, false, true, 1.0 / 60.0)
		await process_frame
	check(not e._hold and e._vol_s > 0.9, "the game back: the engine with it (volume %.2f)" % e._vol_s)
	e.set_process(false)
	e._guard_stop()
	Engine.max_fps = fps


## A car set before the node is in the tree (no bus and no players yet) is set again, in full, once the node is ready:
## its exhaust on the bus's EQ, its turbos' whistle.
func _before_ready(e: EngineAudio) -> void:
	var c: Dictionary = {}
	for cc in Data.CARS:
		if String(cc.id) == "overdrive":
			c = cc
	e.set_car(c)
	var want := _eq_gains(e)
	var e2 := EngineAudio.new()
	e2.set_car(c)
	root.add_child(e2)
	await process_frame
	var diff := 0.0
	var got := _eq_gains(e2)
	for b in got.size():
		diff = maxf(diff, absf(got[b] - want[b]))
	var ws: AudioStream = (e2._aux["whistle"] as AudioStreamPlayer).stream
	check(diff < 0.01 and ws == EngineAudio._loops["whistle2"] and e2.redline == float(c.engine.redline),
		"set before the node was ready, the car is set in full once it is (EQ off by %.2f dB, its two whistles: %s)" % [diff, ws == EngineAudio._loops["whistle2"]])
	e2.queue_free()
	await process_frame


# --- across the cars --------------------------------------------------------------------------------------------------

## Each car's distance from its nearest, over four groups weighed alike: its orders as heard (dB / 6), its exhaust's
## resonance curve (dB / 6), its idle and redline firing frequencies (sixths of an octave), and how loud, how much
## louder on the throttle (3 dB) and how bright (third octaves) it is. (The harness's analyzer measures the same kind
## of thing on the recorded drive; this is the quick look.)
func _apart(feats: Dictionary) -> void:
	var ids := feats.keys()
	var worst := 99.0
	var pair := ""
	var near := {}
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Dictionary = feats[ids[i]]
			var b: Dictionary = feats[ids[j]]
			var d1 := _rms_diff(a.orders, b.orders, 6.0, -40.0)
			var d2 := _rms_diff(a.eq, b.eq, 6.0, -40.0)
			var d3 := sqrt((pow(a.idle - b.idle, 2.0) + pow(a.red - b.red, 2.0)) / 2.0) * 6.0
			var d4 := sqrt((pow((a.loud - b.loud) / 3.0, 2.0) + pow((a.onoff - b.onoff) / 3.0, 2.0) + pow((a.bright - b.bright) * 3.0, 2.0)) / 3.0)
			var d := sqrt((d1 * d1 + d2 * d2 + d3 * d3 + d4 * d4) / 4.0)
			near[ids[i]] = minf(near.get(ids[i], 99.0), d)
			near[ids[j]] = minf(near.get(ids[j], 99.0), d)
			if d < worst:
				worst = d
				pair = "%s / %s" % [ids[i], ids[j]]
	var nn := near.values()
	nn.sort()
	print("  nearest pair %s at %.2f; median nearest %.2f" % [pair, worst, nn[nn.size() / 2]])
	check(worst > APART, "every car apart from every other (nearest %s at %.2f > %.1f)" % [pair, worst, APART])


func _rms_diff(a: PackedFloat32Array, b: PackedFloat32Array, scale: float, floor_db: float) -> float:
	var ma := -1e9
	var mb := -1e9
	for v in a:
		ma = maxf(ma, v)
	for v in b:
		mb = maxf(mb, v)
	var s := 0.0
	for i in a.size():
		var u := maxf(a[i] - ma, floor_db) if floor_db < 0.0 and ma > -1e8 else a[i]
		var w := maxf(b[i] - mb, floor_db) if floor_db < 0.0 and mb > -1e8 else b[i]
		s += pow((u - w) / scale, 2.0)
	return sqrt(s / a.size())


## synth's time per second of sound at full load near the redline, for every combustion car: the best of three
## renders (a timing's noise only ever adds), against the budgets scaled to this machine.
func _synth_cost(e: EngineAudio) -> void:
	e.set_process(false)
	e._guard_stop()
	var costs := []
	for c in Data.CARS:
		var v := EngineAudio.new()._voice(c.engine)
		if String(v.layout) == "ev":
			continue
		e.set_car(c)
		e._audible = true
		e.quiet = false
		e._live = true
		var best := 1e9
		for _r in 3:
			e._rng.seed = 99
			var t := Time.get_ticks_usec()
			_render(e, float(v.redline) * 0.97, 1.0, 0.0, 1.0)
			best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
		costs.append(best)
	costs.sort()
	var mean := 0.0
	for x in costs:
		mean += x
	mean /= maxf(1.0, costs.size())
	print("  %.2f ms per second of sound on average, %.2f the worst" % [mean, costs[-1]])
	check(costs[-1] <= BUDGET_MS * _k, "synth's worst car %.2f ms/s within %.1f" % [costs[-1], BUDGET_MS * _k])
	check(mean <= BUDGET_MEAN_MS * _k, "synth's mean %.2f ms/s within %.1f" % [mean, BUDGET_MEAN_MS * _k])


## A fixed loop of the kind of GDScript the synth runs (float sums, a sine, a packed array), best of 5 (ms).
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


func _set_car_time(e: EngineAudio) -> void:
	var ts := []
	for r in 5:
		for c in Data.CARS:
			var t := Time.get_ticks_usec()
			e.set_car(c)
			ts.append((Time.get_ticks_usec() - t) / 1000.0)
	ts.sort()
	var p95: float = ts[int(0.95 * (ts.size() - 1))]
	print("  set_car: median %.2f ms, p95 %.2f, max %.2f" % [ts[ts.size() / 2], p95, ts[-1]])
	check(p95 <= SET_CAR_P95_MS * _k, "set_car p95 %.2f ms within %.1f" % [p95, SET_CAR_P95_MS * _k])
	check(ts[-1] <= SET_CAR_MAX_MS * _k, "set_car at most %.2f ms within %.1f" % [ts[-1], SET_CAR_MAX_MS * _k])


## As if the mix had played all that was queued (headless, nothing plays it): the generator starts empty again.
func _drained(e: EngineAudio) -> void:
	e._player.stop()
	e._player.play()
	e._pb = e._player.get_stream_playback() as AudioStreamGeneratorPlayback
	e._skips = e._pb.get_skips()


# --- the rules --------------------------------------------------------------------------------------------------------

func _rules(e: EngineAudio) -> void:
	# the game's random numbers are not the sound's: a whole drive's worth of sound leaves them where they were
	seed(4242)
	var a := randf()
	seed(4242)
	for c in Data.CARS:
		e.set_car(c)
		e._audible = true
		for i in 30:
			e.drive(float(c.top) * 0.6, float(c.top), i < 15, false, true, 1.0 / 60.0)
			e._heat = 1.0
			e.synth(368)
	var b := randf()
	check(a == b, "the game's random numbers untouched by the sound")
	check(e._rng is RandomNumberGenerator, "the sound has its own random number generator")
	# nothing made while nobody hears it
	e.set_car(Data.CARS[0])
	e.set_process(true)
	e._process(0.016)
	e.set_enabled(false)
	var sfx := AudioServer.get_bus_index("SFX")
	check(AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(0), "set_enabled(false) mutes the SFX bus only")
	var ang := e._ang
	for i in 5:
		_drained(e)
		e._process(0.05)
	check(e._ang == ang, "sound off (or the garage): nothing synthesised")
	e.set_enabled(true)
	_drained(e)
	e._process(0.05)
	check(e._ang != ang, "sound on: the engine runs again")
	e.quiet = true
	for i in 90:
		e.synth(368)
	ang = e._ang
	e.synth(368)
	check(e._ang == ang, "a paused replay (quiet): faded out, then nothing synthesised")
	e.quiet = false
	paused = true
	check(not e.can_process(), "the game paused: the engine sound's _process stops with it")
	paused = false
	e.set_process(false)
	# the public surface the game uses
	for m in ["set_car", "drive", "set_interior", "set_squeal", "play", "set_enabled", "synth"]:
		check(e.has_method(m), "EngineAudio.%s" % m)
	for p in ["rpm", "gear", "redline", "quiet"]:
		check(p in e, "EngineAudio.%s" % p)
	check(EngineAudio.ping_pitch(3) > 1.0, "EngineAudio.ping_pitch")
	var all_wav := true
	for k in e._sfx:
		all_wav = all_wav and e._sfx[k] is AudioStreamWAV and (e._sfx[k] as AudioStreamWAV).data.size() > 0
	check(all_wav and e._sfx.has("blowoff") and e._sfx.has("flutter"), "the one-shots are WAVs (--save-sfx saves them)")
	check(e._squeal.stream is AudioStreamWAV and e._scrub.stream is AudioStreamWAV, "the tyre loops are WAVs")
	var bus := AudioServer.get_bus_index("Engine")
	var last := AudioServer.get_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	check(last is AudioEffectHardLimiter and (last as AudioEffectHardLimiter).ceiling_db < 0.0, "the Engine bus ends in a limiter under full scale")
