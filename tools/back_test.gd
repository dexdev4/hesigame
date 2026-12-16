extends Node
## Back in the real game, no window needed (a scene, not a --script, as the game needs its autoloads):
##   godot --headless --path . tools/back_test.tscn   (about a minute)
## On Android, Back (the Back key, or a swipe in from the side of the screen that Android takes for Back) reaches Godot as
## a back request: the root Window sends NOTIFICATION_WM_GO_BACK_REQUEST to every node and emits go_back_requested, and
## SceneTree quits on that signal unless application/config/quit_on_go_back is off. This sends the request the same way
## on every screen of the game and checks that the game never quits, and that each screen goes back one level the way its
## own BACK, DONE or close button does, or stays where it is where it must (the main menu, driving, a crash, the fuel stop,
## the upgrade pick, the first page of the tutorial's settings tour, while the screen dips to black). It also checks the
## game's own swipe in from the edge of the screen (touches through the real input path); that a scrub of the replay's
## timeline from either end is not one; that mid-drive the game takes a swipe from the side for steering like any other
## and leaves the pedal held; and that one press of the key or one swipe goes back once (the key's repeats, Android 16's
## second request as the key comes up, a swipe taken for Back by both Android and the game) while two quick presses of the
## key go back twice.
## If the game quits, the test says so as it is torn down and exits with 2. The game saves as it goes; the save on disk is
## put back as it was when the test ends. Exits non-zero if a check fails.

const Game := preload("res://scripts/game.gd")
const Hud := preload("res://scripts/hud.gd")
const GAP := (Game.BACK_GAP_MS + 60) / 1000.0  # seconds: past it, a back is not taken for the one before it again

var _fails := 0
var _checks := 0
var _skips := 0
var _game: Node
var _hud: Node
var _had_save := false
var _save_bytes := PackedByteArray()
var _finished := false


func check(ok: bool, what: String) -> void:
	_checks += 1
	print("  ", "ok      " if ok else "FAILED  ", what)
	if not ok:
		_fails += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func view() -> Vector2:
	return get_viewport().get_visible_rect().size


## Where the game is: its state and the screens showing, e.g. "MENU/menu", "PLAY/" or "PAUSED/pause".
func here() -> String:
	var on: Array[String] = []
	for k in _hud.screens:
		if (_hud.screens[k] as Control).visible:
			on.append(String(k))
	if _hud.tut_welcome_up():
		on.append("welcome")
	return "%s/%s" % [Game.S.keys()[_game.state], ",".join(on)]


## Still running a few frames on (had SceneTree quit, these frames would never come, and _exit_tree would say so).
func alive(what: String) -> void:
	var f0 := Engine.get_process_frames()
	await frames(3)
	check(Engine.get_process_frames() >= f0 + 3, what + ": the game is still running")


## The system's back request as Godot gives it (Window::_event_callback, WINDOW_EVENT_GO_BACK_REQUEST): the notification
## to every node, then the root's go_back_requested, which SceneTree quits on when quit_on_go_back is on.
func send_back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	get_tree().root.go_back_requested.emit()


## A back request alone: Android 16's back swipe (on Android 10 to 15 the swipe comes as the Back key: back_key). It first
## waits out the time in which the game takes a request for the one before it again, unless `fresh` is false.
func back(fresh := true) -> void:
	if fresh:
		await wait(GAP)
	send_back()
	await frames(2)


func key(pressed: bool, echo := false) -> void:
	var k := InputEventKey.new()
	k.keycode = KEY_BACK
	k.physical_keycode = KEY_BACK
	k.pressed = pressed
	k.echo = echo
	Input.parse_input_event(k)
	await frames(1)


## A press of Android's Back key as Godot 4.8 gives it: the key goes down and a back request follows in the same frame.
## With `android16` (Android 16, for a game that targets API level 36) a second request comes as the key comes up, just
## before its release reaches the game (or, with `late`, just after). `hold`: seconds between down and up.
func back_key(android16 := false, hold := 0.0, late := false, fresh := true) -> void:
	if fresh:
		await wait(GAP)
	await key(true)
	send_back()
	await frames(1)
	if hold > 0.0:
		await wait(hold)
	if android16 and not late:
		send_back()
	await key(false)
	if android16 and late:
		send_back()
	await frames(2)


## The Back key held down: a request as it goes down and another with each repeat.
func back_key_held(repeats: int) -> void:
	await wait(GAP)
	await key(true)
	send_back()
	for i in repeats:
		await wait(0.05)
		await key(true, true)
		send_back()
	await key(false)
	await frames(2)


