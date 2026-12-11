extends SceneTree
## Plays the theme for real (on the engine's silent audio driver, which still mixes) and checks what the player hears:
## `godot --headless --path . --script tools/theme_music_test.gd` (about a minute: it waits for the music to play).
##
## The theme starts from its beginning and fades in; the calls the game makes at every run start and return to the menu
## leave it playing as it was; a chase fades it out as the chase song swells in, and the end of the chase brings it back
## at the start of its next section, as quickly as it promises; a quick rematch and a chase that ends while it is still
## fading out turn it round without a jump; the sound setting, the pause and the Music volume work. Then the seam: the mix
## is recorded (an AudioEffectRecord on the master bus) across the loop, from 101 s round to 19.5 s, and the audio after
## the jump is checked against the song played straight from 15 s (to the sample), against the outro (which must not be
## what plays), and for a gap or a click at the join. `-- --save-mix=DIR` also writes the recordings there as WAVs.

const RATE := 44100

var _fails := 0
var _checks := 0
var _rec := AudioEffectRecord.new()
var _save_dir := ""


func check(ok: bool, what: String) -> void:
	_checks += 1
	print("  ", "ok      " if ok else "FAILED  ", what)
	if not ok:
		_fails += 1


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save-mix="):
			_save_dir = a.substr(11)
			DirAccess.make_dir_recursive_absolute(_save_dir)
	EngineAudio.ensure_buses()
	AudioServer.add_bus_effect(0, _rec)
	print("== the loop as the engine works it out (mix rate %d Hz)" % AudioServer.get_mix_rate())
	check(AudioServer.get_mix_rate() == RATE, "the mix runs at the song's rate (no resampling: the recordings line up to the sample)")
	var end_frame := ThemeMusic.loop_end_frame(RATE)
	check(end_frame == 4630500, "the loop ends at sample %d = %.6f s" % [end_frame, end_frame / float(RATE)])
	check(ThemeMusic.LOOP_START == 15.0 and is_equal_approx(end_frame / float(RATE) - ThemeMusic.LOOP_START, 90.0), "and goes back to 15.000 s: 90 s, 36 bars of 2.5 s, earlier")
	check(ThemeMusic.SECTIONS == [15.0, 45.0, 75.0], "it comes back in at 15, 45 or 75 s")
	var nexts := {0.0: 15.0, 5.0: 15.0, 14.9: 15.0, 15.0: 45.0, 44.9: 45.0, 52.0: 75.0, 75.0: 15.0, 90.0: 15.0, 104.99: 15.0}
	var bad := []
	for at: float in nexts:
		if ThemeMusic.next_section(at) != nexts[at]:
			bad.append("%.2f -> %.1f" % [at, ThemeMusic.next_section(at)])
	check(bad.is_empty(), "the next section after where it stopped, round to the first after the last %s" % str(bad))
	check(ThemeMusic.back_fade(0.5) == 1.0 and ThemeMusic.back_fade(1.0) == 1.0 and ThemeMusic.back_fade(2.5) == 1.25 and ThemeMusic.back_fade(6.0) == 3.0 and ThemeMusic.back_fade(20.0) == 3.0, "back in over half the chase song's fade, 1 to 3 s (0.5 and 1 -> 1, 2.5 -> 1.25, 6 -> 3)")

	print("== launch: the song starts from its beginning and fades in")
	await process_frame  # (the tree is up: the game adds the theme from its own _ready, inside the tree)
	var t := ThemeMusic.new()
	var events: Array = []
	t.faded.connect(func(rising: bool, from: float, secs: float) -> void: events.append([rising, from, secs]))
	var t0 := Time.get_ticks_usec()
	root.add_child(t)
	t.begin()  # (as the game does: in _go_menu, the same frame)
	var took := (Time.get_ticks_usec() - t0) / 1000.0
	check(took < 20.0, "creating it and starting it does not wait for the file (%.1f ms)" % took)
	var waited := 0
	while not t.sounding() and waited < 300:
		await process_frame
		waited += 1
	var t1 := (Time.get_ticks_usec() - t0) / 1000.0
	print("  it began %.0f ms (%d frames) after it was asked, once the worker thread had the file" % [t1, waited])
	check(t.sounding(), "it plays")
	check(events.size() == 1 and events[0][0] and events[0][1] == 0.0 and events[0][2] == ThemeMusic.FIRST_FADE, "in from 0.0 s over %.1f s %s" % [ThemeMusic.FIRST_FADE, str(events)])
	var stream := t._stream
	check(stream != null and stream.loop and stream.bpm == ThemeMusic.BPM and stream.beat_count == ThemeMusic.LOOP_BEATS and stream.loop_offset == ThemeMusic.LOOP_START, "its stream has the loop set (loop, %.0f bpm, %d beats, back to %.1f s)" % [stream.bpm, stream.beat_count, stream.loop_offset])
	check(t._player.bus == "Music", "it plays on the Music bus (the Music volume)")
	await wait(0.35)
	var p1 := t.position()
	var l1 := t.level()
	check(p1 > 0.1 and p1 < 1.0, "from its beginning (%.2f s in)" % p1)
	check(l1 > 0.2 and l1 < 0.95, "fading in (%.2f of full, %.1f dB)" % [l1, t._player.volume_db])
	await wait(0.9)
	check(t.level() == 1.0 and is_equal_approx(t._player.volume_db, ThemeMusic.DB + ThemeMusic.GAIN), "at full volume after a second (%.2f dB)" % t._player.volume_db)

	print("== a run starts, the menu comes back: it plays on")
	var before := t.position()
	t.chase(false, 0.5)  # (_start_run: _boss_music(false, 0.5))
	t.chase(false, 1.0)  # (_go_menu: _boss_music(false, 1.0))
	t.begin()
	await wait(0.3)
	check(events.size() == 1, "no fade, no new start (%d log lines)" % events.size())
	check(t.position() > before + 0.15 and t.position() < before + 0.6 and t._player.playing and t.level() == 1.0, "the same playback goes on (%.2f s -> %.2f s)" % [before, t.position()])

	print("== a chase starts: the theme fades out as the chase song swells in")
	var m := BossMusic.new()
	m.forced = 0
	root.add_child(m)
	await wait(0.5)  # (the chase song is loaded ahead, as in the game)
	m.play()
	t.chase(true)
	check(events.size() == 2 and not events[1][0] and is_equal_approx(events[1][2], ThemeMusic.OUT_FADE), "out over %.1f s %s" % [ThemeMusic.OUT_FADE, str(events[1])])
	var chase_p := m.get_child(m._cur) as AudioStreamPlayer
	await wait(1.25)
	check(t.sounding() and t.level() > 0.6 and t.level() < 0.99, "half way: the theme still carries (%.2f of full) while the chase song comes up (%.1f dB)" % [t.level(), chase_p.volume_db])
	await wait(1.4)
	var full_chase := BossMusic.DB + float(BossMusic.SONGS[0].gain)
	check(not t.sounding() and not t._player.playing, "after 2.5 s the theme has stopped")
	check(absf(chase_p.volume_db - full_chase) < 0.3, "and the chase song is at full volume (%.1f dB)" % chase_p.volume_db)
	check(t._stream != null and t._player.stream == t._stream, "the theme's song stays loaded")
	var held := t.position()
	t.chase(true)  # (asked again for the same chase: a rematch's _boss_music(true), say)
	check(events.size() == 2, "a chase that goes on changes nothing")
	await wait(0.5)
	check(t.position() == held and not t._player.playing, "it stays where it stopped (%.2f s) while the chase goes on" % held)

	print("== the chase is over (a won race: the chase song fades out over 6 s): the theme comes back at its next section")
	var want := ThemeMusic.next_section(held)
	m.stop(6.0)
	t.chase(false, 6.0)
	check(events.size() == 3 and events[2][0] and events[2][1] == want and events[2][2] == 3.0, "in from %.1f s (the next section after %.2f s) over 3.0 s %s" % [want, held, str(events[2])])
	await wait(0.25)
	check(t.position() >= want and t.position() < want + 0.5, "at the start of the section (%.2f s)" % t.position())
	var lb := t.level()
	check(lb > 0.05 and lb < 0.4, "rising (%.2f of full after a quarter of a second)" % lb)
	await wait(1.25)
	check(t.level() > 0.65 and t.level() < 0.95, "past half way while the chase song dies away (%.2f; the chase song %.1f dB)" % [t.level(), chase_p.volume_db])
	await wait(1.7)
	check(t.level() == 1.0 and t._player.playing, "back at full volume after 3 s")

	print("== a quick rematch: a chase starts again while the theme is still coming back")
	t.chase(true)
	m.play()
	await wait(2.6)
	check(not t.sounding(), "out")
	held = t.position()
	want = ThemeMusic.next_section(held)
	m.stop(6.0)
	t.chase(false, 6.0)
	await wait(1.0)
	var mid := t.level()
	var pos_mid := t.position()
	var n_log := events.size()
	m.play()
	t.chase(true)  # (the rematch, a second into the theme's return)
	check(events.size() == n_log + 1 and not events[-1][0] and absf(events[-1][2] - ThemeMusic.OUT_FADE * mid) < 0.05, "it turns round: out from %.2f of full over %.2f s %s" % [mid, ThemeMusic.OUT_FADE * mid, str(events[-1])])
	await wait(0.2)
	check(t.sounding() and t.level() < mid and t.position() > pos_mid and t.position() < pos_mid + 0.5, "from where it was, without a jump (%.2f s -> %.2f s, %.2f of full)" % [pos_mid, t.position(), t.level()])
	await wait(2.4)
	check(not t.sounding(), "and out")

	print("== a chase that ends while the theme is still fading out")
	held = t.position()
	m.stop(2.5)
	t.chase(false, 2.5)
	check(events[-1][0] and events[-1][1] == ThemeMusic.next_section(held) and events[-1][2] == 1.25, "in from %.1f s over 1.25 s (the end of a run: fade 2.5) %s" % [ThemeMusic.next_section(held), str(events[-1])])
	await wait(1.4)
	check(t.level() == 1.0, "full after 1.25 s")
	t._player.seek(52.0)  # (somewhere in the middle section)
	await wait(0.1)
	m.play()
	t.chase(true)
	await wait(1.8)
	var lo := t.level()
	var pos_lo := t.position()
	m.stop(3.0)
	t.chase(false, 3.0)  # (a police car that gave up: _trap_pull_out)
	check(events[-1][0] and events[-1][1] == -1.0 and absf(events[-1][2] - 1.5 * (1.0 - lo)) < 0.05, "it rises again from %.2f of full, over %.2f s %s" % [lo, 1.5 * (1.0 - lo), str(events[-1])])
	await wait(0.2)
	check(t.position() > pos_lo and t.position() < pos_lo + 0.5 and t.level() > lo, "from where it was (%.2f s -> %.2f s), no jump to a section" % [pos_lo, t.position()])
	await wait(1.5)
	check(t.level() == 1.0 and t._player.playing, "back at full volume")
	t._player.seek(80.0)  # (the last section: it comes back round at the first)
	await wait(0.1)
	m.play()
	t.chase(true)
	await wait(2.6)
	held = t.position()
	m.stop(1.0)
	t.chase(false, 1.0)  # (back to the menu during a chase)
	check(held > 80.0 and events[-1][0] and events[-1][1] == 15.0 and events[-1][2] == 1.0, "stopped at %.1f s, in from 15.0 s over 1.0 s %s" % [held, str(events[-1])])
	await wait(1.1)

	print("== the sound setting")
	t.enabled = false
	m.enabled = false
	check(not t.sounding() and not t._player.playing and t._player.volume_db <= -80.0, "off: silence at once")
	held = t.position()
	await wait(0.3)
	t.enabled = true
	check(t.sounding() and events[-1][0] and events[-1][1] == ThemeMusic.next_section(held) and events[-1][2] == ThemeMusic.FIRST_FADE, "on: back in from %.1f s over %.1f s %s" % [ThemeMusic.next_section(held), ThemeMusic.FIRST_FADE, str(events[-1])])
	await wait(1.1)
	t.chase(true)
	await wait(0.3)
	t.enabled = false
	t.enabled = true
	await wait(0.2)
	check(not t.sounding(), "switched off and on during a chase: it stays out")
	t.chase(false, 1.0)
	check(t.sounding(), "and comes in when the chase is over")
	await wait(1.1)
	m.enabled = true

	print("== the pause")
	t.set_paused(true)
	var at := t.position()
	await wait(0.4)
	check(absf(t.position() - at) < 0.03, "it stands still while the game is paused (%.2f s -> %.2f s)" % [at, t.position()])
	t.set_paused(false)
	await wait(0.4)
	check(t.position() > at + 0.2 and t._player.playing, "and goes on when it is resumed (%.2f s)" % t.position())
	t.chase(true)
	await wait(1.5)
	var lp := t.level()
	t.set_paused(true)
	await wait(0.5)
	check(lp < 0.95 and absf(t.level() - lp) < 0.01, "a fade waits for the pause too (%.2f -> %.2f)" % [lp, t.level()])
	t.set_paused(false)
	await wait(1.3)
	check(not t.sounding(), "and finishes after it")
	m.stop(0.1)
	t.chase(false, 1.0)
	await wait(1.1)
	var lines := events.size()
	await wait(0.2)
	check(events.size() == lines, "%d log lines in all, none while it simply plays" % lines)
	m.halt()
	t.enabled = false
	print("  log: ", events)

	await _seam(stream)
	print("== %d checks, %d failed" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## The loop for real: the mix recorded across the jump, compared with the song played straight.
func _seam(stream: AudioStreamMP3) -> void:
	print("== the seam")
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = stream  # (the theme's own stream: loaded once, with the loop as ThemeMusic sets it)
	root.add_child(p)

	# where the song is as it plays from 104 s: up to 105.000 s and never beyond, then from 15.000 s
	p.play(104.0)
	var top := 0.0
	var after := -1.0
	var t_end := Time.get_ticks_msec() + 1600
	while Time.get_ticks_msec() < t_end:
		await process_frame
		var pos := p.get_playback_position()
		if pos >= 104.0:
			top = maxf(top, pos)
		elif pos > 1.0 and after < 0.0:
			after = pos
	p.stop()
	check(top > 104.9 and top <= 105.0 + 1e-6, "the song plays up to 105.000 s and no further (%.4f s at most)" % top)
	check(after >= 15.0 and after < 15.2, "and then from 15.000 s (%.4f s at the first look after)" % after)

	var a := await _record(p, 101.0, 8.7)   # across the seam: 101 -> 105 = 15 -> 19.5 s
	var b := await _record(p, 15.0, 4.8)    # the song played straight from 15 s
	stream.loop = false
	var d := await _record(p, 105.0, 1.6)   # what would have followed: the outro
	ThemeMusic.configure(stream)
	EngineAudio.set_volumes(0.5, 1.0)
	var b2 := await _record(p, 15.0, 2.2)   # the Music volume at half
	EngineAudio.set_volumes(1.0, 1.0)
	p.queue_free()
	if a.is_empty() or b.is_empty() or d.is_empty() or b2.is_empty():
		check(false, "the recordings came back")
		return
	var sa := _start(a)
	var sb := _start(b)
	var sd := _start(d)
	var sb2 := _start(b2)
	print("  recordings: %.2f s, %.2f s, %.2f s, %.2f s; the song starts %d, %d, %d, %d samples in" % [a.m.size() / float(RATE), b.m.size() / float(RATE), d.m.size() / float(RATE), b2.m.size() / float(RATE), sa, sb, sd, sb2])
	var seam := sa + 4 * RATE  # where 105.000 s falls in the recording that started at 101.000 s
	check(seam + 4 * RATE < a.m.size() and sb + 4 * RATE < b.m.size(), "the recordings are long enough")
	if seam + 4 * RATE >= a.m.size() or sb + 4 * RATE >= b.m.size():
		return

	# after the seam: the song from 15 s, to the sample
	var skip := 2205  # (50 ms: past the 256-sample overlap of the jump and the volume ramp a playback starts with)
	var lag := _best_lag(a.m, seam + skip, b.m, sb + skip, 4096, 441)
	var r := _corr(a.m, seam + skip + lag, b.m, sb + skip, 3 * RATE)
	check(absi(lag) <= 88, "after the seam the recording lines up with the song played from 15.000 s %d samples (%.2f ms) from where 105.000 s falls" % [lag, lag * 1000.0 / RATE])
	check(r > 0.999, "and matches it over 3 s (correlation %.6f)" % r)
	var diff := 0.0
	for i in range(1024, RATE):  # (past the jump's 256-sample overlap, and the volume ramp over the first 512 the straight one starts with)
		diff = maxf(diff, maxf(absf(a.l[seam + lag + i] - b.l[sb + i]), absf(a.r[seam + lag + i] - b.r[sb + i])))
	check(diff < 1e-4, "sample for sample (largest difference over a second %.6f; a 16-bit step is 0.000031)" % diff)
	var ro := _best_lag_corr(a.m, seam + skip, d.m, sd + skip, 4096, 88)
	check(ro < 0.5, "it is not the outro, which follows 105 s in the file (correlation with it %.3f)" % ro)

	# no gap, no click at the join
	var win := 441  # 10 ms
	var dbs := PackedFloat32Array()
	var lowest := 0.0
	for k in range(-50, 50):
		var v := _rms_db(a.m, seam + k * win, win)
		dbs.append(v)
		lowest = minf(lowest, v)
	var step := absf(dbs[50] - dbs[49])
	print("  10 ms loudness either side of the join (dBFS): ", " ".join(PackedStringArray(Array(dbs.slice(44, 56)).map(func(x: float) -> String: return "%.1f" % x))))
	check(lowest > -40.0, "no gap: no 10 ms within half a second of the join below -40 dBFS (the quietest %.1f dBFS)" % lowest)
	check(step < 6.0, "the loudness carries across the join (%.1f dB between the 10 ms either side; both are the tail of a break)" % step)
	var run_seam := _silent_run(a, seam - 2205, 4410)
	var run_all := _silent_run(a, sa + skip, a.m.size() - sa - skip - 2205)
	check(run_seam < 44, "no run of near-silent samples at the join (longest under -60 dBFS: %d samples; %d anywhere in the recording)" % [run_seam, run_all])
	var jumps := PackedFloat32Array()
	var jump_seam := 0.0
	for i in range(sa + skip, a.m.size() - 1):
		var j := maxf(absf(a.l[i + 1] - a.l[i]), absf(a.r[i + 1] - a.r[i]))
		if absi(i - seam) <= 220:
			jump_seam = maxf(jump_seam, j)
		else:
			jumps.append(j)
	jumps.sort()
	var p999 := jumps[int(jumps.size() * 0.999)]
	check(jump_seam < p999, "no click: the biggest step from one sample to the next within 5 ms of the join (%.4f) is smaller than the music's own 99.9th percentile (%.4f; its largest %.4f)" % [jump_seam, p999, jumps[-1]])

	# the Music volume
	var half := _rms_db(b2.m, sb2 + skip, 2 * RATE - skip) - _rms_db(b.m, sb + skip, 2 * RATE - skip)
	check(absf(half + 6.02) < 0.2, "the Music volume at half takes it down by %.2f dB (6.02 expected)" % -half)

	if _save_dir != "":
		for pair in [["seam", a], ["from15", b], ["outro", d], ["half", b2]]:
			(pair[1].wav as AudioStreamWAV).save_to_wav("%s/%s.wav" % [_save_dir, pair[0]])
		print("  recordings written to ", _save_dir)


## Plays `p` from `from` for `secs` seconds with the master bus recorded (from a little before it starts).
func _record(p: AudioStreamPlayer, from: float, secs: float) -> Dictionary:
	_rec.set_recording_active(true)
	await wait(0.15)
	p.play(from)
	await wait(secs)
	_rec.set_recording_active(false)
	p.stop()
	var wav := _rec.get_recording()
	if wav == null:
		return {}
	var data := wav.data
	var n := data.size() / 4
	var l := PackedFloat32Array()
	var r := PackedFloat32Array()
	var m := PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	m.resize(n)
	for i in n:
		var x := data.decode_s16(i * 4) / 32768.0
		var y := data.decode_s16(i * 4 + 2) / 32768.0
		l[i] = x
		r[i] = y
		m[i] = 0.5 * (x + y)
	await process_frame
	return {"l": l, "r": r, "m": m, "wav": wav}


## The first sample of the song in a recording: the first sound after the 50 ms of digital silence before it (a
## recording can open with a few milliseconds left over from the one before).
func _start(rec: Dictionary) -> int:
	var l: PackedFloat32Array = rec.l
	var r: PackedFloat32Array = rec.r
	var quiet := 0
	for i in l.size():
		if absf(l[i]) > 3.5 / 32768.0 or absf(r[i]) > 3.5 / 32768.0:
			if quiet >= 2205:
				return i
			quiet = 0
		else:
			quiet += 1
	return 0


func _corr(a: PackedFloat32Array, ai: int, b: PackedFloat32Array, bi: int, n: int) -> float:
	n = mini(n, mini(a.size() - ai, b.size() - bi))
	var ab := 0.0
	var aa := 0.0
	var bb := 0.0
	for i in n:
		var x := a[ai + i]
		var y := b[bi + i]
		ab += x * y
		aa += x * x
		bb += y * y
	return ab / sqrt(aa * bb + 1e-30)


## The shift of `a` (within +-`search` samples) that best matches `b`.
func _best_lag(a: PackedFloat32Array, ai: int, b: PackedFloat32Array, bi: int, n: int, search: int) -> int:
	var best := -2.0
	var lag := 0
	for k in range(-search, search + 1):
		var c := _corr(a, ai + k, b, bi, n)
		if c > best:
			best = c
			lag = k
	return lag


func _best_lag_corr(a: PackedFloat32Array, ai: int, b: PackedFloat32Array, bi: int, n: int, search: int) -> float:
	return _corr(a, ai + _best_lag(a, ai, b, bi, n, search), b, bi, n)


func _rms_db(x: PackedFloat32Array, from: int, n: int) -> float:
	var s := 0.0
	for i in range(from, from + n):
		s += x[i] * x[i]
	return 10.0 * log(s / n + 1e-12) / log(10.0)


## The longest run of samples with both channels under -60 dBFS.
func _silent_run(rec: Dictionary, from: int, n: int) -> int:
	var l: PackedFloat32Array = rec.l
	var r: PackedFloat32Array = rec.r
	var run := 0
	var longest := 0
	for i in range(from, from + n):
		if absf(l[i]) < 0.001 and absf(r[i]) < 0.001:
			run += 1
			longest = maxi(longest, run)
		else:
			run = 0
	return longest
