class_name EngineAudio
extends Node
## Car audio made in code, no sound files.
##
## The engine is a source and a filter, as in a real car. The source is made here, live: a crank turning at the
## engine's speed fires each cylinder at its own angle (the firing order and crank of its layout: a crossplane V8's
## banks each fire unevenly, a flat-plane V8's evenly, a three-cylinder every 240 degrees...), and each firing sends one
## pressure pulse down its bank's pipe (the left bank to the left channel, the right bank to the right; an inline
## engine's one pipe to both). A pulse is a short, fixed-length shape (its sharp front, the ring of the header it
## leaves by, an echo off the collector) that is strong and sharp on throttle and weak and hollow when the throttle is
## shut and the cylinder only pumps air; every firing is a little different (cycle-to-cycle variation), and each
## carries a burst of flow noise. Pops and crackles on the overrun, the bark of an ignition cut and the limiter's cut
## are firings too. The filter is the car's exhaust, intake and body: resonances at fixed frequencies, set per car on
## the "Engine" bus (an EQ for the pipe and muffler resonances, a pipe echo, a little overdrive for grit, the muffler's
## low-pass, a compressor), where Godot runs them in C++. So the pitch follows the revs while the timbre stays put in
## Hz, as it does on a real car. Turbo whistle and hiss, wind, road and gear whine are looping sounds on their own
## players, kept in step with the engine; blow-off and compressor flutter are one-shots. The electric car has no
## firings at all: motor and gear whine.
##
## What each car sounds like is data: the "engine" dict of each car in Data.CARS (layout, revs, resonances, pipe,
## noise, roughness, pops, shift and limiter style, turbo). See _voice() for every key.

const RATE := 22050.0
const RATIOS: Array[float] = [3.30, 2.15, 1.58, 1.24, 1.0, 0.84]
const OVS := 4             # sub-sample positions a pulse can start at (1/88 ms: no audible timing steps)
const TAIL := 1024         # frames a pulse or a pop may run past the end of a buffer (carried into the next)
const NOISE_N := 16384     # the shared flow-noise tables (frames each, a power of two): bright, then dark
const QUEUE := 0.1         # seconds of engine sound queued ahead of the mix (the delay from the pedal to the ear)
const QUEUE_MAX := 0.2     # (raised towards this after an underrun: a long frame on a slow phone)
const STALL := 0.035       # s the game's frame may be late before the guard thread tops the queue up (see _guard_loop)
const GUARD_MAX := 0.45    # s of a stall the guard rides through; past that the engine dies away until it ends
const EQ_HZ: Array[float] = [22.0, 32.0, 44.0, 63.0, 90.0, 125.0, 175.0, 250.0, 350.0, 500.0, 700.0, 1000.0, 1400.0,
	2000.0, 2800.0, 4000.0, 5600.0, 8000.0, 11000.0, 16000.0, 22000.0]   # AudioEffectEQ21's bands

## Read by the HUD.
var rpm := 900.0
var gear := 1
var _fresh := false   # (a car just set: its first drive() puts it in the gear for its speed at once)
var redline := 7000.0
var quiet := false  # replay paused: engine silent

var _eng := {}
var _v := {}           # the car's voice: the engine dict with every default filled in (see _voice)
var _ev := false       # the electric car: no firings
var _player: AudioStreamPlayer
var _pb: AudioStreamGeneratorPlayback
var _cap := 0          # frames the generator's ring holds
var _bus := 0
var _eq: AudioEffectEQ21
var _pipe: AudioEffectDelay
var _dist: AudioEffectDistortion
var _lp: AudioEffectLowPassFilter
## The cockpit: the car's sound as it comes through the bulkhead and the floor, dB at 31, 62, 125 ... 16000 Hz.
## It is added to the car's own band gains on the Engine bus's EQ, eased in and out over CAB_S (a switch never clicks).
const CABIN_DB: Array[float] = [-1.0, 0.0, -2.0, -4.0, -7.0, -11.0, -15.0, -19.0, -23.0, -27.0]
const CAB_S := 0.15
const LP_OUT := 1.7   # the muffler's low-pass outside, times its Hz
const LP_CAB := 0.5   # ...and in the cockpit
var _cab := 0.0                          # the cockpit's share of the sound now: 0 outside .. 1 inside
var _eq_car := PackedFloat32Array()      # the car's own band gains (its exhaust and body), dB
var _cab_eq := PackedFloat32Array()      # the cockpit's, at the same bands
var _cam_up := 0.0                       # the cam's intake band step now, dB

# drivetrain state
var _load := 0.0
var _shift_t := 0.0
var _blip_t := 0.0
var _cut_t := 0.0      # ignition cut left (an upshift's)
var _lim_on := false   # on the limiter: synth cuts and fires on its own clock (_lim_ph), so the cut is regular
var _lim_hold := 0.0   # (drive_revs: how much longer the drivetrain's limiter counts as on)
var _lim_ph := 0.0
var _lm := 1.0
var _rc := 900.0       # the revs the sound follows (rpm is that less the limiter's bounce, for the rev counter)
var _boost := 0.0      # turbo shaft speed, 0 (still) .. 1 (full boost)
var _decel := 0.0      # the overrun: 1 when the wheels drive the engine with the throttle shut
var _heat := 0.0       # a hot exhaust after a pull: pops come while it lasts
var _bark := 0.0       # a pop due at the next firing (an upshift's ignition cut ending)
var _bark_t := 0.0     # (a manual's: due when this runs out)
var _lift_armed := false
var _live := false
var _speed := 0.0
var _interior := false
var _cut := false

# synth state
var _ang := 0.0        # crank angle, degrees (720 a cycle), counted up from _base
var _base := 0.0
var _nxt := 0.0        # angle of the next firing
var _si := 0           # which firing slot is next
var _slot_ang := PackedFloat32Array()   # each firing's angle in the cycle
var _slot_bank := PackedInt32Array()    # 0 left pipe, 1 right pipe, 2 both (one pipe heard on both sides)
var _slot_amp := PackedFloat32Array()   # each cylinder's own strength (its manifold runner, its injector...)
var _kon := PackedFloat32Array()        # a firing's pulse: [bank][sub-sample][frame]
var _koff := PackedFloat32Array()       # a cylinder pumping air, throttle shut or ignition cut
var _kmix := PackedFloat32Array()       # the two mixed for the present load
var _kcut := PackedFloat32Array()       # a firing the limiter cuts: pumping only
var _kmix_on := -1.0
var _kmix_off := -1.0
var _klen := 64
var _carry := PackedFloat32Array()      # pulse and pop tails that run into the next buffer
var _zero := PackedFloat32Array()
var _hdr := PackedByteArray()
var _ni := 0
var _el := 0.0         # flow-noise burst of the left and right pipes (as heard: its front softened)...
var _er := 0.0
var _elt := 0.0        # ...and as struck
var _ert := 0.0
var _cg := 1.0         # this cycle's strength (a big cam's idle: some cycles weak, some strong)
var _pacc := 0.0       # the overrun's pops: how near the next one is (it comes when this reaches _pnext)
var _pnext := 1.0
var _rpm_s := 900.0
var _vol_s := 0.0
var _hunt := 0.0       # idle hunting clock, s (a big cam's idle wanders)...
var _hf := 1.0         # ...and the revs' share of it
var _queue_s := QUEUE
var _skips := 0
var _audible := false
var _car := {}         # the car last set (set before the node was ready: applied again in _ready)

# the guard: a thread that keeps the engine sound queued while the game's frame is stalled (a shader compiling, a
# loading hitch on a phone), so a long frame does not empty the queue and cut the engine out (see _guard_loop)
var _mx := Mutex.new() # (the synth's state: drive, set_car, _process and the guard take turns with it)
var _guard: Thread
var _guard_on := false
var _pump_us := 0      # when _process last topped the queue up (usec)
var _hold := false     # the game stalled past GUARD_MAX: the engine dies away (synth's volume heads for 0)
var _guard_n := 0      # how many times the guard has topped the queue up
var _npop := 0         # pops, crackles and barks fired (counted for the test)

# the players around the engine, steered with the engine's own delay (see _snapshot)
var _aux := {}         # name -> AudioStreamPlayer
var _snaps: Array = []
var _due: Array = []   # one-shots waiting for the engine sound queued before them: [usec, name, pitch, db]

var _sfx := {}
var _players: Array[AudioStreamPlayer] = []
var _squeal: AudioStreamPlayer   # tyres sliding (the drift tune): the screech of rubber at the edge of its grip...
var _scrub: AudioStreamPlayer    # ...and the rougher roar of a tyre fully sideways or spinning
var _squeal_k := 0.0
var _flutter := 0.0              # a slow random waver on the loudness, so the loops never sound like loops
var _rng := RandomNumberGenerator.new()  # the sound's own noise: how much of it is made must never change the game's random numbers
var _srng := RandomNumberGenerator.new() # (the tyres' own: set_squeal runs outside the synth's lock)

## Made once per run and shared: the flow-noise table, the pops, the loops the aux players play.
static var _noise := PackedFloat32Array()
static var _pops: Array = []      # [PackedFloat32Array] big pops, then small crackles
static var _loops := {}

## The SFX volume last set (set_volumes), and whether set_enabled has switched the SFX off: either one mutes the bus.
static var _sfx_volume := 1.0
static var _sfx_off := false


## The two buses the player sets the loudness of (Settings › Display › Audio): "Music" (the theme and the chase songs)
## and "SFX" (everything you hear of the driving: the engine, the tyres, the crashes, the score and the menus' ticks).
static func ensure_buses() -> void:
	for n in ["Music", "SFX"]:
		if AudioServer.get_bus_index(n) < 0:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Master")


## How loud each is, 0 (silent) to 1 (full).
static func set_volumes(music: float, sfx: float) -> void:
	ensure_buses()
	_sfx_volume = clampf(sfx, 0.0, 1.0)
	for pair in [["Music", music], ["SFX", sfx]]:
		var i := AudioServer.get_bus_index(String(pair[0]))
		var v := clampf(float(pair[1]), 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
	_mute_sfx()


static func _mute_sfx() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), _sfx_off or _sfx_volume <= 0.001)


