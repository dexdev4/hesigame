class_name ThemeMusic
extends Node
## The game's own song, "Idle Under Orange Lights": the music of the menus and of the driving. It starts, from its quiet
## beginning, as the main menu first appears and plays on, never starting over, through the menus, the garage, a run, the
## fuel stops, the upgrade pick, the end of a run and the replays. A boss race or a police chase has its own music
## (BossMusic): as a chase song swells in the theme fades out and waits, and when the chase is over it comes back in as the
## chase song fades, at the start of its next section.
##
## The song is 121.4 s long, 96 bpm (a bar is 2.5 s): a quiet intro (0-15 s), a main part of three 12-bar sections whose
## first downbeats fall at 15.067, 45.067 and 75.067 s (each ends in a two-beat break), and an outro from 105.07 s that
## fades to silence. The intro plays once, then the main part over and over: at 105.000 s the song goes back to 15.000 s,
## exactly 36 bars earlier, so the beat carries on; both points lie in the tail of a section's closing break, 67 ms before
## the next downbeat, and the outro and the silence after it are never heard. The engine makes the jump itself, to the
## sample: with `loop` on and `bpm` and `beat_count` set, an AudioStreamMP3 goes back to `loop_offset` once it has played
## `beat_count` beats, overlapping the 256 samples (6 ms) that would have followed.
##
## The file is loaded on a worker thread as soon as this node is ready, so the first frame does not wait for it; the song
## starts as soon as it is in.

signal faded(rising: bool, from: float, secs: float)  # in (`from`: where in the song, or -1: from where it was) or out

const PATH := "res://assets/audio/idle_under_orange_lights.mp3"
const TITLE := "Idle Under Orange Lights"
const DB := BossMusic.DB  # the level it plays at, as the chase songs...
const GAIN := 0.0         # ...and its trim: its main part is -13.1 LUFS, 1.2 dB under the chase songs, so a chase lifts
const BPM := 96.0
const LOOP_BEATS := 168   # the loop ends 168 beats in (105.000 s)...
const LOOP_START := 15.0  # ...and goes back to here, 144 beats (36 bars) earlier
## Where it comes back in after a chase: the loop start and the same point in the next two sections, each 67 ms before
## the section's first downbeat.
const SECTIONS: Array[float] = [15.0, 45.0, 75.0]
const FIRST_FADE := 1.0              # s: in at launch, and when the sound is switched back on
const OUT_FADE := BossMusic.FADE_IN  # s: out while a chase song swells in
const BACK_MIN := 1.0                # s: back in after a chase over half of the chase song's fade-out, within these
const BACK_MAX := 3.0

## The game's sound setting: off, the song stops at once (it keeps its place, and comes back in at its next section).
var enabled := true:
	set(v):
		if v == enabled:
			return
		enabled = v
		if v:
			_come_in(FIRST_FADE)
		else:
			_halt()
## A chase is on: its music plays instead.
var chasing := false

var _player: AudioStreamPlayer
var _stream: AudioStreamMP3
var _tween: Tween
var _level := 0.0      # how loud, 0..1 of full (an amplitude: the fades are worked out on it)
var _on := false       # the song has a playback: it is sounding, fading, or paused with the game
var _wanted := false   # the menu has appeared: the song is wanted from now on
var _started := false  # it has played (until then it starts from its beginning)
var _at := 0.0         # where it stopped (s into the song)
var _paused := false   # paused with the game
var _loading := false
var _failed := false   # the file did not load (it is not asked for again)
var _pending := 0.0    # the fade it comes in with once the file is in (0: not wanted yet)


func _init() -> void:
	EngineAudio.ensure_buses()
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = -80.0
	add_child(_player)


func _ready() -> void:
	set_process(_loading)  # (it only watches the loader thread)
	if enabled:
		_load()


## The loop, set on the loaded song (here rather than in its .import, so that it sits beside SECTIONS, which come from the
## same measurements).
static func configure(s: AudioStreamMP3) -> void:
	s.loop = true
	s.bpm = BPM
	s.beat_count = LOOP_BEATS
	s.bar_beats = 4
	s.loop_offset = LOOP_START


## The sample the engine goes back at, at `rate` samples a second (as AudioStreamPlaybackMP3 works it out: the beats times
## the rate times 60, over the tempo, rounded down).
static func loop_end_frame(rate: int) -> int:
	return int(LOOP_BEATS * rate * 60 / BPM)


## Where the song comes back in, having stopped at `at`: the start of the next section, round to the first after the last.
static func next_section(at: float) -> float:
	for s in SECTIONS:
		if s > at + 0.001:
			return s
	return SECTIONS[0]