## A finger: `at` is in the game's view; an event comes in the window's pixels, which the view is stretched over.
func touch(i: int, at: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = get_viewport().get_final_transform() * at
	t.pressed = pressed
	Input.parse_input_event(t)
	await frames(1)


func drag(i: int, to: Vector2, by: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	d.position = get_viewport().get_final_transform() * to
	d.relative = get_viewport().get_final_transform().basis_xform(by)
	Input.parse_input_event(d)
	await frames(1)


## A finger lands at `from` and moves `by` in `steps` moves, a move a frame, then (with `lift`) lets go.
func swipe(i: int, from: Vector2, by: Vector2, steps := 11, lift := true) -> void:
	await touch(i, from, true)
	for s in steps:
		await drag(i, from + by * float(s + 1) / steps, by / steps)
	if lift:
		await touch(i, from + by, false)


## The game's own back swipe: a finger lands 10 px from the left (side -1) or right (1) edge of the view, at 45% of its
## height (clear of the sliders), and moves 220 px inwards (in eleven moves, a move a frame, so that it goes back on the
## sixth; with `quick`, 240 px in two, so that it goes back on the first).
func edge_swipe(side: int, fresh := true, quick := false) -> void:
	if fresh:
		await wait(GAP)
	var x := 10.0 if side < 0 else view().x - 10.0
	if quick:
		await swipe(0, Vector2(x, view().y * 0.45), Vector2(-240.0 * side, 0.0), 2)
	else:
		await swipe(0, Vector2(x, view().y * 0.45), Vector2(-220.0 * side, 0.0))
	await frames(1)


## Two Backs that are one: `first`, then `second` straight after it (coroutines that do not wait first), from the camera
## adjuster, which one back takes to Settings. The game takes a back for the one before it again only within
## Game.BACK_GAP_MS of it, so the check means something only if the pair fits in that time: if a slow frame stretched it,
## the pair is tried again, and after four slow tries the check is skipped rather than failed.
func one_back(first: Callable, second: Callable, what: String) -> void:
	for attempt in 4:
		await two_down()
		await wait(GAP)
		var t0 := Time.get_ticks_msec()
		await first.call()
		await second.call()
		var took := Time.get_ticks_msec() - t0
		if took < Game.BACK_GAP_MS - 50:
			check(here() == "MENU/settings", "%s: one back (%s, the pair in %d ms)" % [what, here(), took])
			return
		print("  (the pair took %d ms, too near %d ms to tell: again)" % [took, Game.BACK_GAP_MS])
		await to_menu()
	_skips += 1
	print("  skipped ", what, ": every try took too long")


## From the main menu to the camera adjuster: two levels down (Settings, then the main menu).
func two_down() -> void:
	_game._on_act("settings", "")
	_game._on_act("cam_adjust", "")
	await frames(2)


func to_menu() -> void:
	if _hud.screens.camadj.visible:
		_game._on_act("cam_done", "")
	if _hud.screens.settings.visible:
		_game._on_act("settings_back", "")
	await frames(2)


func _restore_save() -> void:
	if _had_save:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_buffer(_save_bytes)
		f.close()
	elif FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))


func _ready() -> void:
	_had_save = FileAccess.file_exists(Save.PATH)
	if _had_save:
		_save_bytes = FileAccess.get_file_as_bytes(Save.PATH)
	Save.data = Save.defaults()   # (a fresh save, in memory: the first launch, which offers the tutorial)
	Save.data.cash = 54321
	await _run()
	_finished = true
	_restore_save()
	print("== %d checks, %d failed" % [_checks, _fails] + (", %d skipped (too slow to tell)" % _skips if _skips > 0 else ""))
	get_tree().quit(1 if _fails > 0 else 0)


## Torn down before the end: the game quit.
func _exit_tree() -> void:
	if _finished:
		return
	_finished = true
	print("  FAILED  the game quit (SceneTree quits on a back request with application/config/quit_on_go_back on)")
	print("== %d checks, %d failed" % [_checks + 1, _fails + 1])
	_restore_save()
	get_tree().quit(2)