func _ready() -> void:
	ensure_buses()
	_bus = AudioServer.get_bus_index("Engine")
	if _bus < 0:
		_bus = AudioServer.bus_count
		AudioServer.add_bus(_bus)
		AudioServer.set_bus_name(_bus, "Engine")
	while AudioServer.get_bus_effect_count(_bus) > 0:
		AudioServer.remove_bus_effect(_bus, 0)
	# the car's exhaust and body (set per car in set_car): resonances, the pipe's echo, grit, the muffler
	_eq = AudioEffectEQ21.new()
	AudioServer.add_bus_effect(_bus, _eq)
	_pipe = AudioEffectDelay.new()
	_pipe.dry = 1.0
	_pipe.tap1_active = false
	_pipe.tap2_active = false
	_pipe.feedback_active = true
	AudioServer.add_bus_effect(_bus, _pipe)
	_dist = AudioEffectDistortion.new()
	_dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	_dist.pre_gain = 0.0
	_dist.keep_hf_hz = 8000.0
	AudioServer.add_bus_effect(_bus, _dist)
	_lp = AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(_bus, _lp)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -6.0
	comp.ratio = 4.0
	comp.attack_us = 500.0
	comp.release_ms = 120.0
	AudioServer.add_bus_effect(_bus, comp)
	# the cockpit (set_interior): the boom of the low orders kept, the top of the note and the pipe's rasp taken away,
	# quieter overall; its gains are the EQ's, eased in on top of the car's own (an effect switched on would click)
	_cab_eq = PackedFloat32Array()
	for f in EQ_HZ:
		var u := clampf(log(f / 31.25) / log(2.0), 0.0, 9.0)   # (octaves above the first cabin band)
		var k := mini(int(u), 8)
		_cab_eq.append(lerpf(CABIN_DB[k], CABIN_DB[k + 1], u - k))
	var lim := AudioEffectHardLimiter.new()   # (a pop's or a blip's peak held under full scale: never a clip)
	lim.ceiling_db = -1.0
	lim.release = 0.05
	AudioServer.add_bus_effect(_bus, lim)
	AudioServer.set_bus_send(_bus, "SFX")  # (the engine is part of the driving's loudness)

	_shared()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.bus = "Engine"
	add_child(_player)
	_player.play()
	_pb = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_cap = _pb.get_frames_available()
	for k in ["whistle", "hiss", "wind", "road", "whine", "ev1", "ev2", "ev3"]:
		var p := AudioStreamPlayer.new()
		p.stream = _loops[{"whistle": "sine", "whine": "sine", "ev1": "sine", "ev2": "sine", "ev3": "sine"}.get(k, k)]
		p.bus = "SFX"
		p.volume_db = -80.0
		add_child(p)
		_aux[k] = p
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_sfx["whoosh"] = _make_whoosh()
	_sfx["ping"] = _make_ping()
	_sfx["crash"] = _make_crash()
	_sfx["ding"] = _make_ding()
	_sfx["tick"] = _make_tick()
	_sfx["chime"] = _make_chime()
	_sfx["blowoff"] = _make_blowoff()
	_sfx["flutter"] = _make_flutter()
	_sfx["siren"] = _make_siren()
	_sfx["glass"] = _make_glass()
	_squeal = AudioStreamPlayer.new()
	_squeal.stream = _make_squeal()
	_squeal.volume_db = -60.0
	_squeal.bus = "SFX"
	add_child(_squeal)
	_scrub = AudioStreamPlayer.new()
	_scrub.stream = _make_scrub()
	_scrub.volume_db = -60.0
	_scrub.bus = "SFX"
	add_child(_scrub)
	# (a car set before the node was in the tree had no bus or players yet: it is set again now, in full)
	set_car(Data.CARS[0] if _car.is_empty() else _car)


func _enter_tree() -> void:
	_guard_start()


func _guard_start() -> void:
	# (not when Godot writes a movie (--write-movie): its clock is not the frames', and the mix only runs with a frame)
	if _guard == null and Engine.get_write_movie_path() == "":
		_guard_on = true
		_guard = Thread.new()
		_guard.start(_guard_loop)


func _exit_tree() -> void:
	_guard_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_guard_stop()


func _guard_stop() -> void:
	if _guard != null:
		_guard_on = false
		_guard.wait_to_finish()
		_guard = null


## The guard: if the game's frame is late (_process has not topped the queue up for STALL) while the engine
## is heard, it tops the queue up itself from the last drive state, so a stalled frame (a shader compiling, a loading
## hitch) does not cut the engine out: the queue stays at QUEUE, so the pedal's lag does not grow. Past GUARD_MAX the
## game is stalled, not slow: the engine dies away (as a paused replay's does) until _process is back, and fades in.
## It never runs while nobody hears the engine (the garage, the sound off, the pause: the same rules as _process).
func _guard_loop() -> void:
	var wait := 10
	while _guard_on:
		OS.delay_msec(wait)
		wait = 50   # (nobody hears the engine, or no engine sound is queued: look again now and then)
		if not _audible or _ev or _pb == null or _pump_us == 0:
			continue
		var late := (Time.get_ticks_usec() - _pump_us) / 1e6
		if late < STALL:
			# (asleep till the frame would be STALL late: about 30 wakes a second while the game runs smoothly)
			wait = clampi(int((STALL - late) * 1000.0) + 1, 2, 40)
			continue
		wait = 10
		_mx.lock()
		if _guard_on and _audible and not _sfx_off and not AudioServer.is_bus_mute(0) \
				and (Time.get_ticks_usec() - _pump_us) / 1e6 >= STALL:
			_hold = late > GUARD_MAX
			var queued := _cap - _pb.get_frames_available()
			var want := int(_queue_s * RATE) - queued
			if want > 256 and not (_hold and _vol_s < 0.001):
				_pb.push_buffer(synth(want))
				_guard_n += 1
			elif _hold and _vol_s < 0.001:
				wait = 50   # (died away in a long stall, or the app is in the background: look again now and then)
		_mx.unlock()


## Everything on the SFX bus on or off: the game's sound setting, and the garage (no engine drone there). The Music bus is
## left alone, so the theme plays on in the garage and the menus; the sound setting stops the songs itself.
func set_enabled(on: bool) -> void:
	ensure_buses()
	_sfx_off = not on
	_mute_sfx()


## The tables every engine shares, made once per run: a table of flow noise (read from a random place at each firing,
## so it never repeats audibly), the pops and crackles, and the loops of the aux players.
func _shared() -> void:
	if not _noise.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151
	_noise.resize(2 * NOISE_N)
	var lp := 0.0
	var hp := 0.0
	var hp2 := 0.0
	var lp2 := 0.0
	for i in 2 * NOISE_N:
		var z := rng.randf() * 2.0 - 1.0
		if i < NOISE_N:
			# the rush of gas through the pipe under load: the top octave softened, and steeply little under about 1 kHz
			# (lower down the pulses themselves are the sound; noise there would smear the engine's orders)
			lp += 0.6 * (z - lp)
			hp += 0.3 * (lp - hp)
			hp2 += 0.3 * ((lp - hp) - hp2)
			_noise[i] = (lp - hp - hp2) * 2.6
		else:
			lp += 0.3 * (z - lp)    # (the second half darker: the breath of the overrun and the idle, under 1 kHz)
			lp2 += 0.3 * (lp - lp2)
			hp += 0.05 * (lp2 - hp)
			_noise[i] = (lp2 - hp) * 2.6
	# pops: the bang of fuel lighting in the pipe. A front over a fraction of a millisecond (a bang, not a click), a
	# short roar of noise and the pipe's boom; the big ones longer, with a second kick; the crackles shorter
	for v in 12:
		var big := v < 6
		var n := int(RATE * (rng.randf_range(0.025, 0.04) if big else rng.randf_range(0.01, 0.018)))
		var p := PackedFloat32Array()
		p.resize(mini(n, TAIL - 8))
		var tau := (rng.randf_range(0.006, 0.011) if big else rng.randf_range(0.003, 0.005)) * RATE
		var atk := (0.001 if big else 0.0005) * RATE
		var kick := int(rng.randf_range(0.005, 0.01) * RATE) if big else -1
		var boom := rng.randf_range(110.0, 220.0) / RATE
		var nl := 0.0
		var nl2 := 0.0
		var pk := 0.0
		for i in p.size():
			var t := float(i)
			var e := exp(-t / tau) * (1.0 - exp(-t / atk))
			if kick > 0 and i >= kick:
				e += 0.55 * exp(-(t - kick) / (tau * 1.3)) * (1.0 - exp(-(t - kick) / atk))
			nl += 0.28 * (rng.randf() * 2.0 - 1.0 - nl)
			nl2 += 0.28 * (nl - nl2)
			p[i] = (3.0 * nl2 + (0.6 if big else 0.25) * sin(TAU * boom * t)) * e
			pk = maxf(pk, absf(p[i]))
		var m := int(0.004 * RATE)   # (and it dies away at its end, never stops on a step)
		for i in p.size():
			p[i] /= maxf(pk, 1e-6)
			if i >= p.size() - m:
				p[i] *= 0.5 + 0.5 * cos(PI * float(i - (p.size() - m)) / m)
		_pops.append(p)
	_loops["sine"] = _loop_sine(1000.0)
	# turbo: air rushing through the compressor, a whoosh from about 700 Hz that falls away above 4 kHz (and played at
	# most 1.1 times up, so hardly any of it reaches above 11 kHz, where it would only fizz)
	# (each loop a few seconds long and none the same length, so on a long straight no pattern in the noise repeats
	# that the ear could catch: the loops' lengths share no short common period)
	_loops["hiss"] = _loop_noise(rng, 0.8, 0.18, 3, 2.3)
	_loops["wind"] = _loop_noise(rng, 0.35, 0.05, 2, 2.9)   # wind over the body
	_loops["road"] = _loop_noise(rng, 0.5, 0.06, 2, 3.7)    # tyres on the road: a roar from a few hundred Hz up
	_loops["ehiss"] = _loop_noise(rng, 0.9, 0.18, 2, 1.7)   # an electric car's inverter and pumps: a brighter hiss
	# two turbos never spin at quite the same speed, nor do four: their whistles beat (1000 Hz at pitch 1, like "sine")
	_loops["whistle2"] = _loop_tones([1000.0, 1008.0])
	_loops["whistle4"] = _loop_tones([1000.0, 1021.0, 982.0, 1037.0])


func _loop_sine(hz: float) -> AudioStreamWAV:
	var n := int(RATE / hz) * 40   # (a whole number of cycles: it loops without a click)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f := 40.0 / n
	for i in n:
		buf[i] = sin(TAU * f * i) * 0.5
	return _wav(buf, RATE, true)