## How long it takes to come back in when the chase song fades out over `fade` seconds. The chase song's fade is shaped in
## decibels (BossMusic.stop): it is 10 dB down after 27% of it and 20 dB down after 39%, so the theme rises over half of it,
## on an equal-power curve, which keeps the two together within 2.1 dB of full all the way through (over the whole fade it
## would dip by 5.7 dB). Never quicker than a second (a song coming in quicker sounds switched on) nor slower than three
## (a bar and a bit: longer, and the section's first bar would be lost under the fade).
static func back_fade(fade: float) -> float:
	return clampf(fade * 0.5, BACK_MIN, BACK_MAX)


## The main menu is up: the song starts (once; after that it carries on).
func begin() -> void:
	if _wanted:
		return
	_wanted = true
	_come_in(FIRST_FADE)


## A chase starts (the song fades out over OUT_FADE, as the chase song swells in, and waits) or is over (it comes back in
## as the chase song fades out over `fade`). Asked again for what is already so, nothing changes: the game asks for the end
## of a chase at every run start and every return to the menu.
func chase(on: bool, fade := 6.0) -> void:
	if on == chasing:
		return
	chasing = on
	if on:
		_go_out()
	else:
		_come_in(back_fade(fade))


## Paused with the game (the fades wait too).
func set_paused(p: bool) -> void:
	if p == _paused:
		return
	_paused = p
	if _player != null:
		_player.stream_paused = p
	if _tween != null and _tween.is_valid():
		if p:
			_tween.pause()
		else:
			_tween.play()


## Where the song is (s), and whether it has a playback.
func position() -> float:
	return _player.get_playback_position() if _on else _at


func sounding() -> bool:
	return _on


func level() -> float:
	return _level


func _come_in(secs: float) -> void:
	if not enabled or not _wanted or chasing:
		return
	if _stream == null:
		_pending = secs
		_load()
		return
	if not _on:
		var from := next_section(_at) if _started else 0.0
		_player.play(from)
		_player.stream_paused = _paused
		_on = true
		_started = true
		_set_level(0.0)
		faded.emit(true, from, secs)
	elif _level < 1.0:
		faded.emit(true, -1.0, secs * (1.0 - _level))  # (it was still fading out: it rises again from where it is)
	else:
		return
	_fade(true, secs)


func _go_out() -> void:
	if not _on:
		return
	faded.emit(false, _player.get_playback_position(), OUT_FADE * _level)
	_fade(false, OUT_FADE)


## A fade from where the level is now, at the pace of a full one lasting `full` seconds: in on an equal-power curve; out
## holding on a little longer than that (cos of the square), since the chase song's swell, shaped in decibels, is mostly in
## its last second, which keeps the two together within 3.6 dB of full.
func _fade(rising: bool, full: float) -> void:
	_kill()
	var l0 := _level
	var secs := full * ((1.0 - l0) if rising else l0)
	if secs <= 0.0:
		_set_level(1.0 if rising else 0.0)
		if not rising:
			_hold()
		return
	_tween = create_tween()
	if rising:
		_tween.tween_method(func(s: float) -> void: _set_level(l0 + (1.0 - l0) * sin(s * PI * 0.5)), 0.0, 1.0, secs)
	else:
		_tween.tween_method(func(s: float) -> void: _set_level(l0 * cos(s * s * PI * 0.5)), 0.0, 1.0, secs)
		_tween.tween_callback(_hold)
	if _paused:
		_tween.pause()


func _set_level(v: float) -> void:
	_level = clampf(v, 0.0, 1.0)
	_player.volume_db = DB + GAIN + linear_to_db(_level) if _level > 0.0001 else -80.0


## Faded out for a chase: the playback stops where it is (the song stays loaded; it is the game's main track).
func _hold() -> void:
	_tween = null
	_at = _player.get_playback_position()
	_player.stop()
	_on = false


## Silence at once (the sound has been switched off).
func _halt() -> void:
	_kill()
	_pending = 0.0
	if _on:
		_at = _player.get_playback_position()
		_player.stop()
		_on = false
		faded.emit(false, _at, 0.0)
	_set_level(0.0)


func _kill() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _load() -> void:
	if _stream != null or _loading or _failed:
		return
	if ResourceLoader.load_threaded_request(PATH) == OK:
		_loading = true
		set_process(true)
	else:
		_got(load(PATH))


func _process(_delta: float) -> void:
	var status := ResourceLoader.load_threaded_get_status(PATH)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	_loading = false
	_got(ResourceLoader.load_threaded_get(PATH) if status == ResourceLoader.THREAD_LOAD_LOADED else load(PATH))


func _got(res: Resource) -> void:
	_stream = res as AudioStreamMP3
	if _stream == null:
		_failed = true
		push_warning("theme music: %s did not load" % PATH)
		return
	configure(_stream)
	_player.stream = _stream
	var secs := _pending if _pending > 0.0 else FIRST_FADE
	_pending = 0.0
	_come_in(secs)
