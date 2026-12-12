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
##  - the electric car has no firings.
## Then what it costs: synth's time per second of sound and set_car's time, against the budget; and the rules: the
## sound's random numbers are its own (the game's are untouched), nothing is made while nobody hears it, the public
## surface is all there. Exits non-zero if a check fails.

const RATE := 22050.0
const BUDGET_MS := 13.0         # synth's time per second of sound at full load near the redline, worst car (ms)
const BUDGET_MEAN_MS := 10.0    # ...and averaged over the cars (alone on this machine: 7.5 and 8.6 the worst; the
                                # old synth took about 21 ms per second of sound, measured by the recording harness)
const APART := 0.3              # the nearest two cars at least this far apart (today 0.38: pulse and comet)
const SET_CAR_P95_MS := 6.4
const SET_CAR_MAX_MS := 10.0
const LOUD_DB := [-30.0, -10.0]  # RMS of the pipes' sound at full load, 70 % of the redline (dBFS, before the bus;
                                 # today -27 to -19; after the bus the cars sit at -18.7 to -22.6 LUFS, see the README)

var _fails := 0
var _wav_dir := ""   # --wav=DIR: write each car's drive there (the pipes' sound, before the bus)
var _checks := 0


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("  FAILED: ", what)


func _initialize() -> void:
	_run()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wav="):
			_wav_dir = a.substr(6)
	EngineAudio.ensure_buses()
	var e := EngineAudio.new()
	root.add_child(e)
	await process_frame   # (the root joins the tree after _initialize: then e's _ready builds its bus, players, tables)
	e.set_process(false)   # (synth is driven by hand here)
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
	print("== the turbo's loops")
	_turbo_loops(e)
	print("== every car apart from the others")
	_apart(feats)
	print("== what it costs")
	costs.sort()
	var mean := 0.0
	for x in costs:
		mean += x
	mean /= maxf(1.0, costs.size())
	print("  synth at full load near the redline: %.2f ms per second of sound on average, %.2f the worst" % [mean, costs[-1]])
	check(costs[-1] <= BUDGET_MS, "synth's worst car %.2f ms/s within %.1f" % [costs[-1], BUDGET_MS])
	check(mean <= BUDGET_MEAN_MS, "synth's mean %.2f ms/s within %.1f" % [mean, BUDGET_MEAN_MS])
	_set_car_time(e)
	print("== the rules")
	_rules(e)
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
	# a whole drive: no clicks
	_drive(e, c)
	if v.turbo is Array:
		_turbo(e, c, v.turbo)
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
			e.drive(v, top, gas, brake, true, dt)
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
## 99.9th percentile, and 4x the most the same crank angle has a cycle before and after. Returns their times (s).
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
	e._due.clear()
	for i in 20:
		e.drive(v, top, false, false, true, dt)
	var kind := String(turbo[5]) if turbo.size() > 5 else "bov"
	var got := ""
	for d in e._due:
		got = String(d[1])
	check(got == ("flutter" if kind == "flutter" else "blowoff"), "%s: the throttle shut on boost makes its %s (got '%s')" % [c.id, kind, got])
	e._due.clear()


## The turbo's loops: one whistle per turbo (two or four beat against each other, every tone a whole number of Hz,
## so the loop's seam is no bigger a step than any other), and the compressor's air a whoosh, darker than the electric
## car's inverter hiss (and played at most 1.1 times up, so hardly any of it reaches above 11 kHz). Each car gets its
## own.
func _turbo_loops(e: EngineAudio) -> void:
	var lp: Dictionary = EngineAudio._loops
	for k in ["whistle2", "whistle4"]:
		var x := _pcm(lp[k])
		var step := 0.0
		for i in range(1, x.size()):
			step = maxf(step, absf(x[i] - x[i - 1]))
		var seam := absf(x[0] - x[x.size() - 1])
		check(x.size() == int(RATE) and seam <= step * 1.01, "%s: a second that loops without a step (seam %.3f, the biggest step %.3f)" % [k, seam, step])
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


## A looping sound's samples (16-bit mono, as EngineAudio makes them).
func _pcm(w: AudioStreamWAV) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(w.data.size() / 2)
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
	print("  %-11s ev   no firings, motor at %.0f rpm at half speed" % [c.id, e.rpm])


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
	check(p95 <= SET_CAR_P95_MS, "set_car p95 %.2f ms within %.1f" % [p95, SET_CAR_P95_MS])
	check(ts[-1] <= SET_CAR_MAX_MS, "set_car at most %.2f ms within %.1f" % [ts[-1], SET_CAR_MAX_MS])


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
	e.set_interior(true)
	check(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Engine"), EngineAudio.CABIN_FX), "the cockpit's filter on in the cockpit")
	e.set_interior(false)
	var bus := AudioServer.get_bus_index("Engine")
	var last := AudioServer.get_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	check(last is AudioEffectHardLimiter and (last as AudioEffectHardLimiter).ceiling_db < 0.0, "the Engine bus ends in a limiter under full scale")
