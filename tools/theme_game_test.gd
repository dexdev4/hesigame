extends Node
## The music in the real game, no window needed (a scene, not a --script, as the game needs its autoloads):
##   godot --headless --path . tools/theme_game_test.tscn   (about half a minute: it waits for the music to play)
## tools/theme_music_test.gd plays the songs on their own; this runs the game itself and checks what its screens and its
## pause do to what comes out: the theme is heard in the main menu and the garage (the garage silences the engine, not the
## music), it plays on into a run, a chase song takes over, pausing in the middle of that crossfade holds both halves of
## it, ending the run from the pause menu fades the chase song out while the theme comes back, the menu after a run is
## heard, the sound setting switched off and on in a chase brings the chase song back, and off and on in the menu brings
## the theme back. What is heard is read where Godot measures the master bus after its mute
## (AudioServer.get_bus_peak_volume_left_db): a recording on the bus is taken before the mute and would not show it.
## The game saves as it goes; the save on disk is put back as it was when the test ends. Exits non-zero if a check fails.

const HEARD := -40.0  # dB: the master bus's peak above this is music coming out (silence reads -200)

var _fails := 0
var _checks := 0
var _game: Node
var _had_save := false
var _save_bytes := PackedByteArray()


func check(ok: bool, what: String) -> void:
	_checks += 1
	print("  ", "ok      " if ok else "FAILED  ", what)
	if not ok:
		_fails += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The loudest the master bus's output gets over `seconds` (after its mute: -200 while it is muted or silent).
func out_peak(seconds: float) -> float:
	var top := -200.0
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		top = maxf(top, AudioServer.get_bus_peak_volume_left_db(0, 0))
		await get_tree().process_frame
	return top


## The chase players that have a song going (playing, or paused with the game).
func chase_live() -> Array:
	var live := []
	for p: AudioStreamPlayer in _game.music._players:
		if p.has_stream_playback():
			live.append(p)
	return live


func full_chase_db() -> float:
	return BossMusic.DB + float(BossMusic.SONGS[_game.music.current].gain)