func _run() -> void:
	print("== the project")
	check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "application/config/quit_on_go_back is off in project.godot")
	check(not get_tree().quit_on_go_back, "so the SceneTree does not quit on a back request (before the game sets it off itself too)")
	await back(false)
	await alive("a back request before the game has started")

	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_game)
	_hud = _game.hud
	await frames(60)
	check(not get_tree().quit_on_go_back, "the game keeps it off")

	print("== the first launch's welcome card")
	check(here() == "MENU/menu,welcome", "the card offering the tutorial is up, over the main menu (%s)" % here())
	await back()
	check(here() == "MENU/menu", "Back closes it as SKIP does: the main menu (%s)" % here())
	check(bool(Save.data.tutorial_done) and _game.tut.is_empty(), "the tutorial did not start, and is not offered at the next start (TUTORIAL on the main menu still has it)")

	print("== the main menu: Back does nothing")
	await back()
	check(here() == "MENU/menu", "a back request: Android 16's back swipe (%s)" % here())
	await back_key()
	check(here() == "MENU/menu", "the Back key, which is also how Android 10 to 15 send the back swipe (%s)" % here())
	await back_key(true, 0.6)
	check(here() == "MENU/menu", "the Back key on Android 16, held 0.6 s (%s)" % here())
	await edge_swipe(-1)
	check(here() == "MENU/menu", "the game's own swipe from the left edge (%s)" % here())
	await edge_swipe(1)
	check(here() == "MENU/menu", "and from the right edge (%s)" % here())
	await alive("the main menu after five Backs")

	print("== the menus: Back is the screen's own BACK or DONE")
	_game._on_act("help", "")
	await back()
	check(here() == "MENU/menu", "How to play: back to the main menu, as BACK (%s)" % here())
	_game._on_act("help", "")
	await edge_swipe(-1)
	check(here() == "MENU/menu", "and with the edge swipe (%s)" % here())
	_game._on_act("map", "")
	await back()
	check(here() == "MENU/menu", "the map: as BACK TO GARAGE (%s)" % here())
	var sel := String(Save.data.selected)
	for t in Hud.GARAGE_TABS:
		_game._on_act("garage", t[0])
		await frames(2)
		var was := here()
		await back()
		check(was == "GARAGE/garage" and here() == "MENU/menu", "the garage's %s tab: as DONE (%s -> %s)" % [t[1], was, here()])
	_game._on_act("garage", "cars")
	_hud.browse(1)
	await frames(2)
	await back()
	check(here() == "MENU/menu" and String(Save.data.selected) == sel, "looking at another car in the garage: as DONE, and the car you drive is still the one you chose (%s)" % here())
	for tab in ["controls", "display", "dev"]:
		_game._on_act("settings", tab)
		await back()
		check(here() == "MENU/menu", "Settings, %s page: as DONE (%s)" % [tab, here()])
	_game._on_act("settings", "display")
	await edge_swipe(1)
	check(here() == "MENU/menu", "and with the edge swipe from the right (%s)" % here())

	print("== Settings › Dev › RESET PROGRESS tapped once: Back calls it off")
	_game._on_act("settings", "dev")
	_game._on_act("dev", "reset")
	await back()
	check(here() == "MENU/settings" and _game._reset_armed == 0, "Back calls the reset off and stays on Settings, as it would close a dialog asking (%s)" % here())
	_game._on_act("dev", "reset")
	check(int(Save.data.cash) == 54321, "so the next tap only asks again: nothing is wiped ($%d)" % int(Save.data.cash))
	await back()
	await back()
	check(here() == "MENU/menu" and int(Save.data.cash) == 54321, "Back calls that off too, and the next Back is DONE (%s)" % here())
	_game._on_act("settings", "dev")
	_game._on_act("dev", "reset")
	_game._on_act("settings_back", "")
	_game._on_act("settings", "dev")
	_game._on_act("dev", "reset")
	check(int(Save.data.cash) == 54321, "DONE calls a reset tapped once off as well: a tap on coming back only asks again")
	_game._on_act("settings_back", "")

	print("== the camera adjuster and the pedal layout editor")
	await two_down()
	check(here() == "MENU/camadj" and not _game.garage.active, "Settings › Camera: the adjuster, over the road (%s)" % here())
	await back()
	check(here() == "MENU/settings" and not _hud._cam_adjusting and _game.garage.active, "Back: Settings over the garage again, as DONE (%s)" % here())
	_game._on_act("cam_adjust", "")
	_hud._set_cam_peek(true)
	await back()
	check(here() == "MENU/settings" and not _hud._cam_adjusting, "the same with its bars put away (%s)" % here())
	_game._on_act("pedal_edit", "")
	await frames(2)
	check(here() == "MENU/pedals" and _hud._editing, "Settings › Controls › EDIT ON-SCREEN LAYOUT (%s)" % here())
	await back()
	check(here() == "MENU/settings" and not _hud._editing, "Back: Settings, as DONE (%s)" % here())
	await back()
	check(here() == "MENU/menu", "and Back again: the main menu (%s)" % here())

	print("== one press of the key, or one swipe, goes back once; two go back twice")
	await two_down()
	await back_key(true, 0.6)
	check(here() == "MENU/settings", "Android 16, the Back key held 0.6 s: its requests as it goes down and as it comes up are one back (%s)" % here())
	await two_down()
	await back_key(true, 0.0, true)
	check(here() == "MENU/settings", "the same with the second request after the key's release has reached the game (%s)" % here())
	await two_down()
	await back_key_held(6)
	check(here() == "MENU/settings", "the Back key held down, six repeats: one back (%s)" % here())
	await two_down()
	await back_key()
	await wait(0.1)
	await back_key(false, 0.0, false, false)
	check(here() == "MENU/menu", "two quick presses of the key, 0.1 s apart: two backs (%s)" % here())
	await two_down()
	await back_key(true)
	await wait(0.1)
	await back_key(true, 0.0, false, false)
	check(here() == "MENU/menu", "and on Android 16 (%s)" % here())
	await two_down()
	await back()
	send_back()
	await frames(2)
	check(here() == "MENU/settings", "two requests at once with no key (the system asking twice for one swipe): one back (%s)" % here())
	await back()
	check(here() == "MENU/menu", "a request %.2f s later is a back of its own (%s)" % [GAP, here()])
	await one_back(edge_swipe.bind(-1, false, true), back.bind(false), "the game's edge swipe and a request for the same swipe")
	await one_back(edge_swipe.bind(1, false, true), back_key.bind(false, 0.0, false, false),
			"the edge swipe and the Back key straight after it, as Android 10 to 15 send a swipe")
	await one_back(back.bind(false), edge_swipe.bind(-1, false, true), "a request, then the edge swipe straight after it")
	await to_menu()
	await two_down()
	await edge_swipe(-1)
	await edge_swipe(1, false)
	check(here() == "MENU/menu", "two quick swipes of the game's own: two backs (%s)" % here())
	_game._on_act("help", "")
	_hud._block_clicks_until = Time.get_ticks_msec() + 2000   # (as at the end of a scroll: a tap is held back for a moment)
	await back()
	_hud._block_clicks_until = 0
	check(here() == "MENU/menu", "Back just after a menu was scrolled still goes back (a tap there is held back) (%s)" % here())
	await to_menu()

	print("== Back while the screen dips to black between places does nothing")
	_game._on_act("map", "")
	await wait(GAP)
	_game._on_act("drive", "")
	await back(false)
	check(_hud.curtain_busy() and here() == "MENU/map", "Back under the curtain to the highway: nothing is pressed under it (%s)" % here())
	await wait(1.0)
	check(here() == "PLAY/" and _game.run != null, "and the run starts as it would have (%s)" % here())

	print("== driving: Back and a swipe in from the side do nothing")
	await wait(1.0)
	await back()
	check(here() == "PLAY/", "a back request (Android 16's back swipe) does not pause (%s)" % here())
	await back_key()
	check(here() == "PLAY/", "nor does the Back key, which on Android 10 to 15 is how the back swipe comes too (%s)" % here())
	await back_key(true, 0.3)
	check(here() == "PLAY/", "nor the key on Android 16 (%s)" % here())
	var gas: Vector2 = (_hud.gas as Control).get_global_rect().get_center()
	await touch(1, gas, true)
	check(_game.in_gas, "a finger on the GAS pedal")
	await back()
	check(here() == "PLAY/" and _game.in_gas and _game.touches.has(1), "Back with the GAS held: still driving, still on the gas (%s)" % here())
	await wait(GAP)
	var y := view().y * 0.45
	await swipe(0, Vector2(12.0, y), Vector2(220.0, 0.0), 11, false)
	check(here() == "PLAY/" and _game.in_gas and _game.touches.has(1), "a swipe in from the left edge with the GAS held: still driving, still on the gas (%s)" % here())
	check(_game.touches.has(0) and _game.touches[0].role == "steer" and float(_game.touches[0].x) > 200.0, "and the swiping finger steers, as it does anywhere else on the screen")
	await touch(0, Vector2(232.0, y), false)
	await touch(1, gas, false)
	var gr: Rect2 = (_hud.gas as Control).get_global_rect()
	var p0 := Vector2(minf(gr.end.x - 3.0, view().x - 30.0), gr.get_center().y)
	await touch(1, p0, true)
	var on_gas: bool = _game.in_gas
	for s in 8:
		await drag(1, p0 - Vector2(130.0 * (s + 1) / 8.0, 0.0), Vector2(-130.0 / 8.0, 0.0))
	check(on_gas and _game.in_gas and _game.touches.has(1) and p0.x > view().x - Game.EDGE, "a finger on the GAS pedal %.0f px from the right edge, sliding 130 px in: still on the gas" % (view().x - p0.x))
	await touch(1, p0 - Vector2(130.0, 0.0), false)
	await edge_swipe(1)
	check(here() == "PLAY/", "a swipe in from the right edge with nothing held (%s)" % here())
	var phase := String(_game.run.phase)
	_game._begin_incoming(false)
	await frames(2)
	var incoming := String(_game.run.phase)
	await back()
	await edge_swipe(-1)
	check(here() == "PLAY/" and String(_game.run.phase) == incoming and incoming != phase, "a boss's countdown (%s): Back and the edge swipe do nothing (%s)" % [incoming, here()])
	Save.data.settings.drift_tip = false
	_game._drift_fit(true, true)
	await frames(2)
	var tip_up: bool = _hud._tip != null and _hud._tip.visible
	await back()
	check(tip_up and _hud._tip.visible and here() == "PLAY/", "the drift tune's first how-to: Back leaves it up (GOT IT closes it) and the car drives on (%s)" % here())
	_game._on_act("drift_tip", "")
	_game._drift_fit(false, true)
	await alive("driving after nine Backs and swipes")

	print("== paused: Back resumes, as RESUME")
	_game._on_act("pause", "")
	check(here() == "PAUSED/pause", "the pause menu (%s)" % here())
	await back()
	check(here() == "PLAY/", "Back: driving again (%s)" % here())
	_game._on_act("pause", "")
	await edge_swipe(-1)
	check(here() == "PLAY/" and _game.touches.is_empty(), "the edge swipe too, and its finger does not go on to steer (%s)" % here())
	_game._on_act("pause", "")
	_game._on_act("settings", "")
	await back()
	check(here() == "PAUSED/pause", "Settings from the pause menu: Back to the pause menu, as DONE (%s)" % here())
	_game._on_act("settings", "")
	_game._on_act("cam_adjust", "")
	await back()
	check(here() == "PAUSED/settings", "its camera adjuster: Back to Settings (%s)" % here())
	await back()
	await back()
	check(here() == "PLAY/", "then the pause menu, then the road (%s)" % here())

	print("== the replay viewer: Back is DONE")
	_game._on_act("pause", "")
	_game._on_act("replay", "")
	await frames(2)
	check(here() == "REPLAY/", "the run's replay, from the pause menu (%s)" % here())
	var bar: Rect2 = (_hud._rp.bar as Control).get_global_rect()
	# (the timeline runs to within 20 px of both edges: a scrub from either end of it, or from the margin beside it, starts
	# where a swipe in from the side would)
	for x in [10.0, bar.position.x + 6.0, view().x - 10.0, bar.end.x - 6.0]:
		var from := Vector2(x, bar.get_center().y)
		var inwards := 1.0 if x < view().x * 0.5 else -1.0
		var edge := minf(x, view().x - x)
		await wait(GAP)
		await swipe(0, from, Vector2(160.0 * inwards, 0.0), 8)
		check(edge < Game.EDGE and here() == "REPLAY/", "a scrub of the timeline that starts %.0f px from the %s edge and moves 160 px in: still in the replay (%s)"
				% [edge, "left" if inwards > 0.0 else "right", here()])
	await back()
	check(here() == "PAUSED/pause", "Back: the pause menu, as DONE (%s)" % here())
	_game._on_act("replay", "")
	_game._on_act("rp", "hide")
	await edge_swipe(1)
	check(here() == "PAUSED/pause", "with its controls hidden, the edge swipe too (%s)" % here())
	_game._on_act("resume", "")

	print("== the upgrade pick: Back does nothing (a card must be chosen)")
	_game._show_pick(Data.boss_info(_game.run.stage), false)
	var taken: int = _game.run.taken.size()
	await back()
	check(here() == "PICK/pick", "a back request (%s)" % here())
	await back_key()
	await edge_swipe(-1)
	check(here() == "PICK/pick" and _game.run.taken.size() == taken, "the Back key and the edge swipe: nothing chosen (%s)" % here())
	_game._apply_boon("score")
	check(here() == "PLAY/", "a card chosen: driving again (%s)" % here())

	print("== the fuel stop: Back does nothing (PAY & GO pays and drives off)")
	if _game.station.is_empty():
		_game._new_station(_game.player.z)
	_game.run.pit = {"step": "fuel"}
	_game._open_refuel()
	var fuel: float = _game.run.fuel
	await back()
	check(here() == "REFUEL/refuel", "a back request (%s)" % here())
	await back_key()
	await edge_swipe(1)
	check(here() == "REFUEL/refuel" and _game.run.fuel == fuel and float(_game.pump.bill) == 0.0, "the Back key and the edge swipe: still at the pump, nothing paid (%s)" % here())
	_game.run.pit = {}
	_game._on_act("quit", "")   # (END RUN)

	print("== the end of a run: Back is MAIN MENU")
	await frames(5)
	check(here() == "OVER/over", "the run is over (%s)" % here())
	var cash := int(Save.data.cash)
	await back()
	check(_hud.curtain_busy(), "Back: the screen dips to black, as it does for MAIN MENU")
	await wait(1.0)
	check(here() == "MENU/menu" and int(Save.data.cash) == cash, "and opens on the main menu, the run's earnings kept (%s)" % here())

	print("== the tutorial")
	_game._on_act("tutorial", "")
	await wait(1.0)
	var lesson: int = _game.tut.i
	await back()
	await edge_swipe(-1)
	check(here() == "PLAY/" and _game.tut.i == lesson, "its drive: Back and the edge swipe do nothing (%s, lesson %d)" % [here(), int(_game.tut.i) + 1])
	_game._tut_enter(Game.TUT_STEPS.size())
	await frames(2)
	check(here() == "PAUSED/tutset" and _game.tut.page == 0, "its settings tour (%s, page %d)" % [here(), int(_game.tut.page) + 1])
	await back()
	check(here() == "PAUSED/tutset" and _game.tut.page == 0, "Back on its first page does nothing: it has no ← BACK, and SKIP THE REST would end the tutorial (%s)" % here())
	_game._tut_act("next")
	await back()
	check(here() == "PAUSED/tutset" and _game.tut.page == 0, "on page 2: Back to page 1, as ← BACK (page %d)" % (int(_game.tut.page) + 1))
	_game._tut_act("next")
	_game._on_act("pedal_edit", "")
	await back()
	check(here() == "PAUSED/tutset" and _game.tut.page == 1 and not _hud._editing, "the layout editor opened from the tour: Back to the tour, as DONE (%s, page %d)" % [here(), int(_game.tut.page) + 1])
	_game._tut_act("prev")
	_game._tut_act("try")
	await back()
	await edge_swipe(1)
	check(here() == "PLAY/" and _game.tut.phase == "try", "trying the new steering on the road: Back and the edge swipe do nothing (the sign has BACK TO THE TOUR) (%s)" % here())
	_game._tut_act("next")
	_game._tut_act("garage")
	await frames(2)
	check(here() == "MENU/menu" and _game.tut.is_empty(), "GO TO THE GARAGE: the tutorial is over (%s)" % here())

	print("== a crash on the last life, and the run's end")
	_game._start_run()
	await wait(1.0)
	_game._test_crash = Time.get_ticks_msec() / 1000.0 + 0.1
	var waited := 0.0
	while _game.crash == null and waited < 5.0:
		await wait(0.05)
		waited += 0.05
	check(_game.crash != null, "the car has crashed")
	await back()
	await back_key()
	await edge_swipe(-1)
	check(_game.state == Game.S.PLAY and _game.crash != null and here() == "PLAY/", "Back, the Back key and the edge swipe during the crash do nothing (%s)" % here())
	waited = 0.0
	while _game.state != Game.S.OVER and waited < 20.0:
		await wait(0.1)
		waited += 0.1
	check(here() == "OVER/over", "the run is over (%s, after %.1f s)" % [here(), waited])
	await edge_swipe(1)
	await wait(1.0)
	check(here() == "MENU/menu", "the edge swipe is MAIN MENU too (%s)" % here())
	await alive("the end")