## A second of tones, each a whole number of Hz (so it loops without a click), the first at full strength and the
## others at half, as loud overall as the single tone of "sine".
func _loop_tones(hz: Array) -> AudioStreamWAV:
	var n := int(RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var e := 0.0
	for i in n:
		var y := 0.0
		for j in hz.size():
			y += sin(TAU * float(hz[j]) * i / RATE) * (1.0 if j == 0 else 0.5)
		buf[i] = y
		e += y * y
	var g := 0.5 * sqrt(0.5) / sqrt(e / n)
	for i in n:
		buf[i] *= g
	return _wav(buf, RATE, true)


## `secs` of noise between one-pole filters (poles low-passes of k_lo, then a high-pass of k_hi), its ends blended so
## it loops.
func _loop_noise(rng: RandomNumberGenerator, k_lo: float, k_hi: float, poles: int, secs: float) -> AudioStreamWAV:
	var n := int(RATE * secs)
	var m := int(RATE * 0.05)
	var buf := PackedFloat32Array()
	buf.resize(n + m)
	var l1 := 0.0
	var l2 := 0.0
	var l3 := 0.0
	var c := 0.0
	var pk := 0.0
	for i in n + m:
		l1 += k_lo * (rng.randf() * 2.0 - 1.0 - l1)
		l2 += k_lo * (l1 - l2)
		var b := l2
		if poles > 2:
			l3 += k_lo * (l2 - l3)
			b = l3
		c += k_hi * (b - c)
		buf[i] = b - c
		pk = maxf(pk, absf(b - c))
	for i in m:
		var k := float(i) / m
		buf[i] = buf[i] * k + buf[n + i] * (1.0 - k)
	buf.resize(n)
	for i in n:
		buf[i] *= 0.5 / pk
	return _wav(buf, RATE, true)


## The car's voice: its engine dict with every default filled in.
##   cyl, layout      cylinders and their arrangement: i3 i4 i5 i6 v6 b6 (flat six) v8x (crossplane V8) v8f
##                    (flat-plane V8) v10 v12 w16, or ev (electric)
##   idle, redline    rpm
##   body             Hz, dB: the exhaust's low resonance (muffler body, tailpipe), where a real system booms
##   tone             [[Hz, dB], ...]: its other resonances (pipe modes, a resonator, the intake box, the body)
##   muffle           Hz: the muffler's low-pass (a quiet road car low, an open race pipe high)
##   slope            dB per octave the note falls away above the body (a muffled car steep, an open pipe gentle)
##   pipe             [ms, dB]: the pipe's echo (a resonant comb at 1000/ms Hz), dB < -60 for none
##   ring             [Hz, amount]: the header's ring in each pulse (the bright, metallic part of the note)
##   crack            0..1: how sharp a pulse's front is on throttle (an open exhaust 1, a turbo's muffled 0.3)
##   skew             ms: the right bank's pipe longer than the left's (V and flat engines with two pipes)
##   rasp             flow noise with each pulse; hiss: the steady part of it
##   rough            cycle-to-cycle variation of each firing; cylvar: fixed differences between cylinders
##   lope             a big cam's idle: weak and strong cycles, the idle hunting
##   cam              rpm where a variable cam opens up the intake (0: none); cam_hz, cam_db: the intake band's step
##   pops             overrun pops and crackles per second at full heat; bark: an upshift's ignition-cut pop
##   shift            "cut" (ignition cut, a crack), "quick" (a dual-clutch's), "soft" (smooth), "auto" (a slur)
##   limiter          "hard" (fuel cut, bouncing) or "soft"
##   turbo            0, or [count, lag s, whistle Hz low, high, whistle level, lift-off: "bov" | "flutter"]
##   whine            straight-cut gear whine level
##   level            dB: how loud the car is against the others
func _voice(e: Dictionary) -> Dictionary:
	var v := {"cyl": 4, "layout": "i4", "idle": 850, "redline": 7000, "body": [120.0, 6.0], "tone": [],
		"muffle": 3000.0, "slope": -4.0, "pipe": [4.0, -70.0], "ring": [1400.0, 0.3], "crack": 0.6, "skew": 0.0, "rasp": 0.35,
		"hiss": 0.1, "rough": 0.06, "cylvar": 0.04, "lope": 0.0, "cam": 0, "cam_hz": 1400.0, "cam_db": 6.0, "pops": 0.0, "bark": 0.0,
		"shift": "soft", "limiter": "soft", "turbo": 0, "whine": 0.0, "level": 0.0}
	for k in e:
		v[k] = e[k]
	return v


## Load the engine character of a car from Data.CARS.
func set_car(car: Dictionary) -> void:
	_mx.lock()
	_set_car(car)
	_mx.unlock()


func _set_car(car: Dictionary) -> void:
	_car = car
	_eng = car.engine
	_v = _voice(_eng)
	_ev = String(_v.layout) == "ev"
	redline = float(_v.redline)
	rpm = 0.0 if _ev else float(_v.idle)
	_rc = rpm
	_rpm_s = rpm
	_lim_on = false
	_lim_ph = 0.0
	_hf = 1.0
	_cg = 1.0
	_pacc = 0.0
	gear = 1
	_fresh = true
	_shift_t = 0.0
	_blip_t = 0.0
	_cut_t = 0.0
	_cut = false
	_bark = 0.0
	_bark_t = 0.0
	_boost = 0.0
	_heat = 0.0
	_lift_armed = false
	_due.clear()
	_snaps.clear()   # (the last car's drive must not steer this one's players: an electric whine at its revs)
	_firing(String(_v.layout), int(_v.cyl), hash(car.id))
	_kernels(hash(car.id))
	# (the last car's pulses ring out, the new one fades in: a switch while it is heard never clicks)
	if _carry.size() != 2 * TAIL:
		_carry = PackedFloat32Array()
		_carry.resize(2 * TAIL)
	_vol_s = 0.0
	_si = 0
	_base = 0.0
	_ang = 0.0
	_nxt = _slot_ang[0] if _slot_ang.size() > 0 else 1e9
	_el = 0.0
	_er = 0.0
	_elt = 0.0
	_ert = 0.0
	_bus_for_car()
	if _aux.is_empty():
		return   # (not in the tree yet: _ready sets the car again, with its bus and players)
	for k in _aux:
		(_aux[k] as AudioStreamPlayer).stop()
	# (one whistle per turbo, and an electric car's hiss is its inverter's, not a compressor's)
	var nt := int((_v.turbo as Array)[0]) if _v.turbo is Array and not (_v.turbo as Array).is_empty() else 1
	(_aux["whistle"] as AudioStreamPlayer).stream = _loops[{2: "whistle2", 4: "whistle4"}.get(nt, "sine")]
	(_aux["hiss"] as AudioStreamPlayer).stream = _loops["ehiss" if _ev else "hiss"]


## The cylinders' firing angles (degrees in the 720 of a four-stroke cycle) and which pipe each one's pulse leaves by.
func _firing(layout: String, cyl: int, seed: int) -> void:
	_slot_ang = PackedFloat32Array()
	_slot_bank = PackedInt32Array()
	_slot_amp = PackedFloat32Array()
	if layout == "ev" or cyl <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cv := float(_v.cylvar)
	if layout == "v8x":
		# crossplane V8, firing order 1-8-4-3-6-5-7-2, odd cylinders on the left bank: each bank fires at 90, 180, 270
		# and 180 degree gaps, which is the burble
		var order := [1, 8, 4, 3, 6, 5, 7, 2]
		for k in 8:
			_slot_ang.append(90.0 * k)
			_slot_bank.append(0 if int(order[k]) % 2 == 1 else 1)
	else:
		var gap := 720.0 / cyl
		for k in cyl:
			_slot_ang.append(gap * k)
			# inline engines have one pipe (heard on both sides); the others alternate banks, each bank firing evenly
			_slot_bank.append(2 if layout in ["i3", "i4", "i5", "i6"] else k % 2)
	var bd := clampf(float(_v.skew) / 0.5, 0.0, 1.0)
	for k in cyl:
		var a := 1.0 + cv * rng.randf_range(-1.0, 1.0)
		if layout == "v8x":
			# a crossplane bank's uneven gaps: a pulse that follows its bank-mate by 90 degrees runs into that one's
			# pressure and comes out weaker, one that follows by 270 has the pipe to itself. That, and the two banks'
			# pipes not alike, is the burble (the half orders and orders 1 to 3 under the firing order)
			var prev := k - 1
			while _slot_bank[(prev + 8) % 8] != _slot_bank[k]:
				prev -= 1
			var gap := float(_slot_ang[k]) - float(_slot_ang[(prev + 8) % 8]) + (720.0 if prev < 0 else 0.0)
			a *= 1.0 + 0.3 * (gap - 180.0) / 90.0
			if _slot_bank[k] == 1:
				a *= 1.0 - 0.2 * bd
		_slot_amp.append(a)


## A firing's pulse at each sub-sample start, for each pipe, on throttle (_kon) and pumping (_koff). Fixed in time, not
## in crank angle: so its spectrum, and the ring of the header in it, stay at the same Hz at any revs.
func _kernels(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 11
	var cyl := maxi(1, int(_v.cyl))
	_klen = 80 if cyl <= 6 else (64 if cyl <= 10 else 48)
	var n := 2 * OVS * _klen
	_kon = PackedFloat32Array()
	_kon.resize(n)
	_koff = PackedFloat32Array()
	_koff.resize(n)
	_kmix = PackedFloat32Array()
	_kmix.resize(n)
	_kcut = PackedFloat32Array()
	_kcut.resize(n)
	_kmix_on = -1.0
	var ring: Array = _v.ring
	var crack := float(_v.crack)
	# the push of gas when the exhaust valve opens: a quick rise (quicker with crack: an open exhaust's pulse has the
	# brighter front) and a decay; above about 2 kHz a pulse is noise, not a tone (the flow noise in synth), so the
	# tone stops there. The pumping pulse is slower and weaker, and its echo makes it hollow.
	var rise := (0.32 - 0.22 * crack) * 0.001 * RATE
	var dec := (1.0 - 0.5 * crack) * 0.001 * RATE
	var c0 := ceilf(3.0 * rise) + 1.0
	var fade := 0.3 * _klen
	# the right bank's pipe, the longer one (skew), has its echo later and its ring a little apart; with no skew the
	# two banks sound alike, as a flat-plane V8's or a V12's do through their merged pipes
	var bd := clampf(float(_v.skew) / 0.5, 0.0, 1.0)
	var rd0 := rng.randf_range(0.0, 6.0)
	for b in 2:
		var fr := float(ring[0]) * (1.0 + 0.04 * bd * b) / RATE
		var rd := (0.0008 + 0.0006 * bd * b) * RATE + rd0   # an echo off the collector
		for q in OVS:
			var o := (b * OVS + q) * _klen
			for j in _klen:
				var t := float(j) + float(q) / OVS - c0
				var on := _pulse(t, rise, dec) - 0.35 * _pulse(t - rd, rise * 1.5, dec)
				var off := 0.4 * (_pulse(t, rise * 2.5, dec * 1.6) - 0.85 * _pulse(t - rd * 1.6, rise * 2.5, dec * 1.6))
				if t > 0.0:
					var e := exp(-t / (0.0011 * RATE)) * minf(1.0, t / 3.0)
					on += float(ring[1]) * 0.25 * e * sin(TAU * fr * t)
					off += 0.06 * float(ring[1]) * exp(-t / (0.0007 * RATE)) * sin(TAU * fr * 0.7 * t)
				var tail := minf(1.0, float(_klen - 1 - j) / fade)   # (the end faded, so no pulse ends on a step)
				_kon[o + j] = on * tail
				_koff[o + j] = off * tail


## A pulse of unit area peaking at t = 0 (frames): a half-Gaussian rise of width `rise`, an exponential decay `dec`.
static func _pulse(t: float, rise: float, dec: float) -> float:
	var area := rise * 1.2533 + dec
	if t < 0.0:
		return exp(-0.5 * t * t / (rise * rise)) / area if t > -4.0 * rise else 0.0
	return exp(-t / dec) / area


## The car's exhaust and body on the Engine bus: its resonances (EQ), the pipe's echo, the muffler.
func _bus_for_car() -> void:
	if _eq == null:
		return
	var body: Array = _v.body
	var lb := log(float(body[0])) / log(2.0)
	var muffle := float(_v.muffle)
	_cam_band = -1
	_cam_up = 0.0
	_eq_car.resize(EQ_HZ.size())
	for b in EQ_HZ.size():
		var f: float = EQ_HZ[b]
		var lf := log(f) / log(2.0)
		var g := float(body[1]) * exp(-0.5 * pow((lf - lb) / 0.6, 2.0))
		for t in _v.tone:
			g += float(t[1]) * exp(-0.5 * pow((lf - log(float(t[0])) / log(2.0)) / 0.4, 2.0))
		if lf > lb:
			g += float(_v.slope) * (lf - lb)           # (a pipe's sound falls away above its body...)
		if f < float(body[0]) * 0.6:
			g -= 12.0 * (lb - 0.737 - lf)              # (...and it carries little under it)
		if f > muffle:
			g -= 9.0 * log(f / muffle) / log(2.0)      # (the muffler's packing)
		if _ev:
			g = -60.0
		g = clampf(g, -40.0, 18.0)
		_eq_car[b] = g
		if absf(log(f / float(_v.cam_hz))) < log(2.0) * 0.25:
			_cam_band = b
	_eq_apply()
	var pipe: Array = _v.pipe
	var echo := float(pipe[1]) > -60.0 and not _ev
	AudioServer.set_bus_effect_enabled(_bus, 1, echo)
	if echo:
		_pipe.feedback_delay_ms = float(pipe[0])
		_pipe.feedback_level_db = float(pipe[1])
		_pipe.feedback_lowpass = 3200.0
	_lp.resonance = 0.8
	_set_lp()


## The EQ's bands: the car's own gains, its cam's intake step, and the cockpit's share of the cabin's.
func _eq_apply() -> void:
	if _eq == null or _eq_car.size() != EQ_HZ.size():
		return
	for b in EQ_HZ.size():
		_eq.set_band_gain_db(b, _eq_car[b] + (_cam_up if b == _cam_band else 0.0) + _cab * _cab_eq[b])


## The muffler's low-pass, lower in the cockpit (eased with the cabin's gains: from LP_OUT to LP_CAB times its Hz).
func _set_lp() -> void:
	if _lp:
		_lp.cutoff_hz = float(_v.get("muffle", 3000.0)) * LP_OUT * pow(LP_CAB / LP_OUT, _cab)


## Cockpit view: the engine is heard through the bulkhead, darker and closer (eased in over CAB_S by _process).
func set_interior(on: bool) -> void:
	_interior = on


## The cockpit's share eased towards the view's, over CAB_S (at once while nothing is heard).
func _ease_cabin(delta: float) -> void:
	var to := 1.0 if _interior else 0.0
	if _cab == to:
		return
	_cab = move_toward(_cab, to, delta / CAB_S) if _audible else to
	_eq_apply()
	_set_lp()


## How hard the tyres are sliding, 0 (gripping) .. 1 (fully sideways, or spinning), at `v` m/s. A tyre screeches most
## around the edge of its grip and less as it goes fully sideways, where the scrub of rubber dragged over the road takes
## over; both are louder and higher the faster the car is going, and both stop when the tyres grip again.
func set_squeal(k: float, dt: float, v := 25.0) -> void:
	_squeal_k = move_toward(_squeal_k, clampf(k, 0.0, 1.0), dt * (8.0 if k > _squeal_k else 4.0))
	if _squeal == null:
		return
	if _squeal_k < 0.02:
		for pl in [_squeal, _scrub]:
			if pl.playing:
				pl.stop()
		return
	_flutter = lerpf(_flutter, _srng.randf_range(-1.0, 1.0), minf(1.0, dt * 3.0))
	var sp := clampf(v / 35.0, 0.25, 1.15)
	var screech := smoothstep(0.03, 0.35, _squeal_k) * (1.0 - 0.35 * smoothstep(0.6, 1.0, _squeal_k)) * sp
	var scrub := smoothstep(0.35, 1.0, _squeal_k) * sp
	for pair in [[_squeal, screech * (0.62 + 0.08 * _flutter)], [_scrub, scrub * (0.55 + 0.06 * _flutter)]]:
		var pl: AudioStreamPlayer = pair[0]
		var vol: float = pair[1]
		if vol < 0.01:
			if pl.playing:
				pl.stop()
			continue
		if not pl.playing:
			pl.play(_srng.randf() * 1.5)   # (from somewhere in the loop: never the same start twice)
		pl.volume_db = linear_to_db(vol)
	_squeal.pitch_scale = 0.9 + 0.12 * _squeal_k + 0.1 * (sp - 0.7) + 0.015 * _flutter
	_scrub.pitch_scale = 0.75 + 0.35 * sp


func _rpm_for(v: float, top: float, g: int) -> float:
	return v / maxf(top, 1.0) * redline * 0.93 * RATIOS[g - 1] / RATIOS[RATIOS.size() - 1]


## Called every frame with the player's speed and pedals.
func drive(v: float, top: float, gas: bool, brake: bool, live: bool, dt: float) -> void:
	if _eng.is_empty():
		return
	_mx.lock()
	_drive(v, top, gas, brake, live, dt)
	_mx.unlock()


func _drive(v: float, top: float, gas: bool, brake: bool, live: bool, dt: float) -> void:
	_live = live
	_speed = v
	if _ev:
		_drive_ev(v, top, gas, brake, dt)
		return
	var idle := float(_v.idle)
	var n := RATIOS.size()
	var style := String(_v.shift)
	if _fresh:
		# a run starts at speed: in the gear a driver would be in for it, not in first at the limiter until the gas
		# was pressed (it showed GEAR 1 at 86 km/h with the rev bar in the red)
		_fresh = false
		gear = 1
		while gear < n and _rpm_for(v, top, gear) > redline * 0.8:
			gear += 1
		_rc = clampf(_rpm_for(v, top, gear), idle, redline)
		_rpm_s = _rc
	var prev_gear := gear
	if _cut_t > 0.0:
		_cut_t -= dt
		if _cut_t <= 0.0 and gas:
			_bark = float(_v.bark)   # the cut ends: the fuel it left in the pipe lights
	if _bark_t > 0.0:
		_bark_t -= dt
		if _bark_t <= 0.0:
			_bark = float(_v.bark)
	if _shift_t > 0.0:
		_shift_t -= dt
	else:
		# (up a gear near the limiter under power, or off the throttle when it would over-rev, as an automatic does)
		if gear < n and _rpm_for(v, top, gear) > redline * 0.95 and (gas or _rpm_for(v, top, gear) > redline * 1.02):
			gear += 1
			_shift_t = {"cut": 0.15, "quick": 0.13, "soft": 0.26, "auto": 0.42}.get(style, 0.26)
			if gas and (style == "cut" or (style == "quick" and float(_v.bark) > 0.0)):
				_cut_t = 0.085 if style == "cut" else 0.05   # flat out: the ignition is cut for the shift
			elif gas and style == "soft":
				_bark_t = 0.08   # (a manual's lift: the hot pipe pops as the throttle shuts and the clutch goes down)
		elif gear > 1 and _rpm_for(v, top, gear) < redline * 0.42:
			gear -= 1
			_shift_t = 0.16 if style != "auto" else 0.3
			if brake or not gas:
				_blip_t = 0.14 if style != "auto" else 0.08   # (an automatic matches the revs too, gently)
	var turbo: Array = _v.turbo if _v.turbo is Array else []
	if gear > prev_gear and style == "soft" and gas and not turbo.is_empty() and _boost > 0.45:
		_lift_off(turbo)   # (a manual's shift shuts the throttle on boost; a dual-clutch or an automatic does not)
	var target := _rpm_for(v, top, gear)
	if gear == 1 and v < 9.0:
		# pulling away: the clutch slips and holds the revs until the wheels catch up with them
		var launch := idle + (1900.0 if gas else 0.0)
		target = maxf(target, lerpf(launch, target, clampf(v / 9.0, 0.0, 1.0)))
	target = clampf(target, idle, redline)
	var rate := 16.0
	if _shift_t > 0.0:
		rate = {"cut": 18.0, "quick": 20.0, "soft": 9.0, "auto": 5.0}.get(style, 9.0)
	if _blip_t > 0.0:
		_blip_t -= dt
		target = minf(redline, target + 900.0)
	_rc = lerpf(_rc, target, 1.0 - exp(-dt * rate))
	var want_load := 1.0 if gas else 0.0
	if _shift_t > 0.08 and style in ["soft", "auto"]:
		want_load = 0.2 if style == "soft" else 0.6   # (the torque eased off for the shift)
	elif _shift_t > 0.1 and not gas:
		want_load = 0.0
	if _blip_t > 0.0:
		want_load = 0.7
	_tail(gas, want_load, gas and target >= redline * 0.995 and _shift_t <= 0.0, v, dt, turbo)


## The rest of a step, whoever worked out the revs (_rc): the limiter (`lim_on`: on it), the idle's hunting, the revs the
## rev counter shows, the load, the overrun, the exhaust's heat and the turbo.
func _tail(gas: bool, want_load: float, lim_on: bool, v: float, dt: float, turbo: Array) -> void:
	var idle := float(_v.idle)
	# the limiter: a hard one cuts the fuel until the revs fall, and they bounce off it; a soft one skips some
	# firings. synth cuts on its own clock (so the cut comes at a steady rate, not at the frame rate's whim); the rev
	# counter shows the bounce
	_lim_on = lim_on
	var bounce := 0.0
	if _lim_on:
		_rc = minf(_rc, redline)
		var lim: Array = _limiter()
		var per: float = lim[0]
		var duty: float = lim[1]
		var ph := fmod(_lim_ph, per) / per
		bounce = float(lim[2]) * redline * (ph / duty if ph < duty else (1.0 - ph) / (1.0 - duty))
	# a big cam's idle hunts slowly up and down (in the revs themselves: the rev counter shows it too)
	var ni := clampf(1.0 - (_rc - idle) / (idle * 0.6), 0.0, 1.0) * (1.0 - _load)
	_hunt += dt
	_hf = 1.0 + 0.006 * float(_v.lope) * ni * (sin(TAU * 0.7 * _hunt) + 0.5 * sin(TAU * 0.43 * _hunt + 1.0))
	rpm = _rc * _hf - bounce
	_cut = _cut_t > 0.0
	_load = lerpf(_load, want_load, 1.0 - exp(-dt * 14.0))
	var dc := 1.0 if (not gas and _rc > idle * 1.3 and v > 1.5 and _blip_t <= 0.0) else 0.0
	_decel = lerpf(_decel, dc, 1.0 - exp(-dt * 12.0))
	# a hot exhaust (a hard pull) is what pops on the overrun: it builds under load and cools off in a few seconds
	if _load > 0.5:
		_heat = minf(1.0, _heat + dt * _load * (0.3 + 0.7 * _rc / redline) / 1.2)
	else:
		_heat = maxf(0.0, _heat - dt / 3.5)
	if not turbo.is_empty():
		# the turbo spools with exhaust flow (load and revs) after its lag, and blows down fast when the throttle shuts
		var bt := clampf((_rc / redline - 0.22) / 0.4, 0.0, 1.0) * smoothstep(0.25, 0.9, _load)
		var up := (0.35 + 1.3 * _rc / redline) / maxf(float(turbo[1]), 0.05)
		_boost = move_toward(_boost, bt, dt * (up if bt > _boost else 3.5))
		if _load > 0.8 and _boost > 0.5:
			_lift_armed = true
		elif _lift_armed and _load < 0.35 and not gas:
			_lift_off(turbo)
	_snapshot()


## The drift tune: the engine as its drivetrain has it (DriftModel: `revs`, gear `g`, the throttle as applied and its
## limiter), in place of the gearbox drive() works out from the road speed, so the revs flare with wheelspin, bounce off
## the limiter and change gear when the drift car's box does. A change up on the throttle cuts the ignition (and barks)
## as drive()'s does; the revs through a change are the drivetrain's own (it matches them itself).
func drive_revs(v: float, revs: float, g: int, throttle: float, limiter: bool, live: bool, dt: float) -> void:
	if _eng.is_empty():
		return
	_mx.lock()
	_drive_revs(v, revs, g, throttle, limiter, live, dt)
	_mx.unlock()


func _drive_revs(v: float, revs: float, g: int, throttle: float, limiter: bool, live: bool, dt: float) -> void:
	_live = live
	_speed = v
	_fresh = false
	var idle := float(_v.idle)
	var gas := throttle > 0.3
	if _ev:
		gear = 1
		rpm = lerpf(rpm, clampf(revs, 0.0, redline), 1.0 - exp(-dt * 30.0))
		_rc = rpm
		_load = lerpf(_load, throttle, 1.0 - exp(-dt * 10.0))
		_decel = lerpf(_decel, 1.0 if (not gas and v > 1.0) else 0.0, 1.0 - exp(-dt * 8.0))
		_boost = 0.0
		_cut = false
		_snapshot()
		return
	var style := String(_v.shift)
	var turbo: Array = _v.turbo if _v.turbo is Array else []
	g = clampi(g, 1, RATIOS.size())
	if _cut_t > 0.0:
		_cut_t -= dt
		if _cut_t <= 0.0 and gas:
			_bark = float(_v.bark)
	if _bark_t > 0.0:
		_bark_t -= dt
		if _bark_t <= 0.0:
			_bark = float(_v.bark)
	if _shift_t > 0.0:
		_shift_t -= dt
	if g > gear:
		_shift_t = {"cut": 0.15, "quick": 0.13, "soft": 0.26, "auto": 0.42}.get(style, 0.26)
		if gas and (style == "cut" or (style == "quick" and float(_v.bark) > 0.0)):
			_cut_t = 0.085 if style == "cut" else 0.05
		elif gas and style == "soft":
			_bark_t = 0.08
		if style == "soft" and gas and not turbo.is_empty() and _boost > 0.45:
			_lift_off(turbo)
	elif g < gear:
		_shift_t = 0.16 if style != "auto" else 0.3
	gear = g
	# the revs: the drivetrain's, followed closely (its steps are 1/120 s; this only takes the edge off a long frame)
	_rc = lerpf(_rc, clampf(revs, idle * 0.85, redline), 1.0 - exp(-dt * 40.0))
	var want_load := throttle
	if _shift_t > 0.08 and style in ["soft", "auto"]:
		want_load = minf(want_load, 0.2 if style == "soft" else 0.6)
	# on the limiter: the drivetrain's cut, or the revs pinned at the redline with the throttle open; held a moment so the
	# synth's cut keeps its own steady clock through the drivetrain's bounce
	if limiter or (gas and revs >= redline * 0.985):
		_lim_hold = 0.12
	else:
		_lim_hold = maxf(_lim_hold - dt, 0.0)
	_tail(gas, want_load, _lim_hold > 0.0 and gas and _shift_t <= 0.0, v, dt, turbo)


## The limiter's cycle: [period s, share of it cut, the revs' fall (a share of the redline)]. A hard limiter cuts the
## fuel for a long while and the revs bounce; a soft one skips a firing here and there, quicker and shallower.
func _limiter() -> Array:
	return [0.075, 0.45, 0.035] if String(_v.limiter) == "hard" else [0.05, 0.35, 0.012]


## The throttle shut on boost: a blow-off valve's rush of air, or (without one) the compressor surging against the shut
## throttle, a fluttering chatter. Heard with the engine sound that is queued now.
func _lift_off(turbo: Array) -> void:
	_lift_armed = false
	if not _audible or quiet:
		return
	var kind := String(turbo[5]) if turbo.size() > 5 else "bov"
	var due := Time.get_ticks_usec() + int(_queued_s() * 1e6)
	var lv := clampf(_boost, 0.4, 1.0)
	if kind == "flutter":
		_due.append([due, "flutter", _rng.randf_range(0.92, 1.06) * (1.1 - 0.15 * float(turbo[0]) / 2.0), linear_to_db(lv) - 4.0 + float(_v.level)])
	else:
		_due.append([due, "blowoff", _rng.randf_range(0.95, 1.08), linear_to_db(lv) - 7.0 + float(_v.level)])


## The electric car: one fixed gear, the motor's speed follows the road speed, its whine follows the torque.
func _drive_ev(v: float, top: float, gas: bool, brake: bool, dt: float) -> void:
	gear = 1
	var target := clampf(v / maxf(top, 1.0) * redline * 1.03, 0.0, redline)
	rpm = lerpf(rpm, target, 1.0 - exp(-dt * 20.0))
	_rc = rpm
	var want := 1.0 if gas else (0.0 if v < 1.0 else 0.0)
	_load = lerpf(_load, want, 1.0 - exp(-dt * 10.0))
	_decel = lerpf(_decel, 1.0 if (not gas and v > 1.0) else 0.0, 1.0 - exp(-dt * 8.0))
	_boost = 0.0
	_cut = false
	_snapshot()


## What the bus and the aux players should be doing, kept for when the engine sound made now reaches the speaker.
func _snapshot() -> void:
	var t := Time.get_ticks_usec() / 1e6
	_snaps.append([t, _load, _rc, _boost, _speed, _decel, gear])
	if _snaps.size() > 40:
		_snaps.pop_front()


func _queued_s() -> float:
	if _pb == null or _ev:
		return 0.0
	return float(_cap - _pb.get_frames_available()) / RATE


func _process(delta: float) -> void:
	_mx.lock()
	_pump(delta)
	_mx.unlock()


func _pump(delta: float) -> void:
	var audible := _pb != null and not _sfx_off and not AudioServer.is_bus_mute(0)
	if not audible:
		if _audible:
			_audible = false   # nobody would hear it: the garage, the sound turned off in Settings, or the pause
			for k in _aux:
				(_aux[k] as AudioStreamPlayer).stop()
			_due.clear()
		_ease_cabin(delta)
		return
	if not _audible:
		_audible = true
		_skips = _pb.get_skips()
	_ease_cabin(delta)
	if _ev:
		# (no engine sound queued, but the motors' whine follows the drive as late as an engine's would: the same feel;
		# it fades in and out as the engine sound does)
		var tv := 0.0 if quiet else (1.0 if _live else 0.45)
		_vol_s += (tv - _vol_s) * (1.0 - exp(-delta / (0.06 if tv > _vol_s else 0.15)))
		_apply(_snap_at(Time.get_ticks_usec() / 1e6 - QUEUE))
		return
	var held := _hold
	_hold = false
	var sk := _pb.get_skips()
	if sk > _skips:
		if not held:
			_queue_s = minf(QUEUE_MAX, _queue_s + 0.03)   # (it ran dry: a slow frame; keep more queued for a while)
		_skips = sk
		if _cap - _pb.get_frames_available() < int(0.01 * RATE):
			_vol_s = 0.0   # (and what comes next fades in: it does not start on a step out of the silence)
	else:
		_queue_s = maxf(QUEUE, _queue_s - delta * 0.01)
	var queued := _cap - _pb.get_frames_available()
	var want := int(_queue_s * RATE) - queued
	if want > 16:
		_pb.push_buffer(synth(want))
	_pump_us = Time.get_ticks_usec()
	# the bus and the players as they were when the sound now reaching the mix was made
	var now := Time.get_ticks_usec()
	_apply(_snap_at(now / 1e6 - float(queued) / RATE))
	if quiet:
		_due.clear()   # (a paused replay: no blow-off left to come either)
	while not _due.is_empty() and int(_due[0][0]) <= now:
		var d: Array = _due.pop_front()
		play(String(d[1]), float(d[2]), float(d[3]))


func _snap_at(t: float) -> Array:
	var best: Array = []
	for s in _snaps:
		if float(s[0]) <= t:
			best = s
		else:
			break
	if best.is_empty() and not _snaps.is_empty():
		best = _snaps[0]
	return best


## The bus's grit, the intake opening on the cam, and the aux players, from one snapshot of the drive.
func _apply(s: Array) -> void:
	if s.is_empty():
		return
	var ld := float(s[1])
	var r := float(s[2]) / redline
	var bo := float(s[3])
	var sp := float(s[4]) / 70.0
	var vol := _vol_s
	var lv := db_to_linear(float(_v.level))
	if _dist:
		_dist.drive = (0.08 + 0.32 * float(_v.crack) * ld) * (0.6 + 0.4 * r)
	if int(_v.cam) > 0 and _cam_band >= 0:
		var on := float(s[2]) > float(_v.cam)
		var up := float(_v.cam_db) * (0.3 + 0.7 * ld) if on else 0.0
		if absf(up - _cam_up) > 0.01:
			_cam_up = up
			_eq.set_band_gain_db(_cam_band, _eq_car[_cam_band] + _cam_up + _cab * _cab_eq[_cam_band])
	var cab := _cab   # (the cockpit's share: the players eased in and out with the bus)
	var turbo: Array = _v.turbo if _v.turbo is Array else []
	var wl := 0.0
	var hl := 0.0
	if not turbo.is_empty():
		wl = float(turbo[4]) * bo * bo * (0.3 + 0.7 * ld) * vol * lv
		hl = 0.06 * sqrt(float(turbo[0])) * bo * (0.2 + 0.8 * ld) * vol * lv   # (two turbos' air is not twice as loud)
		# (the shaft never quite holds its speed: the whistle wavers a little)
		var tw := Time.get_ticks_msec() * 0.001
		var wob := 1.0 + 0.004 * sin(tw * 19.5) + 0.003 * sin(tw * 4.6)
		_aux_set("whistle", wl * lerpf(1.0, 0.35, cab), (float(turbo[2]) + (float(turbo[3]) - float(turbo[2])) * bo) * wob / 1000.0)
		_aux_set("hiss", hl * lerpf(1.0, 0.25, cab), (0.8 + 0.3 * bo) * lerpf(1.0, 0.7, cab))
	else:
		_aux_set("whistle", 0.0, 1.0)
		_aux_set("hiss", 0.0, 1.0)
	var w := float(_v.whine)
	_aux_set("whine", w * (0.25 + 0.75 * ld) * minf(1.0, sp * 4.0) * vol, float(s[2]) / 60.0 * 19.0 / 1000.0)
	# (in the cockpit the wind and the road are nearer and the engine further: louder, but darker through the glass)
	var dk := lerpf(1.0, 0.75, cab)
	# (the gusts and the road's surface never quite hold still: each wanders a little, slowly, so no stretch of their
	# loops comes round again in step, even on a long straight at a steady speed)
	_wander[0] = lerpf(_wander[0], _rng.randf_range(-1.0, 1.0), 0.02)
	_wander[1] = lerpf(_wander[1], _rng.randf_range(-1.0, 1.0), 0.02)
	var wd := (0.8 + 0.4 * minf(sp, 1.5)) * dk * (1.0 + WANDER * _wander[0])
	_aux_set("wind", 0.06 * sp * sp * vol * lerpf(1.0, 1.3, cab), wd)
	var rd := (0.75 + 0.5 * minf(sp, 1.5)) * dk * (1.0 + WANDER * _wander[1])
	_aux_set("road", 0.05 * minf(sp, 1.4) * vol * lerpf(1.0, 1.5, cab), rd)
	if _ev:
		# the motors' whine (their electrical frequency, 16 times the shaft's, and its slot harmonic, three times that)
		# and the reduction gear's mesh (10 times the shaft's), all locked to the motor's speed; louder under torque,
		# softer regenerating on the overrun (the slot harmonic and the inverter's hiss are what torque adds: on the
		# power the motor sings brighter)
		var f1 := 16.0 * float(s[2]) / 60.0
		var tq := ld + 0.25 * float(s[5])
		var g := (0.012 + 0.2 * tq) * minf(1.0, r * 12.0) * vol * lv * lerpf(1.0, 0.55, cab)
		var hi := lerpf(1.0, 0.3, cab)   # (in the cockpit the high slot harmonic is the first thing the floor stops)
		_aux_set("ev1", g, f1 / 1000.0)
		_aux_set("ev2", g * (0.1 + 0.6 * ld) * hi, f1 * 3.0 / 1000.0)
		_aux_set("ev3", g * 0.5 * lerpf(1.0, 1.4, cab), f1 * 0.625 / 1000.0)
		# (and the inverter's hiss, with a faint floor while the car stands switched on: its pumps and electronics)
		_aux_set("hiss", (0.015 + 0.04 * ld) * clampf(r * 4.0, 0.3, 1.0) * vol * lv * lerpf(1.0, 0.4, cab), 0.7 + 0.6 * r)
	else:
		for k in ["ev1", "ev2", "ev3"]:
			_aux_set(k, 0.0, 1.0)


var _cam_band := -1
var _wander := PackedFloat32Array([0.0, 0.0])   # the wind's and the road's slow waver (see WANDER and _apply)
## How far the wind's and the road's pitch waver (0.3 % on average): enough that a loop never comes round again in step
## (a few ms off after a pass is enough for noise), small enough not to be heard as a wobble or to blur the engine.
const WANDER := 0.05


func _aux_set(k: String, lin: float, pitch: float) -> void:
	var p: AudioStreamPlayer = _aux[k]
	if lin < 0.0003:   # (-70 dB: stopped only where nobody would hear it, so a fade dies away rather than stops)
		if p.playing:
			p.stop()
		return
	p.pitch_scale = clampf(pitch, 0.02, 16.0)
	p.volume_db = linear_to_db(lin)
	if not p.playing:
		p.play(_rng.randf() * 0.9 * p.stream.get_length())   # (from anywhere in its loop: never the same start twice)


## Renders n stereo frames of engine sound (the left pipe left, the right pipe right) from the current drive state.
func synth(n: int) -> PackedVector2Array:
	_mx.lock()   # (the guard thread may be making sound too)
	var fr := _synth(n)
	_mx.unlock()
	return fr


func _synth(n: int) -> PackedVector2Array:
	var nsl := _slot_ang.size()
	if _zero.size() < 2 * n:
		_zero.resize(2 * n)
	var out := _carry + _zero.slice(0, 2 * n)
	var target_vol := 0.0 if (quiet or _hold) else (1.0 if _live else 0.45)
	if nsl == 0 or (target_vol == 0.0 and _vol_s < 0.001):
		# the electric car, or the sound faded out (a paused replay): only what is left of the last pulses
		_vol_s = 0.0 if nsl > 0 else _vol_s
		_carry = out.slice(2 * n)
		out.resize(2 * n)
		return _to_frames(out, n)
	var vol0 := _vol_s
	# (in over 60 ms; out, for a paused replay, over 150 ms, so it dies away rather than stops)
	var vol1 := vol0 + (target_vol - vol0) * (1.0 - exp(-float(n) / RATE / (0.06 if target_vol > vol0 else 0.15)))
	_vol_s = vol1
	var lvl := db_to_linear(float(_v.level)) * 2.6
	var ld := _load
	var ov := _decel
	var rc := _rc
	var rr := rc / redline
	var idle := float(_v.idle)
	var near_idle := clampf(1.0 - (rc - idle) / (idle * 0.6), 0.0, 1.0) * (1.0 - ld)
	# how strong a firing is: from idle's to full load's; on the overrun (fuel cut) next to nothing but pumping
	var comb := 0.0 if _cut else (0.5 + 0.5 * ld) * (1.0 - 0.94 * ov)
	var pump := 0.55 * (0.35 + 0.65 * ov) * (1.0 - 0.6 * ld)
	if absf(comb - _kmix_on) > 0.01 or absf(pump - _kmix_off) > 0.01:
		_kmix_on = comb
		_kmix_off = pump
		for j in _kmix.size():
			_kmix[j] = _kon[j] * comb + _koff[j] * pump
			_kcut[j] = _koff[j] * 0.45
	var rasp := float(_v.rasp) * 0.3
	var nlev := rasp * ((0.15 + 0.85 * ld) * (1.0 - 0.7 * ov) * (1.0 if not _cut else 0.3) + 0.1 * ov * rr)
	nlev *= sqrt(0.0022 / (0.0022 + 0.005 * ov))
	var nspread := 0.8 * (1.0 - ov)   # (each burst a little different on throttle; on the overrun a steady breath)
	var nfl := (float(_v.hiss) * (0.01 + 0.1 * ld * rr + 0.025 * ov * rr) + 0.0035 * near_idle) * lvl * vol1
	# (the bright flow noise on the throttle; the dark one, a low breath, off it and at idle)
	var noff := 0 if ld > 0.4 else NOISE_N
	# (combustion varies most at idle, where the charge is thin and diluted, and least under full load)
	var rough := float(_v.rough) * (1.0 + 0.8 * (1.0 - ld) + 1.5 * ov + 1.0 * near_idle)
	var lope := float(_v.lope) * near_idle
	# no two firings come at quite the same moment (a few hundredths of a millisecond; a big cam's idle more)
	var jit := (0.012 + 0.08 * near_idle + 0.12 * rough + 0.25 * lope) * 0.006 * rc
	var cyl := maxi(1, int(_v.cyl))
	var pop_p := float(_v.pops) * _heat * ov * (0.4 + 0.6 * rr) / maxf(1.0, cyl * rc / 120.0)
	var bark := _bark
	_bark = 0.0
	# the limiter's cycle, on the sound's own clock
	var lim_on := _lim_on
	var lim: Array = _limiter()
	var lper: float = lim[0]
	var lduty: float = lim[1]
	var ldep: float = lim[2]
	var lhard := lduty > 0.4
	var lph := _lim_ph
	var lm := _lm if lim_on else 1.0   # (the crank's slowing and catching up on the limiter, a share of its speed)
	# the crank's speed through the buffer
	var r0 := _rpm_s
	var r1 := rc * _hf
	_rpm_s = r1
	var w := r0 * 6.0 / RATE
	var dw := (r1 - r0) * 6.0 / RATE / n
	var skw := float(_v.skew) * 0.001 * RATE
	# (a burst of flow noise dies in about 2 ms on the throttle; on the overrun the flow is a steadier breath, each burst
	# longer and weaker for the same energy, so the noise never piles up into something that sounds like a pop)
	var ntau := 0.0022 + 0.005 * ov
	var ndk := exp(-1.0 / (ntau * RATE))
	var natk := 0.25   # (a burst's front softened over a few samples: a hard edge on noise is a click's worth of HF)
	var km := _kmix
	var kc := _kcut
	var klen := _klen
	var nzt := _noise
	var rng := _rng
	var sang := _slot_ang
	var sbank := _slot_bank
	var samp := _slot_amp
	var pops := _pops
	var ang := _ang
	var nxt := _nxt
	var base := _base
	var si := _si
	var ni := _ni
	var el := _el
	var er := _er
	var elt := _elt
	var ert := _ert
	var cg := _cg
	var pacc := _pacc
	var pnext := _pnext
	var gv := vol0 * lvl
	var dgv := (vol1 - vol0) * lvl / n
	for i in n:
		ang += w * lm
		w += dw
		gv += dgv
		if ang >= nxt:
			# a cylinder fires: its pulse goes down its bank's pipe, a little different every time
			var fr := minf((ang - nxt) / (w * lm), 0.999)   # (how far past it this sample is, a fraction of one)
			var b: int = sbank[si]
			var g: float = samp[si] * gv * cg * (1.0 + rough * 1.7 * (rng.randf() + rng.randf() - 1.0))
			if lope > 0.0 and rng.randf() < 0.25 * lope:
				g *= rng.randf_range(0.45, 0.8)   # (a lazy burn: a big cam's overlap at idle)
			var kk := km
			if lim_on:
				# on the limiter: the cut (fuel off while the revs fall), then the firings again (the revs climb back)
				var ph := fmod(lph + float(i) / RATE, lper) / lper
				if ph < lduty:
					lm = 1.0 - ldep * ph / lduty
					if lhard or rng.randf() < 0.7:
						kk = kc
				else:
					lm = 1.0 - ldep * (1.0 - ph) / (1.0 - lduty)
			var nb := nlev * g * (1.0 + nspread * (rng.randf() - 0.5))
			var popk := PackedFloat32Array()
			var gp := 0.0
			# (the pops come at a rate with their gaps uneven, not at pure chance: a hot pipe crackles steadily)
			pacc += pop_p
			if bark > 0.0 or (pop_p > 0.0 and pacc >= pnext):
				var big := bark > 0.0 or rng.randf() < 0.3
				popk = pops[rng.randi_range(0, 5) + (0 if big else 6)]
				gp = gv * (bark * 1.2 if bark > 0.0 else rng.randf_range(0.6, 1.0) * (0.8 if big else 0.6))
				if bark <= 0.0:
					pacc = 0.0
					pnext = rng.randf_range(0.6, 1.4)
				bark = 0.0
				_npop += 1
			for side in 2:
				if b != 2 and b != side:
					continue
				var te := float(i) - fr + (skw if (side == 1 and b == 1) else 0.0)
				var i0 := ceili(te)
				var q := mini(int((float(i0) - te) * OVS), OVS - 1)
				var kb := (side * OVS + q) * klen
				var o := 2 * i0 + side
				for j in klen:
					out[o] += kk[kb + j] * g
					o += 2
				if side == 0:
					elt = nb
				else:
					ert = nb
				# a pop or a crackle: fuel lighting in the hot pipe on the overrun, or an ignition cut's bark
				if popk.size() > 0:
					var op := 2 * i0 + side
					for j in popk.size():
						out[op] += popk[j] * gp
						op += 2
			ni = (rng.randi() & (NOISE_N - 1)) | noff
			si += 1
			if si >= nsl:
				si = 0
				base += 720.0
				if lope > 0.0:
					cg = 1.0 + 0.8 * lope * (rng.randf() - 0.5)   # (the next cycle's strength)
				else:
					cg = 1.0
			nxt = base + sang[si] + jit * (rng.randf() - 0.5)
		# flow noise in each pipe: a burst with every pulse, and the steady rush of the flow
		ni = ((ni + 1) & (NOISE_N - 1)) | noff   # (each pipe reads its own stretch of the table it is on)
		elt *= ndk
		ert *= ndk
		el += (elt - el) * natk
		er += (ert - er) * natk
		var o2 := i + i
		out[o2] += nzt[ni] * (el + nfl)
		out[o2 + 1] += nzt[((ni + 7777) & (NOISE_N - 1)) | noff] * (er + nfl)
	_lim_ph = fmod(lph + float(n) / RATE, lper) if lim_on else 0.0
	_lm = lm
	_cg = cg
	_pacc = pacc if pop_p > 0.0 else 0.0
	_pnext = pnext
	_elt = elt
	_ert = ert
	if base > 72000.0:
		ang -= base
		nxt -= base
		base = 0.0
	_ang = ang
	_nxt = nxt
	_base = base
	_si = si
	_ni = ni
	_el = el
	_er = er
	_carry = out.slice(2 * n)
	out.resize(2 * n)
	return _to_frames(out, n)


## Interleaved floats (left, right, left, ...) to the frames the generator takes, in one copy: the bytes of a
## PackedVector2Array are the same floats after an 8-byte header (its type and length).
func _to_frames(lr: PackedFloat32Array, n: int) -> PackedVector2Array:
	if _hdr.is_empty():
		_hdr = var_to_bytes(PackedVector2Array([Vector2.ZERO])).slice(0, 8)
	_hdr.encode_u32(4, n)
	return bytes_to_var(_hdr + lr.to_byte_array())


func play(name: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not _sfx.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sfx[name]
			p.pitch_scale = pitch
			p.volume_db = vol_db
			p.play()
			return


## 16-bit mono at `rate`. With `loop`, the whole of `samples` loops (forward, from its first frame to its last), and one
## frame more is stored after the last, the first again: Godot's mixer plays the frame AT loop_end as the one after the
## loop's last. Godot 4.3 kept zeros after a WAV's data, so a loop whose loop_end was the end of its data dipped toward
## zero for a sample at every wrap; since 4.5 nothing is kept after it, so every wrap read 2 bytes past the end of the
## block. That was a click of whatever lay there, and on Android, whose allocator puts a block over 64 KiB whose size is
## a multiple of 16 right against a guard page, a crash: the drift tune's tyre squeal (108,800 bytes) and scrub
## (176,400) are such blocks, and the game closed a second or two into the first drift (reproduced on a computer with an
## allocator that places large blocks the same way). With the frame stored, what plays is the loop, exactly, over and
## over.
func _wav(samples: PackedFloat32Array, rate := RATE, loop := false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize((n + (1 if loop else 0)) * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(rate)
	w.stereo = false
	if loop:
		bytes.encode_s16(n * 2, bytes.decode_s16(0))
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	w.data = bytes
	return w


## The scoring sound: a whoosh of air past the car, the faster the closer. A band of noise whose pitch sweeps up as it
## comes and down as it goes (a resonant filter from 320 Hz up to 2.8 kHz and back down to 520), over a low rush of air
## for weight and a faint falling tone that gives it its "fwoosh". Made at the full rate (the top of it needs the room);
## the game plays it lower and louder for a bigger score.
func _make_whoosh() -> AudioStreamWAV:
	var rate := SFX_RATE
	var n := int(rate * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	var low2 := 0.0
	var band2 := 0.0
	var soft := 0.0
	var rush := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var env := smoothstep(0.0, 0.26, t) * pow(1.0 - smoothstep(0.26, 1.0, t), 1.6)
		var fc := 320.0 + 2480.0 * exp(-pow((t - 0.3) / 0.17, 2.0)) + 200.0 * t
		var f := 2.0 * sin(PI * fc / rate)
		var nz := _rng.randf() * 2.0 - 1.0
		# two resonant band-passes one after the other (about Q 2 each: a band that falls away steeply on both sides)
		low += f * band
		band += f * (nz - low - 0.5 * band)
		low2 += f * band2
		band2 += f * (band - low2 - 0.5 * band2)
		soft += (band2 - soft) * 0.42         # (and the top taken off, above about 4 kHz)
		rush += (nz - rush) * 0.035           # (the low rush of air, under 250 Hz)
		var tf := lerpf(560.0, 170.0, t)
		ph += TAU * tf / rate
		out[i] = (soft * 1.1 + rush * 1.4 + sin(ph) * 0.1) * env
	return _wav(_level(out, 0.42), rate)


## A multiplier's ping (each time it goes up a whole number): a bright, clean strike of glass, quick to open and a third
## of a second to ring out, with a quieter shimmer a twelfth and an octave and a half above it.
func _make_ping() -> AudioStreamWAV:
	var rate := SFX_RATE
	var buf := PackedFloat32Array()
	buf.resize(int(rate * 0.6))
	var f0 := 1568.0   # G6
	for i in buf.size():
		var t := float(i) / rate
		var open := 1.0 - exp(-t * 2200.0)
		var s := sin(TAU * f0 * t) * exp(-t * 9.0)
		s += sin(TAU * f0 * 3.0 * t) * 0.18 * exp(-t * 22.0)
		s += sin(TAU * f0 * 2.76 * t) * 0.12 * exp(-t * 30.0)
		s += (_rng.randf() * 2.0 - 1.0) * 0.25 * exp(-t * 1800.0)   # (the tick of the strike)
		buf[i] = s * open
	return _wav(_level(_room(buf), 0.34), rate)


## The ping's pitch for a multiplier of n (2 and up): a step up a major scale for each whole number.
const MAJOR := [0, 2, 4, 5, 7, 9, 11, 12]
static func ping_pitch(n: int) -> float:
	return pow(2.0, float(MAJOR[clampi(n - 2, 0, MAJOR.size() - 1)]) / 12.0)


## Tyres sliding on tarmac: a cluster of close, wavering tones (the rubber's stick-slip) over a rough hiss, a loop of
## 1.7 s whose ends are blended, so it repeats without a click.
func _make_squeal() -> AudioStreamWAV:
	# A tyre's screech is the tread sticking and slipping against the road, a self-excited judder of the tread blocks:
	# nearly regular (so it has a pitch, about 0.85 to 1.1 kHz, with its overtones), but never quite, so the pitch warbles
	# and wanders and the overtones are rough, and now and then the tread slips clean (a skipped beat or a short burst).
	# So: a train of stick-slip clicks whose spacing follows that wandering pitch with a jitter on each one, plus a little
	# hiss, rung through three resonances near the first three overtones (the tyre and the road ringing), with a random
	# chatter on the loudness as the tyre loads and unloads.
	var rate := 32000.0   # (its bands are under 3 kHz: this rate is plenty, and it is made quicker as the game starts)
	var T := 1.7
	var n := int(rate * T)
	var m := int(rate * 0.08)   # (made 80 ms longer, and that end blended into the start)
	var out := PackedFloat32Array()
	out.resize(n + m)
	var res := [[960.0, 6.0, 1.0], [1930.0, 7.0, 0.6], [2900.0, 6.0, 0.3]]   # centre, Q, level
	var st := []
	for r_ in res:
		st.append([0.0, 0.0, 0.0, 0.0])   # (low, band, drift, shake)
	var next_click := 0.0
	var click := 0.0
	var f0 := 960.0        # the judder's pitch...
	var f0_aim := 960.0    # ...wandering towards this
	var f0_t := 0.0
	var warble := 0.0      # (a phase: the pitch shakes 5-9 times a second)
	var chatter := 1.0
	var chat_s := 1.0
	var chat_t := 0.0
	var hiss_lp := 0.0
	var peak := 0.0
	for i in n + m:
		# the stick-slip: a click now and then, sometimes a short burst of them
		next_click -= 1.0
		var x := 0.0
		f0_t -= 1.0
		if f0_t <= 0.0:
			f0_t = rate * _rng.randf_range(0.12, 0.4)
			f0_aim = _rng.randf_range(850.0, 1100.0)
		f0 += (f0_aim - f0) * 0.0003
		warble += TAU * _rng.randf_range(5.0, 9.0) / rate
		if next_click <= 0.0:
			var slip := _rng.randf()
			click = _rng.randf_range(0.55, 1.0) * (1.6 if slip < 0.06 else 1.0)
			var pitch := f0 * (1.0 + 0.035 * sin(warble))
			next_click = rate / pitch * (1.0 + _rng.randfn(0.0, 0.07)) * (2.0 if slip > 0.97 else 1.0)
			x = click
		var nz := _rng.randf() * 2.0 - 1.0
		hiss_lp += 0.35 * (nz - hiss_lp)
		x += (nz - hiss_lp) * 0.22
		# the loudness chatters (the tyre loading and unloading, 6-16 times a second)
		chat_t -= 1.0
		if chat_t <= 0.0:
			chat_t = rate / _rng.randf_range(6.0, 16.0)
			chatter = _rng.randf_range(0.6, 1.0)
		var sig := 0.0
		for k in res.size():
			var r_: Array = res[k]
			var s_: Array = st[k]
			s_[2] = lerpf(float(s_[2]), _rng.randf_range(-1.0, 1.0), 0.00004)   # the slow drift of the band...
			s_[3] = lerpf(float(s_[3]), _rng.randf_range(-1.0, 1.0), 0.004)     # ...and its shake
			var fc := float(r_[0]) * (f0 / 960.0) * (1.0 + float(s_[2]) * 0.05 + float(s_[3]) * 0.015)
			var f := 2.0 * sin(PI * fc / rate)
			var q := 1.0 / float(r_[1])
			s_[0] = float(s_[0]) + f * float(s_[1])
			s_[1] = float(s_[1]) + f * (x - float(s_[0]) - q * float(s_[1]))
			sig += float(s_[1]) * float(r_[2])
		chat_s += (chatter - chat_s) * 0.0015   # (eased, so the chatter never clicks)
		var y := sig * chat_s
		out[i] = y
		peak = maxf(peak, absf(y))
	for i in m:
		var k2 := float(i) / float(m)
		out[i] = out[i] * k2 + out[n + i] * (1.0 - k2)
	out.resize(n)
	var g := 0.85 / maxf(peak, 0.0001)
	for i in n:
		out[i] = clampf(out[i] * g, -1.0, 1.0)
	return _wav(out, rate, true)


## The scrub: a tyre dragged sideways over the road, or spinning, roars more than it screeches: a broad rumble of
## rubber on grit (noise between about 120 and 900 Hz), grainy, with a slow surge in it.
func _make_scrub() -> AudioStreamWAV:
	var rate := SFX_RATE
	var T := 2.0
	var n := int(rate * T)
	var m := int(rate * 0.08)
	var out := PackedFloat32Array()
	out.resize(n + m)
	var lp1 := 0.0
	var lp2 := 0.0
	var hp := 0.0
	var surge := 0.0
	var grain := 0.0
	var peak := 0.0
	for i in n + m:
		var nz := _rng.randf() * 2.0 - 1.0
		lp1 += 0.11 * (nz - lp1)       # (about 900 Hz)
		lp2 += 0.11 * (lp1 - lp2)
		hp += 0.017 * (lp2 - hp)       # (less of what is below about 120 Hz)
		var band := lp2 - hp
		surge = lerpf(surge, _rng.randf_range(0.55, 1.0), 0.00008)
		if _rng.randf() < 0.004:
			grain = _rng.randf_range(0.6, 1.4)   # (bits of grit)
		grain = lerpf(grain, 1.0, 0.002)
		var y := band * surge * grain
		out[i] = y
		peak = maxf(peak, absf(y))
	for i in m:
		var k := float(i) / float(m)
		out[i] = out[i] * k + out[n + i] * (1.0 - k)
	out.resize(n)
	var g := 0.8 / maxf(peak, 0.0001)
	for i in n:
		out[i] = clampf(out[i] * g, -1.0, 1.0)
	return _wav(out, rate, true)


## Impact: low body thump, inharmonic metal ring and a little glass.
func _make_crash() -> AudioStreamWAV:
	var n := int(RATE * 1.0)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var partials := [[233.0, 0.25, 9.0], [377.0, 0.2, 7.0], [611.0, 0.16, 11.0], [1043.0, 0.1, 14.0], [1697.0, 0.06, 18.0]]
	for i in n:
		var t := float(i) / RATE
		var nz := _rng.randf() * 2.0 - 1.0
		lp += lerpf(0.45, 0.03, minf(1.0, t * 2.0)) * (nz - lp)
		var s := lp * exp(-t * 5.0) * 1.3
		s += sin(TAU * lerpf(80.0, 40.0, minf(1.0, t * 3.0)) * t) * exp(-t * 9.0) * 0.9
		for p in partials:
			s += sin(TAU * p[0] * t) * p[1] * exp(-t * p[2])
		if t > 0.05 and t < 0.5 and _rng.randf() < 0.004:
			s += nz * 0.6  # glass tinkle
		out[i] = s * 0.8
	return _wav(out)


const SFX_RATE := 44100.0  # the bells are made at the full rate: a sparkle on top needs the room


## One soft bell strike added into `buf` from sample `at`: an FM strike that settles to a pure tone, a quieter
## octave shimmer, a bright partial that dies at once and a two-millisecond tick for presence.
func _bell(buf: PackedFloat32Array, at: int, f0: float, gain: float, decay := 9.5, max_len := 0.5) -> void:
	var rate := SFX_RATE
	var n := mini(buf.size(), at + int(rate * max_len))  # (a bell is made for no longer than it is heard: this is built at start-up)
	for i in range(at, n):
		var t := float(i - at) / rate
		var env := (1.0 - exp(-t * 1100.0)) * exp(-t * decay)             # about a millisecond to open, then a soft fall
		if t > 0.01 and env < 0.0004:
			break  # (it has died away)
		var idx := 2.3 * exp(-t * 26.0)                                      # the FM depth: metallic at the strike, pure after
		var mod := sin(TAU * f0 * 3.5 * t)
		var tone := sin(TAU * f0 * t + idx * mod) * 0.78
		var shimmer := sin(TAU * f0 * 2.0 * t + 0.5 * idx * mod) * 0.4 * exp(-t * 12.0)
		var spark := sin(TAU * f0 * 5.02 * t) * 0.2 * exp(-t * 38.0)
		var tick := (_rng.randf() * 2.0 - 1.0) * exp(-t * 1100.0) * 0.3
		buf[i] += (tone + shimmer + spark + tick) * env * gain


## Adds a little room to a dry sound: three quiet, short echoes.
func _room(dry: PackedFloat32Array) -> PackedFloat32Array:
	var out := dry.duplicate()
	for e in [[0.019, 0.2], [0.043, 0.12], [0.071, 0.07]]:
		var d := int(SFX_RATE * float(e[0]))
		for i in range(d, dry.size()):
			out[i] += dry[i - d] * float(e[1])
	return out


## Brings the loudest sample to `peak`.
func _level(buf: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in buf:
		m = maxf(m, absf(v))
	var k := peak / m
	for i in buf.size():
		buf[i] *= k
	return buf


## The sound of a menu button going down: a short, soft, dry tick.
func _make_tick() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(SFX_RATE * 0.06))
	for i in buf.size():
		var t := float(i) / SFX_RATE
		buf[i] = (sin(TAU * 1750.0 * t) * 0.7 + sin(TAU * 2630.0 * t) * 0.3) * exp(-t * 110.0) * minf(1.0, t * 900.0)
	return _wav(_level(buf, 0.2), SFX_RATE)


## A soft, glassy bell (G5): the menus' and the game's little rewards (the game plays it higher or lower).
func _make_ding() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(SFX_RATE * 0.5))
	_bell(buf, 0, 784.0, 1.0)
	return _wav(_level(_room(buf), 0.32), SFX_RATE)


## A bigger reward (a boss beaten, an escape, a new highway): a rising three-note arpeggio with a last sparkle.
func _make_chime() -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(SFX_RATE * 1.25))
	var notes := [[784.0, 0.0, 0.9], [987.8, 0.085, 0.9], [1174.7, 0.17, 0.95], [1568.0, 0.27, 0.8]]
	for nt in notes:
		_bell(buf, int(SFX_RATE * float(nt[1])), float(nt[0]), float(nt[2]), 6.5, 0.55)
	return _wav(_level(_room(buf), 0.36), SFX_RATE)


## Glass breaking: a sharp snap, then a shower of small bright pieces landing.
func _make_glass() -> AudioStreamWAV:
	var n := int(RATE * 0.7)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := _rng.randf() * 2.0 - 1.0
		lp += 0.3 * (nz - lp)
		var hp := nz - lp  # (high-passed noise)
		out[i] = hp * exp(-t * 85.0) * 1.0 + hp * exp(-t * 7.0) * 0.1
	for k in 40:
		var at := int(RATE * pow(_rng.randf(), 1.8) * 0.55)  # (more early than late)
		var f := _rng.randf_range(2200.0, 6200.0)
		var dec := _rng.randf_range(35.0, 90.0)
		var amp := _rng.randf_range(0.1, 0.32) * (1.0 - float(at) / float(n))
		for j in int(RATE * 0.08):
			if at + j >= n:
				break
			var tt := float(j) / RATE
			out[at + j] += sin(TAU * f * tt) * exp(-tt * dec) * amp
	var m := 0.0001
	for v in out:
		m = maxf(m, absf(v))
	for i in n:
		out[i] *= 0.5 / m
	return _wav(out)


## One rise-and-fall of a police wail (played on repeat during a pursuit).
func _make_siren() -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var f := 640.0 + 520.0 * sin(PI * t)
		ph += f / RATE
		var env := minf(1.0, t * 20.0) * minf(1.0, (1.0 - t) * 20.0)
		out[i] = (sin(TAU * ph) * 0.7 + sin(TAU * ph * 2.0) * 0.15) * env * 0.35
	return _wav(out)


## A turbo's blow-off valve on lift-off: the boost let out in a rush, a bright hiss that opens with a slight flutter
## of the valve and dies away in under half a second.
func _make_blowoff() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 0.0
	var bd := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := _rng.randf() * 2.0 - 1.0
		var fc := 3800.0 - 1600.0 * minf(1.0, t / 0.4)
		var f := 2.0 * sin(PI * fc / RATE)
		lo += f * bd
		bd += f * (nz - lo - 0.45 * bd)      # (a band of noise around 2-4 kHz, falling as the pressure does)
		var env := minf(1.0, t / 0.008) * exp(-t / 0.13) * (0.82 + 0.18 * sin(TAU * 38.0 * t))
		out[i] = (bd * 0.8 + (nz - lo) * 0.25) * env
	return _wav(_level(out, 0.45))


## A turbo with no blow-off valve, on lift-off: the compressor surges against the shut throttle and the air chatters
## back through it, a fast flutter ("stu-tu-tu") of a dozen puffs that slows and fades in half a second, with the
## whistle falling under it.
func _make_flutter() -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 0.0
	var bd := 0.0
	var ph := 0.0
	var wph := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := _rng.randf() * 2.0 - 1.0
		var f := 2.0 * sin(PI * 1900.0 / RATE)
		lo += f * bd
		bd += f * (nz - lo - 0.6 * bd)
		ph += (17.0 - 7.0 * t / 0.6) / RATE    # (the chatter slows as the pressure falls)
		var puff := pow(maxf(0.0, sin(PI * fmod(ph, 1.0))), 6.0)
		wph += (5200.0 - 2600.0 * t / 0.6) / RATE
		var env := minf(1.0, t / 0.01) * exp(-t / 0.2)
		out[i] = (bd * puff * 1.1 + sin(TAU * wph) * 0.12 * exp(-t / 0.12)) * env
	return _wav(_level(out, 0.45))