func _ready() -> void:
	_had_save = FileAccess.file_exists(Save.PATH)
	if _had_save:
		_save_bytes = FileAccess.get_file_as_bytes(Save.PATH)
	Save.data = Save.defaults()   # (a fresh save, in memory: the sound on, full volumes, the starter car)
	Save.data["tutorial_done"] = true
	await _run()
	if _had_save:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_buffer(_save_bytes)
		f.close()
	elif FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("== %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _run() -> void:
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_game)
	var theme: ThemeMusic = _game.theme
	var sfx := AudioServer.get_bus_index("SFX")

	print("== the main menu, as the game opens")
	var waited := 0.0
	while theme.level() < 1.0 and waited < 8.0:
		await wait(0.1)
		waited += 0.1
	check(_game.state == _game.S.MENU and _game.garage.active, "the main menu is up, over the garage")
	check(theme.sounding() and theme.level() == 1.0, "the theme plays, at full after its fade-in (%.1f s after the game started)" % waited)
	var pos := theme.position()
	var heard := await out_peak(1.5)
	check(heard > HEARD, "and it is heard: the master bus peaks at %.1f dB" % heard)
	check(not AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(sfx), "the garage mutes the SFX bus (no engine drone), not the master")

	print("== the garage")
	_game._on_act("garage", "")
	heard = await out_peak(1.5)
	check(_game.state == _game.S.GARAGE and heard > HEARD, "heard in the garage too (%.1f dB)" % heard)
	_game._on_act("menu", "")
	heard = await out_peak(1.0)
	check(_game.state == _game.S.MENU and heard > HEARD, "and back in the menu (%.1f dB)" % heard)
	check(theme.position() > pos + 3.5 and theme.position() < pos + 6.0, "one playback all along, never starting over (%.2f s -> %.2f s)" % [pos, theme.position()])

	print("== a run: the theme plays on")
	pos = theme.position()
	_game._start_run()
	await wait(1.0)
	check(_game.state == _game.S.PLAY and not AudioServer.is_bus_mute(sfx), "driving, the SFX on")
	check(theme.level() == 1.0 and theme.position() > pos + 0.8 and theme.position() < pos + 2.5, "the theme carries on (%.2f s -> %.2f s)" % [pos, theme.position()])

	print("== a boss's countdown, paused in the middle of the crossfade")
	_game._begin_incoming(false)
	await wait(1.0)
	var chase: AudioStreamPlayer = chase_live()[0] if chase_live().size() == 1 else null
	check(chase != null and chase.volume_db < full_chase_db() - 3.0 and theme.level() > 0.6 and theme.level() < 1.0, "a chase song swells in (%.1f dB) as the theme starts to fall (%.2f of full)" % [chase.volume_db if chase else -99.0, theme.level()])
	_game._pause()
	await wait(0.2)
	var lv := theme.level()
	var db := chase.volume_db if chase else 0.0
	heard = await out_peak(1.0)
	check(_game.state == _game.S.PAUSED and heard < -150.0, "paused: nothing comes out (%.1f dB)" % heard)
	check(chase != null and absf(chase.volume_db - db) < 0.05 and absf(theme.level() - lv) < 0.005, "both halves of the crossfade wait for the pause (the chase song %.1f -> %.1f dB, the theme %.3f -> %.3f)" % [db, chase.volume_db if chase else 0.0, lv, theme.level()])
	_game._resume()
	await wait(2.2)
	check(not theme.sounding() and chase != null and absf(chase.volume_db - full_chase_db()) < 0.3, "resumed, the crossfade finishes: the theme out, the chase song at full (%.1f dB)" % (chase.volume_db if chase else -99.0))

	print("== END RUN from the pause menu during the chase")
	_game._pause()
	await wait(0.3)
	_game._on_act("quit", "")
	check(_game.state == _game.S.OVER, "the run is over")
	await wait(1.25)
	check(chase != null and chase.has_stream_playback() and chase.volume_db < full_chase_db() - 6.0 and chase.volume_db > -60.0, "half way through its 2.5 s the chase song is fading (%.1f dB)" % (chase.volume_db if chase else -99.0))
	check(theme.sounding() and theme.level() > 0.95, "and the theme is back, nearly at full after 1.25 s (%.3f)" % theme.level())
	await wait(1.6)
	check(theme.level() == 1.0, "at full")
	check(chase_live().is_empty(), "after 2.5 s the chase song has stopped and let go of its file")
	heard = await out_peak(1.0)
	check(heard > HEARD, "the theme is heard on the run's end screen (%.1f dB)" % heard)

	print("== back to the menu after the run")
	_game._on_act("menu", "")
	waited = 0.0
	while _game.state != _game.S.MENU and waited < 3.0:
		await wait(0.1)
		waited += 0.1
	heard = await out_peak(1.0)
	check(_game.state == _game.S.MENU and heard > HEARD, "the menu after a run is heard (%.1f dB)" % heard)

	print("== the sound switched off and on during a chase")
	_game._start_run()
	await wait(0.5)
	_game._begin_incoming(false)
	await wait(3.0)
	check(not theme.sounding() and chase_live().size() == 1, "a chase is on")
	_game._pause()
	_game._on_act("toggle", "sound")
	check(chase_live().is_empty() and not theme.sounding(), "off: no music")
	_game._on_act("toggle", "sound")
	_game._resume()
	await wait(3.0)
	var back: Array = chase_live()
	check(back.size() == 1 and absf((back[0] as AudioStreamPlayer).volume_db - full_chase_db()) < 0.3 and not theme.sounding(), "on again: a chase song is back at full for the rest of the chase, the theme still waits")
	_game._pause()
	_game._on_act("quit", "")
	await wait(3.0)
	check(chase_live().is_empty() and theme.level() == 1.0, "and the theme comes back when the run ends")

	print("== the sound switched off and on in the menu")
	_game._on_act("menu", "")
	await wait(1.0)
	_game._on_act("toggle", "sound")
	await wait(0.2)   # (the bus's peak meter takes a moment to fall)
	heard = await out_peak(0.5)
	check(not theme.sounding() and heard < -150.0, "off: silence (%.1f dB)" % heard)
	_game._on_act("toggle", "sound")
	await wait(1.2)
	heard = await out_peak(0.5)
	check(theme.sounding() and theme.level() == 1.0 and heard > HEARD, "on: the theme comes back (%.1f dB)" % heard)
