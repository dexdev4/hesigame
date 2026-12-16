extends Node3D
## Redline Rush main script: driving physics, traffic, the boss race,
## scoring, run flow, camera and touch input.
##
## Logic uses "road coordinates": x = metres from the centre line, z = metres
## travelled. Nodes are placed relative to the player every frame (the player
## is always at the scene origin), so the highway never runs out and floats
## never lose precision.

enum S { MENU, GARAGE, PLAY, PAUSED, PICK, OVER, REPLAY, REFUEL }


class Vehicle:
	var x := 0.0
	var z := 0.0
	var v := 0.0
	var vx := 0.0
	var w := 1.8
	var l := 4.4
	var lane := 0
	var tlane := 0
	var cruise := 25.0
	var sig_t := 0.0
	var lc_t := 5.0
	var ahead := false
	var passed := false
	var min_clear := 99.0
	var cut := false
	var hit := false
	var braking := false
	var truck := false
	var is_boss := false
	var title := ""
	var is_cop := false
	var id := 0
	var yielding := false  # pulling over for the police
	var hold_t := 0.0      # how long it has waited at the lane line for the lane it is moving into to clear
	var acc := 0.0         # a traffic car's speeding up (+) or braking (-), m/s²: the pedal, which eases on and off (see _update_traffic)
	var m_a := 0.0         # test aid (_brake_stats): that, as a passenger feels it (smoothed over about 0.12 s)...
	var m_lvl := 0         # ...how hard it is braking by that (0 not, 1 hard: 7 m/s² or more, 2 beyond what a car can do: 10 or more)...
	var m_fast := 99.0     # ...and how long ago it last went faster than 12 m/s
	var shape_id := "sedan"  # which outline its hit box has (Data.SHAPES, HitShape)
	var mass := 0.0          # how heavy it is in a crash against an ordinary car (CarStats.REF_KG): 0 = what its shape weighs (Wreck.MASS)
	var wreck: Wreck = null  # once it has been hit: a rigid body that slides and spins by itself (no longer driven)
	var reach_h := 0.9       # how far it reaches sideways of its x right now, and where its rearmost point is along
	var reach_z := 0.0       # the road: what the traffic following it goes by (they differ from w and z for a turned wreck)
	var yaw := 0.0         # heading (radians, + = nose right): the player's comes from its steering
	var yaw_rate := 0.0
	var steer := 0.0       # front road-wheel angle (radians)
	var course := 0.0      # direction of travel (radians); lags the heading in a slide
	var b_ahead := false   # boss scoring: this car is ahead of the boss
	var b_min := 99.0      # closest the boss got while passing it
	var b_cut := false
	var model: CarModel


## The last-life crash: the car has lost control and slides and spins on its tyres, its body rocking on its
## springs, until it stops. Road coordinates, like everything else.
class Crash:
	var t := 0.0
	var body: Wreck          # the car as a rigid body: where it is, how it moves and turns (the middle of the car)
	var vel: Vector2:        # x: across the road, y: along it (m/s)
		get:
			return body.vel
		set(v):
			body.vel = v
	var yaw: float:          # heading, radians, + = nose to the right
		get:
			return body.yaw
		set(v):
			body.yaw = v
	var yaw_rate: float:
		get:
			return body.w
		set(v):
			body.w = v
	var roll: float:         # the body on its springs: radians, + = right side up...
		get:
			return body.roll
	var pitch: float:        # ...and + = nose down
		get:
			return body.pitch
	var settled := false


class Run:
	var wrecked := false     # the car has taken all the damage it can: the run is over, whatever lives are left
	var wear_warned := 0     # how far the car's wear has been pointed out in this run (1: 75%, 2: 90%)
	var stage := 1
	var score := 0
	var dist := 0.0
	var stage_dist := 0.0
	var stage_score := 0
	var lives := 3
	var mods := {"accel": 1.0, "brake": 1.0, "handling": 1.0, "top": 1.0, "score": 1.0, "traffic": 1.0, "eco": 1.0,
		"miss": 1.0, "mult": 1.0, "speed": 1.0, "fuel_price": 1.0, "mileage": 1.0, "density": 1.0, "dmg": 1.0, "wear_fx": 1.0, "rival": 1.0}
	var taken: Array = []    # the upgrades chosen in this run (a "once" upgrade is not offered again)
	var clean_m := 0.0       # metres driven since the last hit (Clean licence)
	var shield := 0          # hits the crumple zone will absorb
	var armour := 0.0        # extra seconds of protection after a hit
	var radar := false       # the radar jammer is fitted: it warns of a police speed check SpeedTrap.WARN metres ahead
	var clear_t := 0.0       # traffic stays away while this runs down
	var combo_time := 3.5
	var combo := 0
	var combo_t := 0.0
	var phase := "cruise"  # or "boss"
	var cash_bonus := 0
	var time := 0.0          # seconds played (the autotest's economy lines)
	var fuel_burnt := 0.0    # litres burnt in the run
	var hits := 0            # collisions with a car or the rail
	var invuln := 1.5
	var bosses := 0
	var speed_acc := 0.0
	var dying := 0.0
	var rematch_t := 0.0
	var inc_t := 0.0        # countdown until the boss or police arrives
	var inc_cop := false     # what is coming (kept secret until it arrives)
	# boss race
	var b_len := Data.BOSS_RACE_LENGTH
	var b_dist := 0.0
	var b_score := 0
	var b_rival := 0
	var b_total := 0
	var b_next := 1.0
	var b_info := {}
	var b_skill := 0.0
	var b_edge := 1.25     # how generously this boss's driving is scored (Data.boss_edge)
	var b_combo := 0
	var b_combo_t := 0.0
	var b_speed_acc := 0.0
	var b_drip := 0.0          # points the rival is still to be given for how it drives (see _boss_award): they come in over a second or two
	var b_drip_acc := 0.0
	# police pursuit
	var cop_t := 0.0
	var cop_due := false     # a pursuit happened this stage, so the next trigger is the boss (only the --cop test aid has a pursuit take a stage's trigger)
	var cop_trap := false    # the pursuit came from a speed check: it breaks in on the middle of a stage, so the stage's progress stays
	var siren_t := 0.0
	# fuel
	var fuel := 0.0          # litres in the tank
	var fuel_warned := 0     # low-fuel warnings given so far (at 25 % and 10 %)
	var fuel_paid := 0       # dollars spent on fuel this run
	var fuel_from_run := 0   # ...of which came out of this run's earnings
	var dry_t := 0.0         # seconds stood still with an empty tank
	# the drift tune (a rare boss reward)
	var drift := false       # fitted: the car is a rear-drive drift car (DriftModel) and every point counts Data.DRIFT_SCORE times
	var cash_pts := 0        # the points without that: what the run's money, a stage's target and a boss race go by
	var ds := DriftScore.new()   # the drift chain going on (its points, multiplier and angle): banked when it ends, lost in a hit
	var pit := {}            # pulling in to the pumps, refuelling, pulling out
	var pit_skip := -1.0     # a fuel stop the player has chosen to pass
	var pit_hint := -1.0     # the fuel stop already told 'slow down to pull in'
	var heads_up := -1.0     # the fuel stop already announced


var state := S.MENU
var hud: Hud
var scenery: Scenery
var cam: Camera3D
var sound: EngineAudio
var sparks: CPUParticles3D
var dust: CPUParticles3D
var traffic: Array[Vehicle] = []
var boss: Vehicle = null
var player := Vehicle.new()
var target_x := 0.0
var on_shoulder := false
var player_accel := 0.0   # smoothed longitudinal accel, for body pitch
var finish_z := -1.0
var t := 0.0
var st := {}
var run: Run = null
var cam_x := 0.0
var shake := 0.0
var _flash: ColorRect

# input
var touches := {}       # touch index -> {"role": String, "x": float}
var key_gas := false
var key_brake := false
var key_space := false  # Space: the brake, or with the drift tune the handbrake
var in_hb := false      # the drift tune's handbrake: its button or Space
var key_left := false
var key_right := false
var in_gas := false
var in_brake := false
var ap_t := 0.0
var ap_gas := true
var ap_brake := false

# test flags (see README): --autotest drives itself, --fast shrinks targets
var autotest := false
var auto_quit := 0.0
var showroom := ""  # --showroom=rear|front: every player car parked in a row, simulation frozen (test view)
var _inspect_finish := ""  # --inspect-finish=ID: the car shown by --inspect is in this paint finish (test aid)
var _test_hold_over := false  # --hold-over: with --autotest, stay on the run-over screen rather than start the next run (test aid)
var _test_hold_pick := false  # --hold-pick: with --autotest, stay on the upgrade pick screen rather than take the first upgrade (test aid)
var _test_wear := -1.0  # --wear=F: the selected car starts this worn, 0 to 1 (test aid; the save keeps it)
var _sc_base := 0.0     # --sc-base=M: the showroom view is of the road M metres in (test aid: signs, stations)
var _sc_finish := -1.0  # --sc-finish=M: ... with the finish gantry at M metres (test aid)
var _inspect: PackedStringArray = []
var _inspect_ref := ""  # --inspect-ref=PATH.glb: --inspect shows that model file as it is, instead of the game's car (test aid: to compare the two)
var _inspect_aim := Vector3(0, 0.6, 0)  # where the --inspect camera looks (the 7th part "tail": at the name on the tail)
var _inspect_at := ""  # --inspect-aim=X,Y,Z: the --inspect camera looks at this point of the car (car space: z = -d from the tail) (test aid)
var _inspect_bar := ""  # --inspect-bar[=red|blue|off]: the car shown by --inspect wears the police light bar, lit so (test aid)
var _test_win := Vector2i.ZERO
var shots: Array = []
var burst: Array = []  # --burst=START:COUNT:DIR saves COUNT consecutive frames (test aid)
var _burst_i := 0
var force_cop := false
var _traps_on := true       # --no-traps: no police speed checks on the road (test aid: for the measurements that are not about them)
var _trap_first := -1.0     # --trap-at=METRES: the first speed check is at least this far into the run (test aid)
var _speeding := false      # --speeding: the test driver does not slow down for a speed check (test aid)
var _test_radar := false    # --radar: every run starts with the radar jammer fitted (test aid)
var _test_boon := ""        # --boon=ID: the test driver takes this upgrade after a boss, whether or not it is one of the three on offer (test aid)
var _test_drift := false    # --drift-tune: runs start with the drift tune fitted (test aid)
var _test_assist := ""      # --drift-assist=full|light|off: the drift assist for this session, not saved (test aid)
var _test_block := ""       # --cop-block=KIND: the player sits still behind a stopped car, the police car behind that (test aid)
var auto_speed := 46.0  # --autospeed=M/S: how fast the test driver goes
var _auto_look := 0.0   # --autolook=SECONDS: the test driver brakes when the road ahead is shorter than this many seconds of travel (0: 16 m, as it always did)
var _odo_every := 0.0   # --odometer=METRES: the autotest prints how the run is going every this far
var _odo_next := 0.0
var idcolor := false   # --idcolor: flat unique colour per traffic car, no fog or scenery (flicker test)
var _id_next := 1
var _id_log: FileAccess
var _save_sfx_dir := ""
var demo_pops := false  # --demo-pops: show sample score messages, small to big (test aid)
var _demo_i := 0
var _demo_t := 0.0  # [[seconds, path], ...] from --shot=SEC:PATH
var _log_t := 0.0
var crash: Crash = null
var skids: SkidMarks
var smoke: CPUParticles3D
var dsmoke: CPUParticles3D   # the drift tune's tyre smoke (_drift_smoke)
var _crash_cam_t := 0.0
var _crash_cam_dir := 1.0       # which way the crash camera swings round (towards the middle of the road, as the crash began)
var _cam_user := Vector3.ZERO   # the crash camera as the player has moved it: x turned round the car, y raised (rad), z drawn back (log of the distance)
var _cam_fling := Vector2.ZERO  # how fast a flick left it turning round and up (rad/s), dying away
var _cam_vel := Vector2.ZERO    # the finger's speed lately (pixels/s, measured frame by frame), for the flick...
var _cam_moved := Vector2.ZERO  # ...from how far it has moved since the last frame
var _cam_drag := {}             # the fingers on it (index -> where they are)
var _cam_idle := 9.0            # seconds since the player last moved it: then its own slow turn carries on
const CRASH_CAM_DIST := 10.0    # m from the middle of the car...
const CRASH_CAM_EL := 0.325     # ...and how far above it (rad: 19 degrees)
const CRASH_CAM_EL_MIN := 0.06  # the player can bring it down to just above the road...
const CRASH_CAM_EL_MAX := 1.35  # ...or up to nearly overhead...
const CRASH_CAM_ZOOM := 0.7     # ...and draw it in or back to half or twice the distance (log)
var replay := Replay.new()
var _models := {}    # vehicle id -> CarModel, including cars kept only for the replay
var _retired := {}   # vehicle id -> replay clock when the car left the road
var _next_id := 1
var _fps_t := 0.0
var _env: Environment
var _sky_mat: ShaderMaterial   # shaders/sky.gdshader
var _glare_set := -1.0
var _hour := 14.0        # time of day in the game world (0..24); 1 real minute = 2 hours
var _hour_lock := -1.0   # --hour test aid: hold the clock here
var _lights := 0.0       # how much the cars' lights are on (0 day .. 1 night)
var music: BossMusic        # the boss and police chase songs
var theme: ThemeMusic       # the game's own song: the menus and the driving between chases
var _forced_song := -1      # --music=: always this song (test aid)
var _head_spots: Array[SpotLight3D] = []
var _sky: Sky
var _sun: DirectionalLight3D
var garage: GarageScene
var _orbit_i := -1
var _yaw_kick := 0.0           # a blow's swing of the nose (rad/s), worn off by the tyres (see _drive_manual)
var _sway: Wreck = null        # the player's car's body on its springs while it is driven (Wreck.sway: roll, pitch and their rates)
var _blow_body: Wreck = null   # the player's car as the last blow left it (what a last-life crash goes on from)...
var _blow_kick0 := 0.0         # ...the swing an earlier knock had left in it...
var _blow_t := -1.0            # ...and when (the game clock, t): a crash goes on from it only in the same step
var _hitstop := 0.0            # a brief slow-down on a hard impact
var _post: ColorRect
var _post_mat: ShaderMaterial
var _vig_mat: ShaderMaterial
var _blur := 0.0
var _blur_set := -1.0  # the speed blur last given to the shader
var _test_crash := -1.0
var _test_stage := 0
var _test_dent := ""      # --dent=KIND:STRENGTH[,...]: knock the garage car about (test aid; kinds: front, rear, left, right, corner)
var _test_boss_sk := -99.0  # --boss-sk=X: the skill every boss races at (below -50: not set)
var _test_boss_edge := -99.0  # --boss-edge=X: how generously every boss's driving is scored (Data.boss_edge), to measure what a skill earns on its own
var _test_fuel := 1.0
var _test_start_m := 0.0
var _test_first_station := -1.0
var _pit_test: Array = []   # --pit-test=SPEED:REL:X: start a run at the first fuel stop, SPEED m/s, REL metres from the pumps, x across the road (test aid)
var _pit_test_done := false
var _wear_t := -100.0       # when the player's car last took a knock, and how much wear that crash has added so far
var _wear_sum := 0.0
var _dmg_unsaved := false   # the player's car has taken knocks that the save file does not know about yet
var _test_atlas := 0        # --shadow-atlas=N: the sun's shadow map size, whatever the graphics level (test aid)
var _test_nohud := false
var _test_noglow := false   # --noglow: no bloom, whatever the graphics level (test aid)
var station := {}       # the next fuel stop: {z, name, color, prices: {regular, mid, premium}}
var _trk_on := false      # the HUD's fuel stop tracker (made by _fuel_track): shown, metres to the start of the exit lane, metres to the pumps
var _trk_entry := 0.0
var _trk_pumps := 0.0
var last_station := {}  # the one before (still shown in replays)
var pump := {}          # the refuel screen: {litres, bill, on, auto, t}
var godmode := false
var perf: PerfProbe = null  # --perf: time the frame's sections and count what is drawn (see PerfProbe)
var _frame := 0             # frames since the start, for --shot-frame and --state-log
var _shot_frames: Array = []  # [[frame, path], ...] from --shot-frame=FRAME:PATH (test aid: the same frame every run, with --fixed-fps)
var _state_log := 0         # --state-log=EVERY: print the simulation's state every EVERY frames, to compare builds exactly
var show_hitboxes := false  # --hitboxes (or Settings > Developer): draw every car's hit box
var _test_collide := ""     # --collide-at=SEC:KIND[:LIVES]: set up a real collision (see _collision_test)
var tut := {}                # the tutorial, while it runs (empty otherwise): see _start_tutorial
var _test_tut := false       # --tutorial: start with the tutorial (test aid; with --autotest the test driver plays it through)
var _no_tut := false         # --no-tutorial: never offer the tutorial at start (screenshots of the menus)
var _test_cam_swipe: Array = []  # --crash-swipe=SEC:DX:DY[:FLICK[:PINCH]]: fingers move the crash camera (see _crash_swipe_test)...
var _test_touch_q: Array = []    # ...one touch event a frame
var _test_collide_t := -1.0
var _test_hold := false     # ...and hold the autopilot still, so the collision happens
var _hitbox_mesh: ImmediateMesh
var _hitbox_mi: MeshInstance3D
var _test_replay := -1.0
var _test_replay_cam := ""
var _probe := {}  # first-run frame-rate check that picks the graphics level


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	# the paint, glass and sea light the sun and lamps themselves (shaders/light_43.gdshaderinc): with Lambert's diffuse
	# where the engine uses it for everything else (on phones), as Godot 4.3 had them
	RenderingServer.global_shader_parameter_set("lit_lambert", 1.0 if ProjectSettings.get_setting_with_override(
			"rendering/shading/overrides/force_lambert_over_burley") else 0.0)
	_deal_rng.randomize()
	get_tree().quit_on_go_back = false  # Back never closes the game (application/config/quit_on_go_back is off too): see _go_back
	Input.use_accumulated_input = false  # touches reach the steering as they happen, not once a frame
	autotest = args.has("--autotest")
	if args.has("--fast"):
		Data.target_scale = 0.08
	if args.has("--flat-traffic"):
		Data.speed_traffic = false
	for a in args:
		if a.begins_with("--route-km="):   # every highway this long (test aid)
			Data.route_km_test = float(a.substr(11))
		if a.begins_with("--start-km="):   # runs start this far along the highway (test aid: to see the bends at once)
			_test_start_m = float(a.substr(11)) * 1000.0
		if a.begins_with("--target-scale="):  # stage and boss targets times this (--fast is 0.08; a big one means no boss in the run)
			Data.target_scale = float(a.substr(15))
		if a.begins_with("--autolook="):
			_auto_look = float(a.substr(11))
		if a.begins_with("--odometer="):
			_odo_every = float(a.substr(11))
	for a in args:
		if a.begins_with("--quit-after="):
			auto_quit = float(a.split("=")[1])
		if a.begins_with("--music="):  # always this chase song: its number or part of its name (test aid)
			_forced_song = BossMusic.find(a.substr(8))
		if a.begins_with("--showroom"):
			showroom = a.substr(11) if a.length() > 11 else "rear"
		if a.begins_with("--inspect-finish="):
			_inspect_finish = a.substr(17)
		if a == "--hold-pick":
			_test_hold_pick = true
		if a == "--hold-over":
			_test_hold_over = true
		if a.begins_with("--wear="):
			_test_wear = clampf(float(a.substr(7)), 0.0, 1.0)
		if a.begins_with("--sc-base="):
			_sc_base = float(a.substr(10))
		if a.begins_with("--sc-finish="):
			_sc_finish = float(a.substr(12))
		if a.begins_with("--inspect-aim="):
			_inspect_at = a.substr(14)
		if a == "--inspect-bar" or a.begins_with("--inspect-bar="):
			_inspect_bar = a.substr(14) if a.length() > 14 else "red"
		if a.begins_with("--inspect-ref="):
			_inspect_ref = a.substr(14)
		if a.begins_with("--inspect="):  # one car, camera orbiting it: ID:YAW:PITCH:DIST[:FOV] (test aid)
			showroom = "inspect"
			_inspect = a.substr(10).split(":")
		if a.begins_with("--win="):  # desktop window size for screenshots, e.g. 1280x720 (test aid)
			var wh := a.substr(6).split("x")
			_test_win = Vector2i(int(wh[0]), int(wh[1]))
		if a.begins_with("--cam="):  # chase, hood or cockpit (not saved)
			Save.data.cam.mode = a.substr(6)
		if a.begins_with("--steer="):  # swipe, wheel or buttons (not saved)
			Save.data.settings.steer_mode = a.substr(8)
		if a.begins_with("--fake-tilt="):
			fake_tilt = float(a.substr(12))
		if a.begins_with("--orient="):  # portrait or landscape (not saved)
			Save.data.settings.orientation = a.substr(9)
		if a.begins_with("--autospeed="):
			auto_speed = float(a.substr(12))
		if a.begins_with("--car="):  # test drive another car (not saved)
			Save.data.selected = a.substr(6)
		if a == "--cop":  # every boss trigger is a police pursuit (test aid)
			force_cop = true
		if a.begins_with("--cop-block="):  # the blocking exploit, as it was played (test aid; implies --cop)
			_test_block = a.substr(12)
			force_cop = true
		if a == "--no-traps":  # no police speed checks (test aid)
			_traps_on = false
		if a.begins_with("--trap-at="):  # the first speed check is this many metres into the run, or the next place there is one (test aid)
			_trap_first = float(a.substr(10))
		if a == "--speeding":  # the test driver does not slow down for the speed checks (test aid)
			_speeding = true
		if a == "--radar":  # runs start with the radar jammer fitted (test aid)
			_test_radar = true
		if a.begins_with("--boon="):  # the test driver takes this upgrade after every boss (test aid)
			_test_boon = a.substr(7)
		if a == "--drift-tune":  # runs start with the drift tune fitted (test aid)
			_test_drift = true
		if a == "--drift-drive":  # the test driver drives the drift tune itself, in linked drifts (test aid)
			_drift_drive = true
		if a.begins_with("--drift-assist="):  # full, light or off: the drift assist, not saved (test aid)
			_test_assist = a.substr(15)
		if a.begins_with("--stations="):  # a fuel stop every KM km, tank range scaled to match (test aid)
			Data.station_scale = float(a.substr(11)) / Data.STATION_EVERY_KM
		if a.begins_with("--first-station="):  # the first fuel stop this many metres in (test aid)
			_test_first_station = float(a.substr(16))
		if a.begins_with("--shadow-atlas="):
			_test_atlas = int(a.substr(15))
		if a == "--noglow":
			_test_noglow = true
		if a == "--nohud":   # (test aid: screenshots of the picture alone)
			_test_nohud = true
		if a.begins_with("--pit-test="):  # SPEED:REL:X: put the car there at the first fuel stop and hold its speed (test aid)
			_pit_test = Array(a.substr(11).split(":"))
		if a.begins_with("--route="):  # drive this highway (test aid; opens it if needed)
			Save.data.route_sel = int(a.substr(8))
			Save.data.routes = maxi(int(Save.data.get("routes", 1)), Save.data.route_sel + 1)
		if a.begins_with("--hour="):  # hold the clock at this hour, 0..24 (test aid)
			_hour_lock = float(a.substr(7))
			_hour = _hour_lock
		if a.begins_with("--start-hour="):  # the clock starts at this hour and runs on (test aid)
			_hour = float(a.substr(13))
		if a.begins_with("--fuel="):  # start runs with this fraction of a tank (test aid)
			_test_fuel = float(a.substr(7))
		if a.begins_with("--start-stage="):  # begin runs at this stage (test aid)
			_test_stage = int(a.substr(14))
		if a.begins_with("--dent="):
			_test_dent = a.substr(7)
		if a.begins_with("--boss-sk="):  # every boss races at this skill, whatever the highway and stage (test aid)
			_test_boss_sk = float(a.substr(10))
		if a.begins_with("--boss-edge="):  # every boss's score is scaled by this, whatever the highway and stage (test aid)
			_test_boss_edge = float(a.substr(12))
		if a == "--godmode":  # infinite lives without saving it (test aid)
			godmode = true
		if a == "--hitboxes":  # draw every car's hit box (test aid)
			show_hitboxes = true
		if a == "--perf" or a.begins_with("--perf="):  # time the frame, count what is drawn (test aid)
			perf = PerfProbe.new()
			if a.begins_with("--perf="):
				perf.every = maxi(1, int(a.substr(7)))
		if a.begins_with("--hitch="):  # print every frame that takes this many ms or more, and what was happening in it (test aid)
			if perf == null:
				perf = PerfProbe.new()
				perf.every = 1 << 30
			perf.hitch_ms = float(a.substr(8))
			if OS.get_environment("HITCH_ALL") != "":
				perf.skip_frames = 0  # (HITCH_ALL=1: the first frames count too: what a run's start costs)
			if OS.get_environment("HITCH_SKIP") != "":
				perf.skip_frames = int(OS.get_environment("HITCH_SKIP"))
			PerfProbe.on = true
		if a.begins_with("--seed="):  # the same random world every run (test aid; with --fixed-fps a run repeats exactly)
			seed(int(a.substr(7)))
			_deal_rng.seed = int(a.substr(7)) + 99  # (the deals' own numbers too)
		if a.begins_with("--shot-frame="):  # FRAME:PATH: a screenshot at that frame (test aid)
			var sf := a.substr(13).split(":", true, 1)
			_shot_frames.append([int(sf[0]), sf[1]])
		if a.begins_with("--state-log="):  # print the simulation's state every N frames (test aid)
			_state_log = int(a.substr(12))
		if a.begins_with("--collide-at="):  # SEC:KIND[:LIVES] a real collision at that time (test aid)
			var cp := a.substr(13).split(":")
			_test_collide_t = float(cp[0])
			_test_collide = ":".join(cp.slice(1))
		if a == "--tutorial":
			_test_tut = true
		if a == "--no-tutorial":
			_no_tut = true
		if a.begins_with("--crash-swipe="):  # SEC:DX:DY[:FLICK[:PINCH]]: that far into a crash a finger drags the camera (test aid)
			_test_cam_swipe = Array(a.substr(14).split(":"))
		if a.begins_with("--steer-test="):  # a scripted hand drives the real steering: flick, lane (test aid)
			_steer_test = a.substr(13)
			godmode = true
		if a.begins_with("--steer-speed="):  # speed for --steer-test, m/s
			_steer_test_v = float(a.substr(14))
		if a == "--steer-assist":  # steering assist on for --steer-test
			Save.data.assist = true
		if a.begins_with("--crash-at="):  # last-life crash at this many seconds (test aid)
			_test_crash = float(a.substr(11))
		if a.begins_with("--replay-at="):  # open the replay editor at this many seconds (test aid)
			var rpa := a.substr(12).split(":")
			_test_replay = float(rpa[0])
			if rpa.size() > 1:
				_test_replay_cam = rpa[1]
		if a == "--idcolor":
			idcolor = true
		if a.begins_with("--save-sfx="):  # write every sound effect as a wav file into this folder, then carry on (test aid)
			_save_sfx_dir = a.substr(11)
		if a == "--demo-pops":
			demo_pops = true
		if a.begins_with("--burst="):
			var bp := a.substr(8).split(":", true, 2)
			burst = [float(bp[0]), int(bp[1]), bp[2]]
		if a.begins_with("--shot="):
			var parts := a.substr(7).split(":", true, 1)
			shots.append([float(parts[0]), parts[1]])

	_apply_orientation()
	_build_environment()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.set_biome(Data.route_info(int(Save.data.get("route_sel", 0))).land)  # (what the menus show behind them: the highway chosen last)
	_apply_gfx()
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.5
	cam.far = 1000.0  # mountains and clouds are drawn closer and scaled down, so a short range loses nothing
	add_child(cam)
	cam.current = true
	cam.set_cull_mask_value(GarageScene.LAYER, false)  # the garage has its own camera
	_sun.set("light_cull_mask", _sun.light_cull_mask & ~GarageScene.LAYER)  # and its own lights
	garage = GarageScene.new()
	add_child(garage)
	garage.set_active(false)
	sparks = _make_sparks()
	dust = _make_dust()
	smoke = _make_smoke()
	dsmoke = _make_drift_smoke()
	skids = SkidMarks.new()
	add_child(skids)
	skids.material_override = RoadBend.material(skids.material_override)   # (the marks lie on the bent road)
	_add_bend_hooks()
	sound = EngineAudio.new()
	add_child(sound)
	sound.set_enabled(Save.data.sound)
	if _save_sfx_dir != "":
		DirAccess.make_dir_recursive_absolute(_save_sfx_dir)
		for k in sound._sfx:
			(sound._sfx[k] as AudioStreamWAV).save_to_wav("%s/%s.wav" % [_save_sfx_dir, k])
		# (the tyres' loops too: each loop's own frames, without the one EngineAudio._wav stores after them for the
		# mixer, so the file played end to end is the loop)
		for pl in [sound._squeal, sound._scrub]:
			var w := (pl.stream as AudioStreamWAV).duplicate() as AudioStreamWAV
			w.data = w.data.slice(0, w.loop_end * 2)
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
			w.save_to_wav("%s/%s.wav" % [_save_sfx_dir, "tyre_screech" if pl == sound._squeal else "tyre_scrub"])
	music = BossMusic.new()
	music.enabled = Save.data.sound
	music.forced = _forced_song
	add_child(music)
	EngineAudio.set_volumes(float(Save.setting("vol_music")), float(Save.setting("vol_sfx")))
	if autotest:
		music.started.connect(func(i: int) -> void:
			print("[autotest] chase music: %s (song %d of %d, from %.1f s)" % [BossMusic.SONGS[i].name, i + 1, BossMusic.SONGS.size(), float(BossMusic.SONGS[i].start)]))
	theme = ThemeMusic.new()
	theme.enabled = Save.data.sound
	add_child(theme)   # (its file starts loading now, on a worker thread: it begins as the menu appears, see _go_menu)
	if autotest:
		theme.faded.connect(func(rising: bool, from: float, secs: float) -> void:
			if not rising:
				print("[autotest] theme music: out at %.1f s over %s s" % [from, String.num(secs, 2)])
			elif from >= 0.0:
				print("[autotest] theme music: in from %.1f s over %s s" % [from, String.num(secs, 2)])
			else:
				print("[autotest] theme music: back up over %s s" % String.num(secs, 2)))

	hud = Hud.new()
	add_child(hud)
	hud.act.connect(_on_act)
	garage.free_rect_fn = hud.garage_free_rect  # the garage camera frames the car in the part of the screen the menus leave free
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 0.24, 0.16, 0.0)
	# a hit reddens the edges of the screen (it used to tint the whole of it, the road and the car you were steering)
	var fsh := Shader.new()
	fsh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 d = (SCREEN_UV - 0.5) * vec2(1.0, 1.15);\n\tfloat r = length(d) * 1.4;\n\tCOLOR.a *= smoothstep(0.38, 1.0, r) * 1.6 + 0.08;\n}\n"
	var fmat := ShaderMaterial.new()
	fmat.shader = fsh
	_flash.material = fmat
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.root.add_child(_flash)
	hud.root.move_child(_flash, 0)

	if _test_wear >= 0.0:
		var wid := String(Save.data.selected)
		Save.record_damage(wid, _test_wear - Save.wear(wid), Save.damage_of(wid))
	_set_player_car()
	_compute_stats()
	_reset_world()
	_go_menu()
	if _test_tut:
		_start_tutorial()
	elif autotest or _steer_test != "":
		_start_run()
		if _steer_test != "":
			player.v = _steer_test_v
	if showroom != "":
		_build_showroom()
		# the sky, sun and haze of the hour a run starts at (14:00, or --start-hour), or the one --hour holds, never the
		# sky shader's own defaults: a showroom or --inspect still shows the car as the game lights it (test aid)
		_apply_time(_hour)
	if idcolor:
		scenery.visible = false
		player.model.visible = false
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		for n in get_children():
			if n is WorldEnvironment:
				n.environment.fog_enabled = false
				n.environment.glow_enabled = false
				n.environment.background_mode = Environment.BG_COLOR
				n.environment.background_color = Color.BLACK
				n.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
				n.environment.adjustment_enabled = false
		for c in traffic:
			_paint_id(c)
	for a in args:
		if a.begins_with("--open="):  # e.g. --open=garage or --open=garage:up
			var parts := a.substr(7).split(":")
			_on_act(parts[0], parts[1] if parts.size() > 1 else "")
			if parts.size() > 1 and parts[0] == "garage":
				_on_act("tab", parts[1])
		if a.begins_with("--open-at="):  # SECONDS:ACTION[:ARG]: the same, once that many seconds have passed (test aid)
			var at := a.substr(10).split(":")
			if at.size() > 1:
				get_tree().create_timer(float(at[0])).timeout.connect(func() -> void: _on_act(at[1], at[2] if at.size() > 2 else ""))
	# the first time the game is opened it offers the tutorial (until it has been played or turned down)
	var opened := false
	for a in args:
		opened = opened or a.begins_with("--open")
	if not Save.data.get("tutorial_done", false) and not (autotest or _test_tut or _no_tut or opened or _steer_test != "" or showroom != "" or idcolor):
		hud.tut_welcome()


func _build_showroom() -> void:
	for c in traffic:
		c.model.queue_free()
	traffic.clear()
	player.model.visible = false
	hud.show_screen("")
	var list: Array = Data.CARS
	if showroom == "inspect":
		var car: Dictionary
		if _inspect[0] == "police":  # the police car
			car = {"shape": "sedan", "color": "#f2f3f5", "style": {"rim": "hubcap", "badge": "POLICE", "plate": "PD 911", "livery": "police"}}
		elif _inspect[0].begins_with("t_"):  # a traffic model: t_SHAPE
			car = {"shape": _inspect[0].substr(2), "color": "#2f5d8c", "style": CarModel.traffic_style(_inspect[0].substr(2))}
		else:
			car = Data.car_by_id(_inspect[0])
		if _inspect_finish != "":
			car = car.duplicate(true)
			car.style["finish"] = _inspect_finish
		if _inspect_ref != "":   # the model file itself, placed as the game places the car (its rearmost point at the car's tail)
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(_inspect_ref, st) == OK:
				var ref := doc.generate_scene(st) as Node3D
				add_child(ref)
				if String((st.json as Dictionary).get("asset", {}).get("generator", "")) != "Redline Rush garage exporter":
					ref.rotation.y = PI   # (the older models face +z: tools/convert_coupe.py turns them round)
				var bb := AABB()
				var first := true
				for mi in ref.find_children("*", "MeshInstance3D", true, false):
					if String(mi.name).begins_with("Wheel") or String(mi.name).begins_with("Caliper"):
						continue
					var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
					bb = b if first else bb.merge(b)
					first = false
				ref.position = Vector3(0, 0, float(Data.SHAPES[car.shape].l) / 2.0 - bb.end.z)
			if _inspect.size() > 6 and _inspect[6] == "tail":
				_inspect_aim = Vector3(0, CarModel.badge_y(String(car.shape)), float(Data.SHAPES[car.shape].l) / 2.0)
			return
		var m := CarModel.new()
		m.build(car.shape, Color(car.color), Color("#b5322a"), car.style)
		add_child(m)
		m.position = Vector3(0, 0, float(Data.SHAPES[car.shape].l) / 2.0)  # centred on the origin
		m.build_interior()
		if _inspect.size() > 5 and _inspect[5] == "brake":
			m.set_brake(true)
		if _inspect.size() > 6 and _inspect[6] == "tail":
			_inspect_aim = Vector3(0, CarModel.badge_y(String(car.shape)), float(Data.SHAPES[car.shape].l) / 2.0)
		if _inspect_at != "":
			var at := _inspect_at.split(",")
			_inspect_aim = Vector3(float(at[0]), float(at[1]), float(at[2]) + float(Data.SHAPES[car.shape].l) / 2.0)
		if _inspect_bar != "":   # the police light bar, as the pursuit and the speed check put it on
			m.add_lightbar()
			if _inspect_bar == "off":
				m.lightbar_off()
			else:
				m.flash_lightbar(0.0 if _inspect_bar == "red" else 0.32)
		return
	if showroom.begins_with("t_"):  # traffic models instead of the player cars
		list = []
		for sh in ["hatch", "sedan", "suv", "van", "truck", "sedan", "hatch", "suv"]:
			list.append({"shape": sh, "color": Data.TRAFFIC_COLORS.pick_random(), "style": {"rim": "5spoke"}})
	for i in list.size():
		var car: Dictionary = list[i]
		var m := CarModel.new()
		m.build(car.shape, Color(car.color), Color("#b5322a"), car.style)
		add_child(m)
		m.position = Vector3(-5.4 + (i % 4) * 3.6, 0, -float(i / 4) * 9.0 - 4.0)
		m.build_interior()
		if i == 0:
			m.set_brake(true)


## The share of the sky's light let into the scene (0.9 on Godot 4.3) is 0.9 times this, which depends on how the sky's
## light is worked out (see _sky_fill): Godot 4.6 rewrote the sky's reflection maps, and by the light a grey ground and
## box get from the game's sky alone (in linear light), against 4.3 at 0.9:
## - where the maps are kept as texture arrays (computers: rendering/reflections/sky_reflections/texture_array_reflections),
##   the sky's light comes out 14 to 19% stronger, at either size of map: 0.88 takes it back (on a test ground and box under
##   the game's sky the sunlit parts come out 1.5 to 2.2 steps of 255 darker than on 4.3 and the shade 2.4 to 5.7 lighter);
## - where they are a single texture with its mipmaps (phones, where that setting is off by default on 4.3 and 4.8 alike),
##   it comes out as on 4.3 with the 256 map of High graphics (within a step), while with the 128 map of Medium and Low
##   4.3 gave 1.17 to 1.18 times as much: there the last, roughest mipmap holds only 2 by 2 texels for the whole sky in
##   4.8 (4.3 kept 1 by 1 on each of a cube's six faces). 1.17 brings it most of the way back (the share cannot go above
##   1, so it is 0.9 times 1.11 at the most).
## (Not `ambient_light_energy`: it scales only the ambient colour's share of the light, not the sky's.)
const SKY_FILL_ARRAYS := 0.88
const SKY_FILL_MIPMAPS_LOW := 1.17


## The fill for this device and the radiance map's size (256 on High graphics, 128 otherwise): see SKY_FILL_ARRAYS.
## (The Compatibility renderer, which a phone with no Vulkan 1.1 falls back to, keeps the cube maps 4.3 had: none there.)
static func _sky_fill(map_256: bool) -> float:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return 1.0
	if ProjectSettings.get_setting_with_override("rendering/reflections/sky_reflections/texture_array_reflections"):
		return SKY_FILL_ARRAYS
	return 1.0 if map_256 else SKY_FILL_MIPMAPS_LOW


func _build_environment() -> void:
	# Late-afternoon light: a low warm sun, a deep blue sky fading to a hazy
	# horizon, ACES tone mapping with a mild grade, and haze that takes its
	# colour from the sky so distance reads naturally.
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky = sky
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("noise", load("res://assets/textures/sky/cloud_noise.png"))
	_sky_mat = sm
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL   # (the reflections of a changed sky are worked out over a few frames, not all in one)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = minf(0.9 * _sky_fill(false), 1.0)   # (set again for the graphics: _apply_gfx)
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.02
	env.fog_enabled = true
	env.fog_light_color = Color("#cdc6b6")
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.3
	# Depth fog: a light haze that thickens with distance and reaches 100% at 680 m, before the scenery's far edge
	# (VIEW_AHEAD, 700 m: nothing can be seen appearing there). Cars are drawn within 360 m and fade out of view over the
	# last 70 m of that (_far_shrink), so none pops in, however fast you drive.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 40.0
	env.fog_depth_end = 680.0
	env.fog_depth_curve = 1.7    # (clear near the road, thickening faster towards the end)
	env.fog_aerial_perspective = 0.75   # (the haze takes the sky's colour behind it: bluer away from the sun, warmer towards it)
	env.fog_sky_affect = 0.0     # (the sky does its own haze at the horizon)
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.3
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_fade_start = 0.65
	add_child(sun)
	# full-screen finishing pass, under the HUD
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_post = ColorRect.new()
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_post)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://shaders/post.gdshader")
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = load("res://shaders/vignette.gdshader")


## Graphics quality: High (full shadows, anti-aliasing, speed blur and
## grade), Medium (lighter shadows, slightly lower resolution, vignette only)
## or Low (no shadows or glow, 75% resolution) for older phones.
func _apply_gfx() -> void:
	var g: String = Save.setting("gfx")
	if g == "":
		g = "high"
		Save.data.settings.gfx = g
		if OS.has_feature("mobile"):
			_probe = {"t": 0.0, "n": 0}  # check the frame rate during the first run
	var vp := get_viewport()
	var high := g == "high"
	var low := g == "low"
	vp.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if low or high else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = 1.0 if high else (0.88 if g == "medium" else 0.75)
	_sun.shadow_enabled = not low and not (garage != null and garage.active)  # (the garage turns the sun's shadow off: see _enter_garage)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if high else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 90.0 if high else 55.0
	RenderingServer.directional_shadow_atlas_set_size(_test_atlas if _test_atlas > 0 else (4096 if high else 2048), true)
	_env.glow_enabled = not low and not _test_noglow
	_env.glow_bloom = 0.03 if high else 0.0
	_sky.radiance_size = Sky.RADIANCE_SIZE_256 if high else Sky.RADIANCE_SIZE_128
	_env.ambient_light_sky_contribution = minf(0.9 * _sky_fill(high), 1.0)
	_post.visible = not low
	_post.material = _post_mat if high else _vig_mat
	scenery.set_detail(high)


func _probe_gfx(delta: float) -> void:
	if _probe.is_empty() or state != S.PLAY:
		return
	_probe.t += delta
	if _probe.t < 3.0:
		return  # let the run settle first
	_probe.n += 1
	if _probe.t < 9.0:
		return
	var fps: float = _probe.n / (_probe.t - 3.0)
	var levels := ["high", "medium", "low"]
	var i := levels.find(Save.setting("gfx"))
	if fps < 45.0 and i < 2:
		Save.data.settings.gfx = levels[i + 1]
		_apply_gfx()
		_probe = {"t": 0.0, "n": 0}
		if i + 1 == 2:
			_probe = {}
	else:
		_probe = {}
	Save.persist()


func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 48
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 1)
	p.spread = 60.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 16.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3(0.08, 0.08, 0.2)
	p.mesh = m
	p.material_override = CarModel.mat(Color("#ffc04a"), 6.0)
	add_child(p)
	return p


func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 40
	p.lifetime = 1.0
	p.direction = Vector3(0, 0.5, 1)
	p.spread = 25.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var m := SphereMesh.new()
	m.radius = 0.35
	m.height = 0.7
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.68, 0.55, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mat
	add_child(p)
	return p


## Grey tyre smoke for the crash.
func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 60
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.9, 0.1, 2.0)
	p.direction = Vector3(0, 1, 0.4)
	p.spread = 40.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 0.5
	p.damping_max = 1.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.85, 0.85, 0.32))
	grad.set_color(1, Color(0.9, 0.9, 0.9, 0.0))
	p.color_ramp = grad
	var m := QuadMesh.new()
	m.size = Vector2(1.6, 1.6)
	p.mesh = m
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 64
	puff.height = 64
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	pg.add_point(0.45, Color(1, 1, 1, 0.55))
	puff.gradient = pg
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = puff
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	p.material_override = mat
	add_child(p)
	return p


# ---------------------------------------------------------------- setup

func _set_player_car() -> void:
	var c := Data.car_by_id(Save.data.selected)
	var sh: Dictionary = Data.SHAPES[c.shape]
	player.w = sh.w
	player.l = sh.l
	player.shape_id = c.shape
	player.lane = -1
	player.tlane = -1
	if player.model:
		player.model.queue_free()
	player.model = CarModel.new()
	player.model.build(c.shape, Save.car_color(c), Color("#b5322a"), Save.car_style(c))
	player.model.force_detail()
	add_child(player.model)
	player.model.build_interior()
	player.model.restore_damage(Save.damage_of(String(c.id)), true)  # (a car keeps its damage until it is repaired at the garage)
	_sway = Wreck.make(c.shape)
	_add_head_spots()
	if sound:
		sound.set_car(c)


func _compute_stats() -> void:
	var c := Data.car_by_id(Save.data.selected)
	var m: Dictionary = run.mods if run else {}
	var wear_fx: float = float(run.mods.wear_fx) if run else 1.0   # (Mechanic on call: damage slows the car half as much)
	if not tut.is_empty():
		wear_fx = 0.0   # (the tutorial's car drives as new)
	st = CarStats.compute(c, _perm_levels(), m, Save.wear(String(c.id)) * wear_fx)  # worse damage, worse car
	player.mass = float(st.mass)


## How many of each permanent upgrade the player has bought (for the car they drive: see Save.perm_level).
func _perm_levels() -> Dictionary:
	var lv := {}
	for k in CarStats.PERM_KEYS:
		lv[k] = Save.perm_level(k)
	return lv


func _reset_world() -> void:
	_end_crash()
	for c in traffic:
		_models.erase(c.id)
		c.model.queue_free()
	traffic.clear()
	_free_retired()
	replay.clear()
	replay_keys.clear()
	_remove_boss()
	finish_z = -1.0
	player.z = _test_start_m if tut.is_empty() else 0.0   # (--start-km: a test aid)
	player.x = Data.LANES[1]
	target_x = player.x
	player.v = 24.0
	player.vx = 0.0
	player.yaw = 0.0
	player.course = 0.0
	player.steer = 0.0
	_yaw_kick = 0.0
	var z := 45.0
	while z < 400.0:
		_try_spawn(z)
		z += randf_range(14.0, 26.0)


# ---------------------------------------------------------------- traffic

func _lane_free(lane: int, z: float, ahead: float, behind: float) -> bool:
	var lx: float = Data.LANES[lane]
	for c in traffic:
		if (absf(c.x - lx) < 2.4 or c.tlane == lane) and c.z + c.l > z - behind and c.z < z + ahead:
			return false
	if boss and (absf(boss.x - lx) < 2.4 or boss.tlane == lane) and boss.z + boss.l > z - behind and boss.z < z + ahead:
		return false  # (a car is not put on top of the rival, or of the police car)
	return true


func _try_spawn(z: float, lane_hint := -1, v_override := 0.0) -> bool:
	if _steer_test != "":
		return false  # an empty road for the steering test
	if run and float(run.mods.density) < 1.0 and randf() > float(run.mods.density):
		return false  # (Quiet roads: fewer cars)
	if not tut.is_empty() and not tut.traffic:
		return false  # (an empty road until the tutorial's traffic lesson)
	var lane := lane_hint if lane_hint >= 0 else randi() % 4
	if not _lane_free(lane, z, 28.0, 28.0):
		return false
	var blocked := 0
	for i in 4:
		if i != lane and not _lane_free(i, z, 16.0, 16.0):
			blocked += 1
	if blocked >= 3 or (blocked >= 2 and randf() < 0.5):
		return false
	var r := randf()
	var shape := "hatch"
	if lane >= 2 and r < 0.17:
		shape = "truck"
	elif r < 0.27:
		shape = "van"
	elif r < 0.48:
		shape = "suv"
	elif r < 0.76:
		shape = "sedan"
	_spawn_car(shape, lane, z, v_override)
	return true


## A traffic car of this shape (Data.SHAPES) in a lane, z metres along the road.
func _spawn_car(shape: String, lane: int, z: float, v_override := 0.0) -> Vehicle:
	var sh: Dictionary = Data.SHAPES[shape]
	var c := Vehicle.new()
	c.x = Data.LANES[lane]
	c.z = z
	c.lane = lane
	c.tlane = lane
	c.w = sh.w
	c.l = sh.l
	c.shape_id = shape
	c.truck = shape == "truck"
	c.cruise = v_override if v_override > 0.0 else ([31.0, 27.5, 24.0, 20.5][lane] + randf_range(-1.6, 1.6) - (2.0 if c.truck else 0.0)) * (run.mods.traffic if run else 1.0)
	c.v = c.cruise
	c.lc_t = randf_range(2.0, 9.0)
	c.reach_z = z  # (what _update_traffic gives every car each frame: how far back and across it reaches)
	c.reach_h = c.w / 2.0
	c.ahead = z > player.z + player.l
	c.b_ahead = boss != null and z > boss.z + boss.l
	c.model = CarModel.new()
	var t_build := PerfProbe.t()
	if c.truck:
		c.model.build(shape, Color(Data.TRUCK_BOX_COLORS.pick_random()), Color(Data.TRUCK_CAB_COLORS.pick_random()), CarModel.traffic_style(shape))
	else:
		c.model.build(shape, Color(Data.TRAFFIC_COLORS.pick_random()), Color("#b5322a"), CarModel.traffic_style(shape))
	PerfProbe.note("build traffic " + shape, t_build)
	c.model.position = Vector3(c.x, 0.0, -(c.z - player.z))  # place before it is first drawn
	add_child(c.model)
	_register(c)
	traffic.append(c)
	if idcolor:
		_paint_id(c)
	return c


func _paint_id(c: Vehicle) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color8((_id_next % 32) * 8, (_id_next / 32 % 32) * 8, 200)
	c.set_meta("id", _id_next)
	_id_next += 1
	var stack: Array[Node] = [c.model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).material_override = m
			if n is Label3D:
				n.visible = false
		for ch in n.get_children():
			stack.append(ch)


## Is there room for c in lane nl? `tight`: making way for the police, which asks for less room than an
## ordinary lane change (more only for a faster car coming up behind, or a slower one ahead).
func _lane_open_for(c: Vehicle, nl: int, tight := false) -> bool:
	var lx: float = Data.LANES[nl]
	for o in traffic:
		if o == c:
			continue
		if absf(o.x - lx) < 2.6 or o.tlane == nl:
			var rear := 14.0
			var front := 16.0
			if tight:
				rear = 5.0 + clampf((o.v - c.v) * 0.6, 0.0, 9.0)
				front = 6.0 + clampf((c.v - o.v) * 0.5, 0.0, 8.0)
			else:
				# (a car that moves over leaves the room the one coming up behind it, or the one it will come up
				# behind, needs to settle in at the steady braking traffic starts with: the road they close by
				# while it drifts across, about 2 s, and 0.2 m a (m/s)² for the braking itself)
				var up := maxf(o.v - c.v, 0.0)
				var down := maxf(c.v - o.v, 0.0)
				rear += clampf(2.0 * up + 0.2 * up * up, 0.0, 80.0)
				front += clampf(2.0 * down + 0.2 * down * down, 0.0, 80.0)
			if o.z + o.l > c.z - rear and o.z < c.z + c.l + front:
				return false
	var others: Array[Vehicle] = [player]
	if boss:
		others.append(boss)
	for o in others:
		var rear := 24.0
		if o == boss:
			rear += clampf((o.v - c.v) * 1.2, 0.0, 40.0)  # (a car does not pull in just in front of a rival that is coming up fast: there is no room to stop)
		if absf(o.x - lx) < 2.6 and o.z + o.l > c.z - rear and o.z < c.z + c.l + 14.0:
			return false
	return true


## Test aid: count the cars that are driving through one another.
func _count_overlaps() -> void:
	for i in traffic.size():
		var a := traffic[i]
		if a.wreck:
			continue
		for j in range(i + 1, traffic.size()):
			var b := traffic[j]
			if not b.wreck and absf(a.x - b.x) < (a.w + b.w) / 2.0 - 0.3 and a.z < b.z + b.l - 0.3 and b.z < a.z + a.l - 0.3:
				_overlaps += 1
				if OS.get_environment("OVERLAP_DEBUG") != "" and _overlaps % 60 == 1:
					print("[overlap] a x %.2f z %.1f v %.1f lane %d>%d (%s) | b x %.2f z %.1f v %.1f lane %d>%d (%s) | player z %.1f x %.2f | cop z %.1f x %.2f" % [a.x, a.z, a.v, a.lane, a.tlane, "wreck" if a.wreck else "ok", b.x, b.z, b.v, b.lane, b.tlane, "wreck" if b.wreck else "ok", player.z, player.x, boss.z if boss else 0.0, boss.x if boss else 0.0])


# ---------------------------------------------------------------- making way for the police

const YIELD_ETA := 7.0   # a car starts to make way when the police car will be on it in this many seconds
const YIELD_NEAR := 60.0 # ...or is this close behind it

## Seconds until the police car behind reaches c, or 99 when it is not coming for it: c is in the lane
## the police car is in, or the one it is moving to.
func _cop_eta(c: Vehicle) -> float:
	var dz := c.z - (boss.z + boss.l)
	if dz < -1.0 or dz > 320.0:
		return 99.0
	if absf(c.x - boss.x) > 2.4 and absf(c.x - Data.LANES[boss.tlane]) > 2.4:
		return 99.0
	if dz < YIELD_NEAR:
		return 0.0  # right behind it, whatever the speeds
	return dz / maxf(boss.v - c.v, 1.5)


## Is lane nl where the police car is, or where it is going?
func _cop_claims(nl: int) -> bool:
	return nl == boss.tlane or absf(Data.LANES[nl] - boss.x) < 2.4


## Would a lane change of c into lane nl put it in front of the police car coming up behind?
func _cop_coming_in(c: Vehicle, nl: int) -> bool:
	var dz := c.z - (boss.z + boss.l)
	return dz > -c.l - 1.0 and dz < 320.0 and _cop_claims(nl)


## c is in the police car's way: move over (to the right if there is room, the way drivers do, else to the
## left), and if no lane has room just now, line up with a gap in the next lane by speed. Returns the speed
## c should go for to make that gap, or -1 when it should simply carry on.
func _make_way(c: Vehicle) -> float:
	if c.v < 1.0:
		return -1.0  # (stopped: it cannot drift over, and must not claim a lane it will never reach)
	var dirs := [1, -1] if c.lane < 3 else [-1, 1]
	var lanes: Array[int] = []
	for dl in dirs:
		var nl: int = c.lane + dl
		if nl >= 0 and nl < 4 and not (c.truck and nl < 2) and not _cop_claims(nl):
			lanes.append(nl)
			if _lane_open_for(c, nl, true):
				c.tlane = nl
				c.sig_t = 0.2
				c.yielding = true
				if autotest:
					_yields += 1
				return -1.0
	# no room yet: which gap in a side lane is nearest to where c is, and how fast to go to meet it
	var best_rel := 1e9
	var best_v := -1.0
	for nl in lanes:
		var lx: float = Data.LANES[nl]
		var cars: Array[Vehicle] = []
		for o in traffic:
			if o != c and (absf(o.x - lx) < 2.6 or o.tlane == nl) and o.z > c.z - 70.0 and o.z < c.z + 90.0:
				cars.append(o)
		cars.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return a.z < b.z)
		for k in cars.size() + 1:
			var lo := -1e9  # c's rear may go no further back than this (behind the car A before the gap)...
			var hi := 1e9   # ...and no further forward than this (ahead of the car B after it)
			var flow := c.v
			if k > 0:
				var a := cars[k - 1]
				lo = a.z + a.l + 5.0 + clampf((a.v - c.v) * 0.6, 0.0, 9.0)
				flow = a.v
			if k < cars.size():
				var b := cars[k]
				hi = b.z - c.l - 6.0 - clampf((c.v - b.v) * 0.5, 0.0, 8.0)
				flow = b.v if k == 0 else (flow + b.v) * 0.5
			if hi < lo:
				continue  # too small a gap for it
			var rel := clampf(c.z, lo, hi) - c.z
			if absf(rel) < absf(best_rel):
				best_rel = rel
				best_v = flow + clampf(rel / 2.0, -6.0, 4.0)
	return best_v


## Test aid: how hard the traffic brakes. A car that slams to a stop shows as a huge, brief deceleration (felt over about
## a tenth of a second), as a stop from speed in under a second, or as its speed snapped to the car ahead's (`snap`, m/s).
func _brake_stats(c: Vehicle, v_was: float, snap: float, dt: float, lead: Vehicle = null, gap := 0.0) -> void:
	var a := (c.v - v_was) / dt
	var af := c.m_a + (a - c.m_a) * minf(dt / 0.12, 1.0)
	_tb.jerk = minf(_tb.jerk, (af - c.m_a) / dt)  # (the quickest the brake came on)
	c.m_a = af
	if v_was > 2.0:
		_tb.steps += 1
		if af < -1.0:
			_tb.braking += 1
		if af < -7.0:
			_tb.hard += 1
		_tb.worst = maxf(_tb.worst, -af)
	var lvl := 2 if af < -10.0 else (1 if af < -7.0 else 0)
	if lvl == 2 and c.m_lvl < 2:
		_tb.slams += 1
	if (lvl > c.m_lvl or snap > 0.5) and OS.get_environment("BRAKE_DEBUG") != "":  # (BRAKE_DEBUG=1: where and why the hard braking is)
		var who := "nothing"
		if lead:
			who = "the player" if lead == player else ("the boss" if lead == boss else ("a wreck" if lead.wreck else "a car"))
		print("[brake] t=%.1f lvl %d%s: car z %.1f x %.2f v %.1f -> %.1f acc %.1f (felt %.1f) lane %d>%d sig %.1f | lead %s gap %.1f v %.1f x %.2f lane %d>%d | player z %.1f v %.1f" % [
			t, lvl, " SNAP %.1f" % snap if snap > 0.5 else "", c.z, c.x, v_was, c.v, c.acc, af, c.lane, c.tlane, c.sig_t, who, gap, lead.v if lead else 0.0,
			lead.x if lead else 0.0, lead.lane if lead else 0, lead.tlane if lead else 0, player.z, player.v])
	c.m_lvl = lvl
	if snap > 0.5:
		_tb.snaps += 1
	if v_was > 12.0:
		c.m_fast = 0.0
	else:
		c.m_fast += dt
	if c.v < 0.5 and v_was >= 0.5 and c.m_fast < 0.7:
		_tb.stops += 1


func _brake_line() -> String:
	return "traffic braking: %d car-steps moving, %.1f%% braking, %.2f%% harder than 7 m/s², %d slams (over 10 m/s²), hardest %.1f m/s², brake onset up to %.0f m/s³, %d last-resort snaps, %d stops from speed in under 0.7 s, cars overlapped %d frames" % [
		_tb.steps, 100.0 * _tb.braking / maxf(_tb.steps, 1), 100.0 * _tb.hard / maxf(_tb.steps, 1), _tb.slams, _tb.worst, -_tb.jerk, _tb.snaps, _tb.stops, _overlaps]


var _tdrv := CarDriver.traffic_driver()  # how the traffic's cars speed up and brake (all of them the same)
var _p_v_prev := 0.0  # the player's speed a step ago, and how it is speeding up (-: braking), smoothed: what the cars behind read from its brake lights
var _p_acc := 0.0
var _everyone: Array[Vehicle] = []  # every vehicle on the road, rebuilt by _update_traffic
var _ez := PackedFloat64Array()     # ...and for each of them where its rearmost point is and how far it reaches
var _eh := PackedFloat64Array()     # sideways (arrays are read much faster than the vehicles' fields)


func _update_traffic(dt: float) -> void:
	var stage := run.stage if run else 1
	var everyone := _everyone
	everyone.clear()
	everyone.append_array(traffic)
	everyone.append(player)
	if boss:
		everyone.append(boss)
	# a crashed car sliding or lying across the road blocks its whole footprint
	var n_all := everyone.size()
	_ez.resize(n_all)
	_eh.resize(n_all)
	for i in n_all:
		var o := everyone[i]
		if o.wreck == null and not (o == player and crash):
			o.reach_h = o.w / 2.0  # (what _set_reach gives an ordinary car)
			o.reach_z = o.z
		else:
			_set_reach(o)
		_ez[i] = o.reach_z
		_eh[i] = o.reach_h
	var ez := _ez
	var eh := _eh
	var cop_on := boss != null and boss.is_cop and run != null and run.phase == "cop"
	var wrecks := 0
	_p_acc += ((player.v - _p_v_prev) / dt - _p_acc) * minf(dt / 0.15, 1.0)
	_p_v_prev = player.v
	for c in traffic:
		if c.wreck:
			_update_wreck_car(c, dt)  # hit: it slides and spins by itself and is no longer driven
			wrecks += 1
			continue
		# the car ahead in its way: the nearest that overlaps its lane, as far ahead as it takes to settle in behind
		# it at the steady braking a traffic car starts with (the faster it goes, the further: see look_ahead)
		var gap := 1e9
		var lead: Vehicle = null
		var cx := c.x
		var cz := c.z
		var cend := cz + c.l
		var cw2 := c.w / 2.0
		var far := cend + _tdrv.look_ahead(c.v)
		for j in n_all:
			var oz := ez[j]
			if oz > cz and oz < far:
				var o := everyone[j]
				# (its x as it is now: the cars before this one in the list have already moved over)
				if absf(o.x - cx) < eh[j] + cw2 + 0.35 and o != c:
					var g := oz - cend
					if g < gap:
						gap = g
						lead = o
		var want := c.cruise
		if cop_on and c.tlane == c.lane and _cop_eta(c) < YIELD_ETA:
			var yv := _make_way(c)  # (moves it over if it can, else the speed that lines it up with a gap)
			if yv >= 0.0:
				want = clampf(yv, 0.0, c.cruise * 1.2)
		# Speed: the bosses' law (CarDriver.accel_step). It speeds up smoothly to the pace it wants, and behind a slower
		# car or one that has stopped brakes with one steady squeeze that begins early, as hard as the room it has needs
		# and no harder, and eases onto the brake over a few tenths of a second: it never stops on the spot. (It used to
		# look 46 m ahead and to snap its speed to the car's in front when it got within 60 cm, which was a stop dead.)
		var v_was := c.v
		var vc := 0.0
		if lead:
			# (it reads the brake lights of the car ahead: one that is braking will be going slower in half a second)
			vc = lead.v
			if lead == player:
				vc += minf(_p_acc, 0.0) * 0.5
			elif lead.wreck == null:
				vc += minf(lead.acc, 0.0) * 0.5
			vc = maxf(vc, 0.0)
		c.acc = _tdrv.accel_step(c.v, c.acc, want, gap if lead else 1.0e9, vc, dt)
		c.v = maxf(0.0, c.v + c.acc * dt)
		if c.v == 0.0 and c.acc < 0.0:
			c.acc = 0.0
		var snap := 0.0
		if lead and gap < 0.6 and c.v > lead.v and lead.wreck == null:
			# the last resort, for a car that is all but touching the car in front, or yours, or the rival's (something pulled
			# in on top of it, or you stopped dead right in front of it): it cannot be allowed to drive through it, and it is
			# not you it may hit. It should next to never be needed (see the traffic braking test). A car that comes upon a
			# crash too late to stop, though, is not saved: it runs into the wreck, which is a crash (_wreck_contacts).
			snap = c.v - lead.v
			c.v = lead.v
			c.acc = minf(c.acc, 0.0)
		if autotest:
			_brake_stats(c, v_was, snap, dt, lead, gap)
		c.braking = c.acc < (-0.4 if c.braking else -1.0)  # (the lights come on at 1 m/s² of braking and go off at 0.4)
		c.z += c.v * dt
		c.vx = 0.0
		if c.tlane == c.lane and absf(c.x - Data.LANES[c.lane]) > 0.01:
			# nudged off the middle of its lane by a knock: its driver eases it back
			var off: float = Data.LANES[c.lane] - c.x
			var mv := clampf(off, -0.7 * dt, 0.7 * dt)
			c.x += mv
			c.vx = mv / dt
		if c.tlane == c.lane:
			var stuck := lead != null and gap < 30.0 and lead.v < c.cruise - 2.0
			c.lc_t -= dt * (1.0 + stage * 0.12) * (3.0 if stuck else 1.0)
			if c.lc_t <= 0.0:
				c.lc_t = randf_range(4.0, 11.0)
				var nl := c.lane + (-1 if randf() < 0.5 else 1)
				if nl >= 0 and nl < 4 and not (c.truck and nl < 2) and not (cop_on and _cop_coming_in(c, nl)) and _lane_open_for(c, nl):
					c.tlane = nl
					c.sig_t = 1.15
		elif c.sig_t > 0.0:
			c.sig_t -= dt
		else:
			var tx: float = Data.LANES[c.tlane]
			var d := tx - c.x
			var may_move := true
			if absf(c.x - Data.LANES[c.lane]) < 1.7 and not _lane_open_for(c, c.tlane, c.yielding):  # (only a car making way for the police may be let in tight)
				# the lane it is moving into has filled up while it signalled: wait at the line, or give up
				c.hold_t += dt
				if c.hold_t > 1.2:
					c.tlane = c.lane
					c.yielding = false
					c.hold_t = 0.0
				may_move = false
			if may_move:
				c.hold_t = 0.0
				var lat := 3.2 if c.yielding else 1.9  # quicker when moving over for the police
				lat = minf(lat, c.v * 0.14)  # it can only drift over as fast as it rolls forward
				var step := lat * dt * signf(d)
				c.vx = lat * signf(d)
				if absf(d) <= absf(step):
					c.x = tx
					c.lane = c.tlane
					c.yielding = false
				else:
					c.x += step
	if wrecks > 0:
		_wreck_contacts()
	if autotest:
		_count_overlaps()
	for i in range(traffic.size() - 1, -1, -1):
		var c := traffic[i]
		var tail_z := player.z
		if boss and not boss.is_cop:
			tail_z = clampf(boss.z, player.z - 160.0, player.z)  # keep the traffic a boss behind you is racing through
		if c.z < tail_z - 90.0 or c.z > player.z + 1100.0:
			_retire(c)
			traffic.remove_at(i)
	# keep the road populated
	var dens := (minf(7.2, 3.3 + run.stage * 0.55) if run else 3.4) * Data.traffic_for_speed(player.v)
	# Cars are added and removed only far beyond the haze (and are not drawn
	# past CarModel.DRAW_DISTANCE), so none of them pops in or out of view.
	var ahead := 0
	for c in traffic:
		if c.z > player.z and c.z < player.z + 440.0:
			ahead += 1
	if run and run.clear_t > 0.0:
		run.clear_t -= dt
		return
	for k in 2:
		if ahead < dens * 4.4 and _try_spawn(player.z + randf_range(380.0, 440.0)):
			ahead += 1
	if player.v < 23.0 and randf() < dt * 0.6:
		_try_spawn(player.z - 75.0, 0 if randf() < 0.6 else 1, randf_range(29.0, 33.0))


# ---------------------------------------------------------------- hit boxes and wrecks

## A car's outline on the road (HitShape): where its paint really is, turned the way it points.
func _outline(c: Vehicle) -> Array[PackedVector2Array]:
	if c.wreck:
		return c.wreck.outline()
	if c == player and crash:
		return crash.body.outline()
	var yaw := c.yaw if c == player else atan2(c.vx, maxf(c.v, 1.0))
	return HitShape.of(c.shape_id).world(c.x, c.z, yaw, 0.0)


## How far a vehicle reaches sideways of its x and where its rearmost point is, for the traffic behind it
## (a car lying across the road blocks all of it).
func _set_reach(o: Vehicle) -> void:
	var b: Wreck = o.wreck
	if o == player and crash:
		b = crash.body
	if b == null:
		o.reach_h = o.w / 2.0
		o.reach_z = o.z
		return
	var out := b.outline()
	var xr := HitShape.x_range(out)
	o.reach_h = maxf(absf(xr.x - o.x), absf(xr.y - o.x))
	o.reach_z = HitShape.y_range(out).x


## A rigid body standing in for a car that is still being driven (or the player's), to work out a blow.
## The middle of the car, the way it points and moves; hit cars brake with what is left of their tyres.
func _body_of(c: Vehicle) -> Wreck:
	var b := Wreck.make(c.shape_id)
	var yaw := c.yaw if c == player else atan2(c.vx, maxf(c.v, 1.0))
	b.yaw = yaw
	if c.mass > 0.0:
		b.mass = c.mass  # (a car's own weight, from its table row: see CarStats)
	b.pos = Vector2(c.x + sin(yaw) * c.l / 2.0, c.z + cos(yaw) * c.l / 2.0)
	if c == player:
		b.vel = Vector2(sin(c.course), cos(c.course)) * c.v
		b.w = c.yaw_rate
		if _drifting:
			# (the drift car: its speed and course are its centre of mass's; the middle of the body moves with that and
			# with the car's turning about it)
			var r := b.pos - _cg_of()
			b.vel += b.w * Vector2(r.y, -r.x)
	else:
		b.vel = Vector2(c.vx, c.v)
	b.brake = 0.6
	b.grip = 0.9
	return b


## The result of a blow, back into the driving state of the player's car (x, z at its rear bumper, speed
## along its course). The swing the blow gave the nose goes into _yaw_kick, which the tyres wear off.
func _take_player_body(b: Wreck, w_before: float) -> void:
	_blow_body = b
	_blow_kick0 = _yaw_kick
	_blow_t = t
	if _sway:  # (the blow rocked the body on its springs: Wreck.kick)
		_sway.roll_v += b.roll_v
		_sway.pitch_v += b.pitch_v
	var yaw := player.yaw
	player.x = b.pos.x - sin(yaw) * player.l / 2.0
	player.z = b.pos.y - cos(yaw) * player.l / 2.0
	var vel := b.vel
	if _drifting:
		# (the drift car goes on from what the blow left its centre of mass doing: the middle's speed and the spin about it)
		var r := _cg_of() - b.pos
		vel += b.w * Vector2(r.y, -r.x)
	player.v = vel.length()
	player.course = clampf(atan2(vel.x, maxf(vel.y, 0.01)), -0.7, 0.7)
	player.vx = player.v * sin(player.course)
	_yaw_kick = clampf(_yaw_kick + (b.w - w_before) * float(st.get("swing_catch", 0.6)), -3.0, 3.0)  # (a driver who is still in control catches some of the swing; a stable car swings less)


## The blow itself between the player's car and another vehicle (`ct` from HitShape.contact: n from the
## player's car to the other, p where they touch): momentum, spin and a little bounce for both. A car that
## is hit is a wreck from then on. Returns the size of the blow (about the change of speed it gave).
func _impact(o: Vehicle, ct: Dictionary) -> float:
	var pb := _body_of(player)
	var ob: Wreck = o.wreck if o.wreck else _body_of(o)
	if ct.is_empty():
		ct = HitShape.contact(pb.outline(), ob.outline())
	if ct.is_empty():  # nothing to go by (a test aid forcing a hit): shove it through the middle
		var d := ob.pos - pb.pos
		ct = {"n": d.normalized() if d.length() > 0.01 else Vector2(0.0, 1.0), "depth": 0.0, "p": (pb.pos + ob.pos) * 0.5}
	var w0 := pb.w
	var v0 := pb.vel
	Wreck.separate(pb, ob, ct.n, float(ct.depth))
	var j := Wreck.impact(pb, ob, ct.n, ct.p, -1.0, -1.0, 1.5)
	_damage_pair(player, pb, o, ob, ct, j)
	if autotest:
		print("[autotest] impact j=%.1f player %.1f,%.1f -> %.1f,%.1f m/s spin %+.2f; other %s %.1f,%.1f -> %.1f,%.1f spin %+.2f; contact (%.2f, %.2f) n (%.2f, %.2f)" % [
			j, v0.x, v0.y, pb.vel.x, pb.vel.y, pb.w - w0, o.shape_id, o.vx, o.v, ob.vel.x, ob.vel.y, ob.w, ct.p.x - player.x, ct.p.y - player.z, ct.n.x, ct.n.y])
	_take_player_body(pb, w0)
	_make_wreck(o, ob)
	return j


## The player's car against the guardrail on `side`: the blow at the corner that touches it, as for any rigid body
## (Wreck.impact): a glancing scrape takes a little speed off and the beam springs the car back off it, an angled hit
## takes a lot and swings the nose back towards the road (or, hit with the tail, away from it). `min_sep`: the least
## speed it leaves the rail at (the beam's spring), so a car still in control is not held against it. Returns the
## size of the blow; where it was is kept for the damage (_rail_p).
var _rail_j := 0.0
var _rail_p := Vector2.ZERO


func _rail_impact(side: float, min_sep := 0.0) -> float:
	var b := _body_of(player)
	var w0 := b.w
	var wc := HitShape.wall_contact(b.outline(false), side * Data.RAIL, side, 0.1)
	if wc.is_empty():
		return 0.0
	var j := Wreck.impact(b, null, wc.n, wc.p, -1.0, -1.0, min_sep)
	_take_player_body(b, w0)
	_rail_j = j
	_rail_p = wc.p
	return j


## A vehicle that has been hit: it keeps the rigid body it was given and is no longer driven. (A boss or
## the police car keeps driving itself and only gets the change of speed.) A light tap (under LIGHT_TAP of speed
## change and hardly turned) does not take a driver's car away from them: it is nudged, and drives on.
const LIGHT_TAP := 1.5   # m/s
const LIGHT_SPIN := 0.25  # rad/s


func _make_wreck(o: Vehicle, b: Wreck) -> void:
	o.hit = true
	if o.is_boss or o.is_cop:
		o.v = maxf(0.0, b.vel.y)
		return
	if o.wreck == null and (b.vel - Vector2(o.vx, o.v)).length() < LIGHT_TAP and absf(b.w) < LIGHT_SPIN and b.vel.y > 2.0:
		o.v = b.vel.y
		o.cruise = minf(o.cruise, o.v)   # (the driver lifts off after the knock)
		o.x = b.pos.x
		o.lane = Data.nearest_lane(o.x)
		o.tlane = o.lane
		o.sig_t = 0.0
		return
	if o.wreck == null:
		o.cruise = 0.0
		o.lc_t = 1e9
		o.tlane = o.lane
		o.yielding = false
		o.sig_t = 0.0
	o.wreck = b
	_sync_wreck(o)


## Its road position and speed, as the rest of the game knows them, from its body.
func _sync_wreck(c: Vehicle) -> void:
	var b := c.wreck
	c.x = b.pos.x
	c.z = b.pos.y - c.l / 2.0
	c.v = maxf(b.vel.y, 0.0)
	c.vx = b.vel.x
	c.yaw = b.yaw
	c.braking = b.vel.length() > 1.5


func _update_wreck_car(c: Vehicle, dt: float) -> void:
	c.wreck.step(dt)
	var blow := _wreck_rail(c.wreck)
	_sync_wreck(c)
	if blow > 2.0:
		_damage_rail(c, c.wreck, blow)


## Keep a wreck inside the guardrails: it bounces off them and scrapes along them. Returns the hardest blow.
func _wreck_rail(b: Wreck) -> float:
	var worst := 0.0
	for s: float in [1.0, -1.0]:
		var wc := HitShape.wall_contact(b.outline(false), s * Data.RAIL, s)
		if wc.is_empty():
			continue
		b.pos.x -= s * float(wc.depth)
		worst = maxf(worst, Wreck.impact(b, null, wc.n, wc.p))
	return worst


## Wrecks hit the other cars on the road, and those become wrecks too.
func _wreck_contacts() -> void:
	var n := traffic.size()
	for i in n:
		var a := traffic[i]
		if a.wreck == null:
			continue
		var ra := HitShape.of(a.shape_id).radius
		var ao := a.wreck.outline()
		for j in n:
			var b := traffic[j]
			if b == a or (b.wreck != null and j < i):
				continue  # each pair of wrecks once
			var cb := b.wreck.pos if b.wreck else Vector2(b.x, b.z + b.l / 2.0)
			if a.wreck.pos.distance_to(cb) > ra + HitShape.of(b.shape_id).radius + 0.5:
				continue
			var ct := HitShape.contact(ao, _outline(b))
			if ct.is_empty():
				continue
			var bb: Wreck = b.wreck if b.wreck else _body_of(b)
			Wreck.separate(a.wreck, bb, ct.n, float(ct.depth))
			var jj := Wreck.impact(a.wreck, bb, ct.n, ct.p)
			if jj > 0.0:
				_damage_pair(a, a.wreck, b, bb, ct, jj)
				_make_wreck(b, bb)
				if jj > 2.0 and absf(a.z - player.z) < 80.0:
					sound.play("crash", randf_range(0.9, 1.1), clampf(-16.0 + jj, -16.0, -4.0))
			ao = a.wreck.outline()


# ---------------------------------------------------------------- boss

## True if anything (traffic, a car changing into the lane, or the player)
## occupies `lane` from `behind` metres behind the boss to `ahead` in front.
func _lane_blocked(b: Vehicle, lane: int, ahead: float, behind := 6.0) -> bool:
	var lx: float = Data.LANES[lane]
	for c in traffic:
		if (absf(c.x - lx) < 2.4 or (c.tlane == lane and c.v > 1.0)) and c.z + c.l > b.z - behind and c.z < b.z + b.l + ahead:
			return true
	if absf(player.x - lx) < 2.4 and player.z + player.l > b.z - behind - 4.0 and player.z < b.z + b.l + ahead:
		return true
	return false


## Nearest vehicle ahead of the boss in its path, and the gap to it.
func _boss_leader(b: Vehicle) -> Array:
	var gap := 1e9
	var lead: Vehicle = null
	var others: Array[Vehicle] = traffic.duplicate()
	others.append(player)
	for o in others:
		if absf(o.x - b.x) < (o.w + b.w) / 2.0 + 0.35 and o.z + o.l > b.z:
			var g := o.z - (b.z + b.l)
			if g < gap:
				gap = g
				lead = o
	return [lead, gap]


func _remove_boss() -> void:
	if boss:
		_retire(boss)
		boss = null


## Give a new vehicle an id so the replay can find its model.
func _register(c: Vehicle) -> void:
	c.id = _next_id
	_next_id += 1
	_models[c.id] = c.model


func _free_retired() -> void:
	for id in _retired:
		if _models.has(id):
			(_models[id] as CarModel).queue_free()
			_models.erase(id)
	_retired.clear()


## A vehicle left the road. Its model is kept, hidden, while the replay can
## still show it, then freed.
func _retire(c: Vehicle) -> void:
	if state == S.MENU or state == S.GARAGE:
		_models.erase(c.id)
		c.model.queue_free()
		return
	c.model.visible = false
	_retired[c.id] = replay.clock


func _start_boss(rematch := false) -> void:
	run.b_len = Data.BOSS_RACE_LENGTH
	var left := _route_end() - player.z
	if _marks_on() and run.stage >= Data.STAGES:
		run.b_len = clampf(left, 500.0, 3500.0)   # (the last boss's race finishes at the city)
		if autotest:
			print("[autotest] the last boss: its race runs %.0f m, to the city at %.0f m" % [run.b_len, _route_end()])
	elif left < run.b_len:
		run.b_len = maxf(left, 300.0)
	_clear_station_for(run.b_len + 300.0)
	var bi := Data.boss_info(run.stage)
	var car := Data.car_by_id(bi.car)
	var sh: Dictionary = Data.SHAPES[car.shape]
	_remove_boss()
	boss = Vehicle.new()
	boss.lane = 2 if player.x < 0.0 else 1
	boss.tlane = boss.lane
	boss.x = Data.LANES[boss.lane]
	boss.z = player.z - 45.0
	boss.v = player.v + 4.0  # closes in from behind
	boss.w = sh.w
	boss.l = sh.l
	boss.shape_id = car.shape
	boss.mass = float(car.get("kg", CarStats.REF_KG)) / CarStats.REF_KG
	boss.is_boss = true
	# start in a lane that is clear around the boss's starting spot, the one with the most open road ahead
	var start_lane := -1
	var start_safe := -1.0
	var want_lane := boss.lane
	for k in 8:  # (when a car is in the way in every lane it starts a little further back, up to 56 m: it used to be left on top of one)
		for l in [want_lane, 3 - want_lane, 0, 3]:
			boss.lane = l
			boss.x = Data.LANES[l]
			if not _lane_blocked(boss, l, 12.0, 12.0):
				var safe := _safe_speed_at(boss.z, l, boss.l)
				if safe > start_safe + 3.0:
					start_safe = safe
					start_lane = l
		if start_lane >= 0:
			break
		boss.z -= 8.0
	if start_lane >= 0:
		boss.lane = start_lane
		boss.x = Data.LANES[start_lane]
	boss.tlane = boss.lane
	boss.title = bi.full
	boss.model = CarModel.new()
	var t_build := PerfProbe.t()
	boss.model.build(car.shape, Color(car.color), Color("#b5322a"), car.style)
	PerfProbe.note("build boss " + String(bi.car), t_build)
	var t_tag := PerfProbe.t()
	var tag := Label3D.new()
	tag.text = String(bi.full).to_upper()
	tag.font = Fonts.display()
	tag.font_size = 72
	tag.pixel_size = 0.012
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.modulate = Color("#f3f5ef")
	tag.outline_modulate = Color("#5a1717")
	tag.outline_size = 18
	tag.position = Vector3(0, sh.t + 1.4, -sh.l / 2.0)
	boss.model.add_child(tag)
	boss.model.position = Vector3(boss.x, 0.0, -(boss.z - player.z))  # place before it is first drawn
	add_child(boss.model)
	PerfProbe.note("boss tag and add_child", t_tag)
	_register(boss)
	run.phase = "boss"
	run.b_dist = 0.0
	run.b_score = 0
	run.b_rival = 0
	run.b_drip = 0.0
	run.b_drip_acc = 0.0
	run.b_total = Data.boss_total(run.stage)
	run.b_next = 1.2
	run.b_info = bi
	run.b_skill = Data.boss_skill(run.stage) if _test_boss_sk < -50.0 else _test_boss_sk
	run.b_edge = Data.boss_edge(run.stage) if _test_boss_edge < -50.0 else _test_boss_edge
	run.b_combo = 0
	run.b_combo_t = 0.0
	run.b_speed_acc = 0.0
	_boss_drv = _make_boss_driver(run.b_skill)
	_boss_drv.reset(boss)
	boss.v = minf(minf(boss.v, _boss_cruise(run.b_skill) + 4.0), _safe_speed_at(boss.z, boss.lane, boss.l) + 2.0)  # (it comes up no faster than a driver of its skill would, or than it can brake from for the traffic ahead)
	finish_z = player.z + run.b_len
	var everyone: Array[Vehicle] = traffic.duplicate()
	everyone.append(player)
	for c in everyone:
		c.b_ahead = c.z > boss.z + boss.l
		c.b_min = 99.0
		c.b_cut = false
	# (the one banner for the start of a race: its callers used to put up one of their own as well, so two said the same)
	hud.banner(("REMATCH · VS " if rematch else "VS ") + String(bi.full).to_upper(), ("%s RIVAL · OUT-SCORE HIM IN %s" % [Data.boss_skill_name(run.stage), Fmt.km(run.b_len)]).to_upper(), "alert")


var _bdbg := {}
var _boss_drv: CarDriver          # how the boss drives (see CarDriver); made when the race starts
var _boss_want := 0.0             # (test aid: the speed it was told to want this frame)
var _boss_others: Array = []      # what it looks at: the traffic and the player (refilled each frame)


## How a boss drives, from how good it is (Data.boss_skill: 0 a rookie, 1 an expert, more a legend, which already
## climbs with the highway and from boss to boss). Every boss moves over and brakes the way a good player does, in
## smooth curves and without darting; what grows with its skill is how much it dares: how close it passes a car and
## how little room it leaves behind one, how hard it moves over and brakes, and how much it wants the points that
## passing close earns (so the better bosses weave through the traffic for them, the rookies drive round it).
func _make_boss_driver(sk: float) -> CarDriver:
	var d := CarDriver.new()
	d.lanes = Data.LANES
	d.road_half = Data.ROAD_HALF - 1.1
	d.set_risk(clampf(0.12 + 0.55 * sk, 0.0, 1.0))
	return d


## How fast a car could come into `lane` at z (its rear end) without having to stand on the brakes for what is ahead of
## it there: the speed that lets it settle in behind each car ahead (within 150 m) at a steady 4 m/s².
func _safe_speed_at(z: float, lane: int, length: float) -> float:
	var v_safe := 99.0
	for c in traffic:
		if absf(c.x - Data.LANES[lane]) < 2.4 and c.z > z + length and c.z < z + length + 150.0:
			var gap := c.z - (z + length)
			v_safe = minf(v_safe, c.v + sqrt(2.0 * 4.0 * maxf(gap - 8.0, 0.0)))
	return v_safe


## The speed a boss of this skill drives at when nothing is in its way.
func _boss_cruise(sk: float) -> float:
	var top: float = Data.car_by_id(String(run.b_info.car) if run else "copperhead").top
	return minf(top * lerpf(0.88, 1.0, minf(sk, 1.0)), 33.0 + 26.0 * minf(sk + 0.3, 1.2))


func _update_boss(dt: float) -> void:
	if boss == null:
		return
	if boss.is_cop:
		_update_cop(dt)
		return
	var b := boss
	var sk: float = run.b_skill if run else 0.3
	# Bosses race for points: they drive faster than traffic and weave through
	# it, but stay within sight (a little ahead of you), where the traffic is.
	var top: float = Data.car_by_id(String(run.b_info.car) if run else "copperhead").top
	var cruise := _boss_cruise(sk)
	var rel := b.z - player.z
	var want := cruise
	if rel > 140.0:
		want = minf(want, player.v + (140.0 - rel) * 0.15)  # too far ahead: ease off
	elif rel < 15.0:
		# behind you it speeds up to get back ahead, as far as the traffic it has to get through lets a driver of its skill
		# (a rookie does not rocket through it at 60 m/s and then stand on the brakes)
		want = minf(minf(maxf(want, player.v + clampf((15.0 - rel) * 0.3, 4.0, 14.0)), cruise + lerpf(3.0, 10.0, minf(sk, 1.0))), top * 1.08)
	if rel < -150.0:
		_boss_rejoin(b)
		rel = b.z - player.z
	_boss_want = want
	_boss_others.clear()
	_boss_others.append_array(traffic)
	_boss_others.append(player)
	if autotest and OS.get_environment("BOSS_PLAN") != "":  # test aid: print what the driver makes of each round, between two times (s into the race)
		var win := OS.get_environment("BOSS_PLAN").split(":")
		var tt: float = float(_bm.get("t", 0.0))
		_boss_drv.debug = tt >= float(win[0]) and tt <= float(win[1])
	var t_us := Time.get_ticks_usec() if autotest else 0
	_boss_drv.step(b, _boss_others, dt, want)
	if autotest:
		_drv_cost(Time.get_ticks_usec() - t_us)
	if run == null or run.phase != "boss":
		return
	_boss_score(b, dt, sk)
	if autotest:
		_bdbg["v"] = snappedf(lerpf(float(_bdbg.get("v", b.v)), b.v, 0.002), 0.1)
		_bdbg["rel"] = snappedf(lerpf(float(_bdbg.get("rel", rel)), rel, 0.002), 0.1)
		_boss_metrics(b, dt)


## A boss stuck far behind (out of sight in the haze) rejoins the race just
## behind you, in a clear lane, the way racing games keep rivals in contention.
func _boss_rejoin(b: Vehicle) -> void:
	var best := -1
	var best_safe := -1.0
	var rejoin_z := player.z - 70.0
	for l in [0, 1, 2, 3]:
		var probe := Vehicle.new()
		probe.z = rejoin_z
		probe.l = b.l
		if absf(Data.LANES[l] - player.x) > 1.0 and not _lane_blocked(probe, l, 25.0, 15.0):
			var safe := _safe_speed_at(rejoin_z, l, b.l)  # (the lane with the most open road ahead)
			if safe > best_safe + 3.0:
				best_safe = safe
				best = l
	if best < 0:
		return
	b.lane = best
	b.tlane = best
	b.x = Data.LANES[best]
	b.z = rejoin_z
	b.v = minf(minf(player.v + 6.0, _boss_cruise(run.b_skill) + 3.0), best_safe + 2.0)  # (no faster than a driver of its skill, or than it can brake from)
	_boss_drv.reset(b)
	if not _bm.is_empty():  # (the test's record of how it drove: it was put somewhere else, which is no way of driving)
		_bm.v = b.v
		_bm.vx = 0.0
		_bm.ax = 0.0
		_bm.yaw = 0.0
	for c in traffic:
		c.b_ahead = c.z > b.z + b.l
		c.b_min = 99.0
	player.b_ahead = player.z > b.z + b.l


## Test aid (autotest): how the boss drove, to compare drivers: how hard and how abruptly it moved sideways and along
## (the acceleration and jerk of its sideways speed, jumps in it, and turns that reversed at once), how many lane
## changes it made, how fast it went and how often it was in the way of a car (overlapping one).
var _drv_n := 0
var _drv_sum := 0
var _drv_max := 0


## Test aid: what a frame of a computer driver costs (microseconds).
func _drv_cost(us: int) -> void:
	_drv_n += 1
	_drv_sum += us
	_drv_max = maxi(_drv_max, us)


func _drv_cost_text() -> String:
	var s := "driver cost per frame: mean %.0f µs, worst %d µs" % [float(_drv_sum) / maxf(float(_drv_n), 1.0), _drv_max]
	_drv_n = 0
	_drv_sum = 0
	_drv_max = 0
	return s


var _bm := {}


func _boss_metrics(b: Vehicle, dt: float) -> void:
	if dt <= 0.0:
		return
	if _bm.is_empty():
		_bm = {"t": 0.0, "vx": b.vx, "ax": 0.0, "lane": b.lane, "lc": 0, "axmax": 0.0, "j2": 0.0, "n": 0, "snaps": 0, "rev": 0,
			"vsum": 0.0, "a_lon_max": 0.0, "hard_brake": 0, "ov": 0, "sign": 0, "flip_t": -9.0, "yaw_rate_max": 0.0, "yaw": 0.0, "v": b.v}
	var m := _bm
	m.t += dt
	var ax := (b.vx - float(m.vx)) / dt
	var jerk := (ax - float(m.ax)) / dt
	m.axmax = maxf(float(m.axmax), absf(ax))
	m.j2 += jerk * jerk
	m.n += 1
	if absf(b.vx - float(m.vx)) > 1.5:
		m.snaps += 1  # a jump in the sideways speed within one frame
	var sg := int(signf(b.vx)) if absf(b.vx) > 0.5 else 0
	if sg != 0 and int(m.sign) != 0 and sg != int(m.sign) and m.t - float(m.flip_t) > 0.05:
		if m.t - float(m.flip_t) < 1.2:
			m.rev += 1  # turned back the other way almost at once
		m.flip_t = m.t
	if sg != 0:
		m.sign = sg
	if b.lane != int(m.lane):
		m.lc += 1
		m.lane = b.lane
	m.vx = b.vx
	m.ax = ax
	m.vsum += b.v * dt
	var al := (b.v - float(m.v)) / dt
	if absf(al) > 30.0 and OS.get_environment("BOSS_DEBUG") != "":
		print("[boss-debug] JUMP t=%.2f v %.1f -> %.1f dt %.4f x=%.2f rel=%.0f player v=%.1f" % [m.t, float(m.v), b.v, dt, b.x, b.z - player.z, player.v])
	m.v = b.v
	m.a_lon_max = maxf(float(m.a_lon_max), absf(al))
	if al < -8.0:
		m.hard_brake += 1
		if OS.get_environment("BOSS_DEBUG") != "" and m.hard_brake % 40 == 1:
			var lead_txt := "none"
			var lead_gap := 1.0e9
			var lead_c: Vehicle = null
			var cand: Array = traffic.duplicate()
			cand.append(player)
			for c: Vehicle in cand:
				var ex: Array = _boss_drv._extent(c)
				var lat: float = maxf(float(ex[0]) - (b.x + b.w / 2.0), (b.x - b.w / 2.0) - float(ex[1]))
				if lat < 0.3 and c.z + c.l > b.z and c.z - (b.z + b.l) < lead_gap:
					lead_gap = c.z - (b.z + b.l)
					lead_c = c
			if lead_c != null:
				lead_txt = "%s gap %.0f v %.1f lane %d>%d sig %.2f" % ["PLAYER" if lead_c == player else "car", lead_gap, lead_c.v, lead_c.lane, lead_c.tlane, lead_c.sig_t]
			print("[boss-debug] t=%.1f v=%.1f (want %.1f) al=%.1f a_lon=%.1f x=%.2f rel=%.0f player v=%.1f | lead: %s" % [m.t, b.v, _boss_want, al, _boss_drv.a_lon, b.x, b.z - player.z, player.v, lead_txt])
	var yaw := atan2(b.vx, maxf(b.v, 1.0))
	m.yaw_rate_max = maxf(float(m.yaw_rate_max), absf(yaw - float(m.yaw)) / dt)
	m.yaw = yaw
	for c in traffic:
		if absf(c.x - b.x) < (c.w + b.w) / 2.0 - 0.02 and c.z < b.z + b.l - 0.02 and c.z + c.l > b.z + 0.02:
			m.ov += 1
			if OS.get_environment("BOSS_DEBUG") != "" and m.ov % 20 == 1:
				print("[boss-debug] OVERLAP t=%.2f boss x %.2f z %.1f v %.1f vx %.2f | car x %.2f z %.1f v %.1f len %.1f lane %d>%d sig %.2f wreck %s reach z %.1f h %.2f yielding %s" % [m.t, b.x, b.z, b.v, b.vx, c.x, c.z, c.v, c.l, c.lane, c.tlane, c.sig_t, str(c.wreck != null), c.reach_z, c.reach_h, str(c.yielding)])
			break


func _boss_metrics_line() -> String:
	if _bm.is_empty():
		return ""
	var m := _bm
	var n := maxf(float(m.n), 1.0)
	var line := _drv_cost_text() + ", drove %.0f s: %d lane changes, mean %.1f m/s, sideways accel max %.1f jerk rms %.0f, %d jumps, %d quick reversals, along accel max %.1f, %d hard-brake frames, yaw rate max %.2f rad/s, overlapped a car in %d frames, guard stepped in %d times" % [
		m.t, m.lc, float(m.vsum) / maxf(float(m.t), 0.01), m.axmax, sqrt(float(m.j2) / n), m.snaps, m.rev, m.a_lon_max, m.hard_brake, m.yaw_rate_max, m.ov, _boss_drv.airbags if _boss_drv else 0]
	_bm = {}
	return line


## The boss earns points exactly as you do: passes worth more the faster and
## closer they are, close cuts, a combo multiplier and a high-speed bonus.
func _boss_score(b: Vehicle, dt: float, sk: float) -> void:
	if run.b_combo_t > 0.0:
		run.b_combo_t -= dt
		if run.b_combo_t <= 0.0:
			run.b_combo = 0
	var mult := _boss_mult(sk)
	# style points; scaled so the harder-driving bosses keep the same targets
	# (about 6k for the first boss up to about 20k for the last over 2 km)
	var flair := (lerpf(0.85, 1.25, minf(sk, 1.0)) + maxf(0.0, sk - 1.0) * 0.4) * lerpf(0.8, 0.55, minf(sk, 1.0)) * run.b_edge * float(run.mods.rival)
	if run.b_drip > 0.0:  # the rest of what its driving is worth (Data.boss_style) comes in smoothly, not in the pop-ups
		var give := minf(run.b_drip, maxf(run.b_drip * dt * 1.5, 2.0 * dt))
		run.b_drip -= give
		run.b_drip_acc += give
		if run.b_drip_acc >= 1.0:
			var whole := int(run.b_drip_acc)
			run.b_drip_acc -= whole
			run.b_rival += whole
	if b.v > 33.0:
		run.b_speed_acc += (b.v - 33.0) * 1.3 * dt * mult * flair * Data.boss_style(sk)
		if run.b_speed_acc >= 1.0:
			var n := int(run.b_speed_acc)
			run.b_speed_acc -= n
			run.b_rival += n
	var sf := pow(maxf(b.v, 12.0) / 25.0, 1.5)
	var others: Array[Vehicle] = traffic.duplicate()
	others.append(player)
	for c in others:
		if c.z < b.z + b.l + 1.5 and c.z + c.l > b.z - 1.5:
			var clr := absf(b.x - c.x) - (b.w + c.w) / 2.0
			c.b_min = minf(c.b_min, clr)
			if not c.b_cut and absf(b.vx) > 1.7 and clr < 1.1 and clr > -0.05 and b.v > 18.0:
				c.b_cut = true
				_boss_award(75.0 * sf, 1, "CLOSE CUT", flair)
		if c.b_ahead and b.z > c.z + c.l:
			c.b_ahead = false
			var m := c.b_min
			if m < 0.35:
				_boss_award(245.0 * sf, 2, "RAZOR PASS", flair)
			elif m < 1.0:
				_boss_award(25.0 * sf + 95.0 * sf * (2.0 - m), 1, "NEAR MISS", flair)
			else:
				_boss_award(25.0 * sf, 0, "", flair)
		elif not c.b_ahead and c.z > b.z + b.l:
			c.b_ahead = true
			c.b_min = 99.0
			c.b_cut = false


## A boss's combo multiplier. Better bosses keep longer combos going.
func _boss_mult(sk: float) -> float:
	return minf(lerpf(2.2, 5.0, minf(sk, 1.0)) + maxf(0.0, sk - 1.0) * 3.0, 1.0 + run.b_combo * 0.3)


func _boss_award(base: float, combo: int, label: String, flair: float) -> void:
	if combo > 0:
		run.b_combo += combo
		run.b_combo_t = 3.5
	var pts := roundi(base * _boss_mult(run.b_skill) * flair)
	if autotest:
		_bdbg[label] = int(_bdbg.get(label, 0)) + 1
	run.b_rival += pts
	run.b_drip += float(pts) * (Data.boss_style(run.b_skill) - 1.0)  # (what a pass is worth to it beyond what the pop-up says: Data.boss_style)
	if label != "" and boss and boss.model:
		boss.model.show_tag_pop("%s +%s" % [label, Fmt.num(pts)])


## The highway's final boss is beaten: open the road on to the next city.
func _route_cleared() -> void:
	var r := Data.route
	if r == Data.ROUTES.size() - 1:
		if not Save.data.get("route_done", false):
			Save.data["route_done"] = true
			_notify("MAP CONQUERED · EVERY HIGHWAY CLEARED", "hot")
	elif int(Save.data.get("routes", 1)) < r + 2:
		Save.data.routes = r + 2
		var nxt: String = Data.CITIES[r + 2].name
		_notify("HIGHWAY TO %s OPEN" % nxt.to_upper(), "hot")
		hud.banner("NEW HIGHWAY OPEN", "%s → %s ON THE WORLD MAP" % [String(Data.CITIES[r + 1].name).to_upper(), nxt.to_upper()], "good")
	for id in Save.unlock_for_routes():  # the car that comes with this highway
		_notify("%s NOW FOR SALE IN THE GARAGE" % String(Data.car_by_id(id).name).to_upper(), "hot")
		if autotest:
			print("[autotest] %s is for sale now (highway %d cleared)" % [id, r + 1])
	Save.persist()
	if autotest:
		print("[autotest] route %d cleared, %d highways open" % [r, int(Save.data.get("routes", 1))])


func _end_battle() -> void:
	var bi := run.b_info
	run.b_rival += int(run.b_drip + run.b_drip_acc)  # (what it was still to be given)
	run.b_drip = 0.0
	run.b_drip_acc = 0.0
	_remove_boss()
	_boss_mood_end(6.0)
	finish_z = -1.0
	if autotest:
		print("[autotest] boss race route %d stage %d skill %.2f edge %.2f: you %d, %s %d %s" % [Data.route, run.stage, run.b_skill, run.b_edge, run.b_score, bi.full, run.b_rival, _bdbg])
		print("[autotest] boss drive: %s" % _boss_metrics_line())
		_bdbg = {}
	if run.b_score > run.b_rival:
		run.bosses += 1
		if run.stage == Data.STAGES:
			_route_cleared()
		run.cash_bonus += _boss_prize()
		if autotest:
			_econ_line(true)
		var unlocked_new := false
		if not Save.is_unlocked(bi.car) and Data.car_unlock_route(Data.car_by_id(bi.car)) < 0:
			Save.data.unlocked.append(bi.car)
			Save.persist()
			unlocked_new = true
		sound.play("chime", 1.0, 0.0)
		_show_pick(bi, unlocked_new)
	else:
		if autotest:
			_econ_line(false)
		if not (Save.setting("dev_lives") or godmode):  # infinite lives covers lost races too
			run.lives -= 1
		run.combo = 0
		_vib(200)
		if run.lives <= 0:
			_end_run("Lost the race to " + bi.full)
			return
		_notify("LOST TO %s · -1 LIFE" % String(bi.full).to_upper(), "bad")
		run.phase = "cruise"
		run.rematch_t = 2.5


## The autotest's economy line, at the end of every boss race: what the run has earned so far (score / 40, distance / 50 and
## prize money), what it has cost in fuel, and how it has driven. tools/economy_sim.py reads it.
func _econ_line(won: bool) -> void:
	print("[autotest] economy: car %s route %d stage %d %s | %.0f s, %.0f m, mean %.0f km/h, hits %d | score %d (this race %d, the boss %d) | gross $%d = score $%d + distance $%d + prizes $%d | fuel %.1f L burnt, $%d paid" % [
		Save.data.selected, Data.route, run.stage, "WON" if won else "LOST", run.time, run.dist, run.dist / maxf(run.time, 0.1) * 3.6, run.hits, run.score, run.b_score, run.b_rival,
		_gross_earnings(), run.score / 40, int(run.dist / 50.0), run.cash_bonus, run.fuel_burnt, run.fuel_paid])


# ---------------------------------------------------------------- scoring

## Scoring and crash messages: small text floating just above your car in the
## chase view, low on screen from the bonnet, and on the infotainment screen
## in the cockpit, so they never cover the traffic ahead.
func _notify(text: String, kind := "", pts := 0) -> void:
	if Save.data.cam.mode == "cockpit":
		player.model.show_message(text, kind)  # on the infotainment screen as well
	hud.pop_feed(text, kind, pts)  # (a scoring message's text grows with the points)


func _mult() -> float:
	return minf(8.0, 1.0 + run.combo * 0.35 * float(run.mods.mult)) if run else 1.0


func _add_score(base: float, label: String, combo: int, kind := "") -> int:
	if combo > 0:
		var m0 := _mult()
		run.combo += combo
		run.combo_t = run.combo_time
		# the score's whoosh (deeper and louder for a big one), and a ping when the multiplier goes up a whole number
		if combo > 1:
			sound.play("whoosh", randf_range(0.8, 0.9), 0.0)
		else:
			sound.play("whoosh", randf_range(0.97, 1.12), -3.0)
		if floori(_mult()) > floori(m0):
			sound.play("ping", EngineAudio.ping_pitch(floori(_mult())), -2.0)
			hud.mult_up()
	elif run.combo > 0:
		run.combo_t = minf(run.combo_time, run.combo_t + 0.6)
	var od := 1.25 if run.taken.has("overdrive") and player.v > 44.4 else 1.0   # (Overdrive: above 160 km/h)
	var pts := _bank(roundi(base * _mult() * run.mods.score * od))
	if label != "":
		_notify("%s +%s" % [label, Fmt.num(pts)], kind, pts)
	return pts


func _award(kind: String, c: Vehicle, clr: float) -> void:
	if run == null or state != S.PLAY or run.dying > 0.0 or c.hit:
		return
	var sf := pow(maxf(player.v, 12.0) / 25.0, 1.5)
	clr /= float(run.mods.miss)  # (the Spotter: a pass counts from further out)
	if not tut.is_empty() and kind == "pass":
		tut.passes += 1
		if clr < 1.0:
			tut.near += 1
	var in_drift := run.drift and run.ds.live()   # (in a drift, a pass close by goes into the drift chain: _drift_prox)
	if kind == "pass":
		if clr < 0.35:
			if in_drift:
				_drift_prox(25.0 * sf + 220.0 * sf, "RAZOR PASS", 2)
			else:
				_add_score(25.0 * sf + 220.0 * sf, "RAZOR PASS", 2, "hot")
		elif clr < 1.0:
			if in_drift:
				_drift_prox(25.0 * sf + 95.0 * sf * (2.0 - clr), "TRUCK SKIM" if c.truck else "NEAR MISS", 1)
			else:
				_add_score(25.0 * sf + 95.0 * sf * (2.0 - clr), "TRUCK SKIM" if c.truck else "NEAR MISS", 1)
		else:
			_add_score(25.0 * sf, "", 0)
	elif in_drift:
		_drift_prox(75.0 * sf, "CLOSE CUT", 1)
	else:
		_add_score(75.0 * sf, "CLOSE CUT", 1)


# ---------------------------------------------------------------- player

func _live() -> bool:
	return state == S.PLAY and run != null and run.dying <= 0.0


func _autopilot(dt: float) -> void:
	if not tut.is_empty() and _tut_autopilot():
		return
	if _test_block != "" and run and run.phase == "cop":
		ap_gas = false  # (--cop-block: sit still in this lane for the whole pursuit)
		ap_brake = true
		target_x = Data.LANES[Data.nearest_lane(player.x)]
		return
	if _test_hold:
		ap_gas = true
		ap_brake = false
		return
	if _pit_test.size() == 3:  # hold the speed and the place across the road
		ap_gas = player.v < float(_pit_test[0])
		ap_brake = false
		target_x = float(_pit_test[2])
		return
	ap_t -= dt
	if ap_t > 0.0:
		return
	ap_t = 0.3
	if run and not station.is_empty() and run.pit.is_empty() and state == S.PLAY:
		var rel := player.z - float(station.z)
		if rel > -GasStation.EXIT_FULL - 60.0 and rel < -GasStation.FORE and run.fuel < st.tank * 0.8:
			target_x = GasStation.LANE_X  # pull in for fuel
			ap_brake = player.v > 34.0
			ap_gas = player.v < 28.0
			return
	var cur := Data.nearest_lane(player.x)
	var best := cur
	var best_d := -1e9
	for l in [cur, cur - 1, cur + 1]:
		if l < 0 or l > 3:
			continue
		var d := 300.0
		for c in traffic:
			if absf(c.x - Data.LANES[l]) < 2.3 and c.z + c.l > player.z - (0.0 if l == cur else 5.0) and c.z < player.z + d:
				d = maxf(-5.0, c.z - player.z)
		if l != cur:
			d -= 10.0
		if d > best_d:
			best_d = d
			best = l
	target_x = Data.LANES[best]
	var top_v: float = auto_speed if autotest else 38.0
	var stop := best_d < maxf(16.0, _auto_look * player.v)
	if not _speeding and run and run.phase == "cruise" and _check_rel() < 300.0:
		# a speed check is coming up: slow to well under its limit for the last 300 m (--speeding goes past it as it was)
		top_v = minf(top_v, SpeedTrap.LIMIT - 2.5)
		stop = stop or player.v > top_v + 0.6
	ap_brake = stop
	ap_gas = not ap_brake and player.v < top_v


func _hit(reason: String, other: Vehicle = null, ct := {}) -> void:
	if not _live() or run.invuln > 0.0:
		return
	run.hits += 1
	var shielded := run.shield > 0
	if shielded:
		run.shield -= 1
		_notify("CRUMPLE ZONE SAVED YOU", "hot")
	elif not (Save.setting("dev_lives") or godmode or not tut.is_empty()):
		run.lives -= 1
	var v0 := player.v
	var side := 0.0  # which side the hit came from (+ = right)
	if other:
		side = signf(other.x - player.x)
	elif absf(player.x) > Data.ROAD_HALF:
		side = signf(player.x)  # guardrail
	if side == 0.0:
		side = 1.0 if randf() < 0.5 else -1.0
	run.invuln = 2.4 + run.armour
	run.combo = run.combo / 2 if run.taken.has("cool_head") else 0   # (Cool head keeps half of it)
	run.combo_t = run.combo_time if run.combo > 0 else 0.0
	run.clean_m = 0.0
	if run.ds.live():
		_drift_lose()   # (a drift that ends in a hit is worth nothing)
	var jolt := 0.6
	_blow_body = null  # (_impact or _rail_impact keep the body this blow leaves the car as)
	if other:
		_impact(other, ct)
		jolt = clampf(absf(v0 - player.v) / 12.0 + 0.4, 0.4, 1.3)
		var s := signf(other.x - player.x)
		target_x = Data.LANES[Data.nearest_lane(player.x - (s if s != 0.0 else 1.0) * 1.5)]
	elif run.lives <= 0:
		_rail_impact(side)  # the last life: the corner that touches the rail takes the blow, the crash goes on from there
		jolt = 0.8
	else:
		# a barrier: the blow was worked out where the car touched it (_rail_impact): a glancing scrape costs little
		# speed and does little damage, hitting it at an angle a lot of both
		var at := _rail_p if _rail_j > 0.0 else Vector2(side * Data.RAIL, player.z + player.l * 0.55)
		_damage_hit(player, _body_of(player), at, Vector2(-side, 0.0), maxf(2.5, _rail_j * 1.15))
		jolt = clampf(0.45 + _rail_j / 9.0, 0.45, 1.0)
	shake = jolt
	_flash.color.a = 0.25 + 0.2 * jolt
	# (the blow itself rocked the body on its springs: Wreck.kick, through _take_player_body) and a hard one stops time
	# for a beat
	if jolt > 0.85:
		_hitstop = 0.1
	if jolt > 0.7:
		_debris_at(Vector3(player.x, 0.6, -player.l * 0.7), Save.car_color(Data.car_by_id(Save.data.selected)), 16)
	sparks.position = Vector3(player.x, 0.6, -player.l * 0.5)
	sparks.restart()
	sparks.emitting = true
	sound.play("crash")
	_vib(180)
	if run.lives <= 0:
		_start_crash()
		_notify(reason, "bad")
	else:
		_notify(reason + (" · FREE IN THE TUTORIAL" if not tut.is_empty() else (" · SAVED" if shielded else " · -1 LIFE")), "bad")


func _make_debris() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 32
	p.lifetime = 1.8
	p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 2.4  # (a few of them are whole panels)
	p.particle_flag_rotate_y = true
	var m := BoxMesh.new()
	m.size = Vector3(0.14, 0.03, 0.1)
	p.mesh = m
	var g := Gradient.new()  # body panels, black trim, glass
	g.set_color(0, Color(1, 1, 1))
	g.add_point(0.5, Color(0.08, 0.08, 0.09))
	g.set_color(1, Color(0.75, 0.85, 0.9))
	p.color_initial_ramp = g
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.4
	mat.metallic = 0.3
	p.material_override = mat
	add_child(p)
	return p


var _debris: CPUParticles3D


## A burst of bits (body panel in `paint`, trim and glass) flying off.
func _debris_at(pos: Vector3, paint: Color, n := 32) -> void:
	if _debris == null:
		_debris = _make_debris()
	var g := _debris.color_initial_ramp
	g.set_color(0, paint)
	_debris.amount = n
	_debris.position = pos
	_debris.restart()
	_debris.emitting = true


# ---------------------------------------------------------------- damage

var _parts: Array = []                 # things flying off cars (a wheel): {node, p (road: x, y, z), v, w, t}


## A point on the road (x across, y along) in a car's own space: x across, y up, z along with the nose at -length.
func _model_space(b: Wreck, l: float, pt: Vector2, y: float) -> Vector3:
	var h := b.heading()
	var rel := pt - b.pos
	return Vector3(rel.dot(Vector2(h.y, -h.x)), y, -(l / 2.0 + rel.dot(h)))


## A push on the road in a car's own space.
func _model_dir(b: Wreck, d: Vector2) -> Vector3:
	var h := b.heading()
	return Vector3(d.dot(Vector2(h.y, -h.x)), 0.0, -d.dot(h))


## Both cars of a collision take their share: `ct.n` points from a to b, `j` is the change of speed a got
## (b's is what its weight makes of it).
func _damage_pair(a: Vehicle, ab: Wreck, b: Vehicle, bb: Wreck, ct: Dictionary, j: float) -> void:
	if j <= 0.0:
		return
	var n := Vector2(float(ct.n.x), float(ct.n.y))
	_damage_hit(a, ab, ct.p, -n, j)
	_damage_hit(b, bb, ct.p, n, j * ab.mass / maxf(bb.mass, 0.3))


## A wreck that slides into the guardrail: a dent on the side that touched it.
func _damage_rail(c: Vehicle, b: Wreck, blow: float) -> void:
	var side := signf(c.x) if absf(c.x) > 0.01 else 1.0
	_damage_hit(c, b, Vector2(side * Data.RAIL, b.pos.y), Vector2(-side, 0.0), blow)


## A knock to one car: a dent where it was hit, and for the harder ones broken glass and lamps, the number
## plate, a wheel, smoke. `push` is the way the shell was shoved (a unit vector on the road).
func _damage_hit(v: Vehicle, b: Wreck, pt: Vector2, push: Vector2, strength: float) -> void:
	if strength < 2.5 or v.model == null or not is_instance_valid(v.model) or absf(v.z - player.z) > 150.0:
		return
	if CarDamage.active.size() >= 5 and v != player and v.model.dmg == null:
		return  # (a pile-up: the cars in view first)
	var p := _model_space(b, v.l, pt, randf_range(0.42, 0.78))
	p.x = clampf(p.x, -v.w * 0.5, v.w * 0.5)
	p.z = clampf(p.z, -v.l, 0.0)
	_damage_model(v.model, p, _model_dir(b, push), strength, v, push)
	if strength >= 4.0:  # bits of the car and a shower of sparks where the metal met
		var at := Vector3(pt.x, 0.6, -(pt.y - player.z))
		_debris_at(at, v.model.paint_color, clampi(int(strength * 2.5), 10, 36))
		if strength >= 5.0:
			_spark_at(at)


## The same, on a car's own model: `p` is where it was hit in the car's space and `dir` the way the shell was
## shoved. (`v` is the vehicle it belongs to, when there is one: a wheel needs its speed to fly off.)
func _damage_model(m: CarModel, p: Vector3, dir: Vector3, strength: float, v: Vehicle = null, push := Vector2.ZERO) -> void:
	if v == player and run:
		strength *= float(run.mods.dmg)  # (Armoured panels)
	var d := m.damage()
	d.hit(p, dir, strength)  # (it puts the car on CarDamage.active, which _damage_work steps)
	var l: float = m.shape.l
	var w: float = m.shape.w
	var nose := p.z < -l * 0.72
	var tail := p.z > -l * 0.28
	# glass: the window nearest the blow cracks, shatters when it is hard
	if strength >= 4.0:
		var amount := clampf((strength - 3.0) / 8.0, 0.2, 1.0)
		if v == player:
			amount = minf(amount, 0.5)  # (cracks, not a milky haze: it is the driver's own windscreen)
		if nose:
			m.crack_glass(m.glass_spot("front"), amount)
		elif tail:
			m.crack_glass(m.glass_spot("rear"), amount)
		else:
			m.crack_glass(m.glass_spot("side", signf(p.x) if absf(p.x) > 0.05 else 1.0), amount)
		if strength >= 6.0 and (v == null or absf(v.z - player.z) < 60.0):
			sound.play("glass", randf_range(0.9, 1.15), clampf(-14.0 + strength, -12.0, -2.0))
	if strength >= 5.0 and (nose or tail):
		m.break_lamps()
	if strength >= 6.5:
		m.lose_plate()
	# a corner knocked hard enough loses its wheel
	if strength >= 9.0 and (nose or tail) and absf(p.x) > w * 0.22 and (v != null or _test_dent != "") and randf() < 0.55:
		_throw_wheel(v, m, m.nearest_wheel(p), push, strength)
	if (d.level >= 0.55 and (d.front >= d.rear or nose)) or strength >= 8.0:
		m.start_smoke(d.level >= 1.7 and v != player)  # (no flames in the player's face)
	if m == player.model and run != null and tut.is_empty():   # (the tutorial's knocks are not kept)
		# the player's car keeps what a knock did to it, and is slower for it, until it is repaired at the garage
		# (one crash is several knocks in a couple of seconds, and wrecks the car only so far: a pile-up adds at most 0.25)
		var now := Time.get_ticks_msec() / 1000.0
		if now - _wear_t > 3.0:
			_wear_sum = 0.0
		_wear_t = now
		var add := minf(Data.wear_for_strength(strength), maxf(0.0, 0.25 - _wear_sum))
		_wear_sum += add
		Save.record_damage(String(Save.data.selected), add, m.damage_state())
		_compute_stats()
		_dmg_unsaved = true  # (written to the save a moment after the crash settles: see _damage_work)
		if autotest:
			print("[autotest] player's car: knock of %.1f m/s, wear now %.3f, %d dents, top speed %.0f km/h" % [strength, Save.wear(String(Save.data.selected)),
				m.dmg.dents.size() if m.dmg else 0, float(st.top) * 3.6])
		_check_wreck()


## The player's car has taken all the damage it can (100%): the run is over, whatever lives are left. The knock
## that did it carries on into the crash (see _hit and _update_run).
func _check_wreck() -> void:
	if run == null or run.wrecked or godmode or not tut.is_empty():
		return
	var w := Save.wear(String(Save.data.selected))
	if not Data.is_wrecked(w):
		if w >= 0.9 and run.wear_warned < 2:
			run.wear_warned = 2
			_notify("CAR %d%% WORN · NEARLY A WRECK" % roundi(w * 100.0), "bad")
		elif w >= 0.75 and run.wear_warned < 1:
			run.wear_warned = 1
			_notify("CAR %d%% WORN" % roundi(w * 100.0), "bad")
		return
	run.wrecked = true
	run.lives = 0
	if autotest:
		print("[autotest] the car is a wreck (100% damage): the run is over with its lives gone")


## Test aid (--dent=KIND:STRENGTH,...): the garage car takes some knocks.
func _apply_test_dents() -> void:
	var m := garage.car
	var l: float = m.shape.l
	var w: float = m.shape.w
	for spec in _test_dent.split(","):
		var kv := spec.split(":")
		var strength := float(kv[1]) if kv.size() > 1 else 8.0
		match kv[0]:
			"front":
				_damage_model(m, Vector3(0.25, 0.6, -l), Vector3(0, 0, 1), strength)
			"rear":
				_damage_model(m, Vector3(-0.3, 0.6, 0.0), Vector3(0, 0, -1), strength)
			"left":
				_damage_model(m, Vector3(-w / 2.0, 0.65, -l * 0.45), Vector3(1, 0, 0), strength)
			"right":
				_damage_model(m, Vector3(w / 2.0, 0.65, -l * 0.45), Vector3(-1, 0, 0), strength)
			"corner":
				_damage_model(m, Vector3(-w * 0.4, 0.6, -l * 0.97), Vector3(0.45, 0, 0.9), strength, null, Vector2(0.45, 0.9))
	_test_dent = ""


## Wheel i comes off car v and rolls, bounces and spins away.
func _throw_wheel(v: Vehicle, m: CarModel, i: int, push: Vector2, strength: float) -> void:
	var wn := m.detach_wheel(i)
	if wn == null:
		return
	if autotest:
		print("[autotest] wheel %d came off (strength %.1f)" % [i, strength])
	m.add_child(wn)
	wn.top_level = true  # (it keeps its own place in the world from here on)
	var wp := wn.global_position
	var rp := Vector3(wp.x, maxf(wp.y, 0.3), player.z - wp.z)  # road coordinates: z along the road
	var out := Vector2(float(push.x), float(push.y)).normalized() if push.length() > 0.01 else Vector2(0.0, 1.0)
	var vel := Vector3((v.vx if v else 0.0) + out.x * strength * 0.5, 2.0 + strength * 0.25, (v.v if v else 0.0) + out.y * strength * 0.5 + 2.0)
	_parts.append({"node": wn, "p": rp, "v": vel, "w": vel.z / 0.32, "t": 0.0})
	sound.play("crash", 1.3, -10.0)


## Write the damage the player's car has taken to the save, so that it is still there whatever happens to the app.
func _flush_damage() -> void:
	if _dmg_unsaved:
		_dmg_unsaved = false
		Save.persist()


## Pressing in dents (a few milliseconds a frame) and the parts that have come off.
func _damage_work(delta: float) -> void:
	if _dmg_unsaved and Time.get_ticks_msec() / 1000.0 - _wear_t > 1.0:
		_flush_damage()
	var qi := 0
	while qi < CarDamage.active.size():  # (each step starts or collects work on the worker threads, and never waits)
		if CarDamage.active[qi].step():
			qi += 1
		else:
			CarDamage.active.remove_at(qi)
	var k := _parts.size() - 1
	while k >= 0:
		var pt: Dictionary = _parts[k]
		var node: Node3D = pt.node
		pt.t += delta
		var pos: Vector3 = pt.p
		var vel: Vector3 = pt.v
		vel.y -= 9.8 * delta
		pos += vel * delta
		if pos.y < 0.32:
			pos.y = 0.32
			if vel.y < -0.5:
				vel.y = -vel.y * 0.38
			else:
				vel.y = 0.0
			vel.x *= 1.0 - minf(1.0, 2.0 * delta)
			vel.z *= 1.0 - minf(1.0, 1.4 * delta)
		pt.p = pos
		pt.v = vel
		var roll: float = pt.w * delta
		pt.w = float(pt.w) * (1.0 - minf(1.0, 0.5 * delta))
		node.position = Vector3(pos.x, pos.y, -(pos.z - player.z))
		node.basis = node.basis.rotated(node.basis.x.normalized(), -roll)  # (the wheel has a scale: its own axis is not of unit length)
		if pt.t > 7.0 or pos.z < player.z - 150.0 or pos.z > player.z + 400.0:
			node.queue_free()
			_parts.remove_at(k)
		k -= 1


# ---------------------------------------------------------------- last-life crash

func _start_crash() -> void:
	crash = Crash.new()
	# the car as the blow left it, exactly (its speed and the way it goes, however far round that is, and its spin), with
	# the swing an earlier knock had left in it, and its body rocking on its springs as it was
	var fresh := _blow_body != null and absf(t - _blow_t) < 0.001   # (the blow of this very step: a knock that wrecked the car
	# a moment ago has already gone into how it moves)
	var b: Wreck = _blow_body if fresh else _body_of(player)
	b.w = clampf(b.w + (_blow_kick0 if fresh else _yaw_kick), -Wreck.MAX_SPIN, Wreck.MAX_SPIN)
	_blow_body = null
	_yaw_kick = 0.0
	if _sway:
		b.roll = _sway.roll
		b.pitch = _sway.pitch
		b.roll_v = _sway.roll_v
		b.pitch_v = _sway.pitch_v
	crash.body = b
	# nobody is in control now: the driver stands on the brakes and the rear wheels lock (Wreck.rear_lock), the fronts
	# drag at what they can; nothing else is added. A car with locked rear wheels swings round at the slightest yaw (the
	# blow's) until it slides backwards, so it spins out the way the blow sends it, and slides to a stop
	b.brake = 0.5
	b.grip = 0.95
	b.rear_lock = true
	_crash_cam_t = 0.0
	_crash_cam_dir = 1.0 if player.x <= 0.0 else -1.0
	_cam_user = Vector3.ZERO
	_cam_fling = Vector2.ZERO
	_cam_drag.clear()
	_cam_idle = 9.0
	run.dying = 8.0
	_debris_at(Vector3(player.x, 0.7, -player.l * 0.6), Save.car_color(Data.car_by_id(Save.data.selected)), 40)
	player.v = maxf(b.vel.y, 0.0)
	hud.set_play_visible(false)  # let the crash play out full screen
	hud.crash_hint(true)  # (the camera is the player's to move: _crash_cam_input)
	shake = 1.4


## The wrecked car: Wreck does the sliding on its tyres, the spinning, the coming to rest and the body rocking on its
## springs; this finds where it hits the guardrail and the other cars, and makes the sound and sparks.
func _update_crash(dt: float) -> void:
	var c := crash
	var b := c.body
	c.t += dt
	b.step(dt)
	_crash_rail()
	var out := b.outline()
	var solid: Array[Vehicle] = traffic.duplicate()
	if boss:
		solid.append(boss)
	for o in solid:
		_crash_collide(o, out)
	player.x = b.pos.x
	player.z = b.pos.y - player.l / 2.0
	player.v = maxf(b.vel.y, 0.0)
	player.vx = b.vel.x
	player.yaw = 0.0
	player.course = 0.0
	player.steer = 0.0
	on_shoulder = absf(player.x) + player.w / 2.0 > Data.ROAD_HALF + 0.25 and not (player.x > 0.0 and _in_station_zone())  # (dust off the verge)
	if _test_cam_swipe.size() >= 3 and c.t >= float(_test_cam_swipe[0]):
		_crash_swipe_test()
	if not c.settled and b.vel.length() < 0.4 and absf(b.w) < 0.3:
		c.settled = true
		if run:
			run.dying = minf(run.dying, 2.2)


## The wrecked car against the guardrails: a bounce and a scrape, the corner that touches takes the blow (so a nose
## that hits it is swung back to the road). The beam is built to catch a car and turn it along the road, not to trip
## it: the body rocks on its springs (Wreck.impact) and the car stays on its wheels.
func _crash_rail() -> void:
	var b := crash.body
	for s: float in [1.0, -1.0]:
		var wc := HitShape.wall_contact(b.outline(false), s * Data.RAIL, s)
		if wc.is_empty():
			continue
		b.pos.x -= s * float(wc.depth)
		var into := b.point_vel(wc.p).x * s  # how fast the touching corner was going into the rail
		var j := Wreck.impact(b, null, wc.n, wc.p)
		if j <= 0.0:
			continue
		_damage_hit(player, b, wc.p, -Vector2(float(wc.n.x), float(wc.n.y)), j)
		if into > 2.5:
			sound.play("crash", 1.2, -6.0)
			_spark_at(Vector3(wc.p.x, 0.6, -(wc.p.y - player.z)))
			_vib(int(clampf(into * 10.0, 30.0, 120.0)))


## Test aid (--collide-at=SEC:KIND[:LIVES]): clear the road around the player and put a car where the player
## will really run into it, so everything from the contact test to the wreck physics runs for real.
## KIND: rear, rear_off (0.9 m to one side), corner (1.5 m to the side), side (alongside, drifting in),
## truck (a truck ahead), van, rail (nose into the guardrail). LIVES left for the player (default 1, a crash).
func _collision_test(spec: String) -> void:
	var parts := spec.split(":")
	var kind := parts[0]
	run.lives = int(parts[1]) if parts.size() > 1 else 1
	run.invuln = 0.0
	_test_hold = true
	for i in range(traffic.size() - 1, -1, -1):
		if absf(traffic[i].z - player.z) < 90.0:
			_retire(traffic[i])
			traffic.remove_at(i)
	var lane := Data.nearest_lane(player.x)
	var side := 1.0 if lane < 2 else -1.0
	target_x = Data.LANES[lane]  # stay in this lane (whatever the autopilot had in mind)
	var o: Vehicle = null
	match kind:
		"rear":
			o = _spawn_car("sedan", lane, player.z + player.l + 1.2, player.v * 0.55)
		"rear_off":
			o = _spawn_car("sedan", lane, player.z + player.l + 1.2, player.v * 0.55)
			o.x = player.x + side * 0.9
		"corner":
			o = _spawn_car("suv", lane, player.z + player.l + 1.2, player.v * 0.6)
			o.x = player.x + side * 1.5
		"side":
			o = _spawn_car("sedan", lane, player.z - 0.4, player.v * 0.98)
			o.x = player.x + side * 1.95
			_set_player_vx(side * 3.5)
			target_x = player.x + side * 2.5
		"truck":
			o = _spawn_car("truck", lane, player.z + player.l + 1.2, player.v * 0.5)
		"van":
			o = _spawn_car("van", lane, player.z + player.l + 1.2, player.v * 0.55)
			o.x = player.x - side * 0.5
		"rail":
			player.x = signf(player.x if player.x != 0.0 else 1.0) * 6.9
			_set_player_vx(signf(player.x) * 6.0)
			target_x = signf(player.x) * 8.6
	if o:
		o.lane = lane
		o.tlane = lane
		o.lc_t = 1e9
		o.cruise = o.v
	if burst.size() == 3:
		burst[0] = Time.get_ticks_msec() / 1000.0  # a --burst starts with the collision, not at a fixed time
	if autotest:
		print("[autotest] collision test '%s' lives=%d v=%.1f" % [spec, run.lives, player.v])


## The crashing car against another vehicle, outline against outline (`out` is the crashing car's). The
## blow is worked out at the point where they touch: both cars are shoved, spun and rocked on their springs by
## it, and the other one becomes a wreck too.
func _crash_collide(o: Vehicle, out: Array[PackedVector2Array]) -> void:
	var b := crash.body
	var oc := o.wreck.pos if o.wreck else Vector2(o.x, o.z + o.l * 0.5)
	if b.pos.distance_to(oc) > b.shape.radius + HitShape.of(o.shape_id).radius + 0.3:
		return
	var ct := HitShape.contact(out, _outline(o))
	if ct.is_empty():
		return
	var ob: Wreck = o.wreck if o.wreck else _body_of(o)
	var n: Vector2 = ct.n
	var h := b.heading()
	var r := Vector2(h.y, -h.x)
	Wreck.separate(b, ob, n, float(ct.depth))
	var j := Wreck.impact(b, ob, n, ct.p)
	if j <= 0.0:
		return  # already moving apart
	_damage_pair(player, b, o, ob, ct, j)
	_make_wreck(o, ob)
	var contact: Vector2 = ct.p
	if autotest and j > 1.0:
		print("[autotest] crash contact j=%.1f side=%.2f %s" % [j, n.dot(r), "truck" if o.truck else ""])
	if j > 3.0:
		_hitstop = maxf(_hitstop, 0.06)
	if j > 4.0:
		_debris_at(Vector3(contact.x, 0.6, -(contact.y - player.z)), Save.car_color(Data.car_by_id(Save.data.selected)), 20)
	if j > 2.0:
		sound.play("crash", randf_range(0.85, 1.1), clampf(-14.0 + j, -14.0, 0.0))
		shake = maxf(shake, minf(1.2, j * 0.08))
		_vib(int(clampf(j * 8.0, 30.0, 150.0)))
		_spark_at(Vector3(contact.x, 0.5, -(contact.y - player.z)))


func _spark_at(pos: Vector3) -> void:
	sparks.position = pos
	sparks.restart()
	sparks.emitting = true


func _end_crash() -> void:
	if crash:
		hud.crash_hint(false)
	crash = null
	_yaw_kick = 0.0
	_blow_body = null
	if _sway:  # (back on its wheels, standing level)
		_sway.roll = 0.0
		_sway.pitch = 0.0
		_sway.roll_v = 0.0
		_sway.pitch_v = 0.0
	if player.model:
		player.model.clear_crash_pose()
	skids.clear_all()


func _update_player(dt: float) -> void:
	if crash:
		_update_crash(dt)
		return
	if run and not run.pit.is_empty():
		_update_pit(dt)
		return
	if _pit_test.size() == 3 and not _pit_test_done and run and state == S.PLAY and not station.is_empty() and run.phase == "cruise":
		_pit_test_done = true  # --pit-test: the car is put at that speed and place, and left to find its own way in
		player.z = float(station.z) + float(_pit_test[1])
		player.v = float(_pit_test[0])
		player.x = float(_pit_test[2])
		target_x = player.x
		print("[autotest] pit test: %.1f m/s, %.0f m from the pumps, x %.2f" % [player.v, -float(_pit_test[1]), player.x])
	var live := _live()
	if not live or autotest:
		_autopilot(dt)
	var gas := (in_gas if live else ap_gas) if not autotest else ap_gas
	if run and run.fuel <= 0.0 and state == S.PLAY:
		gas = false  # the tank is dry: the engine has nothing to burn
	var brk := (in_brake if live else ap_brake) if not autotest else ap_brake
	var vr: float = player.v / st.top
	# the drift tune: the car is a rear-drive drift car (DriftModel), which works out its own speed from the pedals
	if _dr_off > 0.0:
		# the drift tune just taken off mid-slide (Settings › Dev): the drift car still drives, off the gas, until it has
		# straightened (or DR_OFF has run out), so the ordinary steering takes over a car pointing where it goes
		_dr_off = 0.0 if run == null or run.drift or absf(DriftModel.angle(player)) < 0.035 else _dr_off - dt
	# (spun round below MIN_V: the drift car keeps the car till it has stopped and turned to where the ordinary steering
	# can take it without a jump; a car merely slow, its nose within SPUN_IN of the road and hardly sliding, goes to the
	# ordinary steering at once)
	_spun = _drifting and player.v < DriftModel.MIN_V and not _drift_settled() \
			and (_spun or absf(DriftModel.angle(player)) > SPUN_OK or absf(player.yaw) > SPUN_IN or absf(player.course) > SPUN_IN)
	# (and the ordinary steering, once it has a slow car, keeps it till MIN_V_BACK: at MIN_V itself the two would take
	# it in turns frame by frame, the drift car never getting going)
	var drifting := run != null and (run.drift or _dr_off > 0.0) and live and (not autotest or _drift_drive) \
			and (player.v >= (DriftModel.MIN_V if _drifting else MIN_V_BACK) or _spun)
	_drifting = drifting
	var a := 0.0
	if gas and not drifting:
		a += CarStats.thrust(st, player.v)
	a -= 0.0 if drifting else CarStats.drag(player.v)
	if run and run.fuel <= 0.0 and state == S.PLAY:
		a -= 1.8  # a dry engine drags the car down
	if brk and not drifting:
		a -= CarStats.braking(st, player.v)
	if on_shoulder:
		a -= 2.5 + player.v * 0.05
	var v_before := player.v
	player.v = maxf(0.0, player.v + a * dt)
	player.braking = brk
	if run and state == S.PLAY and run.dying <= 0.0:
		# fuel: a full tank lasts the car's range flat out (CarStats.range_km), longer driven gently
		var lpm := CarStats.fuel_per_m(st, gas, vr, Data.station_scale) * float(run.mods.eco)
		run.fuel = maxf(0.0, run.fuel - lpm * player.v * dt)
		run.fuel_burnt += lpm * player.v * dt
		if live and _pit_ready():
			_start_pit()
			return
	if drifting:
		_drive_drift(dt, gas, brk)
	elif live and not autotest:
		_drive_manual(dt, brk, vr, _steer_val)
	else:
		_drive_steer(dt, brk, vr)
	# the road bends (RoadCurve): the car holds its own heading, so against the road it turns the other way and runs wide
	# unless it is steered round (or the steering assist straightens it up to the road)
	var bend := scenery.road.curvature(player.z) * player.v * dt
	if bend != 0.0:
		_bend_player(bend, drifting)
	player_accel = lerpf(player_accel, (player.v - v_before) / maxf(dt, 0.0001), minf(1.0, dt * 6.0))
	on_shoulder = absf(player.x) + player.w / 2.0 > Data.ROAD_HALF + 0.25 and not (player.x > 0.0 and _in_station_zone())
	var side := signf(player.x)
	# the car's outline, turned the way it points, is what meets the rail: a nose turned towards it touches first
	var reach := HitShape.of(player.shape_id).x_reach(player.yaw)
	var lim := (_right_limit() - reach.y) if side > 0.0 else (Data.RAIL + reach.x)
	if absf(player.x) > lim and side > 0.0 and _in_station_zone():
		# the fuel stop's tapers and rails: a scrape along them, not a crash
		player.x = lim
		_set_player_vx(minf(player.vx, 0.0) - 0.4)
		player.v = maxf(0.0, player.v - 3.0 * dt)
		target_x = minf(target_x, lim - 0.2)
	elif absf(player.x) > lim and live and run.drift and _rail_kiss(signf(player.x), lim):
		pass   # (the drift tune: a light kiss of the rail is a scrape, not a crash; in a drift it halves the drift)
	elif absf(player.x) > lim:
		var s := signf(player.x)
		player.x = s * lim
		_rail_j = 0.0
		if not (live and run.invuln <= 0.0 and _fatal_next()):
			_rail_impact(s, 1.2)  # (the last life keeps its speed and sideways movement: that is the crash)
			if absf(player.course) < 0.02 or signf(player.course) == s:
				_set_player_vx(-s * 1.2)  # (it did not touch at a corner the rail could push: it leaves at the beam's spring)
		target_x = Data.LANES[3 if s > 0.0 else 0]
		sparks.position = Vector3(s * Data.RAIL, 0.6, -2.0)
		sparks.restart()
		sparks.emitting = true
		if live:
			_hit("GUARDRAIL")


## The road bending under the car by `bend` (rad) this frame: its heading and course turn the other way against the road.
## The drift car turns about its centre of mass (so its rear bumper, player.x and z, moves round it); an ordinary car
## about its rear bumper.
func _bend_player(bend: float, drifting: bool) -> void:
	if drifting:
		var d := _cg_ahead()
		player.x += (sin(player.yaw) - sin(player.yaw - bend)) * d
		player.z += (cos(player.yaw) - cos(player.yaw - bend)) * d
	player.yaw -= bend
	player.course -= bend


## The drift tune: the rail touched lightly (the corner that touches it closing on it at under KISS_V) is a kiss: the
## car springs back off it and no life is lost; in a drift, the drift goes on halved (DriftScore.kiss). A harder touch is
## the rail as always. False (nothing done) if it was not light. (A slide carries the car on a wide arc, and a phone
## player swinging it back late most often brushes the rail at 2 to 4 m/s: a scrape, as a wall tap is in a drift, rather
## than a crash.)
const KISS_V := 3.5   # m/s


func _rail_kiss(s: float, lim: float) -> bool:
	var x0 := player.x
	player.x = s * lim
	var b := _body_of(player)
	var wc := HitShape.wall_contact(b.outline(false), s * Data.RAIL, s, 0.1)
	var closing := b.point_vel(wc.p).dot(wc.n) if not wc.is_empty() else 0.0
	if closing > KISS_V:
		player.x = x0
		return false
	_rail_j = 0.0
	_rail_impact(s, 0.6)
	_rail_j = 0.0   # (no damage: it is a scrape)
	sparks.position = Vector3(s * Data.RAIL, 0.6, -2.0)
	sparks.restart()
	sparks.emitting = true
	sound.play("crash", 1.5, -18.0)
	shake = maxf(shake, 0.12)
	if run.ds.kiss():
		_notify("RAIL KISS · DRIFT HALVED", "bad")
		hud.drift_kiss()
		_vib(25)
		if autotest:
			print("[autotest] drift rail kiss at %.1f m/s into the rail: the drift halved" % closing)
	return true


## True if the next hit takes the player's last life.
func _fatal_next() -> bool:
	return run != null and run.shield <= 0 and run.lives <= 1 and not (Save.setting("dev_lives") or godmode or not tut.is_empty())


## Real steering (a bicycle model): the car can only change direction by
## rolling forward on turned front wheels. Turn rate = speed x tan(wheel
## angle) / wheelbase, so a stopped car cannot turn at all and a slow one
## needs lots of lock. The front wheels turn at a limited rate, the lock
## available shrinks with speed, and the tyres only grip up to a sideways
## acceleration: ask for more and the car runs wide. Braking hard uses up
## some of that grip. The car's sideways speed is just where its nose points.
func _drive_steer(dt: float, brk: bool, vr: float) -> void:
	var v := player.v
	var wb := player.l * 0.6
	# where the input wants the car: a sideways speed towards the target
	var want_vx := clampf((target_x - player.x) * 3.2, -st.lat, st.lat)
	# the heading that gives it (a car moves sideways only by pointing that way)
	var max_head := 0.45
	var head_des := player.yaw
	if v > 0.2:
		head_des = asin(clampf(want_vx / v, -sin(max_head), sin(max_head)))
	var r_des := (head_des - player.yaw) * 6.0
	# the front-wheel angle the driver dials in for that turn rate
	var lock := lerpf(0.6, 0.06, clampf(v / 45.0, 0.0, 1.0))
	var steer_des := clampf(atan(r_des * wb / maxf(v, 0.5)), -lock, lock)
	if v < 0.2:
		steer_des = player.steer  # parked: the wheels stay where they were left
	player.steer = move_toward(player.steer, steer_des, 1.8 * dt)
	var r := v * tan(player.steer) / wb
	# grip limit (friction circle): less sideways grip while braking, on the
	# shoulder, and as the tyres load up near top speed
	var grip := CarStats.grip_for(st, vr, v, brk, on_shoulder)
	if absf(r) * v > grip:
		r = signf(r) * grip / maxf(v, 0.1)  # past the limit: understeer, the car runs wide
	player.yaw_rate = r
	player.yaw = clampf(player.yaw + (r + _yaw_kick) * dt, -0.6, 0.6)
	_yaw_kick = move_toward(_yaw_kick, 0.0, float(st.swing_decay) * dt)
	player.course = player.yaw
	player.vx = v * sin(player.yaw)
	player.x += player.vx * dt
	player.z += v * cos(player.yaw) * dt


## The player's own steering: the input turns the front wheels (like a real
## steering wheel), they self-centre when you let go, and the car keeps
## whatever heading it has: nothing pulls it back into a lane. Full input
## asks for about the most the tyres can give at the current speed, so the
## same push feels alike at 60 and 200 km/h. The car itself is SteerModel
## (tools/steer_test.gd measures how quickly it answers); the hand's side of
## it, SteerInput, turns tilt, stick, wheel and swipe into the command.
## Steering assist (optional) only straightens the car up to the road when
## you let go.
func _drive_manual(dt: float, brk: bool, vr: float, cmd: float) -> void:
	var v := player.v
	var wb := player.l * 0.6
	var grip := CarStats.grip_for(st, vr, v, brk, on_shoulder)
	var auth: float = SteerModel.feel(Save.setting("steer_feel")).auth
	SteerModel.drive(player, dt, v, grip, auth, wb, cmd, Save.data.assist, st.gain, st.quick, scenery.road.curvature(player.z) * v)
	if _yaw_kick != 0.0:
		# a blow swung the nose: the tyres wear the swing off at about what a sliding car's do (see Wreck); a stable car's sooner
		player.yaw = clampf(player.yaw + _yaw_kick * dt, -0.7, 0.7)
		_yaw_kick = move_toward(_yaw_kick, 0.0, float(st.swing_decay) * dt)
	# how hard the tyres are working (0 .. 1: the limit), for the controls and the haptics
	var work := absf(v * player.yaw_rate) / maxf(SteerModel.usable_at(grip, auth, v), 0.1)
	_feel_load = lerpf(_feel_load, clampf(work, 0.0, 1.3), minf(1.0, dt * 14.0))
	player.vx = v * sin(player.course)
	player.x += player.vx * dt
	player.z += v * cos(player.course) * dt
	target_x = player.x  # the autopilot (if it takes over) starts from here


## The drift tune's driving (DriftModel): your steering and pedals go to a rear-drive drift car with the drift assist
## on; its centre of mass moves along its direction of travel, which is not where its nose points while it slides, and
## the body turns about it (so the tail swings out round the middle of the car). A knock's swing of the nose goes into
## its turn rate (the tyres and the assist take it from there).
var _drift_s := {}
var _drifting := false      # (the drift tune is driving the car this frame: _update_player)
const DR_OFF := 1.5         # s: the most the drift car goes on driving once the tune is taken off mid-slide
var _dr_off := 0.0          # (s of that left: _drift_fit, _update_player)
var _drift_drive := false   # --drift-drive: the test driver drives the drift tune itself (_drift_autopilot), with drifts


## A fresh drift-tune state for the car being driven (its engine, shape and layout; its stats are read as it drives).
func _drift_state() -> Dictionary:
	return DriftModel.state(st, Data.car_by_id(Save.data.selected))


## The drift assist the model gets: Settings › Controls › Drift assist (light 0.5, the default; full 1; off 0), or --drift-assist.
func _drift_assist() -> float:
	var a: String = _test_assist if _test_assist != "" else String(Save.setting("drift_assist"))
	return {"full": 1.0, "light": 0.5, "off": 0.0}.get(a, 0.5)


var _dd_pedals := [false, false, false]   # (the test driver's gas, footbrake and handbrake, shown on the pedals)
var _drift_used := 0.0   # (the assist the model was last given: tools/drift_game_test.gd reads it)


func _drive_drift(dt: float, gas: bool, brk: bool) -> void:
	if _drift_s.is_empty() or String(_drift_s._car.get("id", "")) != String(Save.data.selected):
		_drift_s = _drift_state()
	var cmd := _steer_cmd   # (the hand as it is, without the quick-flick boost the ordinary steering adds: in a slide that boost overshoots)
	# the pedals: gas, the brake pedal (the footbrake: S, Down) and the handbrake (its own button, or Space)
	var hb := in_hb and not autotest
	if autotest and _drift_drive:
		var auto := _drift_autopilot(dt)
		cmd = float(auto[0])
		gas = bool(auto[1]) and not (run.fuel <= 0.0)
		brk = bool(auto[2])
		hb = bool(auto[3])
		_dd_pedals = [gas, brk, hb]
		hud.set_pedals(gas, brk, hb)   # (its pedals and handbrake light up on the screen as a player's would)
	if _yaw_kick != 0.0:
		player.yaw_rate += _yaw_kick
		_yaw_kick = 0.0
	_drift_used = _drift_assist()
	if not (autotest and _drift_drive):
		var rg := _rail_hands(dt, cmd, gas, brk, hb)
		cmd = rg[0]
		gas = rg[1]
	var stopping := player.v < DriftModel.MIN_V   # (slower than the drift car's speeds and still sideways: _drift_settled)
	if stopping:
		# spun round at a crawl: the driver stands on the brake till the car stops, then it is turned to face down the
		# road (SPUN_TURN) and the ordinary steering takes it from there, never snapping round in a frame
		gas = false
		brk = true
		hb = false
	if not run.drift:
		# (the tune taken off mid-slide: off the gas and the handbrake, with the full assist, the car straightens itself;
		# the test driver lets go of the wheel too)
		gas = false
		hb = false
		_drift_used = 1.0
		if autotest:
			cmd = 0.0
	# the car turns about its centre of mass, which goes where the drift car's speed and course take it: it is found from
	# the rear bumper (player.x, player.z) and the heading before the step, moved, and the rear bumper put back behind it
	# at the new heading (the tail swings out round the middle of the car, not the middle round the tail)
	var d := _cg_ahead()   # (as the drift car was set up before this step: the same both sides of it)
	var cg := Vector2(player.x + sin(player.yaw) * d, player.z + cos(player.yaw) * d)
	DriftModel.drive(player, dt, st, _wheelbase(), cmd, gas, brk, hb, _drift_used, _drift_s)
	player.braking = brk and not bool(_drift_s.handbrake)
	_feel_load = lerpf(_feel_load, clampf(float(_drift_s.slide) + absf(float(_drift_s.lat)) / maxf(float(st.grip), 1.0) * 0.5, 0.0, 1.3), minf(1.0, dt * 14.0))
	# (the course kept within half a turn of the road's direction and the heading within half a turn of the course: a
	# whole turn of a spin leaves no turn in the numbers the camera, the test driver and the ordinary steering read)
	if absf(player.course) > PI:
		var turns := roundf(player.course / TAU) * TAU
		player.course -= turns
		player.yaw -= turns
	var ang := DriftModel.angle(player)
	if absf(player.course - player.yaw - ang) > 1.0:
		player.yaw = player.course - ang
	if stopping and player.v < SPUN_STOP_V:
		player.v = move_toward(player.v, 0.0, SPUN_STOP_V * 4.0 * dt)
		var to := clampf(player.yaw, -SPUN_OK * 0.5, SPUN_OK * 0.5)
		player.yaw = move_toward(player.yaw, to, SPUN_TURN * dt)
		player.course = player.yaw
		player.yaw_rate = 0.0
		player.steer = move_toward(player.steer, 0.0, 2.0 * dt)
	player.vx = player.v * sin(player.course)   # (the centre of mass's sideways speed)
	cg += Vector2(player.vx, player.v * cos(player.course)) * dt
	player.x = cg.x - sin(player.yaw) * d
	player.z = cg.y - cos(player.yaw) * d
	target_x = player.x


## The full drift assist looks down the road, as the driver it stands for would: a slide whose arc would carry the car's
## centre of mass past RG_EDGE before a swing could turn it back (the path run on through the swing and the next arc's
## turn, as _dd_reach works it out) its hands swing over, the hand hard the other way for RG_SWING and the gas lifted
## for the first RG_LIFT of it, as the player's own hand would. Only in a drift the player asked for (a slide nobody
## asked for the hands catch: DriftModel.asked), not while the player's hand is swinging it already, nor with the
## handbrake or the footbrake on, below 14 m/s, at Light or Off, or for the test driver (it plans its own swings).
## [the hand, the gas]
const RG_EDGE := 6.2     # m: the rail is at 8.8, and the tail swung out reaches about 2 m past the centre of mass
const RG_SWING := 0.45   # s
const RG_LIFT := 0.2     # s
var _rg_t := -1.0        # s into the swing the hands are making (-1: none)
var _rg_hand := 0.0


func _rail_hands(dt: float, cmd: float, gas: bool, brk: bool, hb: bool) -> Array:
	if _rg_t >= 0.0:
		_rg_t += dt
		if _rg_t < RG_SWING and not brk and not hb and _drift_used >= 1.0:
			return [_rg_hand, gas and _rg_t > RG_LIFT]
		_rg_t = -1.0
	var ang := DriftModel.angle(player)
	var side := -signf(ang)   # (the way the arc turns: + right)
	if _drift_used < 1.0 or brk or hb or player.v < 14.0 or absf(ang) < 0.35 or cmd * side < -0.5 or not DriftModel.asked(_drift_s):
		return [cmd, gas]
	var vs := player.v * sin(player.course) * side   # (the centre of mass's speed across the road, the way the arc turns)
	var a_road := -scenery.road.curvature(player.z) * player.v * player.v
	var edge := RG_EDGE if side < 0.0 else minf(RG_EDGE, _right_limit() - 2.6)
	if vs > 0.0 and _cg_of().x * side + _dd_reach(vs, DD_TURN - a_road * side) > edge:
		_rg_t = 0.0
		_rg_hand = -side
		return [_rg_hand, false]
	return [cmd, gas]


## The drift car below MIN_V can go to the ordinary steering (which keeps the nose within 0.6 rad of the road, 0.7 with
## the steering assist off) without a jump: heading and course within SPUN_OUT of the road, and the drift angle under
## SPUN_OK. It keeps a slow car only once it has spun past SPUN_IN or slides past SPUN_OK (_spun), so a car crawling
## at the hand-over is never braked to a stop over and over.
const SPUN_OK := 0.5        # rad
const SPUN_OUT := 0.6       # rad
const SPUN_IN := 0.7        # rad
const SPUN_STOP_V := 1.0    # m/s: spun round at a crawl, below this the car is stopped and turned ...
const SPUN_TURN := 4.5      # rad/s: ... to face down the road at this (half a turn in 0.7 s)
const MIN_V_BACK := 5.5     # m/s: the drift car takes a slow car back from the ordinary steering at this
var _spun := false


func _drift_settled() -> bool:
	return absf(player.yaw) <= SPUN_OUT and absf(player.course) <= SPUN_OUT and absf(DriftModel.angle(player)) <= SPUN_OK


## The player's car's wheelbase (m), from its model's axles.
func _wheelbase() -> float:
	return player.model.axles().y if player.model else player.l * 0.6


## The drift tune's car is a rigid body that turns about its centre of mass, as a real car does (DriftModel's speed and
## course are the centre of mass's): how far that is ahead of the rear bumper (player.x, player.z), along the car, in m:
## the rear axle's distance from the bumper (the model's own, CarModel.axles) and the centre of mass's from the rear axle
## (DriftModel.cg_b: the wheelbase times the front's share of the weight).
func _cg_ahead() -> float:
	var ax: Vector2 = player.model.axles() if player.model else Vector2(0.9, player.l * 0.6)
	return ax.x + (DriftModel.cg_b(_drift_s) if not _drift_s.is_empty() else ax.y * 0.5)


## Where the player's car's centre of mass is (road coordinates: x across, y along).
func _cg_of() -> Vector2:
	var d := _cg_ahead()
	return Vector2(player.x + sin(player.yaw) * d, player.z + cos(player.yaw) * d)


## The test driver with the drift tune (--drift-drive): it drives as a good player does on a phone, with the hand and the
## three pedals only (GAS on or off, the footbrake, the handbrake tapped), and the assist the settings give the car. It
## links drifts down the highway: a slide carries the car on an arc across the road (its tyres pull it round at about
## 0.6 g), so before the arc runs out of room it swings the car over into an arc the other way, and so on, left, right,
## left, each arc using the room it has across the road (between the rails and the traffic beside it, ahead of it or
## coming up from behind faster, DD_KEEP clear of a car's side, and of where a car changing lanes is going). It swings
## over once the path, run on through the swing (DD_LEAD) and the next arc's turn, would carry the centre of mass to the
## edge of that room (_dd_reach), and only while the car is heading across to that edge; through a bend the arc that
## turns with the road takes longer to get there, so it lasts longer. It throws the car in on a clear stretch (DD_ENTER
## of room across the road), from the side of it so the first arc crosses it (round a bend, from the outside, so the
## first arc turns with the road): with the handbrake, or a feint (the hand the other way off the gas, then back hard
## over on the gas with the handbrake), taking turns. A swing is the hand hard the other way with a short lift (with the light
## assist or none, a longer lift and a dab of the handbrake). It lets the slides go at the top of an arc (where the car
## runs straight down the road, so it straightens without heading for a rail) once a run of them has lasted DD_RUN or the
## room has closed up, and at once when it is about to run into a car ahead (unless the arc is already turning it away
## from it), when it has slowed right down or when a slide that has not come round is carrying it at the rail (one that
## is coming round it swings over at once instead, so the new arc turns it back); it never
## brakes while the car still slides (that spins it), and spun round it brakes to a stop and drives off again. Then it
## drives on the grip, GAS on and off to keep its pace, braking for a car close ahead in its lane, before the next.
## [steering, gas, footbrake, handbrake]
const DD_EDGE := 5.4     # m: the furthest from the middle of the road its centre of mass swings (the tail swung out
                         # reaches about 2 m further; the rail is at 8.8)
const DD_KEEP := 2.2     # m: and it keeps this far from the side of a car beside or ahead of it
const DD_ENTER := 7.0    # m: the room across the road it needs to throw a slide ...
const DD_LAST := 5.5     # ... and with less than this it lets the slides go at the top of the next arc
const DD_LEAD := 0.5     # s: a swing turns the arc round over about 0.8 s: the path runs on as if for this long ...
const DD_TURN := 4.0     # m/s²: ... and then the next arc turns it back at about this (measured in the game: a swing at
                         # 5 m/s across the road takes the car 5.4 m further, at 7 m/s 9 m, over 1.4 to 1.9 s)
const DD_RUN := 14.0     # s: a run of linked slides this long, it lets them go at the top of the next arc
var _dd_ph := 0          # 0 on the grip, 1 throwing it in, 2 on an arc, 3 swinging over, 4 straightening
var _dd_t := 0.0         # s in the present phase
var _dd_all := 0.0       # s since the first throw of these linked slides
var _dd_side := 1.0      # the way the present arc turns (+ right); on the grip, the way the first one will
var _dd_gas := true
var _dd_calm := 1.0      # s the car has run straight
var _dd_look := 0.0
var _dd_lane := 1
var _dd_room := 300.0    # m clear ahead in the chosen lane (on the grip)
var _dd_lo := -DD_EDGE   # the room across the road for the centre of mass (m, road x), from the rails and the traffic
var _dd_hi := DD_EDGE
var _dd_cars := 0        # (bit 1: a car sets the room's left edge, bit 2 its right)
var _dd_ttc := 99.0      # s till it would run into the car nearest ahead in its way ...
var _dd_ttc_x := 0.0     # ... and where that car is across the road
var _dd_vx := 0.0        # (the centre of mass's speed across the road last frame, and its acceleration across)
var _dd_ax := 0.0
var _dd_n := 0           # slides thrown in so far (the ways in take turns)
var _dd_kind := 0        # this one's way in: 0 the handbrake, 1 a feint and the handbrake
var _dd_swings := 0
var _dd_apex := false    # (the present arc has passed its top: the car has turned to run back across the road)


## Where the path reaches across the road the way the arc turns (m, from the centre of mass): on through the swing,
## then the next arc turning it back (its pull, less the road's bend that way, at least 2 m/s²).
func _dd_reach(vs: float, a_next: float) -> float:
	return vs * DD_LEAD + vs * absf(vs) / (2.0 * maxf(a_next, 2.0))


func _drift_autopilot(dt: float) -> Array:
	_dd_t += dt
	_dd_all += dt
	var c := _cg_of()   # (it steers the car's path: where its centre of mass goes, not its tail swinging out)
	var px := c.x
	var v := player.v
	var vx := v * sin(player.course)   # (the centre of mass's speed across the road)
	_dd_ax = lerpf(_dd_ax, (vx - _dd_vx) / maxf(dt, 0.001), minf(1.0, dt * 8.0))
	_dd_vx = vx
	_dd_look -= dt
	if _dd_look <= 0.0:
		_dd_look = 0.15
		var others: Array = traffic.duplicate()
		if boss != null:
			others.append(boss)
		# the lane with the most room ahead (for the grip), as the ordinary test driver picks it
		var cur := Data.nearest_lane(px)
		var best_d := -1e9
		for l in [cur, cur - 1, cur + 1]:
			if l < 0 or l > 3:
				continue
			var d := 300.0
			for o in others:
				if absf(o.x - Data.LANES[l]) < 2.3 and o.z + o.l > player.z - (0.0 if l == cur else 5.0) and o.z < player.z + d:
					d = maxf(-5.0, o.z - player.z)
			if l != cur:
				d -= 10.0
			if d > best_d:
				best_d = d
				_dd_lane = l
		_dd_room = best_d
		# the room across the road for the arcs: the rails, and every car beside it, ahead of it that it could reach
		# in about 4 s or coming up from behind faster (the mirror), DD_KEEP clear of its side (on the side of it the car
		# is), and of where a car changing lanes will be by the time it gets there; and how soon it would run into the
		# nearest one in its way
		_dd_lo = -DD_EDGE
		_dd_hi = minf(DD_EDGE, _right_limit() - 3.8)
		_dd_cars = 0
		_dd_ttc = 99.0
		var nose := c.y + 2.3
		for o in others:
			var gap: float = o.z - nose
			var closing: float = v - o.v
			if o.z + o.l < c.y - 7.0 + minf(closing, 0.0) * 3.0 or gap > 6.0 + maxf(closing, 0.0) * 4.5:
				continue
			var ox: float = o.x + o.vx * clampf(gap / maxf(absf(closing), 1.0), 0.0, 1.5)
			if absf(o.x - px) < o.w * 0.5 + 1.6 and o.z > c.y and gap / maxf(closing, 0.1) < _dd_ttc:
				_dd_ttc = maxf(gap, 0.0) / maxf(closing, 0.1)
				_dd_ttc_x = o.x
			var half: float = o.w * 0.5 + DD_KEEP
			if o.x > px and minf(o.x, ox) - half < _dd_hi:
				_dd_hi = minf(o.x, ox) - half
				_dd_cars |= 2
			elif o.x <= px and maxf(o.x, ox) + half > _dd_lo:
				_dd_lo = maxf(o.x, ox) + half
				_dd_cars |= 1
	var ang := DriftModel.angle(player)
	var sliding := _dd_ph >= 1 and _dd_ph <= 3
	_dd_calm = 0.0 if absf(ang) > 0.05 else _dd_calm + dt   # (straight this long: the slide is over)
	var light := _drift_used < 0.75
	var a_road := -scenery.road.curvature(player.z) * v * v   # (the road's bend, as a pull across it)
	var room := _dd_hi - _dd_lo
	var brake := _dd_room < 10.0 + v * 0.8 or _dd_ttc < 2.0
	if sliding:
		# (it lets the slides go at once when it is about to run into a car ahead (it brakes too), when it has slowed right
		# down, or when a slide that has not come round is carrying it at the rail)
		var vs := vx * _dd_side
		var edge := _dd_hi if _dd_side > 0.0 else -_dd_lo
		var far := px * _dd_side + _dd_reach(vs, DD_TURN - a_road * _dd_side)
		var round := -ang * _dd_side > 0.35
		var away := round and (_dd_ttc_x - px) * _dd_side < 0.0   # (the car in its way is on the side the arc turns from)
		var wild := far > maxf(edge, DD_EDGE) + 1.5 and _dd_ph == 2 and not round   # (carried at the rail before it came round)
		if wild and -ang * _dd_side > 0.12 and vs > 0.0:
			_dd_side = -_dd_side   # (it is sliding, only not round yet: swung over at once, the new arc turns it back)
			_dd_swings += 1
			_dd_apex = false
			_dd_ph = 3
			_dd_t = 0.0
		elif (_dd_ttc < 1.0 and not away) or v < 16.0 or v > 34.0 or _dd_all > DD_RUN + 6.0 or wild:
			_dd_ph = 4
			_dd_t = 0.0
	if _dd_ph == 1:
		# (in: the handbrake with the hand hard over, on the gas; or a feint first, the hand the other way off the gas, so
		# the weight swings back as it throws the car in)
		if _dd_kind == 1:
			if _dd_t < 0.3:
				return [-_dd_side, false, false, false]
			if _dd_t < 0.65:
				return [_dd_side, true, false, _dd_t < 0.55]
		elif _dd_t < 0.35:
			return [_dd_side, true, false, _dd_t < 0.3]
		_dd_ph = 2
		_dd_t = 0.0
	if _dd_ph == 2:
		# (on the arc: hands off the wheel, on the gas; the arc carries it across the road its way, and before it runs out
		# of room it swings over. A slide that never came round is thrown in again, with the handbrake)
		var vs := vx * _dd_side
		var edge := (_dd_hi if _dd_side > 0.0 else -_dd_lo) - 0.3
		var far := px * _dd_side + _dd_reach(vs, DD_TURN - a_road * _dd_side)
		var round := -ang * _dd_side > 0.4 or (_dd_t > 0.9 and -ang * _dd_side > 0.2)   # (the slide has come round: a swing
		                                                                                 # before that only fights it)
		if _dd_t > 1.0 and absf(ang) < 0.14:
			_dd_side = signf(_dd_lo + _dd_hi - 2.0 * px) if absf(_dd_lo + _dd_hi - 2.0 * px) > 0.8 else -_dd_side
			_dd_kind = 0
			_dd_ph = 1
			_dd_t = 0.0
			return [_dd_side, true, false, true]
		if vs <= 0.0:
			_dd_apex = true
		if (_dd_all > DD_RUN or room < DD_LAST) and _dd_apex and vs > 0.0:
			_dd_ph = 4   # (just past the top of the arc, running down the road: it lets the slides go)
			_dd_t = 0.0
		elif round and vs > 0.0 and far > edge:   # (heading across to that edge: with a car beside closing the room
			_dd_side = -_dd_side                    # behind it, a swing would only turn it at the rail)
			_dd_swings += 1
			_dd_apex = false
			_dd_ph = 3
			_dd_t = 0.0
		else:
			return [0.0, true, false, false]
	if _dd_ph == 3:
		# (over: the hand hard the other way and a lift; with less assist a longer lift and a touch of the handbrake)
		if _dd_t < (0.6 if light else 0.45):
			return [_dd_side, _dd_t > (0.35 if light else 0.2), false, light and _dd_t < 0.15]
		_dd_ph = 2
		_dd_t = 0.0
		return [0.0, true, false, false]
	# on the grip: the course that brings it to its line in a few seconds, and the hand that turns it so (its full travel
	# is a turn of 1.6 of the tyres' grip; round a bend, plus the road's turn), under 0.6 (more, on the gas, is a power-over). Its line is the lane with the
	# most room; with room across the road for a run of slides, the side of that room the first arc will start from
	var to: float = clampf(Data.LANES[_dd_lane], -DD_EDGE + 1.6, DD_EDGE - 1.6) if _dd_ph == 4 else Data.LANES[_dd_lane]
	var ready := room >= DD_ENTER and not brake and v > 22.0 and _dd_ttc > 4.0
	if ready:
		# (the first arc crosses the room from the side the car is on; round a bend it turns with the road, from the
		# outside of the bend: an arc against the bend runs across the road and out of room much quicker)
		_dd_side = 1.0 if px < (_dd_lo + _dd_hi) * 0.5 else -1.0
		if absf(a_road) > 0.3:
			_dd_side = -signf(a_road)
		to = clampf(px, _dd_lo + 1.0, _dd_hi - 1.0)
		if (_dd_hi - px if _dd_side > 0.0 else px - _dd_lo) < 6.0:
			to = (_dd_hi - 6.0) if _dd_side > 0.0 else (_dd_lo + 6.0)
	var want_c := clampf(-0.6 / maxf(v, 8.0) * (px - to), -0.2, 0.2)
	var hand := (1.3 * (want_c - player.course) * maxf(v, 10.0) - a_road) / (1.6 * float(st.grip))   # (and round a bend, the turn it takes to follow the road)
	var wide := absf(want_c - player.course) > 0.08   # (well off the course it wants: off the gas it can turn harder)
	var crawl := v < 14.0   # (slow: on the gas whatever, or it never gets going again)
	if _dd_ph == 4:
		if _dd_calm > 0.3 or (crawl and absf(ang) < 0.3):
			_dd_ph = 0
			_dd_t = 0.0
		if absf(ang) > 1.6:
			return [0.0, false, true, false]   # (spun round: brakes on till it stops, then away again)
		# (off the gas, and the footbrake only once the slide has all but gone: braking a car still sliding spins it)
		return [clampf(hand * 2.0, -1.0, 1.0), false, (brake or _dd_ttc < 1.5) and absf(ang) < 0.25, false]
	if wide:
		return [clampf(hand * 2.0, -1.0, 1.0), crawl and not brake, brake, false]
	hand = clampf(hand, -0.6, 0.6)
	if _dd_t > 1.0 and ready and v > 24.0 and absf(px - to) < 0.8 and absf(player.course) < 0.06 and _dd_calm > 0.3:
		_dd_kind = [0, 1][_dd_n % 2]
		_dd_n += 1
		_dd_ph = 1
		_dd_t = 0.0
		_dd_all = 0.0
		_dd_apex = false
		return _drift_autopilot(0.0)
	if v > 30.0 or brake or (_dd_calm < 0.3 and not crawl):
		_dd_gas = false
	elif v < 27.0:
		_dd_gas = true   # (between the two it keeps its foot as it was)
	return [hand, _dd_gas, brake, false]


## The drift tune's sliding tyres: black marks on the road from the rear wheels, smoke off them and their squeal,
## all as hard as they slide (k: 0 .. 1).
var _drift_marked := false
var _body_roll := 0.0      # what the body shows, rolled and pitched (recorded for the replays)
var _body_pitch := 0.0
var _dsm_last := Vector3.ZERO   # (the drift tyres this frame: marks, screech, smoke; recorded for the replays)


func _drift_marks(k: float, dt: float) -> void:
	if not _drifting:
		sound.set_squeal(k, dt, player.v)
	smoke.emitting = false   # (the drift tune's smoke is its own: _drift_smoke)
	if k < 0.05:
		smoke.emitting = false
		if _drift_marked:
			for i in 4:
				skids.lift(i)
			_drift_marked = false
		return
	var contacts := player.model.wheel_contacts()
	if contacts.size() < 4:
		return
	var fwd := Vector3(sin(player.yaw), 0.0, -cos(player.yaw))
	var along: Array[float] = []
	for c in contacts:
		along.append(c.dot(fwd))
	var mid := (along[0] + along[1] + along[2] + along[3]) / 4.0
	var at := Vector3.ZERO
	var n := 0
	for i in contacts.size():
		if along[i] < mid:   # (a rear wheel)
			skids.add_point(i, contacts[i].x, player.z - contacts[i].z, clampf(0.35 + k * 0.65, 0.0, 1.0))
			at += contacts[i]
			n += 1
		else:
			skids.lift(i)
	_drift_marked = true


## The drift tune's tyres, for the marks, the screech and the smoke (from the drift car's state): `k` how hard the
## rear tyres slide or spin (0 .. 1: the marks' strength, as before); the screech, by the angle (it rises from the edge of
## grip, about 2 degrees, to a full howl past 30) and the wheelspin; the smoke's density, by how fast the rear tyres'
## rubber is scrubbing over the road (sideways, and spinning), so a slow slide only wisps and a fast deep one billows.
func _drift_tyres() -> Vector3:
	if _drift_s.is_empty() or player.v < 4.0:
		return Vector3.ZERO
	var b := absf(DriftModel.angle(player))
	var spin := float(_drift_s.spin)
	var k := clampf(maxf((float(_drift_s.slide) - 0.25) / 0.75, spin * 0.8), 0.0, 1.0) if player.v > 6.0 else 0.0
	var sq := clampf(0.85 * smoothstep(0.035, 0.55, b) + 0.4 * spin, 0.0, 1.0) * smoothstep(4.0, 9.0, player.v)
	var scrub := player.v * sin(minf(b, 1.4)) + spin * maxf(float(_drift_s.wr) * 0.33 - player.v, 0.0) * 0.6
	var dens := clampf((scrub - 2.5) / 11.0, 0.0, 1.0) * smoothstep(6.0, 12.0, player.v)
	return Vector3(k, sq, dens)


## The drift tune's tyre smoke: thick puffs left behind by the rear wheels where they scrub, that hang over the road
## (each leaves at the road's speed, so it stays where it was made while the car drives on), grow, drift up and thin
## out over two and a half seconds. How thick each puff is, is set as it leaves (its emission point's colour), so the
## smoke already in the air is not changed by what the tyres do next. 110 puffs at most, one quad each, unshaded and
## tinted for the time of day (_apply_time), faded out near the camera so it never fills the screen.
const DSMOKE_N := 110
var _dsm_pts := PackedVector3Array()
var _dsm_cols := PackedColorArray()


func _make_drift_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = DSMOKE_N
	p.lifetime = 2.5
	p.lifetime_randomness = 0.25
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_dsm_pts.resize(6)
	_dsm_cols.resize(6)
	p.emission_points = _dsm_pts
	p.emission_colors = _dsm_cols
	p.direction = Vector3(0, 0, 1)
	p.spread = 7.0
	p.flatness = 0.6
	p.gravity = Vector3(0, 0.8, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.25
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.45))
	curve.add_point(Vector2(0.2, 0.9))
	curve.add_point(Vector2(1.0, 1.7))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.05, Color(1, 1, 1, 0.85))
	grad.add_point(0.45, Color(1, 1, 1, 0.5))
	p.color_ramp = grad
	var m := QuadMesh.new()
	m.size = Vector2(3.0, 3.0)
	p.mesh = m
	var mat := StandardMaterial3D.new()   # (its puff texture is made when the tune is first fitted: _dsm_texture)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true   # (each puff's own size; and a puff not yet made, scaled to nothing, is not drawn at the world's origin)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.5
	mat.distance_fade_max_distance = 6.5
	mat.albedo_color = Color(0.9, 0.9, 0.9)
	p.material_override = mat
	p.visibility_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 10, 90))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (a quad's shadow is a square: smoke casts none)
	add_child(p)
	return p


## The smoke's puff texture, made the first time it is needed (the tune fitted, or a replay of it played), so that a
## run without the tune never spends the 2.5 ms on it.
var _dsm_tex := false


func _dsm_texture() -> void:
	if _dsm_tex:
		return
	_dsm_tex = true
	(dsmoke.material_override as StandardMaterial3D).albedo_texture = _puff_texture()


## A soft, lumpy puff (64 x 64, made once): a round fall-off broken up by a little noise, lighter at the top.
func _puff_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.09
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5) / 31.5
			var r := d.length()
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			a *= clampf(0.8 + 0.5 * nz.get_noise_2d(x, y), 0.0, 1.0)
			var l := clampf(0.86 - 0.14 * d.y + 0.08 * nz.get_noise_2d(x + 40.0, y), 0.0, 1.0)
			img.set_pixel(x, y, Color(l, l, l, a))
	return ImageTexture.create_from_image(img)


## The smoke this frame: `dens` 0 .. 1 (see _drift_tyres), from the rear wheels.
func _drift_smoke(dens: float) -> void:
	if dens < 0.04:
		dsmoke.emitting = false
		return
	var contacts := player.model.wheel_contacts()
	if contacts.size() < 4:
		dsmoke.emitting = false
		return
	var fwd := Vector3(sin(player.yaw), 0.0, -cos(player.yaw))
	var mid := 0.0
	for c in contacts:
		mid += c.dot(fwd) / 4.0
	var j := 0
	var a := 0.22 + 0.78 * dens
	for c in contacts:
		if c.dot(fwd) < mid and j < 6:
			for o in [Vector3(-0.18, 0.45, 0.05), Vector3(0.18, 0.6, 0.25), Vector3(0.0, 0.8, -0.15)]:
				_dsm_pts[j] = c + o
				_dsm_cols[j] = Color(1, 1, 1, a)
				j += 1
	dsmoke.emission_points = _dsm_pts
	dsmoke.emission_colors = _dsm_cols
	# each puff leaves at the road's speed past the car (so it stays put on the road), a little of the car's own
	# movement and the tyres' throw outwards, and rises
	var road := player.v * cos(player.course)
	if _drifting and state != S.REPLAY:
		# (the road is drawn from the rear bumper, which swings round the centre of mass as the car turns: so it passes
		# the car at the speed along the road that the rear bumper has)
		road += sin(player.yaw) * player.yaw_rate * _cg_ahead()
	var vel := Vector3(0.12 * player.v * sin(player.course), 1.1, road * 0.9)   # (it rises as it grows, so the road never cuts a puff in half)
	dsmoke.direction = vel.normalized()
	dsmoke.initial_velocity_min = vel.length() * 0.95
	dsmoke.initial_velocity_max = vel.length() * 1.05
	if not _dsm_tex:
		_dsm_texture()
	dsmoke.emitting = true


## The drift tune's points (DriftScore, which has the rules): while the car slides, points flow into the drift chain going
## on, by its speed and angle; the chain's multiplier climbs in steps as it goes on unbroken (linked transitions keep it,
## add their points and fill the meter, and the counter says LINK for a moment); a pass close by while drifting goes into
## the chain (_drift_prox), and so does sliding close along
## the rail; a light kiss of the rail halves it (_rail_kiss), a hit loses it (_drift_lose). When the car has run straight
## for a moment the chain is banked with its grade, into the run's score as every score is (_add_score: the run's combo
## multiplier, the upgrades, and the tune's x100 in the score but not in the money) and a link in the run's combo for
## every 1.2 s it lasted (up to three). Pulling in for fuel banks it too.
var _dr_prox_t := 0.0     # s the counter still says PROXIMITY after a pass close by
var _dr_link_t := 0.0     # s it still says LINK after a transition
var _dr_worth := -1       # the worth the counter last showed, and its text
var _dr_worth_s := ""


func _drift_score(dt: float) -> void:
	var ds: DriftScore = run.ds
	_dr_prox_t = maxf(_dr_prox_t - dt, 0.0)
	_dr_link_t = maxf(_dr_link_t - dt, 0.0)
	if not _live() or crash:
		return
	if not run.pit.is_empty():
		if ds.live():
			_drift_bank(ds.bank())
		return
	var ev := ds.step(dt, player.v, DriftModel.angle(player))
	if float(ev.spun) >= 0.0:
		_drift_lost(float(ev.spun), "SPUN OUT")
	if ev.flip:
		_dr_link_t = 0.9
	if ds.sliding:
		# how close the car's outline (turned the way it points) is to the rail on either side
		var reach := HitShape.of(player.shape_id).x_reach(player.yaw)
		ds.near_rail(minf(Data.RAIL - (player.x + reach.y), player.x + reach.x + Data.RAIL), dt, player.v)
	if ev.up:
		_drift_up()
	if not (ev.bank as Dictionary).is_empty():
		_drift_bank(ev.bank)


## The chain's multiplier went up a step: its badge jumps, a ping, a light buzz.
func _drift_up() -> void:
	hud.drift_step()
	sound.play("ping", EngineAudio.ping_pitch(run.ds.mult), -5.0)
	_vib(12)


## A chain banked (DriftScore.bank): into the score, with its grade on the counter and in the feed.
func _drift_bank(r: Dictionary) -> void:
	var total := float(r.total)
	if total <= 0.0:
		return
	var links := clampi(int(float(r.t) / 1.2), 0, 3)
	var shown := _add_score(total, "%s %d° x%d" % [r.word, r.deg, r.mult], links, "hot" if int(r.mult) >= 3 or links > 1 else "")
	hud.drift_banked(String(r.word), Fmt.num(shown), int(r.deg), int(r.mult))
	if autotest:
		print("[autotest] drift banked: %.1f s, peak %d deg, %d base points · x%d, mean %d deg, %d links, %d proximity, %s, +%d to the score" % [
			float(r.t), int(r.deg), roundi(total), int(r.mult), int(r.mean), int(r.links), int(r.prox), String(r.word), shown])


## A hit or a crash in a drift: the chain is lost.
func _drift_lose() -> void:
	_drift_lost(run.ds.lose(), "DRIFT LOST")


## A chain lost (in a hit or a crash, or the car spun round: `word`), with what it would have banked (base points).
func _drift_lost(lost: float, word: String) -> void:
	if lost < 1.0:
		hud.drift_lost(word)   # (a drift only just begun: nothing to say it lost)
		return
	_notify(word, "bad")
	hud.drift_lost(word)
	_vib(40)
	if autotest:
		print("[autotest] drift lost: %d base points (%s)" % [roundi(lost), word])


## A near miss, a razor pass, a truck skim or a close cut while drifting: its points, half as much again as on the grip,
## go into the chain (multiplied by the chain's multiplier when it banks, and lost with it), it fills half a step of the
## meter, and it links the run's combo at once as it always does.
func _drift_prox(base: float, label: String, combo: int) -> void:
	var up := run.ds.add_prox(base)
	_add_score(0.0, "", combo)
	var worth := roundi(base * DriftScore.PROX_K * run.ds.mult * _mult() * float(run.mods.score)) * Data.DRIFT_SCORE
	_notify("DRIFT %s +%s" % [label, Fmt.num(worth)], "hot", worth)
	_dr_prox_t = 0.8
	if up:
		_drift_up()
	if autotest:
		print("[autotest] drift proximity: %s, %d base points into the chain (x%d)" % [label, roundi(base * DriftScore.PROX_K), run.ds.mult])


## The drift tune fitted (at the start of a run with it, won from a boss, or Settings › Dev › Drift mode mid-run) or
## taken off (a drift going on is banked first): the drift car's state afresh, the handbrake button and the gear on
## the HUD, and the first time it is ever fitted, the how-to.
func _drift_fit(on: bool, mid_run := false) -> void:
	if run == null:
		return
	if not on and run.ds.live():
		_drift_bank(run.ds.bank())
	# (taken off mid-run with the car sliding: the drift car hands over once it has straightened, _update_player; put
	# back on before that, it carries on as it was)
	var slide := mid_run and _drifting and absf(DriftModel.angle(player)) > 0.05 and player.v >= DriftModel.MIN_V
	if not ((not on and slide) or (on and _dr_off > 0.0)):
		_drift_s = _drift_state()
	_dr_off = DR_OFF if not on and slide else 0.0
	run.drift = on
	_drifting = false
	if on:
		_dsm_texture()
	hud.set_drift(on)
	_refresh_inputs()
	if on and not Save.setting("drift_tip") and tut.is_empty():
		Save.data.settings.drift_tip = true
		Save.persist()
		# (how a slide swings over depends on the assist: the full assist's hands do it when yours turn hard the other way;
		# with light or none it is the driver's own: the hand over, a quick lift and a dab of the handbrake)
		var swing := "or hard the other way to swing it over into a slide the other way" if _drift_assist() >= 0.75 else \
				"or swing it over into a slide the other way: steer hard the other way, lift off the GAS for a moment and dab HANDBRAKE"
		hud.drift_tip("Steer and tap HANDBRAKE%s to throw the tail out, and hold GAS to keep it out. Steer into the slide for more angle, %s: that LINK scores and climbs the multiplier. Lift off the GAS to straighten. Slide close past cars and the rail for a bonus.%s" % [
			"" if OS.has_feature("mobile") else " (or Space)", swing,
			" The drift assist is off: catching a spin is all yours." if _drift_assist() == 0.0 else ""])
	elif not on:
		hud.drift_tip_hide()


## The drift tune's tag under the multiplier while no drift is going on.
func _drift_text() -> String:
	if run == null or not run.drift:
		return ""
	return "DRIFT TUNE · x%d" % Data.DRIFT_SCORE


## The drift counter's readout for the HUD while a chain is going on (see Hud._update_drift), or {}.
func _drift_hud() -> Dictionary:
	var ds: DriftScore = run.ds
	if not ds.live():
		return {}
	var worth := roundi(ds.value() * _mult() * float(run.mods.score)) * Data.DRIFT_SCORE
	if worth != _dr_worth:
		_dr_worth = worth
		_dr_worth_s = Fmt.num(worth)
	return {"pts": _dr_worth_s, "mult": ds.mult, "fill": ds.fill, "ang": roundi(rad_to_deg(absf(DriftModel.angle(player)))),
		"gap": ds.off / DriftScore.GAP, "prox": ds.rail > 0.05 or _dr_prox_t > 0.0, "link": ds.links if _dr_link_t > 0.0 else 0}


## Point the player's car so its sideways speed is vx (after a knock or a
## bounce off the rail). At a crawl it can only point so far.
func _set_player_vx(vx: float) -> void:
	if _drifting:
		# (the drift tune's car: its centre of mass is sent that way and its body stays turned as it was, so nothing jumps;
		# the tyres take it from there)
		player.course = asin(clampf(vx / maxf(player.v, 1.0), -0.5, 0.5))
		player.vx = player.v * sin(player.course)
		return
	player.yaw = asin(clampf(vx / maxf(player.v, 1.0), -0.5, 0.5))
	player.course = player.yaw
	player.vx = player.v * sin(player.yaw)


## Contact is the cars' real outlines (HitShape) touching, not their bounding boxes: the tapering nose,
## the rounded tail and the arches count, and the empty corners of a rectangle do not. The same
## outlines give the clearance of a near miss.
func _collisions() -> void:
	if not _live() or not run.pit.is_empty():
		return
	var p := player
	var po: Array[PackedVector2Array] = []  # the player's outline and how far it reaches, worked out when a car is near enough to matter
	var px := Vector2.ZERO
	var py := Vector2.ZERO
	for c in traffic:
		var near := p.z < c.z + c.l + 12.0 and p.z + p.l > c.z - 12.0 and absf(p.x - c.x) < c.reach_h + 4.0
		var co: Array[PackedVector2Array] = []
		var touching := false  # could the two outlines overlap at all (do the boxes round them)?
		if near:
			if po.is_empty():
				po = _outline(p)
				px = HitShape.x_range(po)
				py = HitShape.y_range(po)
			co = _outline(c)
			var cxr := HitShape.x_range(co)
			var cy := HitShape.y_range(co)
			# how far apart the boxes round the outlines are across the road: the outlines are at least that far apart
			var box_gap := maxf(cxr.x - px.y, px.x - cxr.y)
			touching = box_gap <= 0.0 and py.x <= cy.y and py.y >= cy.x
			# the gap between the paint, as before (the outlines are pulled in a little at each side).
			# A gap of 1.1 m or more scores nothing and cuts nothing, so it is not worked out.
			if py.x < cy.y + 1.5 and py.y > cy.x - 1.5 and box_gap + 2.0 * HitShape.INSET < 1.1:
				var clr := HitShape.lateral_gap(po, co) + 2.0 * HitShape.INSET
				if clr < c.min_clear:
					c.min_clear = clr
				if not c.cut and absf(p.vx) > 1.7 and clr < 1.1 and clr > -0.05 and p.v > 18.0:
					c.cut = true
					_award("cut", c, clr)
		if c.ahead and not c.passed and p.z > c.z + c.l:
			c.passed = true
			_award("pass", c, c.min_clear)
		if not c.ahead and c.z > p.z + p.l:
			c.ahead = true
			c.passed = false
			c.min_clear = 99.0
		if touching and run.invuln <= 0.0:
			var ct := HitShape.contact(po, co)
			if not ct.is_empty():
				_hit("CONTACT", c, ct)
	if boss == null or run.invuln > 0.0:
		return
	var rammed: bool = boss.is_cop and absf(p.x - boss.x) < (p.w + boss.w) / 2.0 - 0.02 \
		and p.z - (boss.z + boss.l) < 0.15 and boss.z < p.z + p.l
	var bct := {}
	if p.z < boss.z + boss.l + 12.0 and p.z + p.l > boss.z - 12.0 and absf(p.x - boss.x) < boss.reach_h + 4.0:
		if po.is_empty():
			po = _outline(p)
		bct = HitShape.contact(po, _outline(boss))
	if rammed and bct.is_empty():
		bct = {"n": Vector2(0.0, -1.0), "depth": 0.0, "p": Vector2(p.x, p.z)}  # the police car right behind: a push on the tail
	if rammed or not bct.is_empty():
		if boss.is_cop:
			if autotest:
				print("[autotest] cop BUSTED after %.1f s, traffic pulled over %d times" % [run.cop_t, _yields])
			_hit("BUSTED", boss, bct)
			if run.phase == "cop":
				hud.banner("BUSTED", "-1 LIFE", "alert")
				_end_cop()
		else:
			_hit("RIVAL CONTACT", boss, bct)


# ---------------------------------------------------------------- run flow

## Drive this highway: its landscape, sky and difficulty.
var _biome_fog := Color("#cdc6b6")  # the haze of the highway's country by day (see _apply_time)


func _set_route(i: int) -> void:
	Data.route = clampi(i, 0, Data.ROUTES.size() - 1)
	var land: Dictionary = Data.route_info(Data.route).land
	_day = DAY.duplicate()
	_day.top = land.sky
	_day.hor = land.hor
	_biome_fog = land.get("fog", Color("#cdc6b6"))
	_cloud_cover = land.get("clouds", 0.45)
	scenery.set_biome(land)
	_time_applied = -1.0  # (the sky and the haze are worked out afresh)


# ---------------------------------------------------------------- things built before they are needed

## Work that would stop the game for a moment if it were first done when it was needed: building the body of a kind of
## car (a boss's, a van's) or the wheels of a kind of car, the first time one comes along. It is done while the player is in the
## garage, a piece a frame (`_warm_step`), and what is left when a run starts is done then, before its first frame
## (`_warm_finish`), so that none of it happens in the middle of a race. (A boss's body took 0.2 to 0.7 s to build, a
## wheel 4 ms, as the first one of every wheel, rim style and colour the session had not met came along: on a phone,
## about four times that, and the game froze for it.)
var _warm: Array = []
var _warm_made := false


func _warm_up_list() -> void:
	_warm_made = true
	var shapes := ["sedan", "hatch", "suv", "van", "truck"]
	for shape in shapes:
		_warm.append(CarModel.warm_kit.bind(shape))
	var bi_seen := {}   # (the bosses of the highways open so far: there are fourteen in all)
	for r in mini(int(Save.data.get("routes", 1)), Data.ROUTES.size()):
		for stg in range(1, Data.STAGES + 1):
			bi_seen[Data.boss_index(stg, r)] = true
	for bi in bi_seen:
		var car := Data.car_by_id(Data.BOSSES[bi].car)
		_warm.append(CarModel.warm_kit.bind(String(car.shape), car.style))
		_warm.append(CarModel.warm_wheels.bind(String(car.shape), String(car.style.get("rim", "steel" if car.shape == "truck" else "5spoke")), car.style))
	for shape in shapes:
		for style in CarModel.traffic_rims(shape):
			_warm.append(CarModel.warm_wheels.bind(shape, style))
	# the lettering on the cars: every car's name and plate, the traffic's makes on each body, the police, the hauliers
	for car in Data.CARS:
		_warm.append(CarLettering.warm.bind(String(car.shape), String(car.style.badge)))
		_warm.append(CarLettering.warm_plate.bind(String(car.style.plate)))
	_warm.append(CarLettering.warm.bind("sedan", "POLICE"))
	_warm.append(CarLettering.warm_plate.bind("PD 911"))
	_warm.append(CarModel.warm_police)
	for shape in ["sedan", "hatch", "suv", "van"]:
		for make in CarModel.MAKES:
			_warm.append(CarLettering.warm.bind(shape, String(make)))
	for fleet in CarModel.FLEETS:
		_warm.append(CarLettering.warm_fleet.bind(String(fleet)))


## Build things from the list for about `budget_us` microseconds (at least one).
func _warm_step(budget_us: int) -> void:
	if not _warm_made:
		_warm_up_list()
	var t0 := Time.get_ticks_usec()
	while not _warm.is_empty():
		var t1 := PerfProbe.t()
		(_warm.pop_front() as Callable).call()
		PerfProbe.note("warm-up item", t1)
		if Time.get_ticks_usec() - t0 >= budget_us:
			break


## Everything left on the list now (a run is about to start).
func _warm_finish() -> void:
	_warm_step(1 << 40)


func _start_run(tutorial := false) -> void:
	_odo_next = _odo_every
	tut = {}
	hud.tut_hide()
	if Save.wrecked(String(Save.data.selected)) and not godmode and not tutorial:
		if autotest:  # (the test driver starts runs by itself: its wreck is mended for nothing)
			Save.repair(String(Save.data.selected))
			print("[autotest] the wrecked %s was repaired for the next run" % Save.data.selected)
		elif _wrecked_block():
			return
	_leave_garage()
	_warm_finish()
	_set_route(0 if tutorial else int(Save.data.get("route_sel", 0)))
	scenery.set_road(RoadCurve.build(Data.route, Data.route_length()), "" if tutorial else String(Data.route_info(Data.route).to), Data.route_length())   # (this highway's bends, and the city at its end)
	_boss_music(false, 0.5)
	_apply_time(_hour)
	_set_player_car()
	run = Run.new()
	_drift_s = _drift_state()
	run.drift = _test_drift or bool(Save.setting("dev_drift"))   # (Settings › Dev › Drift mode)
	run.lives = 3 + Save.perm_level("lives")
	run.radar = _test_radar
	station = {}
	last_station = {}
	if tutorial:
		run.phase = "tutorial"
		run.drift = false
		tut = {"i": 0, "t": 0.0, "n": 0, "lane": -1, "passes": 0, "near": 0, "phase": "drive", "page": 0, "traffic": false}
	if _test_stage > 1:
		run.stage = _test_stage
	_compute_stats()
	_reset_world()
	_traps_reset()
	run.fuel = st.tank * _test_fuel
	if tutorial:
		run.fuel = st.tank
		_trap_site = 1 << 30   # (no speed checks in the tutorial)
		player.v = 6.0          # (it starts slowly, so the first lesson is the gas pedal)
		_send_stations_none()
	else:
		_new_station(player.z)
	touches.clear()
	_refresh_inputs()
	state = S.PLAY
	hud.show_screen("")
	hud.set_play_visible(true)
	_drift_fit(run.drift)
	if tutorial:
		_tut_enter(0)
		_calibrate_tilt()
		return
	var ri := Data.route_info(Data.route)
	hud.banner(ri.name, "%s → %s · STAGE 1" % [String(ri.from).to_upper(), String(ri.to).to_upper()])
	var wear := Save.wear(String(Save.data.selected))
	if autotest:
		print("[autotest] run starts with a %d%% worn %s: top speed %.0f km/h, acceleration %.2f; pull %.1f, agility %.2f, stability %.2f, %d kg, range %.1f km" % [roundi(wear * 100.0), Save.data.selected,
			float(st.top) * 3.6, float(st.accel), float(st.pull), float(st.agility), float(st.stability), roundi(st.kg), float(st.range_km)])
	if wear >= 0.02:
		var fx := Data.damage_effects(wear)
		hud.banner("DAMAGED CAR · %d%% WORN" % roundi(wear * 100.0), ("ANOTHER HARD HIT COULD WRECK IT AND END THE RUN · " if wear >= 0.7 else "") + "TOP SPEED −%d%% · ACCELERATION −%d%% · REPAIR IT AT THE GARAGE" % [
			roundi((1.0 - float(fx.top)) * 100.0), roundi((1.0 - float(fx.accel)) * 100.0)], "alert")
	hud.show_hint()
	_calibrate_tilt()


func _end_run(reason: String) -> void:
	if run == null:
		return
	if run.ds.live():
		_drift_bank(run.ds.bank())   # (a drift still going on when the run ends is banked)
	sound.set_squeal(0.0, 1.0)
	_boss_mood_end(2.5)
	var earned := maxi(0, _gross_earnings() - run.fuel_from_run)
	Save.data.cash += earned
	var rb: Dictionary = Save.data.get("route_best", {})
	rb[str(Data.route)] = maxi(int(rb.get(str(Data.route), 0)), run.score)
	Save.data["route_best"] = rb
	var best: bool = run.score > Save.data.best
	if best:
		Save.data.best = run.score
	Save.data.runs += 1
	Save.persist()
	var notes: Array[String] = []
	if run.cash_bonus > 0:
		notes.append("Includes $%s in boss prizes and deals." % Fmt.num(run.cash_bonus))
	if run.fuel_paid > 0:
		notes.append("Fuel cost $%s this run." % Fmt.num(run.fuel_paid))
	var wear_now := Save.wear(String(Save.data.selected))
	if Data.is_wrecked(wear_now):
		notes.append("Your car is wrecked. It cannot be driven until it is repaired in the Workshop: $%s." % Fmt.num(Save.repair_price(Data.car_by_id(Save.data.selected))))
	elif wear_now > Hud.REPAIR_SHOW:
		notes.append("Your car is %d%% worn, and slower for it: the button below repairs it for $%s." % [roundi(wear_now * 100.0), Fmt.num(Save.repair_price(Data.car_by_id(Save.data.selected)))])
	elif wear_now >= 0.02:
		notes.append("Your car is %d%% worn: repairs in the Workshop cost $%s." % [roundi(wear_now * 100.0), Fmt.num(Data.repair_cost(Data.car_by_id(Save.data.selected), wear_now))])
	var next_car := {}
	for c in Data.CARS:
		if not Save.owns(c.id) and (c.boss < 0 or Save.is_unlocked(c.id)):
			if next_car.is_empty() or c.price < next_car.price:
				next_car = c
	if not next_car.is_empty():
		if Save.data.cash >= next_car.price:
			notes.append("You can afford the %s now." % next_car.name)
		else:
			notes.append("$%s more for the %s." % [Fmt.num(next_car.price - Save.data.cash), next_car.name])
	var score := run.score
	var dist := run.dist
	var bosses := run.bosses
	if autotest:
		print("[autotest] run over: %s score=%d dist=%.0f bosses=%d earned=%d" % [reason, score, dist, bosses, earned])
	run = null
	_remove_boss()
	_trap_clear()
	finish_z = -1.0
	_compute_stats()
	state = S.OVER
	hud.set_play_visible(false)
	hud.crash_hint(false)
	hud.show_over(reason, Fmt.num(score), Fmt.km(dist), str(bosses), "+$" + Fmt.num(earned), " ".join(notes), best)
	if autotest and _test_replay < 0.0 and not _test_hold_over:
		_start_run()


func _show_pick(bi: Dictionary, unlocked_new: bool) -> void:
	state = S.PICK
	var pool: Array = []
	for b in Data.BOONS:
		if b.id == "life" and run.lives >= Data.MAX_LIVES:
			continue
		if b.id == "fuel" and run.fuel > st.tank * 0.85:
			continue  # a refuel is only offered when the tank could use it
		if b.id == "radar" and run.radar:
			continue  # (one jammer is all a car needs)
		if b.get("rare", false):
			continue  # (a rare one is never in the shuffle: see below)
		if b.get("once", false) and run.taken.has(b.id):
			continue  # (it does all it does the first time)
		pool.append(b)
	pool.shuffle()
	# a rare upgrade turns up now and then (with its own coin, so the run's random numbers do not move)
	var rare := {}
	for b in Data.BOONS:
		if b.get("rare", false) and not (b.id == "drift" and run.drift) and (_deal_rng.randf() < Data.RARE_CHANCE or _test_boon == b.id):
			rare = b
			break
	# two upgrades and a deal, when the run can take one (Deals): the upgrades are the first two of the shuffle, as ever
	var run_cash: int = int(_funds().run)
	var opts := Deals.cards(pool, Deals.available(run.lives, run_cash), _deal_rng.randf())
	if not rare.is_empty():
		opts[0] = rare   # (it takes the place of the first upgrade)
	for i in opts.size():
		if opts[i].get("deal", false):
			opts[i] = opts[i].duplicate()
			opts[i]["after"] = Deals.preview(String(opts[i].id), run.lives, run_cash)
	var line := "Choose one upgrade for the rest of this run."
	var boss_car := Data.car_by_id(bi.car)
	if unlocked_new:
		line = "The %s is now for sale in the Garage. " % boss_car.name + line
	elif not Save.is_unlocked(bi.car) and Data.car_unlock_route(boss_car) >= 0:
		line = "The %s goes on sale when you clear %s. " % [boss_car.name, Data.route_info(Data.car_unlock_route(boss_car)).title] + line
	hud.show_pick("%s beaten · +$%s prize" % [bi.full, Fmt.num(_boss_prize())], line, opts)
	if autotest and _test_hold_pick:
		print("[autotest] beat %s, holding the pick screen (frame %d)" % [bi.full, _frame])
	if autotest and not _test_hold_pick:
		var pick: String = _test_boon if _test_boon != "" else opts[0].id
		var offered: Array = []
		for o in opts:
			offered.append(String(o.id))
		print("[autotest] beat %s, picking %s of %s (frame %d)" % [bi.full, pick, "/".join(offered), _frame])
		_apply_boon(pick)


## After an upgrade is chosen: the traffic around you melts away so there is
## room to get a hand on the wheel again. Cars from 80 m behind to 260 m ahead
## are removed and nothing new appears for a second.
func _clear_road() -> void:
	for i in range(traffic.size() - 1, -1, -1):
		var c := traffic[i]
		if c.z > player.z - 80.0 and c.z < player.z + 260.0:
			_retire(c)
			traffic.remove_at(i)
	run.clear_t = 1.0


var _deal_rng := RandomNumberGenerator.new()  # (its own: the toss of a coin and the choice of a deal must not move the simulation's random numbers)


## Take a deal after a boss (see Deals): lives, the run's earnings and its multipliers change as the deal says.
func _take_deal(id: String) -> void:
	var before_lives := run.lives
	var before_cash := int(_funds().run)
	var o := Deals.outcome(id, _deal_rng.randf())
	run.lives = clampi(run.lives + int(o.lives), 1, Data.MAX_LIVES)
	run.cash_bonus += int(o.cash)
	run.mods.score *= float(o.score)
	for k in o.mods:
		run.mods[k] *= float(o.mods[k])
	_notify(String(o.text).to_upper(), "bad" if o.bad else "hot")
	if autotest:
		print("[autotest] deal %s: lives %d -> %d, the run's money $%d -> $%d, score x%.2f" % [id, before_lives, run.lives, before_cash, int(_funds().run), run.mods.score])


func _apply_boon(id: String) -> void:
	if run == null:
		return
	if Deals.is_deal(id):
		_take_deal(id)
	run.taken.append(id)
	match id:
		"accel": run.mods.accel *= 1.15
		"brake": run.mods.brake *= 1.2
		"handling": run.mods.handling *= 1.12
		"top": run.mods.top *= 1.07
		"life": run.lives = mini(Data.MAX_LIVES, run.lives + 1)
		"score": run.mods.score *= 1.15
		"combo": run.combo_time += 1.0
		"fuel":
			run.fuel = st.tank
			run.fuel_warned = 0
		"shield": run.shield += 1
		"armour": run.armour += 1.5
		"calm":
			run.mods.traffic *= 0.9
			for c in traffic:
				c.cruise *= 0.9
		"eco": run.mods.eco *= 0.75
		"radar":
			run.radar = true
			_notify("RADAR JAMMER FITTED", "hot")
		"cash":
			run.cash_bonus += 400 * run.stage
			_notify("SPONSOR DEAL · +$%s" % Fmt.num(400 * run.stage), "hot")
		"nitrous":
			run.mods.accel *= 1.1
			run.mods.top *= 1.03
		"aero":
			run.mods.handling *= 1.08
			run.mods.top *= 1.02
		"spotter": run.mods.miss = 1.3
		"showman": run.mods.mult = 1.3
		"speed_demon": run.mods.speed = 1.5
		"fuel_card": run.mods.fuel_price = 0.7
		"mileage": run.mods.mileage = 2.0
		"quiet": run.mods.density = 0.8
		"panels": run.mods.dmg = 0.5
		"patch": run.mods.wear_fx = 0.5
		"psych": run.mods.rival = 0.85
		"clean": run.clean_m = 0.0
		"drift":
			_drift_fit(true)
			_notify("DRIFT TUNE FITTED · EVERY POINT x%d" % Data.DRIFT_SCORE, "hot")
			if autotest:
				print("[autotest] drift tune fitted")
	_compute_stats()
	_clear_road()
	run.stage += 1
	run.cop_due = false
	run.phase = "cruise"
	run.stage_dist = 0.0
	run.stage_score = 0
	run.invuln = 1.5
	run.combo = 0
	touches.clear()
	_refresh_inputs()
	state = S.PLAY
	hud.show_screen("")
	hud.banner("STAGE %d" % run.stage, String(Data.boss_info(run.stage).full).to_upper() + " WAITS AHEAD")


var _cop_aim := 0.0
var _yields := 0
var _overlaps := 0      # test aid: frames in which two cars on the road were more than 30 cm inside each other
var _tb := {"steps": 0, "braking": 0, "hard": 0, "slams": 0, "snaps": 0, "stops": 0, "worst": 0.0, "jerk": 0.0}  # test aid: how the traffic brakes (see _brake_stats)
var _cop_reach := -1.0  # test aid: seconds into the pursuit when the cop first came within 12 m
var _cop_held := 0.0    # test aid: seconds the cop had a car in its way less than 25 m ahead
const COP_TIME := 40.0    # seconds to survive to escape (_cop_time: less with the Police scanner)
const COP_CLOSE := 9.0    # the most the police car gains on you, m/s (it was 16: on an open road it was on you in 4 s)
const COP_ACCEL := 6.0    # how hard it accelerates, m/s² (was 10.5)
const COP_GAP := 80.0     # how far behind you it starts, m
const BOSS_WARN := 10.0   # seconds of warning before the boss or police arrives


## Police pursuit: a cop car comes up from behind and tries to ram you.
## Survive COP_TIME seconds for an extra life; get rammed and you lose one. `gap` is how far behind you it starts
## (a speed check's patrol car starts from the roadside where it was parked, `from_trap`).
func _start_cop(gap := COP_GAP, from_trap := false) -> void:
	_clear_station_for(COP_TIME * 85.0)
	_remove_boss()
	var sh: Dictionary = Data.SHAPES.sedan
	boss = Vehicle.new()
	boss.is_cop = true
	boss.lane = Data.nearest_lane(player.x)
	boss.tlane = boss.lane
	boss.x = Data.LANES[boss.lane]
	boss.z = player.z - gap
	boss.v = player.v + 5.0
	boss.w = sh.w
	boss.l = sh.l
	# it comes up from behind where the road is clear (not on top of a car), in the lane nearest yours that is open for
	# 70 m ahead; if every lane has cars in the way it starts a little further back (up to 24 m), and if none is open even then
	# it takes a lane that is at least clear right where it starts
	var want_lane := boss.lane
	var found := false
	var z_start := boss.z
	for k in 3:
		for dl in [0, -1, 1, -2, 2, -3, 3]:
			var l: int = want_lane + dl
			if l >= 0 and l <= 3 and not _lane_blocked(boss, l, 70.0, 12.0):
				boss.lane = l
				boss.tlane = l
				boss.x = Data.LANES[l]
				found = true
				break
		if found:
			break
		boss.z -= 8.0
	if not found:
		boss.z = z_start
		for dl in [0, -1, 1, -2, 2, -3, 3]:
			var l: int = want_lane + dl
			if l >= 0 and l <= 3 and not _lane_blocked(boss, l, 16.0, 12.0):
				boss.lane = l
				boss.tlane = l
				boss.x = Data.LANES[l]
				break
	boss.v = minf(boss.v, _safe_speed_at(boss.z, boss.lane, boss.l) + 5.0)  # (it comes up no faster than it can brake from for the cars ahead of it in its lane)
	boss.shape_id = "sedan"
	boss.title = "POLICE"
	_cop_aim = boss.x
	_cop_drv = _make_cop_driver()
	_cop_drv.reset(boss)
	_cop_reversing = false
	boss.model = CarModel.new()
	var t_build := PerfProbe.t()
	boss.model.build("sedan", Color("#f2f3f5"), Color("#b5322a"), {"rim": "hubcap", "badge": "POLICE", "plate": "PD 911", "livery": "police"})
	PerfProbe.note("build police car", t_build)
	boss.model.add_lightbar()
	var tag := Label3D.new()
	tag.text = "POLICE"
	tag.font = Fonts.display()
	tag.font_size = 72
	tag.pixel_size = 0.012
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.modulate = Color("#f3f5ef")
	tag.outline_modulate = Color("#173a6e")
	tag.outline_size = 18
	tag.position = Vector3(0, sh.t + 1.4, -sh.l / 2.0)
	tag.name = "CopTag"
	boss.model.add_child(tag)
	boss.model.position = Vector3(boss.x, 0.0, -(boss.z - player.z))
	add_child(boss.model)
	_register(boss)
	run.phase = "cop"
	run.cop_t = 0.0
	run.siren_t = 0.0
	_cop_reach = -1.0
	_cop_vrel_t = 0.0
	_cop_vrel_s = 0.0
	_cop_overlap = 0
	_cop_held = 0.0
	_yields = 0
	run.cop_trap = from_trap
	if not from_trap:
		run.cop_due = true
	hud.banner("POLICE PURSUIT", "DON'T GET RAMMED FOR %d S · ESCAPE FOR +1 LIFE" % int(_cop_time()), "alert")
	if autotest:
		print("[autotest] police pursuit stage %d%s" % [run.stage, " (from a speed check: it starts %.0f m behind you)" % (player.z - boss.z) if from_trap else ""])
	if _test_block != "":
		_cop_block_setup()


## Test aid (--cop-block=KIND): the exploit as it was played. The player sits still in its lane, a stopped car
## right behind it and the police car right behind that. KIND: queue (one car behind the player), queue2 (two),
## truck (a truck), side (another stopped car beside the first, so one way round is shut), wall (a stopped car in
## every lane beside it: no way round at all, so the police car has to wait), edge (the player in the outermost lane),
## far (the player brakes to a stop from its speed with one car following it in, the police car coming up from where it started),
## overshoot (the player stops dead, the police car comes up at full speed and shoots past, and has to back up to it).
func _cop_block_setup() -> void:
	for i in range(traffic.size() - 1, -1, -1):
		if absf(traffic[i].z - player.z) < 200.0:
			_retire(traffic[i])
			traffic.remove_at(i)
	var lane := 3 if _test_block == "edge" else Data.nearest_lane(player.x)
	player.x = Data.LANES[lane]
	target_x = player.x
	var far := _test_block == "far"
	if not far:
		player.v = 0.0
	var fast_cop := far or _test_block == "overshoot"
	var shape := "truck" if _test_block == "truck" else "sedan"
	var rear := player.z
	var first: Vehicle = null
	for k in (2 if _test_block == "queue2" else 1):
		var sh: Dictionary = Data.SHAPES[shape]
		var c := _spawn_car(shape, lane, rear - (14.0 if far else 7.0 if k == 0 else 3.0) - float(sh.l), maxf(player.v, 0.5))
		c.v = player.v if far else 0.0
		c.cruise = player.v if far else 0.0
		c.lc_t = 1e9
		rear = c.z
		if first == null:
			first = c
	var beside: Array[int] = []
	if _test_block == "side":
		beside = [lane - 1 if lane > 0 else lane + 1]
	elif _test_block == "wall":
		for l in 4:
			if l != lane:
				beside.append(l)
	for l in beside:
		var c := _spawn_car("sedan", l, first.z, 0.5)
		c.v = 0.0
		c.cruise = 0.0
		c.lc_t = 1e9
	boss.lane = lane
	boss.tlane = lane
	boss.x = Data.LANES[lane]
	_cop_aim = boss.x
	if not fast_cop:  # (far, overshoot: the police car comes up from where it started, at speed)
		boss.z = rear - boss.l - 2.0
		boss.v = 0.0
	if autotest:
		print("[autotest] cop blockade '%s': player stopped in lane %d, the police car %.1f m behind it at %.1f m/s" % [_test_block, lane, player.z - boss.z - boss.l, boss.v])


## Pursuit over (escaped or rammed): back to cruising, stage progress resets
## and the next trigger is the real boss.
func _end_cop() -> void:
	if autotest and run:
		print("[autotest] cop pursuit: closing %.1f m/s, reached you after %s s, held up by traffic %.1f s, %d cars pulled over, over after %.1f s, cars overlapped %d frames, the police car inside a car %d frames" % [_cop_vrel_s / maxf(_cop_vrel_t, 0.01), "%.1f" % _cop_reach if _cop_reach >= 0.0 else "never", _cop_held, _yields, run.cop_t, _overlaps, _cop_overlap])
	_remove_boss()
	_boss_mood_end(6.0)
	run.phase = "cruise"
	if not run.cop_trap:  # (a speed check's pursuit came in the middle of a stage: the stage goes on where it was)
		run.stage_dist = 0.0
		run.stage_score = 0
	run.cop_trap = false


var _cop_overlap := 0       # test aid: frames the police car was inside a car of the traffic
var _cop_drv: CarDriver     # how the police car finds its way through the traffic (see CarDriver)
var _cop_reversing := false


## The police car drives the way a good player would if only getting to you mattered: it plans a line through the
## traffic like a boss does, but it does not mind passing a car with a hand's width to spare, brakes late and hard, moves
## over quickly even from a crawl, leans towards where you are (the pull) and takes the strip beside the outer lane when
## that is the way round. The player is not a car in its way: reaching you is the point.
func _make_cop_driver() -> CarDriver:
	var d := CarDriver.new()
	d.lanes = Data.LANES
	d.set_risk(1.0)
	d.road_half = 7.7
	d.lane_hold = 0.0
	d.lat_accel = 17.0
	d.d_min = 0.85
	d.min_vlat = 2.8
	d.a_max = COP_ACCEL
	d.free_gain = 1.5
	d.arcade_follow = true
	d.brake_jerk = 45.0
	d.b_max = 12.0
	d.b_comf = 8.0
	d.margin_hard = 0.16
	d.margin_target = 0.3
	d.follow_gap = 2.2
	d.follow_t = 0.2
	d.react_t = 0.5
	d.crash_buf = 1.2
	d.crash_t = 0.45
	d.pts_weight = 0.0
	d.move_cost = 0.7
	d.switch_need = 1.0
	d.plan_every = 0.15
	d.per_frame = 2
	d.dwell_t = 0.4
	d.goal_cap = false
	d.progress_w = 3.0
	d.end_speed_w = 2.0
	d.edge_x = 5.95
	d.edge_cost = 28.0
	return d


var _cop_vrel_t := 0.0
var _cop_vrel_s := 0.0


func _update_cop(dt: float) -> void:
	var b := boss
	var gap_to_player := player.z - (b.z + b.l)
	if autotest and gap_to_player > 15.0 and _cop_reach < 0.0:
		_cop_vrel_t += dt
		_cop_vrel_s += (b.v - player.v) * dt
	var tag := b.model.get_node_or_null("CopTag") as Label3D
	if tag:  # fade the tag out when it would sit on top of the player's car
		tag.modulate.a = clampf((gap_to_player - 8.0) / 10.0, 0.0, 1.0)
		tag.outline_modulate.a = tag.modulate.a
	# close in fast, then match speed and push for contact
	var want := player.v + clampf(gap_to_player * 0.3 + 2.0, -8.0, COP_CLOSE)  # keeps pushing at contact
	if autotest:
		var lg := _boss_leader(b)
		var lead: Vehicle = lg[0]
		if lead and lead != player and float(lg[1]) < 25.0:
			_cop_held += dt
		if _cop_reach < 0.0 and gap_to_player < 12.0 and run:
			_cop_reach = run.cop_t
		for c in traffic:
			if not c.wreck and absf(c.x - b.x) < (c.w + b.w) / 2.0 - 0.05 and c.z < b.z + b.l - 0.05 and c.z + c.l > b.z + 0.05:
				_cop_overlap += 1  # (it is inside a car: it should never be)
				if OS.get_environment("COP_DEBUG") != "" and _cop_overlap % 20 == 1:
					print("[cop-overlap] cop x %.2f z %.1f v %.1f (len %.1f) | car x %.2f z %.1f v %.1f lane %d>%d len %.1f reach z %.1f h %.2f | drv airbags %d moving? target %.2f" % [b.x, b.z, b.v, b.l, c.x, c.z, c.v, c.lane, c.tlane, c.l, c.reach_z, c.reach_h, _cop_drv.airbags, _cop_drv.target_x])
				break
	# it has gone past a player who has stopped (it was quicker than the player's braking): back up to him
	var reversing := b.z > player.z + player.l - 0.3 and player.v < 4.0
	_cop_aim = lerpf(_cop_aim, player.x, minf(1.0, dt * 1.6))  # (where it thinks you are: it reacts with a delay, so a late lane change can shake it off)
	if reversing:
		_cop_reversing = true
		b.v = clampf(b.v + clampf(-8.0 - b.v, -12.0 * dt, COP_ACCEL * dt), -8.0, 90.0)
		b.z += b.v * dt
		for c in traffic:  # backing up, it stops at the car behind it
			if not c.wreck and absf(c.x - b.x) < (c.w + b.w) / 2.0 + 0.1 and c.z + c.l <= b.z + 1.0 and b.z < c.z + c.l + 0.3:
				b.z = c.z + c.l + 0.3
				b.v = maxf(b.v, minf(c.v, 0.0))
		var rstep := clampf(_cop_aim - b.x, -3.6 * dt, 3.6 * dt)
		b.vx = 0.0
		if absf(rstep) > 0.0:
			var clear := true
			for c in traffic:  # never slide sideways into a car
				if absf(c.x - (b.x + rstep)) < (c.w + b.w) / 2.0 and c.z < b.z + b.l and c.z + c.l > b.z:
					clear = false
					break
			if clear:
				b.x += rstep
				b.vx = rstep / maxf(dt, 0.0001)
		b.lane = Data.nearest_lane(b.x)
		b.tlane = b.lane
	else:
		if _cop_reversing or _cop_drv == null:
			_cop_drv = _make_cop_driver() if _cop_drv == null else _cop_drv
			_cop_drv.reset(b)
			_cop_reversing = false
		# the pull towards you is gentle while it is far (it hunts for the gaps), strong when it is close
		_cop_drv.pull_x = _cop_aim
		_cop_drv.pull_w = lerpf(0.4, 3.0, clampf((45.0 - gap_to_player) / 30.0, 0.0, 1.0))
		_cop_drv.goal_z = player.z - 3.0 - b.l
		_cop_drv.goal_v = player.v
		_cop_drv.road_half = 7.7
		if not station.is_empty() and absf(b.z - float(station.z)) < 250.0:
			_cop_drv.road_half = 6.5  # (the strip on the right is the fuel stop's exit lane there)
		if autotest and OS.get_environment("COP_PLAN") != "":  # test aid: print what the driver makes of each round, between two times (s into the pursuit)
			var win := OS.get_environment("COP_PLAN").split(":")
			_cop_drv.debug = run.cop_t >= float(win[0]) and run.cop_t <= float(win[1])
		_cop_drv.report_airbag = autotest and OS.get_environment("COP_DEBUG") != ""
		var t_us := Time.get_ticks_usec() if autotest else 0
		_cop_drv.step(b, traffic, dt, want)
		if autotest:
			_drv_cost(Time.get_ticks_usec() - t_us)
	if autotest and OS.get_environment("COP_DEBUG") != "" and int(run.cop_t * 4.0) != int((run.cop_t - dt) * 4.0):
		print("[cop-debug] t=%.2f gap %.0f cop v %.1f (want %.1f) x %.2f tgt %.2f a_lon %.1f | player v %.1f x %.2f aim %.2f" % [run.cop_t, gap_to_player, b.v, want, b.x, _cop_drv.target_x, _cop_drv.a_lon, player.v, player.x, _cop_aim])
	# the player is solid: the cop pushes in for contact but never drives through
	# (and keeps a little back while the player is invulnerable)
	if absf(player.x - b.x) < (player.w + b.w) / 2.0 and b.z < player.z + 2.0:
		var limit := player.z + (0.3 if run.invuln <= 0.0 else -1.5) - b.l
		if b.z > limit:
			b.z = limit
			b.v = minf(b.v, player.v)
	b.model.flash_lightbar(t)


# ---------------------------------------------------------------- speed checks

## A police car is parked outside the guardrail every 5 to 15 km of road (SpeedTrap says where). A car that goes past it
## faster than the limit sets off a police pursuit; one that has slowed down for it is let go. The radar jammer, one of
## the rewards for beating a boss, warns of the next speed check SpeedTrap.WARN metres before it.

var _trap_rng := RandomNumberGenerator.new()
var _trap_site := 0   # the site (SpeedTrap.site_z) of the next speed check to put on the road
var _trap_quiet := 0.0   # no speed check before this road distance (a boss race or a pursuit has just been over: SpeedTrap.QUIET)
var _trap_phase := "cruise"  # the phase of the run when _update_traps last looked
var _trap := {}       # the speed check on the road, if there is one: {z (its middle), node, model, state, t, warn, rearm}; the state is
                      # "wait" until the car goes past it, then "alert" for the moment (SpeedTrap.DELAY) between that and the pursuit, or "done"


## A new run: the first speed check is somewhere in its first 2.5 to 7 km.
func _traps_reset() -> void:
	_trap_clear()
	_trap_quiet = 0.0
	_trap_phase = "cruise"
	if not _traps_on:
		return
	_trap_rng.seed = randi()
	if _trap_first >= 0.0:
		_trap_site = ceili((player.z + _trap_first - Scenery.TRAP_SITE) / Scenery.TREE_PERIOD)
	else:
		_trap_site = SpeedTrap.first_site(player.z, _trap_rng)


## Take the speed check off the road.
func _trap_clear() -> void:
	if _trap.has("node") and is_instance_valid(_trap.node):
		(_trap.node as Node3D).queue_free()
	_trap = {}


## The speed check is behind: its patrol car is gone from the road, and the next one is 5 to 15 km further on.
func _trap_next() -> void:
	_trap_clear()
	_trap_site += SpeedTrap.gap_sites(_trap_rng)


## The patrol car, parked in its bay with its nose turned towards the road and its light bar dark.
func _trap_spawn(z: float) -> void:
	var sh: Dictionary = Data.SHAPES.sedan
	var m := CarModel.new()
	m.build("sedan", Color("#f2f3f5"), Color("#b5322a"), {"rim": "hubcap", "badge": "POLICE", "plate": "PD 911", "livery": "police"})
	m.add_lightbar()
	m.lightbar_off()
	m.position = Vector3(0.0, 0.0, float(sh.l) / 2.0)  # (the node stands at its middle, so that it turns about that)
	var node := Node3D.new()
	node.add_child(m)
	node.rotation.y = SpeedTrap.TURN
	node.position = Vector3(SpeedTrap.BAY_X, 0.0, -(z - player.z))
	node.set_meta("bend_rigid", true)
	add_child(node)
	_trap = {"z": z, "node": node, "model": m, "state": "wait", "t": 0.0, "warn": 0, "rearm": false}
	if autotest:
		print("[autotest] speed check on the road at %.0f m, %.0f m ahead" % [z, z - player.z])


## Where the patrol car is on the screen, for the world as it is at road distance `pz`: the live one, or a replay's.
func _place_traps(pz: float) -> void:
	if not _trap.is_empty():
		(_trap.node as Node3D).position = Vector3(SpeedTrap.BAY_X, 0.0, -(float(_trap.z) - pz))


## How far it is, in metres, from the middle of the car to the speed check that it has still to go past (a huge number
## when there is none).
func _check_rel() -> float:
	if _trap.is_empty() or _trap.state != "wait":
		return 1e9
	return float(_trap.z) - (player.z + player.l * 0.5)


## How far ahead the speed check is while the radar jammer is showing it (from SpeedTrap.WARN metres until the car is level
## with it), or -1 when the jammer is not showing one.
func _check_ahead() -> float:
	if run == null or not run.radar or run.phase != "cruise":
		return -1.0
	var rel := _check_rel()
	return rel if rel <= SpeedTrap.WARN and rel > 0.0 else -1.0


## A speed (m/s) as the player reads speeds (Settings > Units): "112 KM/H" or "70 MPH".
func _speed_label(v: float) -> String:
	if Save.setting("units") == "mph":
		return "%d MPH" % roundi(v * 2.23694)
	return "%d KM/H" % roundi(v * 3.6)


## The limit of a speed check in the same units. In miles an hour it is rounded down (74.6 is shown as 74), so that
## a speed that the speedometer shows as the limit or less is never over it.
func _limit_text() -> String:
	if Save.setting("units") == "mph":
		return "%d MPH" % int(SpeedTrap.LIMIT * 2.23694)
	return "%d KM/H" % roundi(SpeedTrap.LIMIT * 3.6)


## Each step of a run: put the next speed check on the road as it comes into view, warn of it if the jammer is fitted,
## tell the car how fast it was going as it passes, and take the patrol car off the road once it is behind.
func _update_traps(dt: float) -> void:
	if not _traps_on or run == null:
		return
	if run.phase != _trap_phase:  # a boss race or a pursuit is over: no speed check for the next SpeedTrap.QUIET metres
		if run.phase == "cruise":
			_trap_quiet = player.z + SpeedTrap.QUIET
		_trap_phase = run.phase
	if _trap.is_empty():
		# a check that would have come while a boss or the police had the road, or soon after, comes at the first place after that
		var from_z := maxf(_trap_quiet, player.z + 100.0)
		if SpeedTrap.site_z(_trap_site) < from_z:
			_trap_site = ceili((from_z - Scenery.TRAP_SITE) / Scenery.TREE_PERIOD)
		var z := SpeedTrap.site_z(_trap_site)
		if run.phase == "cruise" and z - player.z < SpeedTrap.SPAWN:
			_trap_spawn(z)
		return
	var rel: float = float(_trap.z) - (player.z + player.l * 0.5)
	if _trap.state == "wait":
		if run.radar and run.phase == "cruise" and rel > 0.0:
			if _trap.warn < 1 and rel <= SpeedTrap.WARN:
				_trap.warn = 1
				hud.fuel_warning("SPEED CHECK AHEAD", "POLICE %d M AHEAD · KEEP BELOW %s" % [int(SpeedTrap.WARN), _limit_text()], Hud.TAIL)
				sound.play("ding", 1.5, -2.0)
				if autotest:
					print("[autotest] radar jammer: speed check %.0f m ahead, going %.0f km/h" % [rel, player.v * 3.6])
			elif _trap.warn < 2 and rel <= 100.0 and SpeedTrap.speeding(player.v):  # still too fast with 100 m to go
				_trap.warn = 2
				hud.pop("SLOW DOWN", "hot")
				sound.play("ding", 1.9, -3.0)
				if autotest:
					print("[autotest] radar jammer: still going %.0f km/h with %.0f m to the speed check" % [player.v * 3.6, rel])
		if rel <= 0.0:
			_trap_pass()
	elif _trap.state == "alert":
		_trap.t -= dt
		(_trap.model as CarModel).flash_lightbar(t)
		if _trap.t <= 0.0:
			_trap_pull_out()
	if not _trap.is_empty() and _trap.state != "alert" and player.z - float(_trap.z) > SpeedTrap.GONE:
		if _trap.rearm:  # (it did not count: the next one is the next place there is, not 5 to 15 km on)
			_trap_clear()
		else:
			_trap_next()


## The car is level with the patrol car: it is told how fast it was going. Too fast, and the police are after it.
func _trap_pass() -> void:
	var v := player.v
	var busy := not run.pit.is_empty() or crash != null or run.dying > 0.0
	var verdict := SpeedTrap.verdict(v, run.phase, busy)
	_trap.state = "done"
	_trap.rearm = verdict == "ignored"
	if autotest:
		print("[autotest] speed check passed at %.1f km/h (stage %d, %s): %s" % [v * 3.6, run.stage, run.phase, verdict])
	if verdict == "chase":
		_trap.state = "alert"
		_trap.t = SpeedTrap.DELAY
		hud.banner("SPEED TRAP", "%s IN A %s ZONE · THE POLICE ARE COMING" % [_speed_label(v), _limit_text()], "alert")
		sound.play("siren", 1.0, -2.0)
		_boss_music(true)
	elif verdict == "clear":
		_notify("SPEED CHECK CLEAR · %s" % _speed_label(v), "small")


## The patrol car pulls out after the car it has caught: the pursuit starts from where it stood.
func _trap_pull_out() -> void:
	var gap := clampf(player.z - (float(_trap.z) - Data.SHAPES.sedan.l * 0.5), 25.0, COP_GAP)  # (as far behind you as it stood when you went past)
	_trap_next()
	if run.phase == "cruise" and run.pit.is_empty() and crash == null and run.dying <= 0.0:
		_start_cop(gap, true)
	elif run.phase == "cruise":  # (the car has crashed or pulled in to the pumps: the police let it go)
		_boss_music(false, 3.0)


# ---------------------------------------------------------------- boss mood

## The chase music in (one of the songs, at random, fading in) or out (over `fade` seconds); the theme gives way to it
## and comes back after it (ThemeMusic.chase: asked to end a chase when none is on, it just carries on).
func _boss_music(on: bool, fade := 6.0) -> void:
	if music == null:
		return
	if on:
		music.play()
	else:
		music.stop(fade)
	theme.chase(on, fade)


## Afternoon (0) to dusk (1): the sun sinks and reddens, the sky darkens to a
## glowing horizon, the haze cools, and every car's lights come on.
var _day := {}  # DAY with the current highway's sky (set_route)
const DAY := {"sun": Color("#fff0d8"), "sun_e": 1.4, "sun_x": -32.0, "top": Color("#2b5c96"), "hor": Color("#d9d2c2"),
	"ghor": Color("#c4b69c"), "sky_e": 1.05, "amb": 0.75, "fog": Color("#cdc6b6"), "exp": 1.05}
const DUSK := {"sun": Color("#ffa86a"), "sun_e": 1.05, "sun_x": -18.0, "top": Color("#38487e"), "hor": Color("#efa070"),
	"ghor": Color("#7a5c4c"), "sky_e": 0.9, "amb": 0.7, "fog": Color("#a98a8a"), "exp": 1.08}


## The sky through the day: keyframes at set hours, blended between. Day
## keys take their sky colours from the highway's country (_day).
const TIME_KEYS := [
	[0.0, {"sun": Color("#9fb4ff"), "e": 0.22, "elev": 40.0, "top": Color("#070b18"), "hor": Color("#1c2440"), "ghor": Color("#0c0f14"), "sky": 0.3, "amb": 0.34, "fog": Color("#1c2333"), "exp": 1.18, "lights": 1.0, "far": Color(0.22, 0.25, 0.38), "haze": Color(0.12, 0.14, 0.22)}],
	[5.0, {"sun": Color("#9fb4ff"), "e": 0.22, "elev": 30.0, "top": Color("#0a1022"), "hor": Color("#26304e"), "ghor": Color("#10131a"), "sky": 0.32, "amb": 0.36, "fog": Color("#232a3c"), "exp": 1.18, "lights": 1.0, "far": Color(0.25, 0.28, 0.4), "haze": Color(0.15, 0.17, 0.26)}],
	[6.3, {"sun": Color("#ffb07a"), "e": 0.6, "elev": 3.0, "top": Color("#2c3a6a"), "hor": Color("#f0a47a"), "ghor": Color("#5a4a44"), "sky": 0.6, "amb": 0.5, "fog": Color("#a08a8c"), "exp": 1.06, "lights": 0.6, "far": Color(0.7, 0.55, 0.55), "haze": Color(0.78, 0.55, 0.48)}],
	[8.0, {"sun": Color("#fff0dc"), "e": 1.25, "elev": 24.0, "top": "day", "hor": "day", "ghor": Color("#c4b69c"), "sky": 1.0, "amb": 0.72, "fog": Color("#cdc6b6"), "exp": 1.05, "lights": 0.0, "far": Color(1, 1, 1), "haze": Color(0.85, 0.82, 0.76)}],
	[12.5, {"sun": Color("#fffaf0"), "e": 1.5, "elev": 58.0, "top": "day", "hor": "day", "ghor": Color("#c8bca4"), "sky": 1.1, "amb": 0.8, "fog": Color("#d6d2c6"), "exp": 1.02, "lights": 0.0, "far": Color(1, 1, 1), "haze": Color(0.86, 0.84, 0.8)}],
	[16.0, {"sun": Color("#fff0d8"), "e": 1.4, "elev": 32.0, "top": "day", "hor": "day", "ghor": Color("#c4b69c"), "sky": 1.05, "amb": 0.75, "fog": Color("#cdc6b6"), "exp": 1.05, "lights": 0.0, "far": Color(1, 1, 1), "haze": Color(0.85, 0.82, 0.76)}],
	[18.6, {"sun": Color("#ffa86a"), "e": 1.0, "elev": 8.0, "top": Color("#38487e"), "hor": Color("#efa070"), "ghor": Color("#7a5c4c"), "sky": 0.85, "amb": 0.62, "fog": Color("#a98a8a"), "exp": 1.08, "lights": 0.45, "far": Color(0.62, 0.46, 0.46), "haze": Color(0.72, 0.44, 0.36)}],
	[20.0, {"sun": Color("#ff7a5a"), "e": 0.35, "elev": 1.0, "top": Color("#1a2246"), "hor": Color("#b0606a"), "ghor": Color("#3a2c30"), "sky": 0.45, "amb": 0.42, "fog": Color("#5a4a5a"), "exp": 1.12, "lights": 1.0, "far": Color(0.4, 0.32, 0.4), "haze": Color(0.36, 0.26, 0.3)}],
	[21.5, {"sun": Color("#9fb4ff"), "e": 0.22, "elev": 40.0, "top": Color("#070b18"), "hor": Color("#1c2440"), "ghor": Color("#0c0f14"), "sky": 0.3, "amb": 0.34, "fog": Color("#1c2333"), "exp": 1.18, "lights": 1.0, "far": Color(0.22, 0.25, 0.38), "haze": Color(0.12, 0.14, 0.22)}],
	[24.0, {"sun": Color("#9fb4ff"), "e": 0.22, "elev": 40.0, "top": Color("#070b18"), "hor": Color("#1c2440"), "ghor": Color("#0c0f14"), "sky": 0.3, "amb": 0.34, "fog": Color("#1c2333"), "exp": 1.18, "lights": 1.0, "far": Color(0.22, 0.25, 0.38), "haze": Color(0.12, 0.14, 0.22)}],
]


func _key_val(k: Dictionary, name: String) -> Variant:
	var v: Variant = k[name]
	if v is String:  # "day": the country's own sky colour
		return _day.top if name == "top" else _day.hor
	return v


## Light the world for this hour of the day. The work is in four parts (0 the sun, 1 the sky and
## the haze, 2 the cars' and headlights' night look, 3 the scenery and the stars); `part` -1 does all four.
func _apply_time(hour: float, part := -1) -> void:
	if _day.is_empty():
		_day = DAY.duplicate()
	hour = fposmod(hour, 24.0)
	var i := 0
	while i < TIME_KEYS.size() - 2 and hour >= float(TIME_KEYS[i + 1][0]):
		i += 1
	var h0: float = TIME_KEYS[i][0]
	var h1: float = TIME_KEYS[i + 1][0]
	var a: Dictionary = TIME_KEYS[i][1]
	var b: Dictionary = TIME_KEYS[i + 1][1]
	var f := smoothstep(0.0, 1.0, (hour - h0) / maxf(h1 - h0, 0.001))
	var col := func(n: String) -> Color: return (_key_val(a, n) as Color).lerp(_key_val(b, n), f)
	var num := func(n: String) -> float: return lerpf(float(a[n]), float(b[n]), f)
	if part < 0 or part == 0:
		# the sun crosses from east to west by day; the moon hangs high at night
		var t_sun := PerfProbe.t()
		var day_t := clampf((hour - 6.0) / 14.0, 0.0, 1.0)
		_sun_yaw = lerpf(-115.0, 75.0, day_t)
		_sun.rotation_degrees = Vector3(-num.call("elev"), _sun_yaw + _sun_turned, 0.0)
		_sun.light_color = col.call("sun")
		_sun.light_energy = num.call("e")
		PerfProbe.note("time: sun", t_sun)
	var sm := _sky_mat
	var top: Color
	var hor: Color
	if part < 0 or part == 1 or part == 2:
		top = col.call("top")
		hor = col.call("hor")
	if part < 0 or part == 1:
		var t_sky := PerfProbe.t()
		var lights: float = num.call("lights")
		var sun_c: Color = col.call("sun")
		var sun_e: float = num.call("e")
		sm.set_shader_parameter("top_col", top)
		sm.set_shader_parameter("hor_col", hor)
		sm.set_shader_parameter("ground_col", col.call("ghor"))
		sm.set_shader_parameter("energy", num.call("sky"))
		sm.set_shader_parameter("glow_col", sun_c)
		sm.set_shader_parameter("night", smoothstep(0.55, 1.0, lights))
		sm.set_shader_parameter("cover", _cloud_cover)
		sm.set_shader_parameter("wind", Vector2(hour * 0.21, hour * 0.07))
		# the clouds: lit by the sun (white by day, gold and pink at its ends, the moon's grey-blue at night), shaded by the sky
		var day_k := 1.0 - smoothstep(0.3, 1.0, lights)
		var lit := Color(1.0, 0.98, 0.95).lerp(sun_c, 0.35) * clampf(sun_e / 1.3, 0.35, 1.1)
		# (at night a cloud is lit by the moon and the glow of the towns: a soft grey a little lighter than the sky round
		# it, never a dark hole in the stars)
		lit = lit.lerp(hor.lerp(Color(0.56, 0.6, 0.74), 0.5) * 1.25, 1.0 - day_k)
		var shade := top.lerp(hor, 0.6).lerp(Color(0.66, 0.69, 0.76), 0.4 * day_k) * lerpf(0.75, 0.95, day_k)
		shade = shade.lerp(hor.lerp(Color(0.4, 0.43, 0.55), 0.3) * 1.15, 1.0 - day_k)
		sm.set_shader_parameter("cloud_lit", lit)
		sm.set_shader_parameter("cloud_shade", shade)
		if dsmoke:   # (the drift tune's tyre smoke is lit as the clouds are: white in the sun, gold at its ends, grey at night)
			(dsmoke.material_override as StandardMaterial3D).albedo_color = shade.lerp(lit, 0.6) * 0.95
		var night_k: float = num.call("lights")
		_env.ambient_light_energy = num.call("amb") * lerpf(0.8, 1.0, night_k)   # (by day the sky fills the shadows less, so they read)
		_env.fog_light_color = (col.call("fog") as Color).lerp(_biome_fog, 0.55 * (1.0 - _lights))  # (by day the haze takes a tint of the country: warm dust, cool pine mist, bright sea air)
		_env.tonemap_exposure = num.call("exp") * lerpf(0.94, 1.0, night_k)
		_lights = num.call("lights")
		_env.adjustment_saturation = lerpf(1.02, 0.9, _lights)
		_env.glow_intensity = lerpf(0.45, 1.0, _lights)  # lamps bloom more in the dark
		PerfProbe.note("time: sky and environment", t_sky)
	if part < 0 or part == 2:
		var t_night := PerfProbe.t()
		CarModel.set_night(smoothstep(0.0, 1.0, _lights), _sun.global_transform.basis.z.normalized(), top, hor)
		PerfProbe.note("time: CarModel.set_night (%d materials)" % CarModel._mats.size(), t_night)
		for sp in _head_spots:
			if is_instance_valid(sp):
				sp.visible = _lights > 0.02
				sp.light_energy = 6.0 * smoothstep(0.0, 1.0, _lights)
	if part < 0 or part == 3:
		var t_sc := PerfProbe.t()
		if scenery:
			scenery.set_sky_tint(col.call("far"), col.call("haze"))
			scenery.set_night(smoothstep(0.3, 1.0, _lights))
		PerfProbe.note("time: scenery tint and night", t_sc)
		sm.set_shader_parameter("star_k", smoothstep(0.7, 1.0, _lights) * 0.9)
		_time_applied = hour


## The sun turns with the road (as the mountains and the clouds do): round a bend the light and the shadows swing
## across the car. In whole degrees, so the sky's reflections are not worked out again every frame in a bend.
var _sun_yaw := 0.0       # degrees: the sun's bearing for the hour (_apply_time)
var _sun_turned := 0.0    # degrees: how far it has been turned by the road
var _cloud_cover := 0.45  # the highway's country (_set_route)


func _turn_sun() -> void:
	var t := roundf(rad_to_deg(scenery.view_heading))
	if t != _sun_turned:
		_sun_turned = t
		_sun.rotation_degrees.y = _sun_yaw + t


## How often a part of the sky and the light is set for the hour: a quarter of the work every 0.05 s, so each
## part every 0.2 s and no frame does it all. A day passes in 12 minutes, so in a fifth of a second the colours
## move by less than one step of the 8-bit screen: setting them every frame changed nothing anyone could see,
## but cost a fifth of the frame's script time.
const TIME_STEP_EVERY := 0.05
var _time_step_t := 1.0e9    # seconds since the last part was set (a lot at first: the first call sets one)
var _time_step := 0          # which part comes next
var _time_applied := -1.0    # the hour all four parts were last set for


## Time passes while you drive: one real minute is two hours.
func _update_time(dt: float) -> void:
	if _hour_lock >= 0.0:
		_hour = _hour_lock
	else:
		_hour = fposmod(_hour + dt * (2.0 / 60.0), 24.0)
	_time_step_t += dt
	if _time_step_t < TIME_STEP_EVERY or (_hour == _time_applied and _time_step == 0):
		return  # (a held clock, --hour, is set once)
	_time_step_t = 0.0
	_apply_time(_hour, _time_step)
	_time_step = (_time_step + 1) % 4


func clock_text() -> String:
	var m := int(_hour * 60.0)
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


## Real headlight beams on the player's car (the others get light pools).
func _add_head_spots() -> void:
	_head_spots.clear()
	var sh: Dictionary = player.model.shape
	for sd in [-1.0, 1.0]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sd * sh.w * 0.32, 0.7, -sh.l + 0.2)
		sp.rotation_degrees = Vector3(-2.5, sd * -2.5, 0.0)  # along the road, dipped, each lamp angled slightly outwards
		sp.light_color = Color("#fff1d6")
		sp.spot_range = 110.0
		sp.spot_angle = 30.0
		sp.spot_attenuation = 0.45
		sp.spot_angle_attenuation = 1.6  # soft edge to the cone
		sp.shadow_enabled = false
		sp.light_cull_mask = sp.light_cull_mask & ~GarageScene.LAYER
		sp.visible = _lights > 0.02
		sp.light_energy = 6.0 * smoothstep(0.0, 1.0, _lights)
		player.model.add_child(sp)
		_head_spots.append(sp)


## The boss encounter is over (won, lost or escaped): back to daylight.
func _boss_mood_end(fade := 6.0) -> void:
	_boss_music(false, fade)


## A stage is complete: warn that the boss is coming in BOSS_WARN seconds, without
## stopping the game. Fuel stops are moved out of the way of the countdown and the
## race. (The police no longer come at the end of a stage: they come from a speed
## check, see _trap_pass. `cop` is the --cop test aid, which has them come here.)
func _begin_incoming(cop: bool) -> void:
	run.phase = "incoming"
	run.inc_t = BOSS_WARN
	run.inc_cop = cop
	_boss_music(true)
	_clear_station_for(player.v * BOSS_WARN + run.b_len + 300.0)
	var bi := Data.boss_info(run.stage)
	if cop:
		hud.banner("POLICE INCOMING", "THEY ARE COMING IN %d S" % int(BOSS_WARN), "alert")
	else:
		hud.banner(String(bi.full).to_upper() + " INCOMING", String(bi.line).to_upper(), "alert")
	sound.play("ding", 1.2, -2.0)
	if autotest:
		print("[autotest] %s incoming stage %d" % ["police" if cop else "boss", run.stage])


var _req_stage := -1  # the distance and points this stage asks for, worked out once per stage and highway
var _req_route := -1
var _req := {}


func _stage_req() -> Dictionary:
	if run.stage != _req_stage or Data.route != _req_route:
		_req_stage = run.stage
		_req_route = Data.route
		_req = Data.stage_req(run.stage).duplicate()
		if _marks_on():
			# the stage runs to its boss's place on the highway (from here, where the stage starts); the last one has no
			# points shortcut: its race finishes at the city
			_req.d = maxf(300.0, _boss_mark(run.stage) - player.z)
			if run.stage >= Data.STAGES:
				_req.p = 1 << 40
	return _req


## A highway is ROUTE_KM long, city to city (Data.route_length). Its four bosses are spread along it, the last one's
## race finishing at the city line, and the run ends when the car gets there.
const BOSS_LEAD := 400.0    # m: about how far the car goes while a boss is on its way (BOSS_WARN)
const ARRIVE_BONUS := 250   # $ for reaching the city on the first highway (more on the later and the longer ones)


func _marks_on() -> bool:
	return run != null and tut.is_empty() and Data.target_scale == 1.0


func _route_end() -> float:
	return Data.route_length()


## Where on the highway (road distance) the boss of `stage` sets off, if the stage is driven for its distance: the
## races of the four bosses end a quarter, a half, three quarters and all the way along.
func _boss_mark(stage: int) -> float:
	var n := Data.STAGES
	return _route_end() * float(mini(stage, n)) / float(n) - Data.BOSS_RACE_LENGTH - BOSS_LEAD


func _arrive() -> void:
	var ri := Data.route_info(Data.route)
	var bonus := roundi(ARRIVE_BONUS * Data.route_km() / Data.ROUTE_KM * Data.route_scale() / 10.0) * 10
	run.cash_bonus += bonus
	sound.play("chime", 1.0, 0.0)
	if autotest:
		print("[autotest] arrived in %s at %.0f m (highway %.0f km), %d bosses beaten, +$%d" % [ri.to, player.z, Data.route_km(), run.bosses, bonus])
	_end_run("Arrived in %s · +$%s" % [ri.to, Fmt.num(bonus)])


func _update_run(dt: float) -> void:
	if run == null:
		return
	if run.wrecked and run.dying <= 0.0 and crash == null:
		_start_crash()  # (a wreck that did not come in a hit crashes all the same)
	if run.dying > 0.0:
		run.dying -= dt
		if run.dying <= 0.0:
			_end_run("Car wrecked" if run.wrecked else "Out of lives")
		return
	run.invuln = maxf(0.0, run.invuln - dt)
	var d := player.v * dt
	run.dist += d
	if run.taken.has("clean"):
		run.clean_m += d
		if run.clean_m >= 1000.0:
			run.clean_m -= 1000.0
			run.cash_bonus += 150
			_notify("CLEAN KILOMETRE · +$150", "hot")
	run.time += dt
	if autotest and _odo_every > 0.0 and run.dist >= _odo_next:
		_odo_next += _odo_every
		print("[autotest] odometer %.0f m: %.0f s, mean %.0f km/h, score %d, hits %d, fuel %.1f L, stage %d" % [run.dist, run.time, run.dist / maxf(run.time, 0.1) * 3.6, run.score, run.hits, run.fuel_burnt, run.stage])
	if run.combo_t > 0.0:
		run.combo_t -= dt
		if run.combo_t <= 0.0:
			run.combo = 0
	if run.drift:
		_drift_score(dt)
	var sv := 27.8 if run.taken.has("speed_demon") else 33.0   # (the speed bonus: from 120 km/h, or 100 with Speed demon)
	if player.v > sv:
		run.speed_acc += (player.v - sv) * 1.3 * dt * _mult() * run.mods.score * float(run.mods.speed)
		if run.speed_acc >= 1.0:
			var n := int(run.speed_acc)
			run.speed_acc -= n
			_bank(n)
	if not tut.is_empty():
		_tut_update(dt)   # (no fuel to buy, speed checks, bosses or police in the tutorial)
		return
	_update_fuel(dt)
	if run == null:
		return  # ran dry
	if player.z >= _route_end() and run.phase != "boss":
		_arrive()   # the end of the highway: the city
		return
	_update_traps(dt)
	if run.phase == "cruise":
		run.stage_dist += d
		if run.rematch_t > 0.0:
			run.rematch_t -= dt
			if run.rematch_t <= 0.0:
				if _station_busy():
					run.rematch_t = 0.5  # after the fuel stop
				else:
					_start_boss(true)
					_boss_music(true)
			return
		var r := _stage_req()
		if (run.stage_dist >= r.d or run.stage_score >= r.p) and not _station_busy():
			_begin_incoming(not run.cop_due and force_cop)
	elif run.phase == "incoming":
		# the game carries on; the boss (or the police) turns up when this runs out
		var before := run.inc_t
		run.inc_t -= dt
		if ceili(run.inc_t) != ceili(before) and run.inc_t <= 3.0 and run.inc_t > 0.0:
			sound.play("ding", 1.6, -6.0)
		if run.inc_t <= 0.0:
			if run.inc_cop:
				_start_cop()
			else:
				_start_boss()
	elif run.phase == "cop":
		run.cop_t += dt
		run.siren_t -= dt
		if run.siren_t <= 0.0:
			run.siren_t = 1.1
			sound.play("siren", 1.0, -4.0)
		if run.cop_t >= _cop_time():
			run.lives = mini(Data.MAX_LIVES, run.lives + 1)
			_notify("ESCAPED · +1 LIFE", "hot")
			if run.taken.has("bribe"):
				run.cash_bonus += 500
				_notify("FRIENDS IN BLUE · +$500", "hot")
			if autotest:
				print("[autotest] cop ESCAPED, traffic pulled over %d times" % _yields)
			hud.banner("ESCAPED", "+1 LIFE", "good")
			sound.play("chime", 1.0, 0.0)
			_end_cop()
	elif run.phase == "boss":
		run.b_dist += d
		if run.b_dist >= run.b_len:
			_end_battle()


# ---------------------------------------------------------------- frame

func _sim_running() -> bool:
	return state == S.PLAY or state == S.OVER or state == S.REFUEL  # the menus show the garage instead


const IDLE_FPS := 30         # a menu or the pause screen nobody is touching is drawn this often
const IDLE_AFTER_MS := 1500  # ...once it has been left alone this long
var _last_touch_ms := 0
var _cap_now := -1


## How often to draw. Settings > Frame rate sets a ceiling; and a menu, the garage or the pause screen that
## nobody has touched for a moment is drawn 30 times a second (nothing moves there but a slow turn of the car,
## which looks the same), at full rate again the moment a finger goes down.
func _update_frame_cap() -> void:
	var want := int(Save.setting("fps_cap"))
	if autotest:
		if _cap_now == -1:
			print("[autotest] frame rate setting %d (0 = the screen's own); test runs are not limited" % want)
		want = 0  # (the tests run as fast as they can)
	if (state == S.MENU or state == S.GARAGE or state == S.PAUSED) and Time.get_ticks_msec() - maxi(_last_touch_ms, hud.last_input_ms) > IDLE_AFTER_MS:
		want = IDLE_FPS
	if want != _cap_now:
		_cap_now = want
		Engine.max_fps = want


## Paused, the game is silent: everything (the engine, the tyres, the wind, the traffic, the music) until it is resumed.
var _paused_quiet := false
var _hazards := false


func _process(delta: float) -> void:
	if (state == S.PAUSED) != _paused_quiet:
		_paused_quiet = state == S.PAUSED
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _paused_quiet)
		music.set_paused(_paused_quiet)   # (and the songs stand still: here, so that every way out of the pause lets them go on,
		theme.set_paused(_paused_quiet)   # quitting from the pause menu too, which never passes through _resume)
	# paused, the car's hazard lights flash (the pause sign says HAZARDS ON); they go off again when it drives on
	if state == S.PAUSED and player and player.model:
		player.model.set_signal(2, fmod(Time.get_ticks_msec() / 1000.0 * 1.5, 1.0) < 0.5)
		_hazards = true
	elif _hazards:
		_hazards = false
		if player and player.model:
			player.model.set_signal(0, false)
	_frame += 1
	_update_frame_cap()
	if (state == S.MENU or state == S.GARAGE) and showroom == "" and not autotest:
		_warm_step(3000)  # (the garage is where the things a run will need are built: see _warm_up_list)
	if perf:
		perf.begin()
	if showroom != "":
		scenery.update_view(_sc_base, _sc_finish, 0.0)
		_turn_sun()
		var front := showroom == "front"
		cam.fov = 55.0
		var views := {"rear": [Vector3(-9.5, 2.4, 6.0), Vector3(-1.0, 0.6, -6.0)], "front": [Vector3(9.0, 2.2, -24.0), Vector3(-1.0, 0.6, -9.0)],
			"close": [Vector3(-7.6, 1.5, 2.2), Vector3(-5.4, 0.7, -2.0)],
			"m_front": [Vector3(1.6, 1.3, -21.0), Vector3(-1.8, 0.6, -15.4)], "m_rear": [Vector3(-4.6, 1.5, -7.4), Vector3(-1.8, 0.6, -15.0)],
			"m_side": [Vector3(4.2, 1.1, -14.6), Vector3(-1.8, 0.6, -15.3)],
			"sign": [Vector3(0.0, 5.0, -398.0), Vector3(0.0, 6.4, -420.0)], "bill": [Vector3(4.0, 5.0, -232.0), Vector3(22.0, 9.4, -260.0)],
			"trees": [Vector3(9.0, 2.2, -10.0), Vector3(24.0, 4.0, -50.0)],
			"t_rear": [Vector3(-9.5, 2.4, 6.0), Vector3(-1.0, 0.6, -6.0)], "t_front": [Vector3(9.0, 2.2, -24.0), Vector3(-1.0, 0.6, -9.0)]}
		var v: Array = views.get(showroom, views.rear)
		if showroom.begins_with("cam:"):  # a free camera: cam:X,Y,Z,TX,TY,TZ[,FOV] (road space: x right, z = -distance ahead of the start)
			var cf := showroom.substr(4).split(",")
			v = [Vector3(float(cf[0]), float(cf[1]), float(cf[2])), Vector3(float(cf[3]), float(cf[4]), float(cf[5]))]
			if cf.size() > 6:
				cam.fov = float(cf[6])
		if showroom == "inspect":
			# several yaws (comma separated) step every 3 s from 7.5 s, for a set of shots in one run
			var yaws := (_inspect[1] if _inspect.size() > 1 else "35").split(",")
			var yi := clampi(int((Time.get_ticks_msec() / 1000.0 - 7.5) / 3.0), 0, yaws.size() - 1)
			var yaw := deg_to_rad(float(yaws[yi]))
			var pitch := deg_to_rad(float(_inspect[2]) if _inspect.size() > 2 else 12.0)
			var dist := float(_inspect[3]) if _inspect.size() > 3 else 7.5
			cam.fov = float(_inspect[4]) if _inspect.size() > 4 else 40.0
			var aim := _inspect_aim
			v = [aim + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist, aim]
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.global_transform = Transform3D(Basis(), v[0])
		cam.look_at(v[1])
		hud.set_play_visible(false)
		_check_shots()
		return
	_fps_t -= delta
	if _fps_t <= 0.0:
		_fps_t = 0.5
		hud.fps_label.visible = Save.setting("dev_fps")
		hud.fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if state == S.REPLAY:
		_replay_frame(delta)
		_post_speed()
		_check_shots()
		return
	var dt := minf(delta, 0.05)
	if _hitstop > 0.0:
		_hitstop -= delta
		dt *= 0.2
	if _sim_running():
		if crash and state == S.PLAY:
			# slow motion as the car lets go, easing back to real time
			dt *= lerpf(0.35, 1.0, clampf((crash.t - 0.9) / 1.4, 0.0, 1.0))
		if _live() and not autotest and crash == null and run.pit.is_empty():
			_analog_steer(minf(delta, 0.05))  # the hand is read once per frame, in real time, even in hit-stop
		if perf:
			perf.mark("input")
		var h := dt / 2.0
		for i in 2:
			t += h
			_update_player(h)
			if perf:
				perf.mark("player")
			_update_traffic(h)
			if perf:
				perf.mark("traffic")
			_update_boss(h)
			if perf:
				perf.mark("boss")
			_collisions()
			if perf:
				perf.mark("collisions")
			if state == S.PLAY:
				_update_run(h)
			if perf:
				perf.mark("run")
			if not _sim_running():
				break
	if state == S.PLAY and run:
		_record(dt)
	if perf:
		perf.mark("replay record")
	if state == S.REFUEL and run:
		_pump_frame(delta)
	var t_p := PerfProbe.t()
	_probe_gfx(delta)
	PerfProbe.note("_probe_gfx", t_p)
	t_p = PerfProbe.t()
	_damage_work(delta)
	PerfProbe.note("_damage_work", t_p)
	if _test_dent != "" and garage.car != null and garage.active and _frame > 8:
		_apply_test_dents()
	if _sim_running():
		t_p = PerfProbe.t()
		_update_time(delta)
		PerfProbe.note("_update_time", t_p)
	if perf:
		perf.mark("time of day")
	_post_speed()
	var now := Time.get_ticks_msec() / 1000.0
	if _test_crash > 0.0 and now > _test_crash and _live():
		_test_crash = -1.0
		run.lives = 1
		run.invuln = 0.0
		var other: Vehicle = null
		if not traffic.is_empty():
			# test aid: put a car alongside so the crash runs into it
			other = traffic[0]
			var lane := Data.nearest_lane(player.x)
			var nl := lane + (1 if lane < 2 else -1)
			other.lane = nl
			other.tlane = nl
			other.x = Data.LANES[nl]
			other.z = player.z + 6.0
			other.v = player.v * 0.7
			if traffic.size() > 1:  # and one on the side it will be knocked towards
				var o2: Vehicle = traffic[1]
				var l2 := lane - (nl - lane)
				if l2 >= 0 and l2 < 4:
					o2.lane = l2
					o2.tlane = l2
					o2.x = Data.LANES[l2]
					o2.z = player.z + 14.0
					o2.v = player.v * 0.6
		_hit("TEST CRASH", other)
	if not _test_touch_q.is_empty():
		var ev: InputEvent = _test_touch_q.pop_front()
		if ev:
			Input.parse_input_event(ev)
	if _test_collide_t > 0.0 and now > _test_collide_t and _live():
		_test_collide_t = -1.0
		_collision_test(_test_collide)
	if _test_replay > 0.0 and now > _test_replay:
		_test_replay = -1.0
		_open_replay()
		if _test_replay_cam != "":
			rp.cam = _test_replay_cam
		print("[autotest] replay opened, %.1f s recorded" % replay.duration())
	shake = maxf(0.0, shake - delta * 2.2)
	_flash.color.a = maxf(0.0, _flash.color.a - delta * 0.8)
	if perf:
		perf.mark("other")
	_sync_visuals(delta)
	if perf:
		perf.mark("visuals")
	_update_hud()
	if perf:
		perf.mark("hud")
	var snd_gas := ((in_gas if _live() else ap_gas) if not autotest else ap_gas) and state != S.PAUSED
	if run and run.pit.get("step", "") == "out":
		snd_gas = true  # driving itself back out onto the highway
	var snd_brake := (in_brake if _live() else ap_brake) if not autotest else ap_brake
	if _drifting and run and run.drift and (state == S.PLAY or state == S.PAUSED) and not _drift_s.is_empty():
		# the drift tune: the engine as the drift car's drivetrain has it (its revs, gear, throttle and limiter)
		sound.drive_revs(player.v, float(_drift_s.rpm), int(_drift_s.gear), float(_drift_s.throttle), bool(_drift_s.limiter), state == S.PLAY, delta)
	else:
		sound.drive(player.v, st.top, snd_gas, snd_brake, state == S.PLAY, delta)
	dsmoke.speed_scale = 0.0 if state == S.PAUSED else 1.0
	if perf:
		perf.mark("sound")
	if autotest:
		_log_t += delta
		if _log_t > 3.0:
			_log_t = 0.0
			if run:
				print("[autotest] t=%.0f stage=%d phase=%s lives=%d score=%d v=%.0fkm/h dist=%.0f cars=%d bends %.0f us" % [
					Time.get_ticks_msec() / 1000.0, run.stage, run.phase, run.lives, run.score, player.v * 3.6, run.dist, traffic.size(), _bend_us] + " (%d us of it taking on new scenery)" % _bend_flush_us)
				_bend_us = 0
				_bend_flush_us = 0
		if crash:
			print("[autotest] crash t=%.2f x=%.2f vel=%s yaw=%.2f roll=%+.3f pitch=%+.3f settled=%s cam=(%+.2f, %+.2f, %+.2f) fling=%s" % [crash.t, player.x, crash.vel, crash.yaw, crash.roll, crash.pitch, crash.settled, _cam_user.x, _cam_user.y, _cam_user.z, str(_cam_fling)])
	_hitch_monitor()
	if demo_pops and run:
		_demo_t += delta
		if _demo_t > 0.4:
			_demo_t = 0.0
			var amounts := [35, 120, 480, 1800, 6500, 24000]  # small to big: the text grows with the score
			var labels := ["PASS", "NEAR MISS", "NEAR MISS", "RAZOR PASS", "RAZOR PASS", "RAZOR PASS"]
			_demo_i = (_demo_i + 1) % amounts.size()
			_notify("%s +%s" % [labels[_demo_i], Fmt.num(amounts[_demo_i])], "hot" if amounts[_demo_i] >= 1000 else "", amounts[_demo_i])
	_check_shots()


## The simulation's state in one line, to compare two builds exactly (see --state-log).
func _print_state() -> void:
	var sx := 0.0
	var sz := 0.0
	var sv := 0.0
	var svx := 0.0
	for c in traffic:
		sx += c.x
		sz += c.z
		sv += c.v
		svx += c.vx
	var r := ""
	if run:
		r = " | score=%d lives=%d dist=%.4f stage=%d phase=%s combo=%d fuel=%.4f" % [run.score, run.lives, run.dist, run.stage, run.phase, run.combo, run.fuel]
	print("[state] f=%d player x=%.6f z=%.6f v=%.6f vx=%.6f yaw=%.6f course=%.6f | traffic n=%d x=%.6f z=%.6f v=%.6f vx=%.6f%s" % [
		_frame, player.x, player.z, player.v, player.vx, player.yaw, player.course, traffic.size(), sx, sz, sv, svx, r])


# ---------------------------------------------------------------- the hitch log (Settings > DEV > Hitch log)

const HITCH_LOG_MS := 45.0
var _hm_last := 0       # when the last frame ended, microseconds
var _hm_count := 0      # how many frames took HITCH_LOG_MS or more since it was switched on, and the worst
var _hm_worst := 0.0
var _hm_until := 0.0    # the message stays up until then (seconds on the clock)


## With the developer tool on, says on the screen when a frame takes much longer than it should (the time from one frame
## to the next, so the graphics card and the phone are in it, not only the game) and what the game noted in it (see
## PerfProbe.note: a car being built, a mesh being put in, the save being written). A frame with nothing noted was the
## engine, the graphics card or the phone: a shader being compiled the first time something is drawn, say.
func _hitch_monitor() -> void:
	var on := bool(Save.setting("dev_hitch"))
	PerfProbe.on = on or (perf != null and perf.hitch_ms > 0.0)
	if not on:
		_hm_last = 0
		if hud.hitch_label.visible:
			hud.hitch_label.visible = false
		if not (perf != null and perf.hitch_ms > 0.0):
			PerfProbe.events.clear()
		return
	var now := Time.get_ticks_usec()
	var clock := float(Time.get_ticks_msec()) / 1000.0
	# (a frame is expected to take as long as the frame rate cap says: a hitch is well over that)
	var limit := maxf(HITCH_LOG_MS, 1500.0 / float(_cap_now) if _cap_now > 0 else 0.0)
	if _hm_last > 0 and _frame > 120 and state == S.PLAY:
		var gap := float(now - _hm_last) / 1000.0
		if gap >= limit and gap < 20000.0:
			_hm_count += 1
			_hm_worst = maxf(_hm_worst, gap)
			var ev: Array = PerfProbe.events.duplicate()
			ev.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
			var what := ""  # (what the game noted that was big enough to matter: a car being built, a mesh being put in...)
			var all := ""
			for e: Array in ev.slice(0, 4):
				var one := "%s %.0f" % [String(e[0]).strip_edges().trim_prefix("_").replace("_", " "), float(e[1])]
				all += ("; " if all != "" else "") + "%s %.1f" % [String(e[0]).strip_edges(), float(e[1])]
				if float(e[1]) >= maxf(2.0, gap * 0.1) and what.length() < 60:
					what += (" | " if what != "" else "") + one
			hud.hitch_label.text = "HITCH %.0f ms\n%s\n%d so far, the worst %.0f ms" % [gap, what if what != "" else "none of the game's work: the engine, graphics or phone", _hm_count, _hm_worst]
			hud.hitch_label.visible = true
			_hm_until = clock + 7.0
			print("[hitch] %.0f ms in a run (noted: %s)" % [gap, all if all != "" else "nothing"])
	_hm_last = Time.get_ticks_usec()
	PerfProbe.events.clear()
	if hud.hitch_label.visible and clock > _hm_until:
		hud.hitch_label.visible = false


func _check_shots() -> void:
	if _test_nohud and hud.visible:
		hud.visible = false
	for sf in _shot_frames:
		if sf[0] == _frame:
			get_viewport().get_texture().get_image().save_png(sf[1])
	if _state_log > 0 and _frame % _state_log == 0:
		_print_state()
	if perf and perf.end_frame():
		var tms: Array = []
		for c in traffic:
			if c.model and c.model.visible:
				tms.append(c.model)
		perf.report(self, player.model, tms, scenery, hud.mirror.get("_vp") as SubViewport if hud and hud.mirror else null)
	if idcolor and burst.size() == 3 and Time.get_ticks_msec() / 1000.0 > burst[0] and burst[1] > 0:
		if _id_log == null:
			_id_log = FileAccess.open(burst[2] + "/log.txt", FileAccess.WRITE)
		var line := "%d" % _burst_i
		for c in traffic:
			var wp := c.model.global_position + Vector3(0, 0.7, -c.l / 2.0)
			if not cam.is_position_behind(wp):
				var sp := cam.unproject_position(wp)
				line += " %d:%.0f:%.0f:%.0f" % [c.get_meta("id", 0), c.z - player.z, sp.x, sp.y]
		_id_log.store_line(line)
		_id_log.flush()
	if burst.size() == 3 and Time.get_ticks_msec() / 1000.0 > burst[0] and burst[1] > 0:
		get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [burst[2], _burst_i])
		_burst_i += 1
		burst[1] -= 1
	for sh in shots:
		if sh[0] > 0.0 and Time.get_ticks_msec() / 1000.0 > sh[0]:
			sh[0] = -1.0
			get_viewport().get_texture().get_image().save_png(sh[1])
	if auto_quit > 0.0 and Time.get_ticks_msec() / 1000.0 > auto_quit:
		print("[autotest] done")
		get_tree().quit()


func _place(c: Vehicle, delta: float) -> void:
	c.model.spin(c.v, delta)
	if c.wreck:
		# a car that has been hit slides and spins about its middle, its body rocking on its springs
		c.model.set_crash_pose(c.x, c.wreck.yaw, -(c.z - player.z), c.wreck.roll, c.wreck.pitch)
	else:
		c.model.position = Vector3(c.x, 0.0, -(c.z - player.z))
		# a car points where it is going (none of them can move sideways while stopped)
		c.model.rotation.y = -(c.yaw if c == player else atan2(c.vx, maxf(c.v, 1.0)))
	c.model.set_wheel_steer(_steer_vis / 7.0 if c == player else (0.0 if c.wreck else clampf(atan2(c.vx, maxf(c.v, 1.0)) * 2.5, -0.5, 0.5)))
	c.model.set_brake(c.braking)
	var dir := 0
	if c.tlane >= 0 and c.tlane != c.lane:
		dir = -1 if Data.LANES[c.tlane] < c.x else 1
	c.model.set_signal(dir, fmod(t * 2.6, 1.0) < 0.55)


## The hit boxes as lines at the height of the beltline (developer tool).
func _draw_hitboxes() -> void:
	if _hitbox_mi == null:
		_hitbox_mesh = ImmediateMesh.new()
		_hitbox_mi = MeshInstance3D.new()
		_hitbox_mi.mesh = _hitbox_mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.25, 0.9)
		m.no_depth_test = true
		_hitbox_mi.material_override = m
		_hitbox_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_hitbox_mi)
	_hitbox_mesh.clear_surfaces()
	_hitbox_mi.visible = show_hitboxes or Save.setting("dev_hitbox")
	if not _hitbox_mi.visible:
		return
	var all: Array[Vehicle] = traffic.duplicate()
	all.append(player)
	if boss:
		all.append(boss)
	_hitbox_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for c in all:
		if absf(c.z - player.z) > 90.0:
			continue
		for part in _outline(c):
			var n := part.size()
			for i in n:
				var a := part[i]
				var b := part[(i + 1) % n]
				_hitbox_mesh.surface_add_vertex(Vector3(a.x, 0.85, -(a.y - player.z)))
				_hitbox_mesh.surface_add_vertex(Vector3(b.x, 0.85, -(b.y - player.z)))
	_hitbox_mesh.surface_end()


## The highway's bends on screen (RoadCurve, RoadBend). The scenery bends in its shaders; the cars (and the speed check's
## patrol car, and the scenery's text and cars) are moved whole onto the bent road just before the frame is drawn, and put
## back first thing in the next frame, so that everything the game works out stays in the road's own straight terms.
var _bent: Array = []   # [node, its transform before it was moved]


class _BendHook extends Node:
	var fn: Callable

	func _process(_d: float) -> void:
		fn.call()


func _add_bend_hooks() -> void:
	var pre := _BendHook.new()
	pre.fn = _bend_restore
	pre.process_priority = -100000   # (before anything else this frame)
	pre.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pre)
	var post := _BendHook.new()
	post.fn = _bend_apply
	post.process_priority = 100000   # (after everything else, just before drawing)
	post.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(post)


func _bend_restore() -> void:
	for e in _bent:
		if is_instance_valid(e[0]):
			(e[0] as Node3D).transform = e[1]
	_bent.clear()


func _bend_apply() -> void:
	if scenery == null:
		return
	var t0 := Time.get_ticks_usec()
	scenery.flush_bend()
	_bend_flush_us += Time.get_ticks_usec() - t0
	var bend: bool = scenery.road.on and not scenery.bend_flat   # (on a straight stretch nothing needs moving)
	var tab := scenery.bend_tab
	for n in scenery.rigid:
		if is_instance_valid(n):
			var kept := _far_shrink(n) if n is CarModel else false
			if bend:
				_bend_one(n, tab, kept)
	for c in get_children():
		if c is CarModel:
			var kept := _far_shrink(c)
			if bend:
				_bend_one(c, tab, kept)
		elif bend and c.has_meta("bend_rigid"):
			_bend_one(c, tab)
	_bend_us += Time.get_ticks_usec() - t0


## Cars are drawn out to CarModel.DRAW_DISTANCE and added and taken away beyond it. So that one never pops into view
## out of the light haze, over the last FAR_SHRINK metres a car is drawn smaller and smaller, down to nothing (it is a
## few pixels wide there, so it reads as fading out of the haze). The renderer's own fading does not work on phones (the
## Mobile renderer leaves it out), and this costs nothing on the graphics side. Undone with the bends (_bend_restore).
const FAR_SHRINK := 70.0


func _far_shrink(n: Node3D) -> bool:
	if not n.is_visible_in_tree():
		return false
	var d := n.global_position.distance_to(cam.global_position)
	var k := (CarModel.DRAW_DISTANCE - d) / FAR_SHRINK
	if k >= 1.0:
		return false
	_bent.append([n, n.transform])
	var s := smoothstep(0.0, 1.0, maxf(k, 0.0)) * 0.98 + 0.02
	n.transform = Transform3D(n.transform.basis * Basis.from_scale(Vector3(s, s, s)), n.transform.origin)
	return true


var _bend_us := 0   # (test aid: time spent on the bends, printed with the autotest's log)
var _bend_flush_us := 0


func _bend_one(n: Node3D, tab: PackedFloat32Array, kept := false) -> void:
	if not n.is_visible_in_tree():
		return
	if not kept:   # (already kept by _far_shrink)
		_bent.append([n, n.transform])
	n.global_transform = RoadCurve.xform(tab, n.global_transform)


func _sync_visuals(delta: float) -> void:
	scenery.update_view(player.z, finish_z, delta)
	_turn_sun()
	_place_traps(player.z)
	if show_hitboxes or _hitbox_mi != null or Save.setting("dev_hitbox"):
		_draw_hitboxes()
	for c in traffic:
		_place(c, delta)
	if boss:
		_place(boss, delta)
	_place(player, delta)
	if crash:
		player.model.set_crash_pose(player.x, crash.yaw, 0.0, crash.roll, crash.pitch)
		_crash_marks()
	else:
		# the body on its springs: it leans out of a turn and dips its nose as it slows (the way the car is pushed: round
		# the turn at speed x the rate it turns, along it at the change of speed), and rocks when a blow kicks it
		if _drifting and run and run.drift and _live() and not _drift_s.is_empty():
			# the drift tune: the body rolls and pitches as the drift car's own springs do (DriftModel: s.roll, s.pitch);
			# _sway is left with only what a blow gave it, rocking out
			if _sway:
				_sway.sway(0.0, 0.0, delta)
			_body_roll = float(_drift_s.roll) + (_sway.roll if _sway else 0.0)
			_body_pitch = float(_drift_s.pitch) + (_sway.pitch if _sway else 0.0)
			var ty := _drift_tyres()
			_drift_marks(ty.x, delta)
			sound.set_squeal(ty.y, delta, player.v)
			_drift_smoke(ty.z)
			_dsm_last = ty
		else:
			if _sway:
				var lat := player.v * player.yaw_rate
				if run and run.drift and _live() and not _drift_s.is_empty():
					lat = float(_drift_s.lat)  # (the drift tune's tyres: sideways in the car's own frame, sliding or not)
				_sway.sway(player_accel, lat, delta)
			_body_roll = _sway.roll if _sway else 0.0
			_body_pitch = _sway.pitch if _sway else 0.0
			var sliding := 0.0   # the drift tune: how hard the rear tyres are sliding or spinning
			if run and run.drift and _live() and not _drift_s.is_empty() and player.v > 6.0:
				sliding = clampf(maxf((float(_drift_s.slide) - 0.25) / 0.75, float(_drift_s.spin) * 0.8), 0.0, 1.0)
			_drift_marks(sliding, delta)
			if dsmoke.emitting:
				dsmoke.emitting = false
			_dsm_last = Vector3.ZERO
		player.model.set_roll(_body_roll)
		player.model.set_pitch(_body_pitch)
	skids.update_view(player.z)
	var cam_mode: String = Save.data.cam.mode
	hud.set_speedo_visible(cam_mode != "cockpit")
	player.model.set_inside(cam_mode == "cockpit")  # (a car with its own interior shows it from outside, the driver's view from inside)
	# Invulnerability used to blink the car on and off, which in the chase view
	# looked like a car popping in and out at the centre of the road. Now a
	# soft glow pulses on the road under the car instead.
	player.model.visible = not idcolor
	player.model.set_ghost(run != null and run.invuln > 0.0 and run.dying <= 0.0, t)
	player.model.set_gauges(player.v * 3.6 / 300.0, sound.rpm / CabinParts.tach_max(sound.redline))
	# the wheel in the car turns with your hand however fast you go (at a crawl, with the road wheels)
	var hand := _steer_cmd * 1.5 if (_live() and not autotest) else 0.0
	var phys := player.steer * 7.0
	var vis_to := hand if absf(hand) > absf(phys) else phys
	_steer_vis = lerpf(_steer_vis, clampf(vis_to, -2.6, 2.6) if crash == null else 0.0, 1.0 - exp(-delta * 30.0))
	player.model.set_steer(_steer_vis)
	hud.set_feel(_steer_cmd if (_live() and not autotest) else 0.0, player.yaw, _feel_load)
	_feel_haptics(delta)
	player.model.set_gear(sound.gear, delta)
	var sp := _speed_text()
	var trip: String
	if run:
		var fuel_i := ceili(run.fuel)
		if fuel_i != _trip_fuel:
			_trip_fuel = fuel_i
			_trip_text = "Fuel %d L" % fuel_i
		trip = _trip_text
	else:
		trip = "%.1f km" % (player.z / 1000.0)
	player.model.set_display(sound.gear, sp[0], sp[1], trip)
	# rear-view mirror camera: above the tail of the car, looking back
	var sh: Dictionary = player.model.shape
	var eye := Transform3D(Basis.looking_at(Vector3(0.0, -0.045, 1.0)), Vector3(0.0, float(sh.t) * 0.92, 0.45))
	hud.mirror.half_rate = Save.setting("gfx") != "high"
	hud.mirror.update_view(player.model.global_transform * eye)
	dust.position = Vector3(player.x, 0.2, 0.0)
	dust.emitting = on_shoulder and player.v > 8.0
	_update_camera(delta, cam_mode)


## Tyre marks and smoke while the crashed car slides on its wheels.
func _crash_marks() -> void:
	var c := crash
	var h := Vector2(sin(c.yaw), cos(c.yaw))
	var sl := absf(c.vel.dot(Vector2(h.y, -h.x)))
	var sliding := c.vel.length() > 1.0  # (its rear wheels are locked and the fronts are braking at their limit)
	var contacts := player.model.wheel_contacts()
	for i in contacts.size():
		if sliding:
			skids.add_point(i, contacts[i].x, player.z - contacts[i].z, clampf(maxf(sl, c.vel.length() * 0.3) / 6.0, 0.4, 1.0))
		else:
			skids.lift(i)
	smoke.emitting = sliding or c.vel.length() > 3.0 or c.settled
	smoke.position = Vector3(player.x, 0.3, -player.l * 0.5)
	if c.settled:  # the wrecked engine smokes once it comes to rest
		var h3 := Vector2(sin(c.yaw), cos(c.yaw))
		smoke.position = Vector3(player.x + h3.x * player.l * 0.35, 0.7, -player.l * 0.5 - h3.y * player.l * 0.35)


var _trip_fuel := -1          # the litres in the tank as the dash's screen last said it
var _trip_text := ""
var _speed_n := -1            # the speed shown last time, and its text
var _speed_mph := false
var _speed_arr: Array = ["0", "KM/H"]


## [the speed, its unit] as text. The same array comes back while the number is the same: do not change it.
func _speed_text() -> Array:
	var mph: bool = Save.setting("units") == "mph"
	var n := roundi(player.v * (2.23694 if mph else 3.6))
	if n != _speed_n or mph != _speed_mph:
		_speed_n = n
		_speed_mph = mph
		_speed_arr = [str(n), "MPH" if mph else "KM/H"]
	return _speed_arr


func _shake_k() -> float:
	return 1.0 if Save.setting("shake") else 0.0


func _vib(ms: int) -> void:
	if Save.setting("haptics"):
		Input.vibrate_handheld(ms)


## What the car feels like through the phone: a rumble-strip buzz on the verge
## (quicker the faster you go) and a faint tremble when the tyres are working at
## their limit, so you can feel the grip run out before the car runs wide.
func _feel_haptics(delta: float) -> void:
	if not Save.setting("haptics") or not _live() or autotest:
		return
	_rumble_t -= delta
	if on_shoulder and player.v > 8.0 and _rumble_t <= 0.0:
		_rumble_t = clampf(3.2 / player.v, 0.05, 0.16)
		Input.vibrate_handheld(22, 0.6)
	_slide_t -= delta
	if _feel_load > 0.93 and not on_shoulder and _slide_t <= 0.0:
		_slide_t = 0.11
		Input.vibrate_handheld(14, 0.3)


## Portrait or landscape, chosen in Settings. The screen is locked to it, so
## turning the phone never switches orientation by accident.
func _apply_orientation() -> void:
	var land: bool = Save.setting("orientation") == "landscape"
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE if land else DisplayServer.SCREEN_PORTRAIT)
	get_tree().root.content_scale_size = Vector2i(1280, 720) if land else Vector2i(720, 1280)
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(_test_win if _test_win != Vector2i.ZERO else (Vector2i(768, 432) if land else Vector2i(432, 768)))
	if hud:
		hud.layout_pedals()


func _update_camera(delta: float, mode: String) -> void:
	if mode == "inspect":  # test view (--cam=inspect): looks across the cabin from the back seat
		var e: Vector3 = player.model.cockpit_eye()
		var from := Vector3(-e.x + 0.15, e.y + 0.05, e.z + 0.75)
		cam.near = 0.02
		cam.fov = 75.0
		cam.global_transform = player.model.body_node().global_transform * Transform3D(Basis.looking_at(Vector3(e.x * 0.6, e.y - 0.35, e.z - 0.7) - from), from)
		return
	if crash and state != S.REPLAY:
		player.model.set_cabin_view(false)
		if not _cam_drag.is_empty() and delta > 0.0:
			_cam_vel = _cam_vel.lerp(_cam_moved / delta, 0.5)
			_cam_moved = Vector2.ZERO
		# a flick of the player's keeps it turning, dying away
		if _cam_drag.is_empty() and _cam_fling != Vector2.ZERO:
			_cam_user.x += _cam_fling.x * delta
			_cam_user.y = clampf(_cam_user.y + _cam_fling.y * delta, CRASH_CAM_EL_MIN - CRASH_CAM_EL, CRASH_CAM_EL_MAX - CRASH_CAM_EL)
			_cam_fling *= exp(-2.5 * delta)
			if _cam_fling.length() < 0.02:
				_cam_fling = Vector2.ZERO
		# left alone it swings round from behind to a rear three-quarter view, then turns slowly (towards the middle of
		# the road, so it never ends up out on the verge); while the player moves it, it waits
		_cam_idle += delta
		if _cam_idle > 4.0:
			_cam_drag.clear()  # (a lift of the finger that never reached us: a finger held still for that long has let go)
		if _cam_drag.is_empty() and _cam_fling == Vector2.ZERO and _cam_idle > 1.5:
			_crash_cam_t += delta
		var ang := _crash_cam_dir * (0.9 * smoothstep(0.0, 3.5, _crash_cam_t) + 0.04 * _crash_cam_t) + _cam_user.x
		var el := clampf(CRASH_CAM_EL + _cam_user.y, CRASH_CAM_EL_MIN, CRASH_CAM_EL_MAX)
		var dist := CRASH_CAM_DIST * exp(_cam_user.z)
		_orbit_cam(ang, dist * cos(el), dist * sin(el))
		return
	var cfg := Save.cam(mode)
	# portrait keeps the horizontal field of view; landscape keeps a vertical one
	var land := get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if land else Camera3D.KEEP_WIDTH
	var fov_k := 0.82 if land else 1.0
	var speed_k := clampf(player.v / 70.0, 0.0, 1.0)
	# the cockpit looks a little lower than the road, so the wheel and dials are in view
	var pitch := Basis(Vector3.RIGHT, deg_to_rad(float(cfg.angle) - ((4.0 if land else 1.0) if mode == "cockpit" else 0.0)))
	cam_x = lerpf(cam_x, (_cg_of().x if _cam_on_cg() else player.x) * 0.62, minf(1.0, delta * 3.5))
	sound.set_interior(mode == "cockpit")
	player.model.set_cabin_view(mode == "cockpit")
	if mode == "chase" and run and not run.pit.is_empty():
		# at the fuel stop: drop under the canopy and follow the car right in
		cam.near = 0.3
		cam.fov = cfg.fov * fov_k
		cam_x = lerpf(cam_x, player.x - 1.2, minf(1.0, delta * 3.0))
		var low := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
		cam.global_transform = Transform3D(low, Vector3(cam_x, 3.0, 7.2))
		return
	if mode == "chase" and run and (run.drift or not _dc_still()):
		_drift_cam(delta, cfg, pitch, speed_k, fov_k)
		return
	if mode == "chase":
		# high chase view so the next few cars are readable
		cam.near = 0.5
		cam.fov = (cfg.fov + 12.0 * speed_k) * fov_k
		var jitter := Vector3.ZERO
		if shake > 0.0:
			jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.35 * shake * _shake_k()
		cam.global_transform = Transform3D(pitch, Vector3(cam_x, cfg.height - 0.6 * speed_k, cfg.dist - 1.2 * speed_k) + jitter)
		return
	# hood and cockpit ride on the car body, so they lean and dip with it
	cam.near = 0.05
	cam.fov = (cfg.fov + 8.0 * speed_k) * fov_k
	var eye: Vector3 = player.model.cockpit_eye() if mode == "cockpit" else player.model.hood_eye()
	eye += Vector3(0, cfg.height, -cfg.dist)
	var buzz := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * (0.003 * speed_k + 0.04 * shake) * _shake_k()
	if run and (run.drift or _dc_look != 0.0):
		# the drift tune: the driver's eyes go a little the way the car is going, not only where its nose points
		var want := clampf(-DC_LOOK * DriftModel.angle(player), -DC_LOOK_MAX, DC_LOOK_MAX) if run.drift and (crash == null or state == S.REPLAY) else 0.0
		var r := _spring(_dc_look, _dc_look_v, want, DC_LOOK_W, delta)
		_dc_look = r.x if absf(r.x) > 0.0005 or absf(want) > 0.0 else 0.0
		_dc_look_v = r.y
		pitch = Basis(Vector3.UP, _dc_look) * pitch
	cam.global_transform = player.model.body_node().global_transform * Transform3D(pitch, eye + buzz)


## The drift tune's chase view: the camera rides behind the car's centre of mass on a spring, turned the way the car is
## going (its course: where the centre of mass is heading, never where the nose points), so in a drift it looks down
## the road the car is sliding along and shows the car's side at its angle, and the swing from one side to the other is
## the car turning in the picture, not the picture turning. It follows the course closely (DC_W: about half a second
## behind) and nothing in it changes sign as the car swings over, so a run of linked drifts is an even sweep from side
## to side with no jolt at each transition. It lags a little on the car's speeding up and slowing down, and the field
## of view opens a few degrees with the drift and holds open through the transitions of a run of them (the widest angle
## of the last moment or so, _dc_env), closing again once the car runs straight. Driving straight it is the ordinary
## chase view (the same height, distance, angle and field of view from Camera settings), so it eases in and out of
## drifts with no jump.
const DC_YAW_MAX := 0.22    # rad: the most the view turns from straight down the road (so the road ahead stays in view)
const DC_W := 4.5           # rad/s: how quickly it follows (a critically damped spring)
const DC_FOV := 5.0         # degrees more field of view in a full drift ...
const DC_ENV := 0.3         # ... held through a transition: the angle it goes by falls at most this fast (rad/s)
const DC_LOOK := 0.45       # the share of the drift angle the hood and cockpit views look into a drift (the driver's
                            # eyes towards where the car is going) ...
const DC_LOOK_MAX := 0.3    # ... and the most (rad)
const DC_LOOK_W := 8.0      # rad/s: how quickly they look round (with the car swinging over)
var _dc_env := 0.0
var _dc_yaw := 0.0
var _dc_yaw_v := 0.0
var _dc_z := 0.0
var _dc_z_v := 0.0
var _dc_fov := 0.0
var _dc_look := 0.0
var _dc_look_v := 0.0


func _dc_still() -> bool:
	return _dc_yaw == 0.0 and _dc_fov == 0.0 and _dc_z == 0.0


func _drift_cam(delta: float, cfg: Dictionary, pitch: Basis, speed_k: float, fov_k: float) -> void:
	var on := run.drift and (crash == null or state == S.REPLAY) and player.v > 2.0
	var ang := DriftModel.angle(player) if on else 0.0
	var want_yaw := clampf(player.course, -DC_YAW_MAX, DC_YAW_MAX) if on else 0.0
	var r := _spring(_dc_yaw, _dc_yaw_v, want_yaw, DC_W, delta)
	_dc_yaw = r.x
	_dc_yaw_v = r.y
	var want_z := clampf(player_accel * 0.08, -0.4, 0.7) if on else 0.0   # (speeding up it drops back a little; braking, it closes in)
	r = _spring(_dc_z, _dc_z_v, want_z, 2.5, delta)
	_dc_z = r.x
	_dc_z_v = r.y
	_dc_env = maxf(absf(ang), _dc_env - DC_ENV * delta)
	_dc_fov = lerpf(_dc_fov, DC_FOV * smoothstep(0.1, 0.5, _dc_env) * smoothstep(8.0, 20.0, player.v), minf(1.0, delta * 2.5))
	if not run.drift and absf(_dc_yaw) < 0.0005 and absf(_dc_yaw_v) < 0.001 and _dc_fov < 0.02 and absf(_dc_z) < 0.005:
		_dc_yaw = 0.0
		_dc_yaw_v = 0.0
		_dc_fov = 0.0
		_dc_z = 0.0
		_dc_z_v = 0.0
	cam.near = 0.5
	cam.fov = (cfg.fov + 12.0 * speed_k + _dc_fov) * fov_k
	var jitter := Vector3.ZERO
	if shake > 0.0:
		jitter = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.35 * shake * _shake_k()
	# round the car's middle (with the tune, its centre of mass, which the tail swings out round): turned by the view's
	# yaw, the ordinary chase view's place behind it (behind the rear bumper with the car straight)
	var ahead := player.l * 0.5   # (how far the middle is ahead of the rear bumper, along the car and along the road)
	var along := ahead
	if _cam_on_cg():
		ahead = _cg_ahead()
		along = _cg_of().y - player.z
	var mid := Vector3(cam_x, 0.0, -along)
	var back := float(cfg.dist) - 1.2 * speed_k + _dc_z + ahead
	var off := Vector3(-sin(_dc_yaw) * back, float(cfg.height) - 0.6 * speed_k, cos(_dc_yaw) * back)
	cam.global_transform = Transform3D(Basis(Vector3.UP, -_dc_yaw) * pitch, mid + off + jitter)


## The chase views follow the drift tune's car by its centre of mass (_cg_of), not its rear bumper: in a drift the tail
## swings out round the middle of the car, and a view riding on the tail would swing with it. (In a crash, and a replay's
## crashed frames, they follow the wreck as ever.)
func _cam_on_cg() -> bool:
	return run != null and (run.drift or _dr_off > 0.0) and (not _rp_crash if state == S.REPLAY else crash == null)


## A critically damped spring (angle or distance x, its rate v) going to `want` at w rad/s for dt: smooth, no overshoot.
static func _spring(x: float, v: float, want: float, w: float, dt: float) -> Vector2:
	var n := maxi(1, ceili(dt / 0.02))
	var h := dt / float(n)
	for _i in n:
		v += (w * w * (want - x) - 2.0 * w * v) * h
		x += v * h
	return Vector2(x, v)


## Speed blur strength for the High graphics pass.
func _post_speed() -> void:
	if _post.material != _post_mat:
		return
	var k := 0.0
	var mode: String = rp.cam if state == S.REPLAY else Save.data.cam.mode
	if (state == S.PLAY or state == S.REPLAY) and crash == null and mode in ["chase", "hood", "cockpit"]:
		k = clampf((player.v - 22.0) / maxf(float(st.top) - 22.0, 1.0), 0.0, 1.0) * (0.6 if mode == "cockpit" else 1.0)
	_blur = lerpf(_blur, k, 0.08)
	if _blur != _blur_set:  # (once it has settled it is not sent to the shader again and again)
		_blur_set = _blur
		_post_mat.set_shader_parameter("speed", _blur)
	# the sun's glare: where the sun is on the screen, and how strong (none at night, nor with the sun high or behind)
	var sk := 0.0
	var to_sun := _sun.global_transform.basis.z.normalized()
	var far_pt := cam.global_position + to_sun * 1000.0
	var suv := Vector2(0.5, -1.0)
	if (state == S.PLAY or state == S.REPLAY) and not cam.is_position_behind(far_pt) and to_sun.y > -0.02:
		var vs := get_viewport().get_visible_rect().size
		suv = cam.unproject_position(far_pt) / vs
		var edge := minf(minf(suv.x, 1.0 - suv.x), minf(suv.y, 1.0 - suv.y))
		sk = smoothstep(-0.05, 0.08, edge) * (1.0 - smoothstep(0.3, 1.0, _lights)) * (1.0 - smoothstep(0.45, 0.8, to_sun.y))
	if absf(sk - _glare_set) > 0.002 or sk > 0.0:
		_glare_set = sk
		_post_mat.set_shader_parameter("sun_k", sk)
		_post_mat.set_shader_parameter("sun_uv", suv)
		_post_mat.set_shader_parameter("sun_col", _sun.light_color)


## Look at the player's car from `ang` radians round from straight behind.
func _orbit_cam(ang: float, radius: float, height: float) -> void:
	var centre := Vector3(player.x, 0.7, -player.l * 0.5)
	cam.near = 0.1
	cam.fov = 60.0
	var land := get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if land else Camera3D.KEEP_WIDTH
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.25 * shake * _shake_k()
	var from := centre + Vector3(sin(ang) * radius, height, cos(ang) * radius)
	from.x = clampf(from.x, -Data.RAIL - 1.0, Data.RAIL + 1.0)
	cam.global_transform = Transform3D(Basis.looking_at(centre - from), from + jitter)


var _hud_score := -1          # text that only changes when its number does, kept between frames
var _hud_score_s := ""
var _hud_combo := -1
var _hud_mult_s := ""
var _hud_fuel_l := -1
var _hud_fuel_s := ""
var _hud_minute := -1
var _hud_clock_s := ""
var _hud_stage := -1          # ...and what only changes with the stage and the highway
var _hud_route := -1
var _hud_title := ""
var _hud_boss_sub := ""


func _update_hud() -> void:
	if run == null:
		return
	if run.score != _hud_score:
		_hud_score = run.score
		_hud_score_s = Fmt.num(run.score)
	if run.combo != _hud_combo:
		_hud_combo = run.combo
		_hud_mult_s = "x%.1f" % _mult()
	var fuel_l := ceili(run.fuel)
	if fuel_l != _hud_fuel_l:
		_hud_fuel_l = fuel_l
		_hud_fuel_s = "%d L" % fuel_l
	var minute := int(_hour * 60.0)
	if minute != _hud_minute:
		_hud_minute = minute
		_hud_clock_s = clock_text()
	var sp := _speed_text()
	_fuel_track()
	var d := {
		"score": _hud_score_s,
		"mult": _hud_mult_s,
		"combo_on": run.combo > 0,
		"combo_frac": run.combo_t / run.combo_time if run.combo > 0 else 0.0,
		"lives": run.lives,
		"max_lives": maxi(3 + Save.perm_level("lives"), run.lives),
		"kmh": sp[0],
		"unit": sp[1],
		"gear": sound.gear,
		"rpm": sound.rpm / sound.redline,
		"fast": player.v > 33.0,
		"drift": _drift_text(),
		"boss": run.phase == "boss",
		"cop": run.phase == "cop",
		"inf": Save.setting("dev_lives") or godmode,
		"fuel": run.fuel / maxf(st.tank, 1.0),
		"fuel_l": _hud_fuel_s,
		"trk_on": _trk_on,
		"trk_entry": _trk_entry,
		"trk_pumps": _trk_pumps,
		"clock": _hud_clock_s,
	}
	if run.drift:
		var dr := _drift_hud()
		if not dr.is_empty():
			d["dr"] = dr
		if _drifting and not _drift_s.is_empty():
			# the drift tune's drivetrain: its gear and revs, and the limiter
			d["gear"] = int(_drift_s.gear)
			d["gear_dr"] = int(_drift_s.gear)
			d["rpm"] = float(_drift_s.rpm) / maxf(float(_drift_s.redline), 1.0)
			d["lim"] = bool(_drift_s.limiter)
	if not tut.is_empty():
		d.merge({"title": "TUTORIAL", "sub": "STEP %d OF %d" % [mini(int(tut.i) + 1, TUT_STEPS.size()), TUT_STEPS.size() + 1], "l1": "STEP", "l2": "PTS",
			"f1": float(tut.i) / float(TUT_STEPS.size() + 1), "f2": clampf(run.score / 1500.0, 0.0, 1.0), "v1": "%d/%d" % [mini(int(tut.i) + 1, TUT_STEPS.size()), TUT_STEPS.size() + 1], "v2": Fmt.num(run.score),
			"done1": false, "done2": false})
	elif run.phase == "cop":
		var gp: float = maxf(0.0, player.z - (boss.z + boss.l)) if boss else 99.0
		d.merge({"title": "POLICE PURSUIT", "sub": "ESCAPE IN %d S" % ceili(maxf(0.0, _cop_time() - run.cop_t)),
			"l1": "ESCAPE", "l2": "GAP", "f1": run.cop_t / _cop_time(), "f2": clampf(gp / 60.0, 0.0, 1.0),
			"v1": "%d/%d s" % [int(run.cop_t), int(_cop_time())], "v2": "%d m" % int(gp), "done1": false, "done2": gp > 30.0})
	elif run.phase == "incoming":
		var bi := Data.boss_info(run.stage)
		d.merge({"title": ("POLICE" if run.inc_cop else String(bi.full).to_upper()) + " · %d" % ceili(maxf(run.inc_t, 0.0)),
			"sub": "ARRIVING IN %d S" % ceili(maxf(run.inc_t, 0.0)), "l1": "ARRIVES", "l2": "RIVAL",
			"f1": 1.0 - run.inc_t / BOSS_WARN, "f2": 0.0, "v1": "%d s" % ceili(maxf(run.inc_t, 0.0)),
			"v2": "POLICE" if run.inc_cop else Data.boss_skill_name(run.stage).to_upper(), "done1": false, "done2": false})
		d.boss = true
	elif run.phase == "boss":
		var mx := maxf(float(maxi(run.b_score, run.b_rival)) * 1.15, 1000.0)
		d.merge({"title": "VS " + String(run.b_info.full).to_upper(), "sub": "FINISH " + Fmt.km(maxf(0.0, run.b_len - run.b_dist), 2),
			"l1": "YOU", "l2": "RIVAL", "f1": run.b_score / mx, "f2": run.b_rival / mx,
			"v1": Fmt.num(run.b_score), "v2": Fmt.num(run.b_rival), "done1": run.b_score > run.b_rival, "done2": false})
	else:
		if run.stage != _hud_stage or Data.route != _hud_route:  # what only changes with the stage, worked out once
			_hud_stage = run.stage
			_hud_route = Data.route
			_hud_title = "%s · STAGE %d OF %d" % [Data.ROUTES[Data.route].name, mini(run.stage, Data.STAGES), Data.STAGES]
			_hud_boss_sub = "BOSS · " + String(Data.boss_info(run.stage).full).to_upper()
		var r := _stage_req()
		var d_ok: bool = run.stage_dist >= r.d
		var p_ok: bool = run.stage_score >= r.p
		var sub := _hud_boss_sub
		if run.rematch_t > 0.0:
			sub = "REMATCH INCOMING"
		if _marks_on() and run.stage >= Data.STAGES:
			# the last stage: no points shortcut, the second bar is the way to the city
			var end := _route_end()
			d.merge({"title": _hud_title, "sub": sub, "l1": "DIST", "l2": "CITY",
				"f1": run.stage_dist / r.d, "f2": clampf(player.z / end, 0.0, 1.0),
				"v1": "%.1f/%.1f km" % [minf(run.stage_dist, r.d) / 1000.0, r.d / 1000.0],
				"v2": "%.1f km" % maxf(0.0, (end - player.z) / 1000.0),
				"done1": d_ok, "done2": false})
		else:
			d.merge({"title": _hud_title, "sub": sub, "l1": "DIST", "l2": "PTS",
				"f1": run.stage_dist / r.d, "f2": run.stage_score / r.p,
				"v1": "%.1f/%.1f km" % [minf(run.stage_dist, r.d) / 1000.0, r.d / 1000.0],
				"v2": "%s/%s" % [Fmt.num(mini(run.stage_score, int(r.p))), Fmt.num(r.p)],
				"done1": d_ok, "done2": p_ok})
	var chk := _check_ahead()
	if chk >= 0.0:  # the radar jammer's speed check tracker
		d.merge({"chk_on": true, "chk_dist": chk, "chk_hot": SpeedTrap.speeding(player.v), "chk_limit": _limit_text()})
	hud.update_play(d)


# ---------------------------------------------------------------- input

var _steer_val := 0.0     # the command the car gets: the hand's, shaped, plus the quick-movement boost
var _steer_cmd := 0.0     # the same without the boost: what the hand is asking for (drawn on the controls)
var _steer_vis := 0.0     # how far the steering wheel in the car is turned (radians)
var _steer_in := SteerInput.new()
var _arrow_val := 0.0
var _btn_val := 0.0
var _feel_load := 0.0     # how much of its grip the car is using, 0 .. 1
var _rumble_t := 0.0
var _slide_t := 0.0

const SWIPE_RANGE := 130.0  # how far a finger travels sideways for full lock, in screen units


## Reads the steering control once per frame: the hand's movement becomes a
## command from -1 (full left) to 1 (full right) with as little delay as the
## sensors and the screen allow (see SteerInput), and the car gets it at once.
func _analog_steer(dt: float) -> void:
	var mode: String = Save.setting("steer_mode")
	var held := false
	var left := key_left
	var right := key_right
	var swipe := 0.0
	var swiping := false
	for k in touches:
		match touches[k].role:
			"wheel":
				held = true
			"left":
				left = true
			"right":
				right = true
			"steer":
				# swipe: how far the finger has moved sideways from where it landed
				# (the start point trails the finger past full lock, so reversing answers at once)
				swiping = true
				swipe = clampf((float(touches[k].x) - float(touches[k].x0)) / SWIPE_RANGE, -1.0, 1.0)
	hud.wheel.held = held
	hud.arrows.left_on = left
	hud.arrows.right_on = right
	var raw := 0.0
	match mode:
		"wheel":
			if not held:
				hud.wheel.angle = _wheel_return(hud.wheel.angle, dt)
			raw = SteerInput.dead(hud.wheel.angle / SteerWheel.MAX_ANGLE, float(Save.setting("dz_wheel")))
		"tilt":
			var ang := _roll() - _tilt_zero
			_steer_in.tilt_dead = float(Save.setting("dz_tilt"))
			raw = _steer_in.tilt(-ang if Save.setting("tilt_invert") else ang, dt, Input.get_gyroscope().z)
		"stick":
			raw = hud.stick.value()
		"buttons":
			var want := (1.0 if right else 0.0) - (1.0 if left else 0.0)
			_btn_val = move_toward(_btn_val, want, (7.0 if want != 0.0 else 14.0) * dt)  # eases in, lets go quickly
			raw = _btn_val
		_:  # swipe
			raw = SteerInput.dead(swipe, float(Save.setting("dz_swipe"))) if swiping else 0.0
	if _steer_test != "":
		raw = _steer_test_raw(dt, raw)
	# the arrow keys steer in every mode (desktop testing)
	if mode != "buttons" and (key_left or key_right):
		_arrow_val = move_toward(_arrow_val, (1.0 if key_right else 0.0) - (1.0 if key_left else 0.0), 6.0 * dt)
		raw = _arrow_val
	else:
		_arrow_val = 0.0
	_steer_cmd = SteerInput.shape(raw, float(Save.setting("steer_sens")))
	_steer_val = _steer_in.boosted(_steer_cmd, dt, SteerModel.feel(Save.setting("steer_feel")).lead * (0.6 if mode == "tilt" else 1.0))


var _steer_test := ""
var _steer_test_v := 30.0
var _steer_test_t := 0.0
var _steer_test_phase := 0
var _steer_test_x0 := 0.0
var _steer_test_t0 := 0.0


## A scripted hand for --steer-test, fed through the real pipeline; logs what the car does.
func _steer_test_raw(dt: float, hand := 0.0) -> float:
	Save.data.settings.steer_sens = 1.0
	_steer_test_t += dt
	var tt := _steer_test_t
	var raw := 0.0
	match _steer_test:
		"pass":  # the real control's own value goes through (to check the dead zones and the controls themselves)
			raw = hand
		"flick":  # a 60 ms flick to half lock at 1 s, held
			raw = 0.5 * clampf((tt - 1.0) / 0.06, 0.0, 1.0)
		"full":  # a 60 ms flick to full lock at 1 s, held
			raw = clampf((tt - 1.0) / 0.06, 0.0, 1.0)
		"lane":  # hard right, then hard left until the nose is back along the road, then let go
			match _steer_test_phase:
				0:
					if tt >= 1.0:
						_steer_test_phase = 1
						_steer_test_x0 = player.x
						_steer_test_t0 = tt
				1:
					raw = clampf((tt - _steer_test_t0) / 0.06, 0.0, 1.0)
					if tt - _steer_test_t0 >= 0.5:
						_steer_test_phase = 2
				2:
					raw = -clampf((tt - _steer_test_t0 - 0.5) / 0.06 + 0.0, 0.0, 1.0)
					if player.yaw <= 0.0:
						_steer_test_phase = 3
						print("[steer] lane change: %.2f m in %.2f s, nose %.2f deg" % [player.x - _steer_test_x0, tt - _steer_test_t0, rad_to_deg(player.yaw)])
	var mode: String = Save.setting("steer_mode")
	if mode == "stick":  # show the control being used, so the feel marks can be seen in a screenshot
		var vs := get_viewport().get_visible_rect().size
		if not hud.stick.active:
			hud.stick.press(Vector2(vs.x * 0.3, vs.y * 0.62))
		hud.stick.drag(hud.stick.origin + Vector2(raw * hud.stick.radius() * 0.8, 0.0))
	elif mode == "wheel":
		hud.wheel.angle = raw * SteerWheel.MAX_ANGLE
	print("[steer] t=%.3f raw=%.3f cmd=%.3f boosted=%.3f wheel=%.4f yaw=%.4f course=%.4f x=%.3f vx=%.3f v=%.1f load=%.2f" % [tt, raw, SteerInput.shape(raw, float(Save.setting("steer_sens"))), _steer_val, player.steer, player.yaw, player.course, player.x, player.vx, player.v, _feel_load])
	return raw


## The on-screen wheel, let go of, runs back to centre like a real one: a
## spring that is stiffer the faster the car goes.
func _wheel_return(angle: float, dt: float) -> float:
	var a := angle * exp(-(9.0 + 0.2 * player.v) * dt)
	return 0.0 if absf(a) < 0.01 else a


var _tilt_zero := 0.0
var fake_tilt := 0.0  # --fake-tilt=DEGREES: pretend the phone is tilted (test aid)


## The phone's left-right roll in radians, from the accelerometer (Godot
## reports it relative to the current screen orientation).
func _roll() -> float:
	var a := Input.get_accelerometer()
	if a.length() < 1.0:
		return _tilt_zero + deg_to_rad(fake_tilt)
	return atan2(a.x, sqrt(a.y * a.y + a.z * a.z)) + deg_to_rad(fake_tilt)


## Hold the phone however is comfortable: the angle at the start of a run
## (or when resuming) counts as straight ahead.
func _calibrate_tilt() -> void:
	_tilt_zero = _roll() - deg_to_rad(fake_tilt)
	_steer_in.reset()


func _refresh_inputs() -> void:
	if hud and hud.stick.active and not touches.values().any(func(t: Dictionary) -> bool: return t.role == "stick"):
		hud.stick.release()  # its finger was let go of (or the touches were cleared)
	var tg := false
	var tb := false
	var th := false
	for k in touches:
		if touches[k].role == "gas":
			tg = true
		elif touches[k].role == "brake":
			tb = true
		elif touches[k].role == "handbrake":
			th = true
	var tune := run != null and run.drift
	in_gas = tg or key_gas
	in_brake = tb or key_brake or (key_space and not tune)
	in_hb = tune and (th or key_space)
	hud.set_pedals(in_gas and state == S.PLAY, in_brake and state == S.PLAY, in_hb and state == S.PLAY)


const EDGE := 36.0        # a swipe that starts this close to a screen edge goes back
const EDGE_PULL := 110.0  # and has to travel this far inwards


## Swipe in from the left or right edge of the screen to go back (_go_back), in the menus. Mid-drive it is off: a swipe
## from the side is steering like any other, and the pedals and the wheel stay held. (Android can still take one for its
## own back gesture while its bars show and no other finger is down: it then cancels that finger, which stops steering,
## and the Back it sends is ignored mid-drive.)
func _edge_swipe(event: InputEvent) -> bool:
	if state == S.PLAY:
		_edge = {}
		return false
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		var w := get_viewport().get_visible_rect().size.x
		if e.pressed and (e.position.x < EDGE or e.position.x > w - EDGE) and not hud.blocks_edge(e.position):  # (a drag of a slider or the replay's timeline from its end is not one)
			_edge = {"i": e.index, "x0": e.position.x, "dir": 1.0 if e.position.x < EDGE else -1.0}
		elif not e.pressed and not _edge.is_empty() and e.index == _edge.i:
			_edge = {}
	elif event is InputEventScreenDrag and not _edge.is_empty() and (event as InputEventScreenDrag).index == _edge.i:
		var d := ((event as InputEventScreenDrag).position.x - float(_edge.x0)) * float(_edge.dir)
		if d > EDGE_PULL:
			_edge = {}
			touches.clear()
			_refresh_inputs()
			if _back_once("swipe"):
				_go_back()
			get_viewport().set_input_as_handled()
			return true
	return not _edge.is_empty()


var _edge := {}

## One press of the Back key can reach the game as several back requests: one as it goes down, one for each repeat while
## it is held and, on Android 16 for a game that targets API level 36, possibly one more as it comes up (Android 16 hands
## the key's release to the app's back callback, which Godot turns into a second request: Godot issue #123454, still open).
## A swipe in from the side is one, but the system and the game's own edge swipe could both take it for Back. Each press
## of the key and each swipe goes back once.
const BACK_GAP_MS := 400
var _back_key_down := false    # the Back key is held
var _back_key_ms := -100000    # when it last went down, repeated or came up
var _back_key_used := false    # this press of it has gone back already
var _back_ms := -100000        # when a back last went back
var _back_by := ""             # and what it was: "key", "system" (a back with no key: Android 16's back swipe) or "swipe" (the game's own)


func _back_key_event(k: InputEventKey) -> void:
	if k.pressed and not k.echo:
		_back_key_used = false
	_back_key_down = k.pressed
	_back_key_ms = Time.get_ticks_msec()


## A back request from the system: the Back key, or a swipe in from the side of the screen that Android takes for Back.
func _system_back() -> void:
	var now := Time.get_ticks_msec()
	var by := "system"
	# (a key held down repeats every 50 ms or so after the first half second: one that has said nothing for 2 s was let
	# go of where the game could not see it)
	if now - _back_key_ms < BACK_GAP_MS or (_back_key_down and now - _back_key_ms < 2000):
		if _back_key_used:
			return  # the same press of the key again
		_back_key_used = true
		by = "key"
	if _back_once(by):
		_go_back()


## False for a back that is the one just before it again: one swipe that both the system and the game's own edge swipe
## took for Back, or the system asking twice. Two presses of the Back key, or two of the game's own swipes, are two backs
## however quick they are; two requests with no key (Android 16's back swipe comes with none) less than BACK_GAP_MS apart
## are one, as the game cannot tell two quick swipes from the system asking twice for one.
func _back_once(by: String) -> bool:
	var now := Time.get_ticks_msec()
	if now - _back_ms < BACK_GAP_MS and (by != _back_by or by == "system"):
		return false
	_back_ms = now
	_back_by = by
	return true


## Test aid (--crash-swipe=SEC:DX:DY[:FLICK[:PINCH]]): a finger lands in the middle of the screen and drags DX, DY (as a
## share of the screen's width and height) in ten moves, a move a frame, through the real input path; with FLICK 1 it
## lets go while still moving (so the camera carries on), with FLICK 0 it holds still for a moment first. PINCH (a factor:
## 1.5 spreads two fingers to half as far apart again) puts a second finger down and spreads them.
func _crash_swipe_test() -> void:
	var sw := _test_cam_swipe
	_test_cam_swipe = []
	# (an event comes in the window's pixels, which the game's view is stretched over: the moves are worked out on the view
	# and turned into the window's)
	var to_win := get_viewport().get_final_transform()
	var view := get_viewport().get_visible_rect().size
	var win := to_win.basis_xform(view).abs()
	var mid := to_win * (view * 0.5)
	var d := Vector2(float(sw[1]), float(sw[2])) * win
	var flick := sw.size() > 3 and int(sw[3]) == 1
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = mid
	touch.pressed = true
	_test_touch_q.append(touch)
	for i in 10:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = mid + d * float(i + 1) / 10.0
		e.relative = d / 10.0
		_test_touch_q.append(e)
	if not flick:
		for i in 8:
			_test_touch_q.append(null)  # (the finger rests)
	if sw.size() > 4:
		var k := float(sw[4])
		var two := InputEventScreenTouch.new()
		two.index = 1
		two.position = mid + d + Vector2(win.x * 0.1, 0.0)
		two.pressed = true
		_test_touch_q.append(two)
		for i in 5:
			var e2 := InputEventScreenDrag.new()
			e2.index = 1
			e2.position = mid + d + Vector2(win.x * 0.1 * lerpf(1.0, k, float(i + 1) / 5.0), 0.0)
			e2.relative = Vector2(win.x * 0.1 * (k - 1.0) / 5.0, 0.0)
			_test_touch_q.append(e2)
		var up2 := InputEventScreenTouch.new()
		up2.index = 1
		up2.position = mid + d + Vector2(win.x * 0.1 * k, 0.0)
		up2.pressed = false
		_test_touch_q.append(up2)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = mid + d
	up.pressed = false
	_test_touch_q.append(up)
	if autotest:
		print("[autotest] crash camera: a finger drags %s of the screen%s%s" % [str(Vector2(float(sw[1]), float(sw[2]))), " and flicks" if flick else ", then rests", (" and a pinch of %s" % sw[4]) if sw.size() > 4 else ""])


## The crash camera in the player's hands: drag a finger (or the mouse) across the screen to swing it round the wreck
## and up or down, let go mid-swipe to send it on round, pinch with two fingers (or turn the mouse wheel) to draw it in
## or back. Left alone for a moment it carries on its own slow turn from where it was left.
func _crash_cam_input(event: InputEvent) -> void:
	var size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed and not hud.ui_blocks(e.position):
			if _cam_idle > 8.0:
				hud.crash_hint(false)  # (found it)
			_cam_drag[e.index] = e.position
			_cam_fling = Vector2.ZERO
			_cam_vel = Vector2.ZERO
			_cam_moved = Vector2.ZERO
			_cam_idle = 0.0
		elif not e.pressed and _cam_drag.has(e.index):
			_cam_drag.erase(e.index)
			if _cam_drag.is_empty() and _cam_idle < 0.1:
				var v := _cam_vel.lerp(_cam_moved / maxf(get_process_delta_time(), 0.008), 0.5)   # (the finger's speed as it let go)
				_cam_fling = Vector2(-v.x * PI / size.x, v.y * 1.6 / size.y)   # (a flick: it goes on as fast as the finger went)
				if _cam_fling.length() < 0.25:
					_cam_fling = Vector2.ZERO
			_cam_vel = Vector2.ZERO
			_cam_moved = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if not _cam_drag.has(e.index):
			return
		if _cam_drag.size() == 1:
			# across the screen is half a turn round the car, up the screen lifts it about 90 degrees
			_cam_user.x -= e.relative.x * PI / size.x
			_cam_user.y = clampf(_cam_user.y + e.relative.y * 1.6 / size.y, CRASH_CAM_EL_MIN - CRASH_CAM_EL, CRASH_CAM_EL_MAX - CRASH_CAM_EL)
			_cam_moved += e.relative
		else:
			# two fingers: the camera follows the gap between them
			var other := Vector2.ZERO
			for k in _cam_drag:
				if k != e.index:
					other = _cam_drag[k]
			var before := (_cam_drag[e.index] as Vector2).distance_to(other)
			var after := e.position.distance_to(other)
			if before > 8.0 and after > 8.0:
				_cam_user.z = clampf(_cam_user.z - log(after / before), -CRASH_CAM_ZOOM, CRASH_CAM_ZOOM)
			_cam_vel = Vector2.ZERO
			_cam_moved = Vector2.ZERO
		_cam_drag[e.index] = e.position
		_cam_idle = 0.0
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_user.z = clampf(_cam_user.z + (-0.1 if b == MOUSE_BUTTON_WHEEL_UP else 0.1), -CRASH_CAM_ZOOM, CRASH_CAM_ZOOM)
			_cam_idle = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventKey:
		_last_touch_ms = Time.get_ticks_msec()
	if event is InputEventKey and KEY_BACK in [(event as InputEventKey).keycode, (event as InputEventKey).physical_keycode]:
		_back_key_event(event as InputEventKey)  # (Android's Back key: see _system_back)
	if _edge_swipe(event):
		return  # an edge swipe is not a tap on whatever is underneath
	if state == S.REPLAY:
		_replay_input(event)
		return
	if crash and state == S.PLAY:
		_crash_cam_input(event)
	if garage.active and (state == S.MENU or state == S.GARAGE):
		# drag the 3D view (not the panels) to look round the car
		if event is InputEventScreenTouch:
			var e := event as InputEventScreenTouch
			if e.pressed and not hud.ui_blocks(e.position):
				_orbit_i = e.index
			elif not e.pressed and e.index == _orbit_i:
				_orbit_i = -1
		elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _orbit_i:
			var e := event as InputEventScreenDrag
			garage.orbit(e.relative.x, e.relative.y)
		elif event is InputEventMouseMotion and not OS.has_feature("mobile") and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) \
				and not hud.ui_blocks((event as InputEventMouseMotion).position):
			garage.orbit((event as InputEventMouseMotion).relative.x, (event as InputEventMouseMotion).relative.y)
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var role := hud.role_at(e.position) if state == S.PLAY else "ui"
			if role == "":
				role = "steer"
			touches[e.index] = {"role": role, "x": e.position.x, "x0": e.position.x}
			if role == "stick":
				hud.stick.press(e.position)
			if role == "wheel":
				touches[e.index]["a"] = (e.position - hud.wheel.centre()).angle()
		else:
			var tt: Variant = touches.get(e.index)
			touches.erase(e.index)
			if tt and tt.role == "stick":
				hud.stick.release()
		_refresh_inputs()
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		var tt: Variant = touches.get(e.index)
		if tt == null:
			return
		tt.x = e.position.x
		if tt.role == "steer":
			var dx: float = e.position.x - float(tt.x0)
			if absf(dx) > SWIPE_RANGE:
				tt.x0 = e.position.x - signf(dx) * SWIPE_RANGE  # the start point trails the finger past full lock: reversing answers at once
		if tt.role == "stick":
			hud.stick.drag(e.position)
		if tt.role == "wheel":
			var a: float = (e.position - hud.wheel.centre()).angle()
			hud.wheel.angle = clampf(hud.wheel.angle + wrapf(a - tt.a, -PI, PI), -SteerWheel.MAX_ANGLE, SteerWheel.MAX_ANGLE)
			tt.a = a
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.echo:
			return
		match k.physical_keycode:
			KEY_UP, KEY_W:
				key_gas = k.pressed
			KEY_DOWN, KEY_S:
				key_brake = k.pressed
			KEY_SPACE:
				key_space = k.pressed   # (the brake; with the drift tune, the handbrake: see _refresh_inputs)
			KEY_LEFT, KEY_A:
				key_left = k.pressed
			KEY_RIGHT, KEY_D:
				key_right = k.pressed
			KEY_ESCAPE, KEY_P:
				if k.pressed:
					if state == S.PLAY:
						_pause()
					elif state == S.PAUSED:
						_resume()
		_refresh_inputs()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_flush_damage()  # (the system may close an app that is in the background without a word)
			_back_key_down = false  # (its release may not come)
			if state == S.PLAY and not autotest:
				_pause()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_flush_damage()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_system_back()


func _exit_tree() -> void:
	if autotest and _tb.steps > 0:
		print("[autotest] " + _brake_line())  # (--quit-after stops the engine without a word: this is where a test run's totals come out)
	if perf and perf.hitch_ms > 0.0:
		print(perf.summary())
	_flush_damage()
	CarDamage.finish_all()  # (no batch of dents is left on the worker threads when the game closes)


## Back: the system's (the Back key, or a swipe in from the side of the screen that Android takes for Back) or the game's
## own edge swipe (_edge_swipe). It goes back one level by pressing the screen's own back, close or DONE button, so it does
## exactly what that button does. It never takes the player out of the game: application/config/quit_on_go_back is off in
## project.godot, so Godot does not quit on Back, and Godot's Android side always takes Back for the game, so Android
## never closes it or sends it home. Where there is no way back, or going back would throw away a choice or the run, it
## does nothing: on the main menu, mid-drive (a swipe in from the side is steering; the pause button pauses, and so does
## leaving the game), at the fuel stop (PAY & GO pays the bill and drives off), at the upgrade pick (a card must be
## chosen), on the first page of the tutorial's settings tour and while the screen dips to black between places.
func _go_back() -> void:
	if state == S.PLAY or state == S.REFUEL or state == S.PICK or hud.curtain_busy():
		return
	if state == S.REPLAY:
		_back_press("rp", "done")
	elif hud.tut_welcome_up():
		_back_press("tut_decline")  # SKIP (the tutorial stays on the main menu)
	elif hud.screens.pedals.visible:
		_back_press("pedal_done")
	elif hud.screens.has("tutset") and hud.screens.tutset.visible:
		_back_press("tut", "prev")  # ← BACK (on the first page there is none)
	elif hud.screens.camadj.visible:
		_back_press("cam_done")
	elif hud.screens.settings.visible:
		if Time.get_ticks_msec() < _reset_armed:
			_reset_armed = 0  # RESET PROGRESS was tapped once: Back calls it off, as it would close a dialog asking
			hud.dev_note("Reset called off: nothing was wiped.")
		else:
			_back_press("settings_back")
	elif hud.screens.help.visible or hud.screens.map.visible or state == S.GARAGE or state == S.OVER:
		_back_press("menu")  # BACK, BACK TO GARAGE, DONE, MAIN MENU
	elif state == S.PAUSED:
		_back_press("resume")


var _backing := false  # Back is pressing a button (see _back_press)


## Press a screen's button for Back: the same as a tap on it, even just after a menu was scrolled (hud.clicks_blocked
## holds a tap back for a moment then, so that the end of a scroll does not press the button under the finger).
func _back_press(action: String, arg := "") -> void:
	_backing = true
	_on_act(action, arg)
	_backing = false


# ---------------------------------------------------------------- screens

func _go_menu() -> void:
	_boss_music(false, 1.0)
	theme.begin()   # (the first time: the song starts; after that it carries on)
	_end_crash()
	_free_retired()
	scenery.set_road(RoadCurve.straight())
	state = S.MENU
	hud.set_drift(false)
	hud.drift_tip_hide()
	hud.set_play_visible(false)
	hud.render_menu()
	hud.show_screen("menu")
	_enter_garage()


## Show the workshop with the selected car (or another car to look at).
func _enter_garage(view_id := "") -> void:
	if showroom != "" or _inspect.size() > 0:
		return
	var c := Data.car_by_id(view_id if view_id != "" else Save.data.selected)
	var locked: bool = c.boss >= 0 and not Save.is_unlocked(c.id)  # (a car not on sale yet stands under a dark cover)
	var shown: String = c.id + str(Save.car_color(c)) + str(Save.car_style(c)) + str(Save.damage_of(String(c.id)).hash()) + str(locked)
	if garage.car == null or garage.get_meta("car", "") != shown:
		garage.locked = locked
		garage.set_car(c, Save.car_color(c), Save.car_style(c), hud.browse_dir if hud.browse_dir != 0 else 1)
		garage.set_meta("car", shown)
	hud.browse_dir = 0
	garage.focus(hud.garage_tab if state == S.GARAGE else "cars")
	garage.set_active(true)
	_sun.shadow_enabled = false  # the sun does not light the garage, but its shadow maps would still draw the car (twice)
	sound.set_enabled(false)  # no engine drone in the garage


## The sound setting, on or off: the SFX (never in the garage: no engine drone there), the chase songs and the theme (off:
## silence at once).
func _apply_sound() -> void:
	sound.set_enabled(Save.data.sound and not garage.active)
	music.enabled = Save.data.sound
	theme.enabled = Save.data.sound


func _leave_garage() -> void:
	if garage.active:
		garage.set_active(false)
		_sun.shadow_enabled = Save.setting("gfx") != "low"
		cam.current = true
		sound.set_enabled(Save.data.sound)


func _pause() -> void:
	if state != S.PLAY:
		return
	sound.set_squeal(0.0, 1.0)
	state = S.PAUSED
	touches.clear()
	key_gas = false
	key_brake = false
	key_space = false
	_refresh_inputs()
	hud.show_pause(Fmt.num(run.score), Fmt.km(run.dist), str(run.stage))
	hud.render_cam()


func _resume() -> void:
	if state != S.PAUSED:
		return
	state = S.PLAY
	hud.show_screen("")
	_calibrate_tilt()


var _reset_armed := 0  # msec until which a second RESET PROGRESS tap wipes the save


func _dev_tool(id: String) -> void:
	match id:
		"cars":
			Save.unlock_all_cars()
			hud.dev_note("Every car is unlocked and in your Garage.")
		"upgrades":
			Save.max_all_upgrades()
			_compute_stats()
			hud.dev_note("Every Garage upgrade is at its top level.")
		"cash":
			Save.data.cash += 100000
			Save.persist()
			hud.dev_note("Added $100,000. You now have $%s." % Fmt.num(Save.data.cash))
		"reset":
			if Time.get_ticks_msec() < _reset_armed:
				_reset_armed = 0
				Save.reset_progress()
				if run == null:
					_set_player_car()
				_compute_stats()
				hud.dev_note("Progress reset. Settings were kept.")
			else:
				_reset_armed = Time.get_ticks_msec() + 3000
				hud.dev_note("Tap RESET PROGRESS again within 3 seconds to wipe cars, cash and upgrades.")
				return
	sound.play("ding", 1.4)


## A wrecked car cannot be driven: say so and take the player to its repair. True if it was the car.
func _wrecked_block() -> bool:
	var id := String(Save.data.selected)
	if godmode or not Save.wrecked(id):
		return false
	var c := Data.car_by_id(id)
	_end_crash()
	_free_retired()
	state = S.GARAGE
	hud.garage_view = ""
	hud.garage_tab = "repair"
	hud.show_screen("garage")
	_enter_garage()
	hud.garage_say("Your %s is wrecked: 100%% damage. It cannot be driven until it is repaired." % c.name)
	sound.play("ding", 0.6, -6.0)
	return true


func _on_act(action: String, arg: String) -> void:
	# a drag that scrolled a menu must not also press the button it started on
	if hud and hud.clicks_blocked() and not _backing and not action in ["cam_set", "set", "cam_save", "save", "pause", "cam_cycle", "rp", "rp_scrub", "pump", "fill", "pay"]:
		return
	match action:
		"start":
			if state == S.OVER:
				hud.curtain(_start_run)   # (run again: through a dip to black, not a cut)
			else:
				_start_run()
		"garage":
			if state == S.OVER and not hud.curtain_busy():
				hud.curtain(func() -> void: _on_act("garage", arg))   # (from the road back to the garage)
				return
			_end_crash()
			_free_retired()
			state = S.GARAGE
			hud.garage_view = ""  # it opens on the car you drive
			if arg != "":
				hud.garage_tab = arg
			hud.render_garage()
			hud.show_screen("garage")
			_enter_garage()
		"help":
			hud.show_screen("help")
		"tutorial":   # the main menu's TUTORIAL, or the first launch's welcome card
			hud.tut_welcome_hide()
			_start_tutorial()
		"tut_decline":
			hud.tut_welcome_hide()
			Save.data["tutorial_done"] = true
			Save.persist()
		"tut":
			_tut_act(arg)
		"map":
			if _wrecked_block():
				return
			state = S.MENU
			hud.render_map()
			hud.show_screen("map")
			hud.call_deferred("_apply_safe_area")
			get_tree().create_timer(0.15).timeout.connect(hud._apply_safe_area)  # again once the panel has its real size
		"route":
			var ri := int(arg)
			if ri < int(Save.data.get("routes", 1)):
				Save.data.route_sel = ri
				_warm.append(scenery.warm_flora.bind(String(Data.route_info(ri).land.flora)))  # (its plants are made while the map is up, not as the run starts)
				Save.persist()
				sound.play("ding", 1.4, -8.0)
				hud.render_map()
			else:
				hud.render_map()
				hud.map_note("Locked. Beat %s, the final boss on the highway before it, to open this one." % Data.final_boss(maxi(0, ri - 1)).name)
		"drive":
			hud.curtain(_start_run)
		"preview":
			_enter_garage(arg)
		"browse":
			hud.browse(int(arg))  # the next (1) or the previous (-1) car in the garage
		"_tick":
			sound.play("tick", randf_range(0.96, 1.04), -9.0)  # (a menu button going down)
		"scroll":
			hud.scroll_garage(int(arg))  # (test aid)
		"swipe":
			hud.test_swipe(int(arg))  # (test aid: -1 swipes to the left)
		"finish":
			var fin := Data.finish_by_id(arg)
			if Save.finish_owned(arg) or Save.buy_finish(arg):
				Save.set_look(Save.data.selected, "finish", "" if arg == "gloss" else arg)
				sound.play("ding", 1.5, -8.0)
				_enter_garage()
				hud.render_garage()
				if autotest:
					print("[autotest] finish %s on the %s (cash $%d)" % [arg, Save.data.selected, int(Save.data.cash)])
			else:
				hud.garage_say("%s costs $%s: you need $%s more." % [fin.name, Fmt.num(fin.price), Fmt.num(int(fin.price) - int(Save.data.cash))])
				sound.play("ding", 0.6, -8.0)
		"paint", "pearl", "rim", "rim_color", "rim_reset":
			var key: String = {"paint": "color", "pearl": "pearl", "rim": "rim", "rim_color": "rim_color"}.get(action, "")
			if action == "rim_reset":
				Save.set_look(Save.data.selected, "rim", "")
				Save.set_look(Save.data.selected, "rim_color", "")
			else:
				Save.set_look(Save.data.selected, key, arg)
			sound.play("ding", 1.5, -8.0)
			_enter_garage()
			hud.render_garage()
		"menu":
			if state == S.OVER or state == S.PAUSED:
				hud.curtain(_go_menu)   # (from the road back to the garage)
			else:
				_go_menu()
		"tab":
			hud.garage_tab = arg
			hud.render_garage()
			if state == S.GARAGE:
				_enter_garage()  # back to your own car after looking at others
		"buy":
			var c := Data.car_by_id(arg)
			if Save.data.cash >= c.price and not Save.owns(arg):
				Save.data.cash -= c.price
				Save.data.owned.append(arg)
				Save.data.selected = arg
				Save.persist()
				_set_player_car()
				_compute_stats()
				sound.play("ding", 1.5)
				_enter_garage()
			hud.render_garage()
		"select":
			if Save.owns(arg):
				Save.data.selected = arg
				Save.persist()
				_set_player_car()
				_compute_stats()
				_enter_garage()
			hud.render_garage()
		"repair_now":   # the repair button on the garage's front panel and at the end of a run: pay, and it is fixed
			var nid: String = Save.data.selected
			var ncost := Save.repair_price(Data.car_by_id(nid))
			if Save.wear(nid) > 0.004 and Save.data.cash >= ncost:
				Save.data.cash -= ncost
				Save.repair(nid)  # (this saves, too)
				_compute_stats()
				sound.play("ding", 1.4)
				if arg == "menu":
					_set_player_car()
					_enter_garage()  # (the car on the turntable comes back mended, with a flash of light)
				# (at the end of a run the crashed car stays where it is: the next run, or the garage, builds it mended)
				hud.repaired(ncost)
		"repair":
			var rid: String = Save.data.selected
			var rw := Save.wear(rid)
			var rcost := Save.repair_price(Data.car_by_id(rid))
			if rw > 0.004 and Save.data.cash >= rcost:
				Save.data.cash -= rcost
				Save.repair(rid)  # (this saves, too)
				_set_player_car()
				_compute_stats()
				sound.play("ding", 1.4)
				_enter_garage()  # the car on the turntable is swapped for the repaired one, with a flash of light
			hud.render_garage()
		"perm":
			for p in Data.PERM:
				if p.id == arg:
					var lv := Save.perm_level(arg)
					var cost := Data.perm_cost(p, lv)
					if lv < p.max and Save.data.cash >= cost:
						Save.data.cash -= cost
						Save.set_perm(arg, lv + 1)  # this car only
						Save.persist()
						_compute_stats()
						sound.play("ding", 1.3 + lv * 0.08)
			hud.render_garage()
		"settings":
			# (from the main menu the settings open over the garage: the road, and the car's engine, are not woken for them)
			if arg == "camera":  # (--open=settings:camera) the camera adjuster is not a page of the sheet
				_leave_garage()  # (it shows the road, to see the camera)
				hud.render_settings()
				hud.enter_cam_adjust()
				return
			if arg != "":
				hud.settings_tab = arg  # e.g. --open=settings:display
			hud.render_settings()
			hud.show_screen("settings")
		"settings_back":
			Save.persist()
			if _reset_armed > 0:
				_reset_armed = 0  # (a RESET PROGRESS tapped once is called off)
				hud.dev_note("")
			if state == S.PAUSED:
				hud.show_screen("pause")
			else:
				_go_menu()
		"cam_adjust":
			_leave_garage()  # (the camera adjuster shows the road behind the car, to see the camera on it)
			hud.enter_cam_adjust()
		"cam_done":
			Save.persist()
			hud.leave_cam_adjust()
			if state == S.MENU or state == S.GARAGE:
				_enter_garage()  # (back to the settings over the garage)
			hud.render_settings()
			hud.show_screen("settings")
		"set":
			var kv := arg.split("=")
			Save.data.settings[kv[0]] = float(kv[1])
			if kv[0] == "vol_music" or kv[0] == "vol_sfx":
				EngineAudio.set_volumes(float(Save.setting("vol_music")), float(Save.setting("vol_sfx")))
			if kv[0] == "pedal_scale" or kv[0] == "mirror_scale":
				hud.layout_pedals()
			hud.render_settings()
		"save":
			Save.persist()
		"toggle":
			match arg:
				"sound":
					Save.data.sound = not Save.data.sound
					_apply_sound()
				"assist":
					Save.data.assist = not Save.data.assist
				"steer_feel":
					Save.data.settings.steer_feel = SteerModel.FEEL_ORDER[(SteerModel.FEEL_ORDER.find(Save.setting("steer_feel")) + 1) % SteerModel.FEEL_ORDER.size()]
				"steer_mode":
					var order := ["swipe", "wheel", "buttons", "tilt", "stick"]
					Save.data.settings.steer_mode = order[(order.find(Save.setting("steer_mode")) + 1) % order.size()]
					hud.layout_pedals()
				"orientation":
					Save.data.settings.orientation = "portrait" if Save.setting("orientation") == "landscape" else "landscape"
					_apply_orientation()
				"units":
					Save.data.settings.units = "kmh" if Save.setting("units") == "mph" else "mph"
				"mirror":
					Save.data.settings.mirror = not Save.setting("mirror")
					hud.layout_pedals()
				"fps_cap":
					var caps := [0, 60, 30]
					Save.data.settings.fps_cap = caps[(caps.find(int(Save.setting("fps_cap"))) + 1) % caps.size()]
				"gfx":
					var levels := ["high", "medium", "low"]
					Save.data.settings.gfx = levels[(levels.find(Save.setting("gfx")) + 1) % levels.size()]
					_apply_gfx()
				"drift_assist":
					var da := ["light", "full", "off"]
					Save.data.settings.drift_assist = da[(da.find(Save.setting("drift_assist")) + 1) % da.size()]
				_:
					Save.data.settings[arg] = not Save.setting(arg)
					if arg == "dev_drift" and run:  # (at once, in the run going on too; a drift tune won from a boss stays)
						var want := bool(Save.setting("dev_drift")) or run.taken.has("drift") or _test_drift
						if want != run.drift:
							_drift_fit(want, true)
			Save.persist()
			hud.render_settings()
		"dev":
			_dev_tool(arg)
		"drift_tip":
			hud.drift_tip_hide()
		"pump":
			if state == S.REFUEL:
				pump.on = arg == "on"
				pump.auto = false
		"fill":
			if state == S.REFUEL:
				pump.on = true
				pump.auto = true
		"pay":
			if state == S.REFUEL:
				_pay_and_go()
		"replay":
			_open_replay()
		"rp":
			if state == S.REPLAY:
				_replay_act(arg)
		"rp_scrub":
			if state == S.REPLAY:
				rp.play = false
				rp.t = lerpf(replay.start_t(), replay.end_t(), clampf(float(arg), 0.0, 1.0))
		"pedal_edit":
			hud.begin_pedal_edit()
		"pedal_done":
			hud.end_pedal_edit()
			Save.persist()
			hud.render_settings()
			if not tut.is_empty() and tut.phase == "settings":
				hud.show_screen("tutset")   # (back to the tutorial's settings tour)
				hud.render_tut_settings(int(tut.page))
			else:
				hud.show_screen("settings")
		"pedal_moved":
			Save.persist()
		"pedal_swap":
			hud.swap_pedals()
			Save.persist()
		"mirror_size":
			var ms := float(Save.setting("mirror_scale")) + (0.1 if arg == "+" else -0.1)
			Save.data.settings.mirror_scale = clampf(ms, 0.6, 1.8)
			hud.layout_pedals()
			Save.persist()
		"pedal_reset":
			Save.data.settings.gas_pos = []
			Save.data.settings.brake_pos = []
			Save.data.settings.hb_pos = []
			Save.data.settings.mirror_pos = []
			hud.layout_pedals()
			Save.persist()
		"sound":
			Save.data.sound = not Save.data.sound
			Save.persist()
			_apply_sound()
			hud.render_menu()
		"assist":
			Save.data.assist = not Save.data.assist
			Save.persist()
			hud.render_menu()
		"boon":
			if state == S.PICK:
				_apply_boon(arg)
		"pick_demo":  # test aid (--open=pick_demo, or pick_demo:blood and the like for another deal): the upgrade pick screen with the wordiest cards, to see how it fits
			var demo_deal: Dictionary = Deals.by_id(arg if Deals.is_deal(arg) else "gamble").duplicate()
			demo_deal["after"] = Deals.preview(String(demo_deal.id), 3, 12400)
			var first: Dictionary = Data.BOONS[12]
			if arg == "rare":   # (pick_demo:rare: with the rare drift tune in the first place, as it turns up)
				for bb in Data.BOONS:
					if bb.get("rare", false):
						first = bb
			hud.show_pick("Copperhead beaten · +$200 prize", "The Copperhead is now for sale in the Garage. Choose one upgrade for the rest of this run.",
				[first, Data.BOONS[10], demo_deal])
		"over_demo":  # test aid (--open=over_demo): the run's end after a good run, with a new best, to see how it looks
			hud.show_over("Out of lives", Fmt.num(184250), Fmt.km(23400.0), "2", "+$" + Fmt.num(6420),
				"Includes $2,000 in boss prizes and deals. Fuel cost $380 this run. $1,580 more for the Vector GS.", true)
		"refuel_demo":  # test aid (--open=refuel_demo): the pump screen at a stop where the prices have climbed a long way, to see how it fits
			hud.show_refuel({"name": "Interstate Oil", "grade": "premium", "prices": {"regular": 41.59, "mid": 46.59, "premium": 56.59}, "rise": 0.17,
				"fuel": 9.5, "tank": 52.0, "litres": 12.3, "bill": 696.0, "pumping": false, "bank": 12400, "run": 3400, "total": 15800, "to_fill": 2410.0,
				"price": 56.59, "msg": "", "car": "Halcyon"})
		"fuel_warn_demo":  # test aid (--open-at=2:fuel_warn_demo with --autotest): the 1 km warning at a stop where the prices have climbed, to see how it fits
			hud.fuel_warning("FUEL STOP IN 1 KM", "INTERSTATE OIL · PREM $56.59/L\nPRICES UP 17% ON THE LAST STOP")
		"pause":
			_pause()
		"cam_cycle":
			var i: int = (Data.CAM_MODES.find(Save.data.cam.mode) + 1) % Data.CAM_MODES.size()
			Save.data.cam.mode = Data.CAM_MODES[i]
			Save.persist()
			hud.pop(String(Data.CAM_NAMES[Save.data.cam.mode]).to_upper() + " VIEW", "small")
			hud.render_cam()
		"cam_mode":
			Save.data.cam.mode = arg
			Save.persist()
			hud.render_cam()
		"cam_set":
			var kv := arg.split("=")
			Save.cam(Save.data.cam.mode)[kv[0]] = float(kv[1])
			hud.render_cam()
		"cam_save":
			Save.persist()
		"cam_reset":
			Save.data.cam[Save.data.cam.mode] = Data.CAM_DEFAULTS[Save.data.cam.mode].duplicate()
			Save.persist()
			hud.render_cam()
		"resume":
			_resume()
		"quit":
			if not tut.is_empty():
				_end_tutorial("menu")   # (quitting the tutorial is skipping it)
			elif run:
				state = S.PLAY
				hud.show_screen("")
				_end_run("You ended the run")


# ---------------------------------------------------------------- replay

const REPLAY_CAMS := ["chase", "hood", "cockpit", "free", "keys", "tv", "drone"]
const REPLAY_CAM_NAMES := {"chase": "CHASE", "hood": "HOOD", "cockpit": "COCKPIT", "free": "FREE CAM", "keys": "KEYFRAMES", "tv": "TRACKSIDE", "drone": "DRONE"}
const FREE_CAM := {"yaw": 0.7, "pitch": 0.28, "dist": 9.0, "px": 0.0, "py": 0.0, "pz": 0.0, "fov": 55.0}

## Camera keyframes for the replay, by recording time. Kept while the run's
## recording lasts, so closing and reopening the editor keeps your shot.
var replay_keys: Array[Dictionary] = []
const REPLAY_SPEEDS := [1.0, 0.5, 0.25, 2.0]

var rp := {}  # replay editor state while state == S.REPLAY
var _rp_crash := false   # (the replay's frame shown is of the crash)


## Store one frame of the run for the replay.
func _record(dt: float) -> void:
	if not replay.tick(dt):
		return
	var pv := PackedFloat32Array()
	pv.resize(13)
	pv[Replay.P_X] = player.x
	pv[Replay.P_Z] = player.z
	pv[Replay.P_V] = player.v
	pv[Replay.P_VX] = player.vx
	if crash:
		pv[Replay.P_YAW] = crash.yaw
		pv[Replay.P_ROLL] = crash.roll
		pv[Replay.P_PITCH] = crash.pitch
		pv[Replay.P_CRASH] = 1.0
	elif run.drift:
		pv[Replay.P_YAW] = player.yaw
		pv[Replay.P_ROLL] = _body_roll   # (what the body showed: the drift car's springs)
		pv[Replay.P_PITCH] = _body_pitch
	else:
		pv[Replay.P_YAW] = player.yaw
		pv[Replay.P_ROLL] = _sway.roll if _sway else 0.0   # (what the body showed: Wreck.sway)
		pv[Replay.P_PITCH] = _sway.pitch if _sway else 0.0
	var live := _live()
	pv[Replay.P_GAS] = 1.0 if (in_gas if live and not autotest else ap_gas) else 0.0
	pv[Replay.P_BRAKE] = 1.0 if player.braking else 0.0
	pv[Replay.P_STEER] = _steer_vis if crash == null else 0.0
	pv[Replay.P_GHOST] = 1.0 if run.invuln > 0.0 and run.dying <= 0.0 else 0.0
	var cars := {}
	var all: Array[Vehicle] = traffic.duplicate()
	if boss:
		all.append(boss)
	for c in all:
		if c.z > player.z - 130.0 and c.z < player.z + 420.0:
			var dir := 0
			if c.tlane >= 0 and c.tlane != c.lane:
				dir = -1 if Data.LANES[c.tlane] < c.x else 1
			cars[c.id] = PackedFloat32Array([c.x, c.z, c.v, c.vx, 1.0 if c.braking else 0.0, dir, c.wreck.yaw if c.wreck else 0.0, 1.0 if c.wreck else 0.0,
				c.wreck.roll if c.wreck else 0.0, c.wreck.pitch if c.wreck else 0.0])
	var f := {"p": pv, "cars": cars, "finish": finish_z, "gear": sound.gear, "rpm": sound.rpm}
	if boss and boss.is_cop:
		f["cop"] = boss.id
	if _drifting and crash == null and not _drift_s.is_empty():
		# the drift tune: its course (the camera follows it), drivetrain (the engine's sound), and tyres (screech, smoke)
		f["d"] = PackedFloat32Array([player.course, float(_drift_s.rpm), float(_drift_s.gear), float(_drift_s.throttle),
			1.0 if _drift_s.limiter else 0.0, _dsm_last.y, _dsm_last.z])
	replay.push(f)
	# forget cars that have dropped out of the recording
	for id in _retired.keys():
		if replay.clock - float(_retired[id]) > Replay.LENGTH + 1.0:
			if _models.has(id):
				(_models[id] as CarModel).queue_free()
				_models.erase(id)
			_retired.erase(id)


func _open_replay() -> void:
	if replay.empty():
		hud.pop("NOTHING RECORDED YET", "small")
		return
	hud.crash_hint(false)
	rp = {"from": state, "t": replay.start_t(), "play": true, "speed": 1.0, "cam": "chase",
		"a": replay.start_t(), "b": replay.end_t(), "tv_z": -1.0, "tv_x": 0.0, "hide": false,
		"live": [player.x, player.z, player.v, player.vx], "touch": {}, "fc": FREE_CAM.duplicate()}
	if run and run.drift:
		rp.live.append_array([player.yaw, player.course, player.yaw_rate, player.steer])   # (a drift's angle comes back as it was)
	if Save.data.cam.mode in REPLAY_CAMS:
		rp.cam = Save.data.cam.mode
	state = S.REPLAY
	touches.clear()
	key_gas = false
	key_brake = false
	key_space = false
	_refresh_inputs()
	sparks.emitting = false
	smoke.emitting = false
	dsmoke.emitting = false
	dust.emitting = false
	scenery.begin_replay()
	hud.show_screen("")
	hud.set_play_visible(false)
	hud.show_replay(true)
	_replay_show(rp.t, 0.0)


func _close_replay() -> void:
	if state != S.REPLAY:
		return
	_replay_ui(true)  # restores name tags hidden for a clean view
	scenery.end_replay()
	var lv: Array = rp.live
	player.x = lv[0]
	player.z = lv[1]
	player.v = lv[2]
	player.vx = lv[3]
	player.yaw = asin(clampf(player.vx / maxf(player.v, 1.0), -0.5, 0.5))
	player.course = player.yaw
	if lv.size() >= 8:
		player.yaw = lv[4]
		player.course = lv[5]
		player.yaw_rate = lv[6]
		player.steer = lv[7]
	dsmoke.emitting = false
	dsmoke.speed_scale = 1.0
	for id in _models:
		(_models[id] as CarModel).visible = not _retired.has(id)
	if crash == null:
		player.model.clear_crash_pose()
	skids.visible = true
	sound.quiet = false
	state = rp.from
	hud.show_replay(false)
	if run and crash == null:
		hud.set_play_visible(true)
	match state:
		S.OVER:
			hud.show_screen("over")
		S.PAUSED:
			hud.show_screen("pause")
	_sync_visuals(0.0)


func _replay_frame(delta: float) -> void:
	var prev: float = rp.t
	if rp.play:
		rp.t += delta * rp.speed
		if rp.t >= rp.b:
			rp.t = rp.a  # loop the clip
			prev = rp.t
	_replay_show(rp.t, rp.t - prev)
	_replay_cam(delta)
	var s := replay.start_t()
	var e := replay.end_t()
	var span := maxf(e - s, 0.001)
	hud.update_replay({"pos": (rp.t - s) / span, "a": (rp.a - s) / span, "b": (rp.b - s) / span,
		"time": "%.1f s" % (rp.t - rp.a), "clip": "%.1f s" % (rp.b - rp.a), "play": rp.play,
		"speed": {1.0: "1x", 0.5: "0.5x", 0.25: "0.25x", 2.0: "2x"}.get(rp.speed, "1x"),
		"keys": replay_keys.map(func(k: Dictionary) -> float: return (float(k.t) - s) / span), "nkeys": replay_keys.size(), "cam": REPLAY_CAM_NAMES[rp.cam], "len": span})


## Put the world, every car and the player where they were at time t.
func _replay_show(t: float, dt: float) -> void:
	var f := replay.sample(t)
	if f.is_empty():
		return
	var p: PackedFloat32Array = f.p
	var pz: float = p[Replay.P_Z]
	player.x = p[Replay.P_X]
	player.z = pz
	player.v = p[Replay.P_V]
	player.vx = p[Replay.P_VX]
	scenery.update_view(pz, f.finish, dt)
	_turn_sun()
	_place_traps(pz)
	var crashed := p[Replay.P_CRASH] > 0.5
	_rp_crash = crashed
	skids.visible = crashed
	skids.update_view(pz)
	var seen := {}
	var cars: Dictionary = f.cars
	for id in cars:
		var m: CarModel = _models.get(id)
		if m == null:
			continue
		var v: PackedFloat32Array = cars[id]
		m.visible = true
		if v.size() > Replay.C_PITCH and v[Replay.C_WRECK] > 0.5:
			m.set_crash_pose(v[Replay.C_X], v[Replay.C_YAW], -(v[Replay.C_Z] - pz), v[Replay.C_ROLL], v[Replay.C_PITCH])
		else:
			m.position = Vector3(v[Replay.C_X], 0.0, -(v[Replay.C_Z] - pz))
			m.rotation = Vector3(0.0, -atan2(v[Replay.C_VX], maxf(v[Replay.C_V], 1.0)), 0.0)
			m.clear_lean()  # (scrubbed back to before it was hit)
		m.spin(v[Replay.C_V], absf(dt))
		m.set_brake(v[Replay.C_BRAKE] > 0.5)
		m.set_signal(roundi(v[Replay.C_SIG]), fmod(t * 2.6, 1.0) < 0.55)
		seen[id] = true
	for id in _models:
		if not seen.has(id):
			(_models[id] as CarModel).visible = false
	if f.has("cop") and _models.has(f.cop):
		(_models[f.cop] as CarModel).flash_lightbar(t)
	var pm := player.model
	pm.spin(p[Replay.P_V], absf(dt))
	if crashed:
		pm.set_crash_pose(p[Replay.P_X], p[Replay.P_YAW], 0.0, p[Replay.P_ROLL], p[Replay.P_PITCH])
	else:
		pm.clear_crash_pose()
		pm.position = Vector3(p[Replay.P_X], 0.0, 0.0)
		pm.rotation.y = -p[Replay.P_YAW]
		pm.set_roll(p[Replay.P_ROLL])
		pm.set_pitch(p[Replay.P_PITCH])
	pm.set_brake(p[Replay.P_BRAKE] > 0.5)
	pm.set_ghost(p[Replay.P_GHOST] > 0.5, t)
	pm.set_steer(p[Replay.P_STEER])
	pm.set_wheel_steer(p[Replay.P_STEER] / 7.0)
	pm.set_gear(int(f.gear), absf(dt))
	pm.set_gauges(p[Replay.P_V] * 3.6 / 300.0, float(f.rpm) / CabinParts.tach_max(sound.redline))
	sound.quiet = not rp.play
	var sdt := absf(dt) if absf(dt) > 0.0 else 0.016
	if f.has("d") and not crashed:
		# a drift tune's frame: the drivetrain's engine, the screech and the smoke as they were; the car's course for the camera
		var d: PackedFloat32Array = f.d
		player.yaw = p[Replay.P_YAW]
		player.course = d[0]
		sound.drive_revs(p[Replay.P_V], d[1], int(d[2]), d[3], d[4] > 0.5, true, sdt)
		sound.set_squeal(d[5], sdt, p[Replay.P_V])
		dsmoke.speed_scale = 1.0 if rp.play else 0.0
		if rp.play and dt > 0.0:
			_drift_smoke(d[6])
		else:
			dsmoke.emitting = false
	else:
		if run and run.drift:
			player.yaw = p[Replay.P_YAW]
			player.course = player.yaw
			sound.set_squeal(0.0, sdt)
			dsmoke.emitting = false
		sound.drive(p[Replay.P_V], st.top, p[Replay.P_GAS] > 0.5, p[Replay.P_BRAKE] > 0.5, true, sdt)


func _replay_cam(delta: float) -> void:
	match rp.cam:
		"free":
			_free_cam(rp.fc)
		"keys":
			if replay_keys.is_empty():
				_free_cam(rp.fc)
			else:
				_free_cam(_keyed_cam(rp.t))
		"tv":
			# a camera operator at the roadside who pans and zooms as the car goes by
			var pz := player.z
			if rp.tv_z < 0.0 or pz - rp.tv_z > 40.0 or rp.tv_z - pz > 160.0:
				rp.tv_z = pz + 70.0 + player.v * 0.8
				rp.tv_x = (Data.RAIL + 2.5) * (1.0 if randf() < 0.5 else -1.0)
			var from := Vector3(rp.tv_x, 1.5, -(rp.tv_z - pz))
			var centre := Vector3(player.x, 0.8, -player.l * 0.5)
			var dist := from.distance_to(centre)
			cam.near = 0.2
			cam.fov = clampf(rad_to_deg(2.0 * atan(5.5 / dist)), 6.0, 55.0)
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.global_transform = Transform3D(Basis.looking_at(centre - from), from)
		"drone":
			var centre := Vector3(player.x, 0.0, -player.l * 0.5)
			var from := centre + Vector3(0.0, 26.0, 16.0)
			cam.near = 0.5
			cam.fov = 50.0
			cam.global_transform = Transform3D(Basis.looking_at(centre + Vector3(0, 0, -14.0) - from), from)
		_:
			_update_camera(delta, rp.cam)


func _replay_act(arg: String) -> void:
	match arg:
		"play":
			rp.play = not rp.play
			if rp.play and rp.t >= rp.b - 0.05:
				rp.t = rp.a
		"back", "fwd":
			rp.play = false
			rp.t = clampf(rp.t + (-1.0 if arg == "back" else 1.0) / Replay.RATE, replay.start_t(), replay.end_t())
		"speed":
			rp.speed = REPLAY_SPEEDS[(REPLAY_SPEEDS.find(rp.speed) + 1) % REPLAY_SPEEDS.size()]
		"cam":
			var was: String = rp.cam
			rp.cam = REPLAY_CAMS[(REPLAY_CAMS.find(rp.cam) + 1) % REPLAY_CAMS.size()]
			rp.tv_z = -1.0
			if rp.cam == "free":
				_grab_free_cam(was)
		"key_add":
			if rp.cam != "free" and rp.cam != "keys":
				_grab_free_cam(rp.cam)
			var cur: Dictionary = rp.fc if rp.cam != "keys" or replay_keys.is_empty() else _keyed_cam(rp.t)
			var key := cur.duplicate()
			key["t"] = rp.t
			for i in range(replay_keys.size() - 1, -1, -1):
				if absf(float(replay_keys[i].t) - rp.t) < 0.1:
					replay_keys.remove_at(i)  # replace a key at the same moment
			replay_keys.append(key)
			replay_keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
			rp.cam = "keys"
			hud.pop("KEYFRAME %d SET" % replay_keys.size(), "small")
		"key_del":
			var best := -1
			for i in replay_keys.size():
				if absf(float(replay_keys[i].t) - rp.t) < 0.4 and (best < 0 or absf(float(replay_keys[i].t) - rp.t) < absf(float(replay_keys[best].t) - rp.t)):
					best = i
			if best >= 0:
				replay_keys.remove_at(best)
				hud.pop("KEYFRAME DELETED", "small")
			else:
				hud.pop("MOVE THE PLAYHEAD ONTO A KEYFRAME", "small")
		"key_prev", "key_next":
			rp.play = false
			var nxt := arg == "key_next"
			var pick := -1.0
			for k in replay_keys:
				var kt: float = k.t
				if (nxt and kt > rp.t + 0.02 and (pick < 0.0 or kt < pick)) or (not nxt and kt < rp.t - 0.02 and (pick < 0.0 or kt > pick)):
					pick = kt
			if pick >= 0.0:
				rp.t = pick
		"key_clear":
			replay_keys.clear()
			if rp.cam == "keys":
				rp.cam = "free"
			hud.pop("KEYFRAMES CLEARED", "small")
		"in":
			rp.a = minf(rp.t, rp.b - 0.5)
		"out":
			rp.b = maxf(rp.t, rp.a + 0.5)
		"clear":
			rp.a = replay.start_t()
			rp.b = replay.end_t()
		"start":
			rp.t = rp.a
		"hide":
			_replay_ui(false)
		"show":
			_replay_ui(true)
		"done":
			_close_replay()


## Clean view: no controls and no floating name tags or score messages, so
## the clip looks like footage. The camera can still be moved; a tap (or the
## faint SHOW UI button) brings the controls back.
func _replay_ui(on: bool) -> void:
	rp.hide = not on
	hud.replay_ui_visible(on)
	var models: Array = _models.values()
	models.append(player.model)
	for m in models:
		for ch in (m as Node).get_children():
			if ch is Label3D:
				(ch as Label3D).visible = on


func _replay_input(event: InputEvent) -> void:
	var touch: Dictionary = rp.touch
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed and not hud.replay_ui_at(e.position):
			touch[e.index] = e.position
			rp["tap"] = [e.position, Time.get_ticks_msec()]
		elif not e.pressed:
			touch.erase(e.index)
			# a quick tap without dragging brings the hidden controls back
			if rp.hide and rp.has("tap") and e.position.distance_to(rp.tap[0]) < 14.0 and Time.get_ticks_msec() - int(rp.tap[1]) < 350:
				_replay_ui(true)
			rp.erase("tap")
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if not touch.has(e.index):
			return
		_take_free_cam()
		var fc: Dictionary = rp.fc
		if touch.size() == 1:
			# one finger: swing round the car
			fc.yaw = float(fc.yaw) - e.relative.x * 0.008
			fc.pitch = clampf(float(fc.pitch) + e.relative.y * 0.006, -0.08, 1.5)
		else:
			# two fingers: pinch to move in and out, drag together to pan
			var ids := touch.keys()
			var other: Vector2 = touch[ids[0] if ids[0] != e.index else ids[1]]
			var before: float = (touch[e.index] as Vector2).distance_to(other)
			var after := e.position.distance_to(other)
			if before > 10.0 and after > 10.0:
				fc.dist = clampf(float(fc.dist) * before / after, 2.5, 60.0)
			var yaw: float = fc.yaw
			var k: float = float(fc.dist) * 0.0006
			fc.px = float(fc.px) - cos(yaw) * e.relative.x * k
			fc.pz = float(fc.pz) + sin(yaw) * e.relative.x * k
			fc.py = clampf(float(fc.py) + e.relative.y * k, -0.6, 6.0)
		touch[e.index] = e.position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_take_free_cam()
			rp.fc.dist = clampf(float(rp.fc.dist) * (0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 2.5, 60.0)
	elif event is InputEventKey and (event as InputEventKey).pressed:
		match (event as InputEventKey).keycode:
			KEY_SPACE:
				_replay_act("play")
			KEY_LEFT:
				_replay_act("back")
			KEY_RIGHT:
				_replay_act("fwd")
			KEY_K:
				_replay_act("key_add")
			KEY_ESCAPE:
				_close_replay()


## Moving the view by hand: switch to the free camera, starting from
## wherever the camera is now so nothing jumps.
func _take_free_cam() -> void:
	if rp.cam == "free":
		return
	if rp.cam == "keys" and not replay_keys.is_empty():
		rp.fc = _keyed_cam(rp.t).duplicate()
	else:
		_grab_free_cam(rp.cam)
	rp.cam = "free"


## Free-camera settings that reproduce the current view of the car.
func _grab_free_cam(_from_mode: String) -> void:
	var centre := Vector3(player.x, 0.8, -player.l * 0.5)
	var d := cam.global_position - centre
	var dist := clampf(d.length(), 2.5, 60.0)
	rp.fc = {"yaw": atan2(d.x, d.z), "pitch": clampf(asin(clampf(d.y / maxf(d.length(), 0.01), -1.0, 1.0)), -0.08, 1.5),
		"dist": dist, "px": 0.0, "py": 0.0, "pz": 0.0, "fov": clampf(cam.fov, 20.0, 90.0)}


## A camera on a sphere round the car (plus a pan offset), so a shot keeps
## following the car however far it travels.
func _free_cam(fc: Dictionary) -> void:
	var centre := Vector3(player.x + float(fc.px), 0.8 + float(fc.py), -player.l * 0.5 + float(fc.pz))
	var yaw: float = fc.yaw
	var pitch: float = fc.pitch
	var dist: float = fc.dist
	var from := centre + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	from.y = maxf(from.y, 0.25)
	cam.near = 0.1
	cam.fov = fc.fov
	var land := get_viewport().get_visible_rect().size.x > get_viewport().get_visible_rect().size.y
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if land else Camera3D.KEEP_WIDTH
	cam.global_transform = Transform3D(Basis.looking_at(centre - from), from)


## The camera between keyframes: a smooth Catmull-Rom curve through them.
func _keyed_cam(t: float) -> Dictionary:
	var n := replay_keys.size()
	if n == 1 or t <= float(replay_keys[0].t):
		return replay_keys[0]
	if t >= float(replay_keys[n - 1].t):
		return replay_keys[n - 1]
	var i := 0
	while i < n - 2 and float(replay_keys[i + 1].t) <= t:
		i += 1
	var k1: Dictionary = replay_keys[i]
	var k2: Dictionary = replay_keys[i + 1]
	var k0: Dictionary = replay_keys[maxi(i - 1, 0)]
	var k3: Dictionary = replay_keys[mini(i + 2, n - 1)]
	var u := (t - float(k1.t)) / maxf(float(k2.t) - float(k1.t), 0.001)
	var out := {}
	for key in ["yaw", "pitch", "dist", "px", "py", "pz", "fov"]:
		var p1: float = k1[key]
		var p0: float = k0[key]
		var p2: float = k2[key]
		var p3: float = k3[key]
		if key == "yaw":  # turn the short way round
			p0 = p1 + wrapf(p0 - p1, -PI, PI)
			p2 = p1 + wrapf(p2 - p1, -PI, PI)
			p3 = p2 + wrapf(p3 - p2, -PI, PI)
		out[key] = 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)
	out.pitch = clampf(out.pitch, -0.08, 1.5)
	out.dist = clampf(out.dist, 2.5, 60.0)
	return out


# ---------------------------------------------------------------- fuel

## Plan the next fuel stop about STATION_EVERY_KM past after_z, on one of the
## scenery's station sites, with its own name and prices.
func _new_station(after_z: float) -> void:
	if not station.is_empty():
		last_station = station
	var km := randf_range(0.96, 1.08) * Data.STATION_EVERY_KM * Data.station_scale
	if _test_first_station > 0.0 and station.is_empty():
		km = _test_first_station / 1000.0
	var n := ceili((after_z + km * 1000.0 - Scenery.SITE) / Scenery.TREE_PERIOD)
	var pr := _station_prices(last_station.get("prices", {}))
	station = {"z": Scenery.site_z(n), "name": Data.STATION_NAMES.pick_random(), "color": Data.STATION_COLORS.pick_random(),
		"prices": pr.prices, "rise": pr.rise, "n": int(last_station.get("n", 0)) + 1}
	_send_stations()


## The prices at the next fuel stop, from the ones at the stop before it (empty for the first of a run). The first stop
## charges what a station does (regular $2.40 to $4.40 a litre, mid-grade about $5 and premium about $15 more); every
## stop after it asks 5 to 25% more than the one before (one rise for the whole board, rolled for each stop, and counted
## from the pump prices on the sign: Data.raised_price), whether or not the run stopped there, so the further a run goes
## the more fuel costs. Returns {"prices": {grade: $/L}, "rise": how much more regular is than at the stop before, as a fraction}.
func _station_prices(prev: Dictionary) -> Dictionary:
	if prev.is_empty():
		var reg := randf_range(2.4, 4.4)
		return {"prices": {"regular": Data.pump_price(reg), "mid": Data.pump_price(reg + 5.0 + randf_range(-0.8, 0.8)),
			"premium": Data.pump_price(reg + 15.0 + randf_range(-1.6, 1.6))}, "rise": 0.0}
	var rise := randf_range(Data.PRICE_RISE_MIN, Data.PRICE_RISE_MAX)
	var out := {}
	for g in Data.FUEL_ORDER:
		out[g] = Data.raised_price(float(prev[g]), rise)
	return {"prices": out, "rise": float(out.regular) / float(prev.regular) - 1.0}


func _send_stations() -> void:
	var list: Array = [station]
	if not last_station.is_empty():
		list.append(last_station)
	scenery.set_stations(list)


## Road distance of the player from the next fuel stop's pumps (negative before them).
func _station_rel() -> float:
	return player.z - float(station.z) if not station.is_empty() else -1.0e9


func _in_station_zone() -> bool:
	var rel := _station_rel()
	return rel > -GasStation.EXIT_START and rel < GasStation.MERGE_END


func _right_limit() -> float:
	return GasStation.right_edge(_station_rel()) if run and not station.is_empty() else Data.RAIL


## The exit lane counts as a lane (for lane assist and the arrow keys) while
## it is there to turn into.
func _exit_open() -> bool:
	if run == null or station.is_empty() or not run.pit.is_empty() or run.pit_skip == float(station.z):
		return false
	var rel := _station_rel()
	return rel > -GasStation.EXIT_FULL - 30.0 and rel < -GasStation.FORE + 5.0


func _lane_xs() -> Array:
	var xs: Array = Data.LANES.duplicate()
	if _exit_open():
		xs.append(GasStation.LANE_X)
	return xs


func _nearest_x(x: float) -> float:
	var best: float = Data.LANES[0]
	for lx in _lane_xs():
		if absf(float(lx) - x) < absf(best - x):
			best = lx
	return best


func _step_lane(x: float, dir: int) -> float:
	var xs := _lane_xs()
	var i := xs.find(_nearest_x(x))
	return xs[clampi(i + dir, 0, xs.size() - 1)]


## A fuel stop is close (or the car is at the pumps): hold back the boss and
## the police until it is behind.
func _station_busy() -> bool:
	if run == null or station.is_empty():
		return false
	if not run.pit.is_empty():
		return true
	var ahead := float(station.z) - player.z
	return ahead < GasStation.SIGNS[0] + 760.0 and ahead > -GasStation.MERGE_END - 30.0


## A race or pursuit is starting: if the next fuel stop would come up during
## it, move the stop to just after (it is still out of sight).
func _clear_station_for(span: float) -> void:
	if station.is_empty():
		return
	if float(station.z) - player.z < span + 400.0:
		var n := ceili((player.z + span + 600.0 - Scenery.SITE) / Scenery.TREE_PERIOD)
		station.z = Scenery.site_z(n)
		_send_stations()


func _gross_earnings() -> int:
	return run.cash_pts / 40 + int(run.dist / 50.0 * float(run.mods.mileage)) + run.cash_bonus   # (the points without the drift tune's x100)


## Points earned: into the run's score (Data.DRIFT_SCORE times over with the drift tune), and as they are into what
## the money, the stage's target and a boss race go by (so the tune makes the score, not the bosses or the bank, a
## hundred times bigger). Returns what the score got.
func _bank(pts: int) -> int:
	var shown := pts * (Data.DRIFT_SCORE if run.drift else 1)
	run.score += shown
	run.stage_score += pts
	run.cash_pts += pts
	if run.phase == "boss":
		run.b_score += pts
	return shown


## Money that can pay for fuel: the bank, plus what this run has earned so far.
func _funds() -> Dictionary:
	var from_run := maxi(0, _gross_earnings() - run.fuel_from_run)
	return {"bank": Save.data.cash, "run": from_run, "total": Save.data.cash + from_run}


## What the HUD's fuel stop tracker shows: how far it is to where the next stop's exit lane begins to peel off
## (negative inside the lane's length) and to its pumps. It is off when there is nothing to head for: the stop is far
## away and the tank is fine, it is too late to pull in, or the car is pulling in or has chosen to pass.
func _fuel_track() -> void:
	_trk_on = false
	if station.is_empty() or run == null or not run.pit.is_empty() or run.pit_skip == float(station.z):
		return
	_trk_pumps = float(station.z) - player.z
	_trk_entry = _trk_pumps - GasStation.EXIT_START
	if _trk_pumps < GasStation.FORE - 20.0:  # (a car this close to the pumps can no longer pull in: _pit_ready)
		return
	_trk_on = _trk_entry < 3000.0 or run.fuel <= st.tank * 0.3


## Warnings, the heads-up for the next stop, running dry, and moving on to
## the next stop once this one is behind.
func _update_fuel(dt: float) -> void:
	var frac: float = run.fuel / maxf(st.tank, 1.0)
	if frac > 0.3:
		run.fuel_warned = 0
	elif frac < 0.1 and run.fuel_warned < 2 and run.fuel > 0.0:
		run.fuel_warned = 2
		_notify("FUEL CRITICAL", "bad")
		sound.play("ding", 0.55, 0.0)
	elif frac < 0.25 and run.fuel_warned < 1:
		run.fuel_warned = 1
		_notify("LOW FUEL", "bad")
		sound.play("ding", 0.6, -2.0)
	if not station.is_empty():
		var ahead := float(station.z) - player.z
		# a kilometre from where the exit lane begins: a warning along the top of the screen (it fades by itself)
		var to_lane := ahead - GasStation.EXIT_START
		if to_lane < 1000.0 and to_lane > 100.0 and run.heads_up != float(station.z):
			run.heads_up = float(station.z)
			var g: String = st.grade
			var sub := "%s · %s $%.2f/L" % [String(station.name).to_upper(), Data.FUEL_GRADES[g].short, station.prices[g]]
			if float(station.rise) > 0.0:
				sub += "\nPRICES UP %d%% ON THE LAST STOP" % roundi(float(station.rise) * 100.0)
			hud.fuel_warning("FUEL STOP IN 1 KM", sub)
		if ahead < -GasStation.MERGE_END - 30.0 and run.pit.is_empty():
			_new_station(float(station.z))
	if run.fuel <= 0.0 and run.pit.is_empty():
		if run.dry_t == 0.0:
			hud.banner("OUT OF FUEL", "COASTING", "alert")
		run.dry_t += dt if player.v < 1.0 else 0.0001
		if run.dry_t > 1.2:
			_end_run("Ran out of fuel")


## How hard the car brakes when it pulls in without any rush (m/s²), the hardest it will brake to reach a pump it
## would otherwise miss, and the speed a car that comes in slower than that picks up to, so a crawl does not take
## a minute to reach the pumps.
const PIT_BRAKE := 13.0
const PIT_BRAKE_MAX := 24.0
const PIT_SPEED_IN := 14.0


## Can the car still stop at a pump? It parks with its middle level with the nearer pump, or the one beyond it,
## braking evenly from where it is, and it must have the room to swing across to the bay before the pump islands
## begin. That works at any speed and from anywhere along the exit lane: the car brakes as hard as it has to (up to
## PIT_BRAKE_MAX), and only a car that really cannot stop in time is left to drive on. Returns the plan: the car's
## rear when it stops, the braking, the speed it starts from and where it is lined up with the bay (or {}).
func _pit_plan() -> Dictionary:
	var zs: float = station.z
	var l: float = player.l
	var v := maxf(player.v, PIT_SPEED_IN)
	var swing := absf(GasStation.PUMP_X - player.x)
	for pump_rel in GasStation.PUMPS:
		var stop: float = zs + float(pump_rel) - l * 0.5
		var total := stop - player.z
		var align := minf(stop - 4.0, zs - 6.5 - l - 0.5)  # in line with the bay before the islands begin
		var room := align - player.z
		if total < 2.0 or room < 8.0:
			continue
		var a := v * v / (2.0 * total)
		if a > PIT_BRAKE_MAX:
			continue
		# the swing across takes as long as the car needs to cover the room it has, and that must not be a dart
		var t_room := (v - sqrt(maxf(v * v - 2.0 * a * room, 0.0))) / maxf(a, 0.001)
		if t_room < clampf(swing / 5.5, 0.9, 3.0):
			continue
		return {"stop": stop, "a": a, "v0": v, "align": align}
	return {}


## The car is in the exit lane (over the road's edge line, anywhere from where the lane begins to peel off) and can
## still stop at a pump: pull in.
func _pit_ready() -> bool:
	if station.is_empty() or run.phase != "cruise" or run.pit_skip == float(station.z):
		return false
	var rel := _station_rel()
	if rel < -GasStation.EXIT_START + 5.0 or rel > -GasStation.FORE + 20.0 or player.x <= Data.ROAD_HALF + 0.6:
		return false
	if _pit_plan().is_empty():
		if run.pit_hint != float(station.z) and rel < -50.0:  # too fast for now: brake and it will take you in
			run.pit_hint = float(station.z)
			hud.pop("SLOW DOWN TO PULL IN", "small")
		return false
	return true


func _start_pit() -> void:
	var plan := _pit_plan()
	if plan.is_empty():
		return
	run.pit = {"step": "in", "z0": player.z, "x0": player.x, "stop": plan.stop, "a": plan.a, "align": plan.align}
	run.combo = 0
	touches.clear()
	_refresh_inputs()
	_notify("PULLING IN", "small")
	if autotest:
		print("[autotest] pit start: %.1f m/s, %.1f m before the pumps, x %.2f; stops %.1f m past them, braking %.1f m/s²" % [
			player.v, -_station_rel(), player.x, float(plan.stop) - float(station.z), float(plan.a)])


## The car drives itself into the station, stops at a pump, and afterwards
## drives back out along the slip road to merge into the right-hand lane.
func _update_pit(dt: float) -> void:
	var pt: Dictionary = run.pit
	var zs: float = station.z
	var nx := player.x
	match pt.step:
		"in":
			var left: float = float(pt.stop) - player.z
			# braking evenly to the stop: the speed the car can still have with `left` to go (a car that came in slower
			# than the profile speeds up to it, a few m/s² at a time)
			var v_prof := sqrt(maxf(0.0, 2.0 * float(pt.a) * left))
			var v_was: float = player.v
			player.v = maxf(minf(v_prof, v_was + 4.0 * dt), 1.0 if left > 0.3 else 0.0)
			player.z = minf(player.z + player.v * dt, float(pt.stop))
			# across to the exit lane, then to the bay: from where the car is now (not from fixed places, so a car
			# that comes in late does not jump), and never over the rail before the forecourt opens
			var swing_from: float = maxf(zs - GasStation.FORE - 6.0, float(pt.z0))
			var lane_x := lerpf(float(pt.x0), GasStation.LANE_X, smoothstep(float(pt.z0), float(pt.z0) + 30.0, player.z))
			nx = lerpf(lane_x, GasStation.PUMP_X, smoothstep(swing_from, float(pt.align), player.z))
			player.braking = player.v <= v_was
			if player.z >= float(pt.stop) - 0.01:
				player.v = 0.0
				nx = GasStation.PUMP_X
				pt.step = "fuel"
				_open_refuel()
		"fuel":
			player.v = 0.0
		"out":
			player.v = minf(player.v + 6.0 * dt, 26.0)
			player.z += player.v * dt
			player.braking = false
			var to_lane := lerpf(GasStation.PUMP_X, GasStation.LANE_X, smoothstep(float(pt.stop) + 3.0, zs + GasStation.FORE + 10.0, player.z))
			nx = lerpf(to_lane, Data.LANES[3], smoothstep(zs + GasStation.FORE + 25.0, zs + GasStation.MERGE_END - 20.0, player.z))
			if player.z >= zs + GasStation.MERGE_END - 20.0:
				nx = Data.LANES[3]
				run.pit = {}
				target_x = nx
				run.invuln = maxf(run.invuln, 1.6)
	player.vx = (nx - player.x) / maxf(dt, 0.0001)
	player.x = nx
	if player.v > 0.05:
		# point along the path it is driving; the wheels turn for its curve
		var ny := clampf(atan2(player.vx, maxf(player.v, 0.5)), -0.5, 0.5)
		var r := (ny - player.yaw) / maxf(dt, 0.0001)
		player.yaw = ny
		player.course = ny
		player.yaw_rate = r
		player.steer = move_toward(player.steer, clampf(atan(r * player.l * 0.6 / maxf(player.v, 0.5)), -0.6, 0.6), 1.8 * dt)
	player_accel = 0.0


func _open_refuel() -> void:
	state = S.REFUEL
	pump = {"litres": 0.0, "bill": 0.0, "on": false, "auto": false, "t": 0.0, "msg": ""}
	touches.clear()
	key_gas = false
	key_brake = false
	key_space = false
	_refresh_inputs()
	hud.set_play_visible(false)
	hud.show_refuel(_refuel_view())
	sound.play("ding", 0.8, -6.0)
	if autotest:
		print("[autotest] fuel stop %d %s: %.1f of %.0f L, %s $%.2f/L (%+.0f%% on the stop before), funds $%d, car centre %.2f m from a pump, x %.1f" % [station.n, station.name, run.fuel, st.tank, st.grade, station.prices[st.grade], float(station.rise) * 100.0, _funds().total,
			minf(absf(player.z + player.l * 0.5 - float(station.z) - GasStation.PUMPS[0]), absf(player.z + player.l * 0.5 - float(station.z) - GasStation.PUMPS[1])), player.x])


func _pump_frame(dt: float) -> void:
	pump.t += dt
	var price: float = _fuel_price()
	if pump.on:
		var room: float = st.tank - run.fuel
		var afford: float = (float(_funds().total) - float(pump.bill)) / price
		var add := minf((32.0 if pump.auto else 14.0) * dt, minf(room, afford))
		if add <= 0.0005:
			pump.on = false
			pump.auto = false
			pump.msg = "Tank full." if room <= 0.01 else "That's all the money you have."
			sound.play("ding", 1.2, -4.0)
		else:
			run.fuel += add
			pump.litres += add
			pump.bill += add * price
	hud.update_refuel(_refuel_view())
	if autotest:
		if pump.t > 0.5 and float(pump.litres) == 0.0 and not pump.on:
			pump.on = true
			pump.auto = true
		elif pump.t > 3.0 and not pump.on:
			_pay_and_go()


## What a litre costs this run at this stop: the price on the sign, less the Fuel card's discount.
func _fuel_price() -> float:
	return float(station.prices[st.grade]) * (float(run.mods.fuel_price) if run else 1.0)


## How long a police pursuit lasts before you have escaped it (shorter with the Police scanner).
func _cop_time() -> float:
	return COP_TIME * (0.75 if run and run.taken.has("scanner") else 1.0)


## The prize for beating this stage's boss (double for a Bounty hunter).
func _boss_prize() -> int:
	return 200 * run.stage * (2 if run.taken.has("bounty") else 1)


func _refuel_view() -> Dictionary:
	var f := _funds()
	var price: float = _fuel_price()
	return {"name": station.name, "grade": st.grade, "prices": station.prices, "rise": station.rise, "fuel": run.fuel, "tank": st.tank,
		"litres": pump.litres, "bill": pump.bill, "pumping": pump.on, "bank": f.bank, "run": f.run, "total": f.total,
		"to_fill": (st.tank - run.fuel) * price, "price": price, "msg": pump.msg,
		"car": Data.car_by_id(Save.data.selected).name}


## Pay what was pumped (this run's earnings first, then the bank) and drive on.
func _pay_and_go() -> void:
	if state != S.REFUEL:
		return
	var bill := ceili(float(pump.bill) - 0.0001)
	if bill > 0:
		var from_run := mini(bill, maxi(0, _gross_earnings() - run.fuel_from_run))
		run.fuel_from_run += from_run
		Save.data.cash = maxi(0, Save.data.cash - (bill - from_run))
		run.fuel_paid += bill
		Save.persist()
		_notify("PAID $%s · %.1f L" % [Fmt.num(bill), pump.litres], "hot")
		if autotest:
			print("[autotest] paid $%d for %.1f L (%d from this run), tank %.1f L" % [bill, pump.litres, from_run, run.fuel])
	pump.on = false
	state = S.PLAY
	hud.show_screen("")
	hud.set_play_visible(true)
	run.pit.step = "out"
	run.dry_t = 0.0


# ---------------------------------------------------------------- tutorial

## The tutorial: a short drive on an empty highway, a lesson at a time on a sign at the top of the screen (Hud.tut_show),
## then a tour of the settings that matter on a phone (the steering method, where the pedals go, the mirror). Nothing
## in it costs anything: no lives are lost, the car is not damaged, there is no fuel to buy, and no boss, police car or
## speed check turns up. Each lesson has a goal the game checks (`goal`, counted in tut.n); a lesson with none is read
## and passed with NEXT. After TUT_SKIP_AFTER seconds on a lesson NEXT appears anyway, so nobody is ever stuck.
const TUT_STEPS := [
	{"id": "welcome", "title": "WELCOME TO REDLINE RUSH", "goal": 0,
		"text": "A short drive to learn the controls. Do what this sign says; it ticks off each step as you do it."},
	{"id": "gas", "title": "ACCELERATE", "goal": 1, "pulse": "gas",
		"text": "Hold the GAS pedal (bottom right) to speed up. Get to %s."},
	{"id": "steer", "title": "STEER", "goal": 2,
		"text": "%s Change lanes twice."},
	{"id": "brake", "title": "BRAKE", "goal": 1, "pulse": "brake",
		"text": "Hold the BRAKE pedal (bottom left) to slow down. Get below %s."},
	{"id": "traffic", "title": "WEAVE THROUGH TRAFFIC", "goal": 5, "traffic": true,
		"text": "Cars ahead! Hold GAS and steer round them. Pass 5 cars without hitting them."},
	{"id": "near", "title": "NEAR MISSES", "goal": 2, "traffic": true,
		"text": "Passing close (under 1 m) is a NEAR MISS: big points. Chain them quickly and your multiplier (top left) climbs. Get 2."},
	{"id": "rules", "title": "HOW A RUN WORKS", "goal": 0, "traffic": true,
		"text": "Every hit costs a life (here it is free) and the run ends when they are gone. Drive far or score enough and a BOSS races you: beat it for cash and an upgrade. Fill up at the fuel stops on the right."},
]
const TUT_SKIP_AFTER := 14.0


## Start the tutorial (the first launch's welcome card, or TUTORIAL on the main menu).
func _start_tutorial() -> void:
	if state == S.PLAY and run:
		return
	_start_run(true)
	if autotest:
		print("[autotest] tutorial started")


func _send_stations_none() -> void:
	scenery.set_stations([])


## What a lesson's sign says, with the player's own speed unit and steering method in it.
func _tut_text(i: int) -> String:
	var st_: Dictionary = TUT_STEPS[i]
	var text: String = st_.text
	var mph: bool = Save.setting("units") == "mph"
	match String(st_.id):
		"gas":
			text = text % ("62 mph" if mph else "100 km/h")
		"brake":
			text = text % ("37 mph" if mph else "60 km/h")
		"steer":
			text = text % _steer_how()
	return text


## How the chosen steering method is used, in one sentence.
func _steer_how() -> String:
	return {"swipe": "Swipe left or right anywhere on the screen to steer.", "stick": "Touch anywhere and push the stick that appears left or right to steer.",
		"wheel": "Turn the on-screen wheel with your thumb to steer.", "buttons": "Hold the left and right arrow buttons to steer.",
		"tilt": "Tilt your phone left or right, like a steering wheel, to steer."}.get(Save.setting("steer_mode"), "Swipe left or right to steer.")


## Go to lesson `i` (past the last: the settings tour).
func _tut_enter(i: int) -> void:
	tut.i = i
	tut.t = 0.0
	tut.n = 0
	tut.passes = 0
	tut.near = 0
	tut.lane = Data.nearest_lane(player.x)
	if i >= TUT_STEPS.size():
		_tut_settings(0)
		return
	var st_: Dictionary = TUT_STEPS[i]
	var had_traffic: bool = tut.traffic
	tut.traffic = st_.get("traffic", false)
	if tut.traffic and not had_traffic:
		for k in 6:  # (a few cars ahead to start the lesson with, in different lanes)
			_try_spawn(player.z + 70.0 + k * 38.0, k % 4)
	hud.tut_pulse(String(st_.get("pulse", "")))
	_tut_show()
	if i > 0:
		sound.play("ding", 1.3, -6.0)
	if autotest:
		print("[autotest] tutorial step %d: %s" % [i + 1, st_.id])


func _tut_show() -> void:
	var i: int = tut.i
	var st_: Dictionary = TUT_STEPS[i]
	var goal: int = st_.goal
	hud.tut_show({"step": i + 1, "of": TUT_STEPS.size() + 1, "title": st_.title, "text": _tut_text(i),
		"goal": goal, "n": mini(int(tut.n), goal), "next": goal == 0 or float(tut.t) > TUT_SKIP_AFTER,
		"next_text": "NEXT  →" if goal == 0 else "SKIP THIS STEP  →"})


## Each frame of the drive: check the lesson's goal.
func _tut_update(dt: float) -> void:
	if tut.phase == "settings":
		return
	tut.t += dt
	var kmh := player.v * 3.6
	var n0: int = tut.n
	if tut.phase == "try":   # trying a new steering method out, from the settings tour
		var ln := Data.nearest_lane(player.x)
		if ln != int(tut.lane):
			tut.lane = ln
			tut.n += 1
		if int(tut.n) != n0:
			hud.tut_show({"step": 0, "of": 0, "title": "TRY YOUR NEW CONTROLS", "text": _steer_how() + " Change lanes twice.", "goal": 2, "n": mini(int(tut.n), 2), "next": true, "next_text": "BACK TO THE TOUR  →"})
		if int(tut.n) >= 2:
			sound.play("chime", 1.2, -4.0)
			_tut_settings(1)
		return
	var st_: Dictionary = TUT_STEPS[int(tut.i)]
	match String(st_.id):
		"gas":
			tut.n = 1 if kmh >= 100.0 else 0
		"steer":
			var ln := Data.nearest_lane(player.x)
			if ln != int(tut.lane) and absf(player.x - Data.LANES[ln]) < 0.6:
				tut.lane = ln
				tut.n += 1
		"brake":
			tut.n = 1 if kmh < 60.0 else 0
		"traffic":
			tut.n = tut.passes
		"near":
			tut.n = tut.near
	var goal: int = st_.goal
	if goal > 0 and int(tut.n) >= goal:
		sound.play("chime", 1.2, -4.0)
		_tut_enter(int(tut.i) + 1)
		return
	if int(tut.n) != n0 or (float(tut.t) > TUT_SKIP_AFTER and float(tut.t) - dt <= TUT_SKIP_AFTER):
		_tut_show()
	if autotest and ((goal == 0 and float(tut.t) > 2.5) or float(tut.t) > TUT_SKIP_AFTER + 1.0):
		_tut_act("next")   # (the test driver reads quickly, and takes SKIP THIS STEP when it is offered)


## The test driver's hands in the tutorial: what each lesson asks for. Returns false to drive as usual (in traffic).
func _tut_autopilot() -> bool:
	if tut.phase == "try":
		ap_gas = player.v < 22.0
		ap_brake = false
		if absf(player.x - target_x) < 0.4:
			target_x = Data.LANES[1] if absf(target_x - Data.LANES[2]) < 0.1 else Data.LANES[2]
		return true
	match String(TUT_STEPS[int(tut.i)].id):
		"welcome", "rules":
			ap_gas = false
			ap_brake = false
			return true
		"gas":
			ap_gas = true
			ap_brake = false
			return true
		"steer":
			ap_gas = player.v < 28.0
			ap_brake = false
			if absf(player.x - target_x) < 0.4:
				target_x = Data.LANES[1] if absf(target_x - Data.LANES[2]) < 0.1 else Data.LANES[2]
			return true
		"brake":
			ap_gas = false
			ap_brake = true
			return true
	return false


## The settings tour: a sheet over the paused game, page by page (Hud.render_tut_settings).
func _tut_settings(page: int) -> void:
	tut.phase = "settings"
	tut.page = page
	hud.tut_pulse("")
	hud.tut_hide()
	state = S.PAUSED
	touches.clear()
	key_gas = false
	key_brake = false
	key_space = false
	_refresh_inputs()
	hud.render_tut_settings(page)
	hud.show_screen("tutset")
	if autotest:
		print("[autotest] tutorial settings page %d" % (page + 1))
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if not tut.is_empty() and tut.phase == "settings" and int(tut.page) == page:
				_tut_act("try" if page == 0 and not tut.has("tried") else ("garage" if page >= 3 else "next")))


## The tutorial's buttons: next, skip, and in the settings tour prev, try (drive with the new steering), run, garage.
func _tut_act(what: String) -> void:
	if tut.is_empty():
		return
	match what:
		"next":
			if tut.phase == "settings":
				_tut_settings(mini(int(tut.page) + 1, 3))
			elif tut.phase == "try":
				_tut_settings(1)
			else:
				_tut_enter(int(tut.i) + 1)
		"prev":
			if tut.phase == "settings" and int(tut.page) > 0:
				_tut_settings(int(tut.page) - 1)
		"try":
			tut.phase = "try"
			tut.tried = true
			tut.n = 0
			tut.lane = Data.nearest_lane(player.x)
			target_x = player.x
			state = S.PLAY
			hud.show_screen("")
			hud.set_play_visible(true)
			hud.layout_pedals()
			_calibrate_tilt()
			hud.tut_show({"step": 0, "of": 0, "title": "TRY YOUR NEW CONTROLS", "text": _steer_how() + " Change lanes twice.", "goal": 2, "n": 0, "next": true, "next_text": "BACK TO THE TOUR  →"})
		"skip":
			_end_tutorial("menu")
		"run":
			_end_tutorial("run")
		"garage":
			_end_tutorial("menu")


## The tutorial is over (finished or skipped): it is not offered at start again, and the game goes on to `then`
## ("run": the player's first real run, "menu": the garage).
func _end_tutorial(then: String) -> void:
	Save.data["tutorial_done"] = true
	Save.persist()
	if autotest:
		print("[autotest] tutorial over: %s" % then)
	tut = {}
	hud.tut_hide()
	hud.tut_pulse("")
	_end_crash()
	run = null
	_remove_boss()
	_trap_clear()
	finish_z = -1.0
	_compute_stats()
	if then == "run":
		_start_run()
	else:
		_go_menu()
