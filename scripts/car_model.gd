class_name CarModel
extends Node3D
## Low-poly vehicle with real proportions. The body is lofted from a side
## profile with rounded shoulders; the greenhouse has a raked windshield and
## rear glass with painted pillars. Geometry is built once per vehicle type
## and shared; only materials differ per car. Origin is the centre of the
## rear bumper at ground level; the car faces -Z.

static var _mats := {}
static var _meshes := {}
static var _kits := {}
static var _shadow_mat: StandardMaterial3D
static var _shadow_mesh: PlaneMesh
static var night := 0.0  # 0 = day .. 1 = dusk with headlights on (set_night)
static var _beam_mat: StandardMaterial3D
static var _beam_mesh: ArrayMesh

# Per-type body data. body stations: [distance from rear (m), top height, width scale].
# gh (greenhouse): [base rear z, base front z, roof rear z, roof front z, base y, roof y, base width, roof width].
# pillars: side-window pillar spans along the side, 0 = rear edge, 1 = front edge.
const PROFILES := {
	# BEGIN IMPORTED PROFILES
	"hot_hatch": {
		"mesh": "res://assets/models/car_pulse.mesh",
		"mesh_lq": "res://assets/models/car_pulse_lq.mesh",
		"body": [[0, 0.989, 0.913], [0.1, 1.015, 0.944], [0.3, 0.929, 0.965], [0.7, 0.929, 0.994], [1.2, 0.929, 0.973], [1.8, 0.929, 0.954], [2.4, 0.929, 0.956], [3, 0.954, 0.977], [3.5, 0.85, 0.996], [3.9, 0.81, 0.977], [4.2, 0.788, 0.949], [4.371, 0.733, 0.888]],
		"gh": [0.169, 2.836, 0.726, 2.056, 0.889, 1.457, 0.856, 0.651],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.745,
		"tyre": [0.23, 0.23],
		"wheel": [0.324, 0.796, 3.446],
		"wheel_x": [0.785, 0.78],
		"plate_y": 0.66,
		"badge_y": 0.765,
		"eye_back": 1.3,
		"eye_y": 1.249,
		"dash_drop": 0,
		"dash_hw": 0.62,
		"ws_base_hw": 0.58,
		"mirror_d": 2.01,
		"parts": "res://assets/models/car_pulse_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#232427",
		"eye": [-0.37, 1.1, -1.816],
		"plate_z": -0.028},
	"sport_sedan": {
		"mesh": "res://assets/models/car_vector.mesh",
		"mesh_lq": "res://assets/models/car_vector_lq.mesh",
		"body": [[0, 1.018, 0.875], [0.1, 1.185, 0.918], [0.3, 1.215, 0.955], [0.7, 0.93, 0.996], [1.2, 0.93, 0.988], [1.8, 0.93, 0.953], [2.4, 0.93, 0.952], [3, 0.909, 0.964], [3.5, 0.869, 0.992], [3.9, 0.84, 0.986], [4.2, 0.825, 0.958], [4.545, 0.783, 0.883]],
		"gh": [0.397, 2.665, 1.047, 1.615, 0.89, 1.517, 0.858, 0.526],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.699,
		"tyre": [0.24, 0.24],
		"wheel": [0.327, 0.905, 3.555],
		"wheel_x": [0.773, 0.773],
		"plate_y": 0.62,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.25,
		"dash_drop": 0,
		"dash_hw": 0.62,
		"ws_base_hw": 0.59,
		"mirror_d": 1.56,
		"parts": "res://assets/models/car_vector_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#1c1d20",
		"eye": [-0.37, 1.07, -1.645],
		"plate_z": -0.037},
	"compact": {
		"mesh": "res://assets/models/car_hornet.mesh",
		"mesh_lq": "res://assets/models/car_hornet_lq.mesh",
		"body": [[0, 0.921, 0.878], [0.1, 1.091, 0.924], [0.3, 0.918, 0.97], [0.7, 0.918, 1], [1.2, 0.918, 0.965], [1.8, 0.918, 0.964], [2.4, 0.918, 0.971], [3, 0.871, 0.998], [3.5, 0.795, 0.956], [3.688, 0.712, 0.827]],
		"gh": [0.122, 2.582, 0.605, 0.609, 0.878, 1.663, 0.841, 0.003],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.724,
		"tyre": [0.201, 0.201],
		"wheel": [0.298, 0.682, 2.982],
		"wheel_x": [0.7, 0.705],
		"plate_y": 0.66,
		"badge_y": 0.77,
		"eye_back": 1.3,
		"eye_y": 1.238,
		"dash_drop": 0,
		"dash_hw": 0.54,
		"ws_base_hw": 0.51,
		"mirror_d": 0.56,
		"parts": "res://assets/models/car_hornet_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#1d1e21",
		"eye": [-0.37, 1.16, -1.572],
		"plate_z": -0.019},
	"coupe": {
		"mesh": "res://assets/models/car_comet.mesh",
		"mesh_lq": "res://assets/models/car_comet_lq.mesh",
		"body": [[0, 0.987, 0.887], [0.1, 0.987, 0.914], [0.3, 0.95, 0.951], [0.7, 0.829, 0.999], [1.2, 0.829, 0.98], [1.8, 0.829, 0.937], [2.4, 0.829, 1.076], [3, 0.785, 0.97], [3.5, 0.778, 0.982], [3.9, 0.731, 0.963], [4.2, 0.701, 0.92], [4.304, 0.676, 0.864]],
		"gh": [0.316, 2.466, 1.238, 1.372, 0.789, 1.356, 0.874, 0.432],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.726,
		"tyre": [0.21, 0.21],
		"wheel": [0.315, 0.861, 3.436],
		"wheel_x": [0.775, 0.76],
		"plate_y": 0.58,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.149,
		"dash_drop": 0,
		"dash_hw": 0.59,
		"ws_base_hw": 0.56,
		"mirror_d": 1.32,
		"parts": "res://assets/models/car_comet_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1b1c1f",
		"eye": [-0.37, 0.97, -1.456],
		"plate_z": -0.028},
	"kestrel": {
		"mesh": "res://assets/models/car_kestrel.mesh",
		"mesh_lq": "res://assets/models/car_kestrel_lq.mesh",
		"body": [[0, 0.901, 0.935], [0.1, 0.928, 0.969], [0.3, 0.873, 0.987], [0.7, 0.873, 0.996], [1.2, 0.873, 0.992], [1.8, 0.873, 0.992], [2.4, 0.873, 0.992], [3, 0.864, 0.999], [3.5, 0.832, 0.996], [3.9, 0.806, 0.974], [4.021, 0.781, 0.939]],
		"gh": [0.221, 2.741, 1.946, 1.949, 0.833, 1.587, 0.845, 0.003],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.603,
		"tyre": [0.181, 0.181],
		"wheel": [0.295, 0.741, 3.211],
		"wheel_x": [0.7, 0.7],
		"plate_y": 0.585,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.193,
		"dash_drop": 0,
		"dash_hw": 0.58,
		"ws_base_hw": 0.55,
		"mirror_d": 1.9,
		"parts": "res://assets/models/car_kestrel_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#2b2c2f",
		"eye": [-0.37, 1.12, -1.771],
		"plate_z": -0.028},
	"bruiser": {
		"mesh": "res://assets/models/car_bruiser.mesh",
		"mesh_lq": "res://assets/models/car_bruiser_lq.mesh",
		"body": [[0, 1.016, 0.896], [0.1, 1.069, 0.933], [0.3, 1.056, 0.956], [0.7, 1.045, 0.987], [1.2, 0.966, 0.991], [1.8, 0.966, 0.976], [2.4, 0.966, 0.963], [3, 0.983, 0.965], [3.5, 0.951, 0.976], [3.9, 0.959, 0.985], [4.2, 0.959, 0.977], [5.08, 0.84, 0.914]],
		"gh": [0.83, 2.93, 1.43, 2.29, 0.926, 1.38, 0.834, 0.6],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.715,
		"tyre": [0.264, 0.264],
		"wheel": [0.355, 1.13, 4.09],
		"wheel_x": [0.81, 0.815],
		"plate_y": 0.62,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.21,
		"dash_drop": 0,
		"dash_hw": 0.65,
		"ws_base_hw": 0.61,
		"mirror_d": 2.24,
		"parts": "res://assets/models/car_bruiser_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#1a1a1c",
		"eye": [-0.37, 1.06, -1.9],
		"plate_z": -0.037},
	"copperhead": {
		"mesh": "res://assets/models/car_copperhead.mesh",
		"mesh_lq": "res://assets/models/car_copperhead_lq.mesh",
		"body": [[0, 1.018, 0.872], [0.1, 1.035, 0.907], [0.3, 0.849, 0.931], [0.7, 0.849, 0.975], [1.2, 0.849, 0.999], [1.8, 0.849, 0.939], [2.4, 0.849, 0.922], [3, 0.89, 0.934], [3.5, 0.881, 0.973], [3.9, 0.881, 0.97], [4.2, 0.836, 0.974], [4.819, 0.806, 0.903]],
		"gh": [0.261, 2.801, 1.212, 3.161, 0.809, 1.3, 0.836, 0.673],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.666,
		"tyre": [0.279, 0.279],
		"wheel": [0.343, 1.111, 3.861],
		"wheel_x": [0.795, 0.8],
		"plate_y": 0.47,
		"badge_y": 0.67,
		"eye_back": 1.3,
		"eye_y": 1.13,
		"dash_drop": 0.17,
		"dash_hw": 0.62,
		"ws_base_hw": 0.58,
		"mirror_d": 3.11,
		"parts": "res://assets/models/car_copperhead_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#2a1d14",
		"eye": [-0.37, 1.04, -1.841],
		"plate_z": -0.028},
	"halcyon": {
		"mesh": "res://assets/models/car_halcyon.mesh",
		"mesh_lq": "res://assets/models/car_halcyon_lq.mesh",
		"body": [[0, 1.001, 0.814], [0.1, 1.001, 0.923], [0.3, 0.993, 0.97], [0.7, 0.835, 1], [1.2, 0.835, 0.998], [1.8, 0.835, 0.946], [2.4, 0.835, 0.924], [3, 0.872, 0.961], [3.5, 0.774, 0.978], [3.9, 0.725, 0.974], [4.2, 0.65, 0.958], [4.602, 0.459, 0.734]],
		"gh": [0.649, 2.939, 1.529, 2.339, 0.795, 1.18, 0.798, 0.602],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.722,
		"tyre": [0.269, 0.269],
		"wheel": [0.343, 0.889, 3.539],
		"wheel_x": [0.825, 0.835],
		"plate_y": 0.4,
		"badge_y": 0.78,
		"eye_back": 1.36,
		"eye_y": 1.01,
		"dash_drop": 0.17,
		"dash_hw": 0.63,
		"ws_base_hw": 0.6,
		"mirror_d": 2.29,
		"parts": "res://assets/models/car_halcyon_parts/",
		"paint_pbr": [0, 0.3, 1, 0.03],
		"back": "#18181a",
		"eye": [-0.37, 0.93, -1.989],
		"plate_z": -0.036},
	"static": {
		"mesh": "res://assets/models/car_static.mesh",
		"mesh_lq": "res://assets/models/car_static_lq.mesh",
		"body": [[0, 0.942, 0.811], [0.1, 0.962, 0.906], [0.3, 0.977, 0.957], [0.7, 0.971, 0.999], [1.2, 0.828, 0.998], [1.8, 0.828, 0.954], [2.4, 0.828, 0.928], [3, 0.828, 1.011], [3.5, 0.785, 0.99], [3.9, 0.785, 0.994], [4.2, 0.723, 0.971], [4.768, 0.47, 0.687]],
		"gh": [0.765, 3.055, 1.675, 2.427, 0.788, 1.175, 0.78, 0.54],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.744,
		"tyre": [0.289, 0.289],
		"wheel": [0.35, 1.005, 3.765],
		"wheel_x": [0.835, 0.84],
		"plate_y": 0.73,
		"badge_y": 0.63,
		"eye_back": 1.37,
		"eye_y": 1.005,
		"dash_drop": 0.17,
		"dash_hw": 0.59,
		"ws_base_hw": 0.56,
		"mirror_d": 2.38,
		"parts": "res://assets/models/car_static_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#8e8f8c",
		"eye": [-0.37, 0.93, -2.055],
		"plate_z": -0.003},
	"marshal": {
		"mesh": "res://assets/models/car_marshal.mesh",
		"mesh_lq": "res://assets/models/car_marshal_lq.mesh",
		"body": [[0, 1.045, 0.902], [0.1, 1.084, 0.935], [0.3, 1.085, 0.95], [0.7, 0.963, 0.982], [1.2, 0.963, 0.998], [1.8, 0.963, 0.985], [2.4, 0.963, 0.984], [3, 0.963, 0.984], [3.5, 0.96, 0.986], [3.9, 0.94, 0.998], [4.2, 0.928, 0.98], [5.311, 0.823, 0.402]],
		"gh": [0.591, 3.051, 1.418, 1.674, 0.923, 1.564, 0.853, 0.209],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.663,
		"tyre": [0.24, 0.24],
		"wheel": [0.345, 1.091, 4.131],
		"wheel_x": [0.8, 0.8],
		"plate_y": 0.64,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.283,
		"dash_drop": 0,
		"dash_hw": 0.65,
		"ws_base_hw": 0.62,
		"mirror_d": 1.62,
		"parts": "res://assets/models/car_marshal_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#2a2b2e",
		"eye": [-0.37, 1.14, -2.091],
		"plate_z": -0.028},
	"lastexit": {
		"mesh": "res://assets/models/car_lastexit.mesh",
		"mesh_lq": "res://assets/models/car_lastexit_lq.mesh",
		"body": [[0, 0.924, 0.828], [0.1, 0.96, 0.926], [0.3, 1.129, 0.958], [0.7, 0.969, 0.994], [1.2, 0.805, 0.997], [1.8, 0.805, 0.957], [2.4, 0.805, 0.913], [3, 0.805, 1.039], [3.5, 0.757, 0.969], [3.9, 0.762, 0.979], [4.2, 0.684, 0.97], [4.882, 0.424, 0.761]],
		"gh": [0.829, 3.139, 0.255, 2.269, 0.765, 1.174, 0.765, 0.883],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.737,
		"tyre": [0.304, 0.304],
		"wheel": [0.353, 1.079, 3.809],
		"wheel_x": [0.855, 0.87],
		"plate_y": 0.47,
		"badge_y": 0.78,
		"eye_back": 1.37,
		"eye_y": 1.004,
		"dash_drop": 0.17,
		"dash_hw": 0.63,
		"ws_base_hw": 0.59,
		"mirror_d": 2.22,
		"parts": "res://assets/models/car_lastexit_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#141416",
		"eye": [-0.37, 0.9, -2.169]},
	"vanta": {
		"mesh": "res://assets/models/car_vanta.mesh",
		"mesh_lq": "res://assets/models/car_vanta_lq.mesh",
		"body": [[0, 0.952, 0.834], [0.1, 1.022, 0.898], [0.3, 0.992, 0.937], [0.7, 0.856, 0.981], [1.2, 0.856, 0.992], [1.8, 0.856, 0.958], [2.4, 0.856, 0.953], [3, 0.856, 1.078], [3.5, 0.839, 0.986], [3.9, 0.829, 0.992], [4.2, 0.799, 0.991], [4.763, 0.688, 0.852]],
		"gh": [0.482, 3.04, 1.272, 1.87, 0.816, 1.463, 0.86, 0.508],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.727,
		"tyre": [0.25, 0.25],
		"wheel": [0.332, 1.05, 3.9],
		"wheel_x": [0.785, 0.79],
		"plate_y": 0.6,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.176,
		"dash_drop": 0,
		"dash_hw": 0.64,
		"ws_base_hw": 0.6,
		"mirror_d": 1.82,
		"parts": "res://assets/models/car_vanta_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1b1c1f",
		"eye": [-0.37, 1.07, -1.95],
		"plate_z": -0.037},
	"overdrive": {
		"mesh": "res://assets/models/car_overdrive.mesh",
		"mesh_lq": "res://assets/models/car_overdrive_lq.mesh",
		"body": [[0, 0.923, 0.824], [0.1, 0.989, 0.904], [0.3, 1.274, 0.934], [0.7, 0.86, 0.973], [1.2, 0.86, 0.989], [1.8, 0.86, 0.953], [2.4, 0.86, 0.952], [3, 0.891, 0.961], [3.5, 0.821, 0.993], [3.9, 0.777, 0.994], [4.2, 0.745, 0.95], [4.565, 0.628, 0.813]],
		"gh": [0.473, 2.85, 0.211, 2.25, 0.82, 1.28, 0.823, 0.812],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.679,
		"tyre": [0.24, 0.24],
		"wheel": [0.318, 1.06, 3.61],
		"wheel_x": [0.765, 0.765],
		"plate_y": 0.58,
		"badge_y": 0.68,
		"eye_back": 1.3,
		"eye_y": 1.11,
		"dash_drop": 0.17,
		"dash_hw": 0.6,
		"ws_base_hw": 0.56,
		"mirror_d": 2.2,
		"parts": "res://assets/models/car_overdrive_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#232427",
		"eye": [-0.37, 1, -1.67],
		"plate_z": -0.037},
	"blackice": {
		"mesh": "res://assets/models/car_blackice.mesh",
		"mesh_lq": "res://assets/models/car_blackice_lq.mesh",
		"body": [[0, 1.284, 0.853], [0.1, 0.915, 0.894], [0.3, 0.915, 0.93], [0.7, 0.915, 0.982], [1.2, 0.915, 0.997], [1.8, 0.915, 0.966], [2.4, 0.915, 0.947], [3, 0.915, 0.952], [3.5, 0.905, 0.973], [3.9, 0.902, 0.997], [4.2, 0.899, 0.994], [5.048, 0.732, 0.836]],
		"gh": [0.083, 3.17, 0.44, 2.34, 0.875, 1.484, 0.865, 0.617],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.765,
		"tyre": [0.279, 0.279],
		"wheel": [0.365, 1.132, 4.06],
		"wheel_x": [0.815, 0.82],
		"plate_y": 0.64,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.235,
		"dash_drop": 0,
		"dash_hw": 0.67,
		"ws_base_hw": 0.63,
		"mirror_d": 2.29,
		"parts": "res://assets/models/car_blackice_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1b1c1f",
		"eye": [-0.37, 1.08, -2.07],
		"plate_z": -0.042},
	"risingsun": {
		"mesh": "res://assets/models/car_risingsun.mesh",
		"mesh_lq": "res://assets/models/car_risingsun_lq.mesh",
		"body": [[0, 1.008, 0.867], [0.1, 1.06, 0.913], [0.3, 1.162, 0.95], [0.7, 0.912, 0.989], [1.2, 0.912, 0.999], [1.8, 0.912, 0.961], [2.4, 0.912, 0.955], [3, 0.969, 0.958], [3.5, 0.879, 0.993], [3.9, 0.871, 0.985], [4.2, 0.85, 0.986], [4.76, 0.707, 0.859]],
		"gh": [0.451, 2.98, 1.222, 2.2, 0.872, 1.399, 0.858, 0.568],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.715,
		"tyre": [0.264, 0.264],
		"wheel": [0.355, 1.04, 3.82],
		"wheel_x": [0.8, 0.795],
		"plate_y": 0.64,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.229,
		"dash_drop": 0,
		"dash_hw": 0.65,
		"ws_base_hw": 0.61,
		"mirror_d": 2.15,
		"parts": "res://assets/models/car_risingsun_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1b1c1f",
		"eye": [-0.37, 1.07, -1.81],
		"plate_z": -0.037},
	"kingpin": {
		"mesh": "res://assets/models/car_kingpin.mesh",
		"mesh_lq": "res://assets/models/car_kingpin_lq.mesh",
		"body": [[0, 1.046, 0.865], [0.1, 1.318, 0.904], [0.3, 1.058, 0.932], [0.7, 1.058, 0.982], [1.2, 1.058, 0.632], [1.8, 1.058, 0.96], [2.4, 1.058, 0.944], [3, 1.058, 0.949], [3.5, 1.04, 0.965], [3.9, 1.002, 0.989], [4.2, 0.983, 0.661], [5.155, 0.847, 0.87]],
		"gh": [0.272, 3.182, 0.924, 2.432, 1.018, 1.638, 0.872, 0.635],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.745,
		"tyre": [0.294, 0.294],
		"wheel": [0.392, 1.119, 4.122],
		"wheel_x": [0.835, 0.85],
		"plate_y": 0.78,
		"badge_y": 0.88,
		"eye_back": 1.3,
		"eye_y": 1.378,
		"dash_drop": 0,
		"dash_hw": 0.69,
		"ws_base_hw": 0.65,
		"mirror_d": 2.38,
		"parts": "res://assets/models/car_kingpin_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1b1c1f",
		"eye": [-0.37, 1.28, -1.982],
		"plate_z": -0.037},
	"knightfall": {
		"mesh": "res://assets/models/car_knightfall.mesh",
		"mesh_lq": "res://assets/models/car_knightfall_lq.mesh",
		"body": [[0, 0.938, 0.834], [0.1, 0.99, 0.899], [0.3, 0.989, 0.949], [0.7, 0.869, 0.999], [1.2, 0.869, 0.991], [1.8, 0.869, 0.941], [2.4, 0.869, 0.935], [3, 0.886, 0.946], [3.5, 0.884, 0.988], [3.9, 0.895, 0.976], [4.2, 0.86, 0.976], [4.76, 0.704, 0.789]],
		"gh": [0.342, 2.682, 1.294, 2.082, 0.829, 1.304, 0.856, 0.542],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.743,
		"tyre": [0.279, 0.279],
		"wheel": [0.359, 1.027, 3.832],
		"wheel_x": [0.815, 0.815],
		"plate_y": 0.6,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.134,
		"dash_drop": 0.17,
		"dash_hw": 0.64,
		"ws_base_hw": 0.61,
		"mirror_d": 2.03,
		"parts": "res://assets/models/car_knightfall_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#2a1d14",
		"eye": [-0.37, 0.98, -1.662],
		"plate_z": -0.037},
	"silverarrow": {
		"mesh": "res://assets/models/car_silverarrow.mesh",
		"mesh_lq": "res://assets/models/car_silverarrow_lq.mesh",
		"body": [[0, 0.93, 0.817], [0.1, 0.979, 0.878], [0.3, 0.841, 0.926], [0.7, 0.841, 0.993], [1.2, 0.841, 0.988], [1.8, 0.841, 0.922], [2.4, 0.841, 1.014], [3, 0.86, 0.922], [3.5, 0.862, 0.971], [3.9, 0.85, 0.96], [4.2, 0.81, 0.919], [4.599, 0.645, 0.747]],
		"gh": [0.137, 2.486, 0.268, 1.946, 0.801, 1.286, 0.859, 0.86],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.714,
		"tyre": [0.304, 0.304],
		"wheel": [0.347, 1.066, 3.696],
		"wheel_x": [0.83, 0.835],
		"plate_y": 0.58,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.116,
		"dash_drop": 0.17,
		"dash_hw": 0.67,
		"ws_base_hw": 0.63,
		"mirror_d": 1.9,
		"parts": "res://assets/models/car_silverarrow_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#141416",
		"eye": [-0.37, 0.94, -1.396],
		"plate_z": -0.037},
	"widowmaker": {
		"mesh": "res://assets/models/car_widowmaker.mesh",
		"mesh_lq": "res://assets/models/car_widowmaker_lq.mesh",
		"body": [[0, 0.86, 0.832], [0.1, 0.931, 0.902], [0.3, 0.96, 0.925], [0.7, 0.828, 0.976], [1.2, 0.828, 0.983], [1.8, 0.828, 0.945], [2.4, 0.828, 0.926], [3, 0.879, 0.94], [3.5, 0.888, 0.989], [3.9, 0.861, 0.994], [4.2, 0.806, 0.951], [4.615, 0.661, 0.767]],
		"gh": [0.464, 2.942, 0.463, 2.402, 0.788, 1.322, 0.859, 0.857],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.725,
		"tyre": [0.299, 0.299],
		"wheel": [0.359, 1.185, 3.642],
		"wheel_x": [0.77, 0.79],
		"plate_y": 0.56,
		"badge_y": 0.74,
		"eye_back": 1.3,
		"eye_y": 1.148,
		"dash_drop": 0.17,
		"dash_hw": 0.62,
		"ws_base_hw": 0.58,
		"mirror_d": 2.35,
		"parts": "res://assets/models/car_widowmaker_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#18181a",
		"glass_body": [1.0, 0.6],   # (its low, narrow cabin: through a side window at a slant, its far side's door tops and buttress)
		"eye": [-0.37, 0.93, -1.922],
		"plate_z": -0.037},
	"sidewinder": {
		"mesh": "res://assets/models/car_sidewinder.mesh",
		"mesh_lq": "res://assets/models/car_sidewinder_lq.mesh",
		"body": [[0, 0.945, 0.816], [0.1, 0.992, 0.925], [0.3, 1.122, 0.963], [0.7, 0.836, 0.999], [1.2, 0.836, 0.998], [1.8, 0.836, 0.959], [2.4, 0.836, 0.937], [3, 0.836, 0.983], [3.5, 0.772, 0.986], [3.9, 0.742, 0.983], [4.2, 0.675, 0.961], [4.727, 0.448, 0.759]],
		"gh": [0.674, 3.014, 1.634, 2.36, 0.796, 1.23, 0.779, 0.569],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.754,
		"tyre": [0.304, 0.304],
		"wheel": [0.345, 0.972, 3.694],
		"wheel_x": [0.835, 0.855],
		"plate_y": 0.42,
		"badge_y": 0.8,
		"eye_back": 1.3,
		"eye_y": 1.06,
		"dash_drop": 0.17,
		"dash_hw": 0.63,
		"ws_base_hw": 0.59,
		"mirror_d": 2.31,
		"parts": "res://assets/models/car_sidewinder_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#18181a",
		"eye": [-0.37, 0.91, -2.014],
		"plate_z": -0.036},
	"oldflame": {
		"mesh": "res://assets/models/car_oldflame.mesh",
		"mesh_lq": "res://assets/models/car_oldflame_lq.mesh",
		"body": [[0, 1.095, 0.881], [0.1, 1.099, 0.976], [0.3, 1.099, 0.988], [0.7, 0.765, 1], [1.2, 0.765, 0.992], [1.8, 0.765, 0.954], [2.4, 0.765, 0.954], [3, 0.717, 0.981], [3.5, 0.688, 0.98], [3.9, 0.604, 0.979], [4.2, 0.502, 0.955], [4.402, 0.407, 0.808]],
		"gh": [0.397, 2.737, 0.035, 2.167, 0.725, 1.124, 0.82, 0.95],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.666,
		"tyre": [0.284, 0.284],
		"wheel": [0.324, 0.947, 3.397],
		"wheel_x": [0.795, 0.8],
		"plate_y": 0.5,
		"badge_y": 0.63,
		"eye_back": 1.45,
		"eye_y": 0.954,
		"dash_drop": 0.17,
		"dash_hw": 0.64,
		"ws_base_hw": 0.6,
		"mirror_d": 2.12,
		"parts": "res://assets/models/car_oldflame_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#1a1a1b",
		"eye": [-0.37, 0.89, -1.767],
		"plate_z": -0.036},
	"apex": {
		"mesh": "res://assets/models/car_apex.mesh",
		"mesh_lq": "res://assets/models/car_apex_lq.mesh",
		"body": [[0, 0.993, 0.846], [0.1, 0.993, 0.934], [0.3, 0.982, 0.98], [0.7, 0.827, 1], [1.2, 0.827, 0.992], [1.8, 0.827, 0.944], [2.4, 0.827, 0.929], [3, 0.841, 0.955], [3.5, 0.78, 0.989], [3.9, 0.74, 0.976], [4.2, 0.659, 0.949], [4.562, 0.468, 0.694]],
		"gh": [0.549, 2.869, 1.436, 2.179, 0.787, 1.231, 0.785, 0.486],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.748,
		"tyre": [0.308, 0.308],
		"wheel": [0.348, 0.858, 3.569],
		"wheel_x": [0.835, 0.86],
		"plate_y": 0.4,
		"badge_y": 0.67,
		"eye_back": 1.3,
		"eye_y": 1.061,
		"dash_drop": 0.17,
		"dash_hw": 0.61,
		"ws_base_hw": 0.58,
		"mirror_d": 2.13,
		"parts": "res://assets/models/car_apex_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#1d2a4a",
		"eye": [-0.37, 0.91, -1.819],
		"plate_z": -0.003},
	"suv": {
		"mesh": "res://assets/models/car_traffic_suv.mesh",
		"mesh_lq": "res://assets/models/car_traffic_suv_lq.mesh",
		"body": [[0, 1.105, 0.9], [0.1, 1.05, 0.938], [0.3, 1.05, 0.977], [0.7, 1.05, 0.991], [1.2, 1.05, 0.998], [1.8, 1.05, 0.995], [2.4, 1.05, 0.994], [3, 1.05, 0.994], [3.5, 1.045, 1], [3.9, 1.013, 0.998], [4.2, 0.995, 0.989], [4.652, 0.907, 0.888]],
		"gh": [0.082, 3.022, 0.492, 2.092, 1.01, 1.713, 0.874, 0.606],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.635,
		"tyre": [0.22, 0.22],
		"wheel": [0.36, 1.022, 3.722],
		"wheel_x": [0.8, 0.8],
		"plate_y": 0.8,
		"badge_y": 0.95,
		"eye_back": 1.3,
		"eye_y": 1.37,
		"dash_drop": 0,
		"dash_hw": 0.68,
		"ws_base_hw": 0.64,
		"mirror_d": 2.04,
		"parts": "res://assets/models/car_traffic_suv_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#3a3c40",
		"eye": [-0.37, 1.3, -1.972],
		"plate_z": -0.019,
		"lod_near": 18,
		"no_cabin": false},
	"van": {
		"mesh": "res://assets/models/car_traffic_van.mesh",
		"mesh_lq": "res://assets/models/car_traffic_van_lq.mesh",
		"body": [[0, 2.278, 0.973], [0.1, 2.382, 0.98], [0.3, 2.397, 0.991], [0.7, 2.4, 0.993], [1.2, 2.4, 1], [1.8, 2.398, 0.994], [2.4, 2.395, 0.993], [3, 2.388, 0.993], [3.5, 1.03, 0.993], [3.9, 1.03, 0.993], [4.2, 1.03, 1], [5.432, 0.948, 0.895]],
		"gh": [3.347, 4.412, 0.108, 3.242, 0.99, 2.4, 0.948, 0.74],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.564,
		"tyre": [0.21, 0.21],
		"wheel": [0.36, 1.172, 4.472],
		"wheel_x": [0.86, 0.86],
		"plate_y": 0.62,
		"badge_y": 0.95,
		"eye_back": 1.3,
		"eye_y": 0.82,
		"dash_drop": 0,
		"dash_hw": 0.7,
		"ws_base_hw": 0.7,
		"mirror_d": 3.19,
		"parts": "res://assets/models/car_traffic_van_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#3a3b3e",
		"eye": [-0.42, 1.52, -3.432],
		"plate_z": -0.019,
		"lod_near": 18,
		"no_cabin": false},
	"sedan": {
		"mesh": "res://assets/models/car_traffic_sedan.mesh",
		"mesh_lq": "res://assets/models/car_traffic_sedan_lq.mesh",
		"body": [[0, 1.043, 0.891], [0.1, 1.05, 0.913], [0.3, 1.046, 0.939], [0.7, 0.946, 0.969], [1.2, 0.946, 0.979], [1.8, 0.946, 0.968], [2.4, 0.946, 0.964], [3, 0.96, 0.966], [3.5, 0.904, 0.996], [3.9, 0.876, 0.988], [4.2, 0.841, 0.995], [4.913, 0.758, 0.875]],
		"gh": [0.537, 2.847, 1.219, 1.797, 0.906, 1.483, 0.844, 0.528],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.646,
		"tyre": [0.21, 0.21],
		"wheel": [0.334, 1.062, 3.887],
		"wheel_x": [0.8, 0.8],
		"plate_y": 0.62,
		"badge_y": 0.95,
		"eye_back": 1.3,
		"eye_y": 1.266,
		"dash_drop": 0,
		"dash_hw": 0.64,
		"ws_base_hw": 0.6,
		"mirror_d": 1.75,
		"parts": "res://assets/models/car_traffic_sedan_parts/",
		"paint_pbr": [0.4, 0.36, 1, 0.03],
		"back": "#3a3631",
		"eye": [-0.37, 1.1, -1.867],
		"plate_z": -0.019,
		"lod_near": 18,
		"no_cabin": false},
	"hatch": {
		"mesh": "res://assets/models/car_traffic_hatch.mesh",
		"mesh_lq": "res://assets/models/car_traffic_hatch_lq.mesh",
		"body": [[0, 0.986, 0.904], [0.1, 1.094, 0.939], [0.3, 0.928, 0.971], [0.7, 0.928, 0.985], [1.2, 0.928, 0.973], [1.8, 0.928, 0.97], [2.4, 0.928, 0.973], [3, 0.882, 1], [3.5, 0.83, 0.995], [3.9, 0.801, 0.954], [4.08, 0.754, 0.878]],
		"gh": [0.105, 2.505, 0.555, 1.785, 0.888, 1.455, 0.847, 0.632],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.655,
		"tyre": [0.191, 0.191],
		"wheel": [0.31, 0.703, 3.255],
		"wheel_x": [0.76, 0.762],
		"plate_y": 0.7,
		"badge_y": 0.95,
		"eye_back": 1.3,
		"eye_y": 1.248,
		"dash_drop": 0,
		"dash_hw": 0.6,
		"ws_base_hw": 0.57,
		"mirror_d": 1.73,
		"parts": "res://assets/models/car_traffic_hatch_parts/",
		"paint_pbr": [0, 0.42, 1, 0.03],
		"back": "#2f3033",
		"eye": [-0.37, 1.12, -1.505],
		"plate_z": -0.019,
		"lod_near": 18,
		"no_cabin": false},
	"truck": {
		"mesh": "res://assets/models/car_traffic_truck.mesh",
		"mesh_lq": "res://assets/models/car_traffic_truck_lq.mesh",
		"body": [[0, 3.91, 1], [0.1, 3.91, 1], [0.7, 0.9, 0.951], [2.4, 0.49, 0.843], [10.955, 1.595, 0.825]],
		"gh": [9.165, 10.881, 8.725, 10.105, 1.591, 3, 0.901, 0.805],
		"pillars": [[0, 0.28], [0.5, 0.54], [0.93, 1]],
		"rim_frac": 0.7,
		"tyre": [0.3, 0.3],
		"wheel": [0.51, 1.31, 9.86],
		"wheel_x": [0.98, 0.98],
		"plate_y": 0.82,
		"badge_y": 0.95,
		"eye_back": 1.3,
		"eye_y": 1.951,
		"dash_drop": 0,
		"dash_hw": 0.7,
		"ws_base_hw": 0.7,
		"mirror_d": 10.05,
		"lod_near": 18,
		"no_cabin": true,
		"extra_axles": [2.66],
		"truck": true},
	# END IMPORTED PROFILES
	# Optional shape keys read by BodyBuilder: corner = plan-view corner radii
	# [tail, nose]; flare / fender = arch flares and wing peaks [rear, front];
	# crease_h / tumble = shoulder crease height and how far the side leans in
	# above it; sharp = crisp crease; grille = "frame" (chrome-framed),
	# "none" (mid-engine cars breathe through the bumper), "bar" (slim slot).
	# compact performance saloon after the 2007 E90 M3: 4.58 m long, 1.82 m wide,
	# 2.76 m wheelbase, short rear and front overhangs, long bonnet, high short
	# boot, kinked C-pillar, flared wings, quad exhausts
	"msedan": {
		"mesh": "res://assets/models/cars/msedan.mesh", "mesh_lq": "res://assets/models/cars/msedan_lq.mesh",
		"body": [[0.0, 0.8, 0.9], [0.08, 0.9, 0.96], [0.22, 0.96, 0.99], [0.85, 0.97, 1.0], [3.1, 0.94, 1.0], [3.6, 0.89, 1.0], [4.1, 0.85, 0.98], [4.44, 0.8, 0.94], [4.58, 0.7, 0.88]],
		"gh": [0.88, 3.12, 1.44, 2.44, 0.96, 1.43, 0.93, 0.78], "pillars": [[0.0, 0.16], [0.47, 0.51], [0.92, 1.0]],
		"kink": [0.16, 0.25, 0.34], "roof_drop": 0.03, "rim_frac": 0.7, "tyre": [0.265, 0.245], "head": [-0.17, -0.05, 0.3], "drl": "none", "wheel": [0.34, 0.98, 3.74], "exhaust": 4, "exhaust_pairs": true,
		"corner": [0.2, 0.28], "flare": [0.04, 0.035], "crease_h": 0.7},
	# muscle notchback: long flat bonnet, upright nose, short high glasshouse
	"muscle": {
		"mesh": "res://assets/models/cars/muscle.mesh", "mesh_lq": "res://assets/models/cars/muscle_lq.mesh",
		"body": [[0.0, 0.86, 0.94], [0.12, 0.95, 0.98], [0.6, 0.98, 1.0], [1.4, 0.98, 1.0], [3.3, 0.96, 1.0], [4.4, 0.93, 0.99], [4.7, 0.87, 0.96], [4.8, 0.76, 0.93]],
		"gh": [1.18, 3.32, 1.62, 2.78, 0.98, 1.33, 0.92, 0.75], "pillars": [[0.0, 0.22], [0.9, 1.0]],
		"roof_drop": 0.02, "rim_frac": 0.68, "tyre": [0.275, 0.255], "head": [-0.2, -0.06, 0.5], "projectors": 2, "drl": "none", "tail": [-0.22, -0.05, 0.3], "wheel": [0.355, 0.95, 3.85], "exhaust": 2, "spoiler": "lip",
		"corner": [0.14, 0.16], "flare": [0.04, 0.03], "crease_h": 0.6, "tumble": 0.04},
	# muscle fastback: the roof runs in one long slope down to a short ducktail
	"fastback": {
		"mesh": "res://assets/models/cars/fastback.mesh", "mesh_lq": "res://assets/models/cars/fastback_lq.mesh",
		"body": [[0.0, 0.84, 0.94], [0.12, 0.93, 0.98], [0.5, 0.96, 1.0], [1.6, 0.97, 1.0], [3.3, 0.95, 1.0], [4.3, 0.9, 0.99], [4.65, 0.82, 0.95], [4.75, 0.72, 0.92]],
		"gh": [0.42, 3.3, 1.78, 2.8, 0.96, 1.31, 0.92, 0.74], "pillars": [[0.0, 0.42], [0.9, 1.0]],
		"rim_frac": 0.69, "tyre": [0.285, 0.255], "head": [-0.16, -0.05, 0.42], "projectors": 2, "drl": "L", "tail": [-0.2, -0.06, 0.38], "wheel": [0.355, 0.95, 3.76], "exhaust": 2, "spoiler": "ducktail",
		"corner": [0.16, 0.2], "flare": [0.045, 0.035], "fender": [0.02, 0.0], "crease_h": 0.62, "tumble": 0.05},
	# mid-engine supercar: cab forward, short nose, long engine deck, wing peaks
	"super": {
		"mesh": "res://assets/models/cars/super.mesh", "mesh_lq": "res://assets/models/cars/super_lq.mesh",
		"body": [[0.0, 0.8, 0.9], [0.12, 0.9, 0.96], [0.5, 0.93, 1.0], [1.45, 0.88, 1.0], [2.4, 0.84, 1.0], [3.5, 0.74, 1.0], [3.95, 0.66, 0.98], [4.35, 0.56, 0.93], [4.5, 0.48, 0.88]],
		"gh": [1.45, 3.5, 2.05, 2.86, 0.84, 1.2, 0.86, 0.66], "pillars": [[0.0, 0.26], [0.9, 1.0]],
		"roof_drop": 0.04, "rim_frac": 0.72, "tyre": [0.305, 0.255], "head": [-0.1, -0.035, 0.38], "tail": [-0.14, -0.05, 0.45], "wheel": [0.35, 0.86, 3.52], "exhaust": 2, "spoiler": "lip", "diffuser": true, "grille": "none",
		"corner": [0.26, 0.4], "flare": [0.06, 0.05], "fender": [0.04, 0.06], "crease_h": 0.55, "tumble": 0.1},
	# rear-engine sports coupe: rounded nose with tall front wings, roof sloping
	# smoothly to the tail, wide rear hips
	"rcoupe": {
		"mesh": "res://assets/models/cars/rcoupe.mesh", "mesh_lq": "res://assets/models/cars/rcoupe_lq.mesh",
		"body": [[0.0, 0.8, 0.9], [0.12, 0.88, 0.96], [0.6, 0.9, 1.0], [1.2, 0.9, 1.0], [2.6, 0.88, 1.0], [3.3, 0.82, 1.0], [3.9, 0.72, 0.97], [4.35, 0.62, 0.92], [4.5, 0.55, 0.88]],
		"gh": [0.45, 3.32, 1.72, 2.64, 0.9, 1.29, 0.9, 0.7], "pillars": [[0.0, 0.3], [0.9, 1.0]],
		"roof_drop": 0.08, "rim_frac": 0.71, "tyre": [0.305, 0.245], "round_lamps": true, "tail": [-0.11, -0.06, 0.0], "wheel": [0.345, 1.0, 3.45], "exhaust": 2, "spoiler": "ducktail", "diffuser": true, "grille": "bar",
		"corner": [0.32, 0.4], "flare": [0.085, 0.045], "fender": [0.04, 0.075], "crease_h": 0.6, "tumble": 0.08, "sharp": false},
	# V12 hypercar: very long and low, canopy far forward, long tail and a big wing
	"hyper": {
		"mesh": "res://assets/models/cars/hyper.mesh", "mesh_lq": "res://assets/models/cars/hyper_lq.mesh",
		"body": [[0.0, 0.78, 0.92], [0.12, 0.88, 0.97], [0.6, 0.9, 1.0], [1.65, 0.86, 1.0], [2.6, 0.8, 1.0], [3.7, 0.7, 1.0], [4.2, 0.6, 0.97], [4.6, 0.5, 0.92], [4.75, 0.42, 0.88]],
		"gh": [1.65, 3.72, 2.3, 3.1, 0.78, 1.13, 0.84, 0.62], "pillars": [[0.0, 0.3], [0.9, 1.0]],
		"roof_drop": 0.05, "rim_frac": 0.73, "tyre": [0.335, 0.275], "head": [-0.085, -0.03, 0.42], "projectors": 0, "tail": [-0.1, -0.045, 0.52], "wheel": [0.36, 0.95, 3.72], "exhaust": 4, "spoiler": "wing", "diffuser": true, "grille": "none",
		"corner": [0.3, 0.46], "flare": [0.07, 0.06], "fender": [0.06, 0.085], "crease_h": 0.55, "tumble": 0.11},
}


static func mat(c: Color, glow := 0.0, rough := 0.55, metal := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), glow, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


## Emissive lamp that fades out with distance. A lit pixel that flickers on
## and off at the horizon (and gets bloomed) reads as a flashing car, so far
## lamps dissolve smoothly instead.
static func lamp(c: Color, glow: float) -> StandardMaterial3D:
	var key := "lamp|%s|%s" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = glow
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 230.0  # min > max: fully faded beyond 230 m, solid within 110 m
	m.distance_fade_max_distance = 110.0
	_mats[key] = m
	return m


static var _paint_shader: Shader
static var _glass_shader: Shader
static var _glass_cracked_shader: Shader


## A material from shaders/car_paint.gdshader: glossy paint, trim, chrome or
## alloy with sharp reflections of the surroundings.
static var _paint_shader_2s: Shader


static func _car_shader_mat(key: String, params: Dictionary, two_sided := false, back := Color(0, 0, 0, 0)) -> ShaderMaterial:
	if back.a > 0.0:   # (the body of a car with its own interior: the inside of it, seen through the glass, in the lining's colour)
		key += "|back" + back.to_html(false)
		two_sided = true
		params = params.duplicate()
		params["back_color"] = Color(back, 1.0)
	if _mats.has(key):
		return _mats[key]
	if _paint_shader == null:
		_paint_shader = load("res://shaders/car_paint.gdshader")
	if two_sided and _paint_shader_2s == null:   # (the same shader, drawing both faces: a model's materials are two-sided)
		_paint_shader_2s = Shader.new()
		_paint_shader_2s.code = _paint_shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;\n#define TWO_SIDED")
	var m := ShaderMaterial.new()
	m.shader = _paint_shader_2s if two_sided else _paint_shader
	for k in params:
		m.set_shader_parameter(k, params[k])
	_dusk_params(m)  # a car built now reflects the sky of the moment
	_mats[key] = m
	return m


## What each paint finish asks of the paint shader (Data.FINISHES are the ones the workshop sells). "gloss" is the
## factory finish: a deep, glossy colour under a clear coat (no flake: that is what the metallic finish is for).
const FINISH_LOOKS := {
	"gloss": {"metallic": 0.32, "roughness": 0.36, "coat": 0.6, "coat_roughness": 0.05, "reflect_amount": 1.0, "reflect_f0": 0.045, "flake": 0.0},
	"semigloss": {"metallic": 0.08, "roughness": 0.56, "coat": 0.2, "coat_roughness": 0.38, "reflect_amount": 0.4, "reflect_f0": 0.04, "flake": 0.0, "sheen": 0.3},
	"matte": {"metallic": 0.0, "roughness": 0.93, "coat": 0.0, "coat_roughness": 0.5, "reflect_amount": 0.05, "reflect_f0": 0.03, "flake": 0.0, "sheen": 0.6},
	"metallic": {"metallic": 0.5, "roughness": 0.3, "coat": 0.85, "coat_roughness": 0.05, "reflect_amount": 1.0, "reflect_f0": 0.06, "metal_tint": 0.35,
		"flake": 1.15, "flake_scale": 200.0, "flake_far": 10.0, "flake_tint": 0.7},
	"pearl": {"metallic": 0.3, "roughness": 0.32, "coat": 1.0, "coat_roughness": 0.04, "reflect_amount": 1.0, "reflect_f0": 0.05,
		"flake": 0.45, "flake_scale": 170.0, "flake_far": 6.0, "flake_tint": 0.5, "pearl": 1.0},
	"candy": {"metallic": 0.85, "roughness": 0.2, "coat": 1.0, "coat_roughness": 0.03, "reflect_amount": 1.2, "reflect_f0": 0.12, "metal_tint": 0.95, "flake": 0.5, "flake_tint": 0.92, "candy": 1.0},
	"chrome": {"metallic": 1.0, "roughness": 0.05, "coat": 0.0, "coat_roughness": 0.05, "reflect_amount": 1.15, "reflect_f0": 0.78, "metal_tint": 0.8, "flake": 0.0, "env_near": 1.0},
}


## The colour a pearlescent paint turns to at a glancing view: another hue, lighter (whites go warm, darks go blue-violet).
static func pearl_shift(c: Color) -> Color:
	if c.s < 0.14:
		return Color.from_hsv(0.07, 0.38, minf(1.0, c.v + 0.2)) if c.v > 0.45 else Color.from_hsv(0.72, 0.55, 0.5)
	return Color.from_hsv(fposmod(c.h + 0.08, 1.0), clampf(c.s * 0.85 + 0.05, 0.0, 1.0), clampf(c.v + 0.2, 0.0, 1.0))


## Paint in a colour and a finish (FINISH_LOOKS): gloss, semi-gloss, matte, metallic, pearlescent, candy or chrome.
## A pearlescent paint has two colours: `c` and the one under it that it turns to (`under`; with no alpha, one is made from c).
## `back`: the colour of the inside of a body with its own interior (see _car_shader_mat).
static func paint(c: Color, finish := "gloss", under := Color(0, 0, 0, 0), back := Color(0, 0, 0, 0)) -> Material:
	var look: Dictionary = FINISH_LOOKS.get(finish, FINISH_LOOKS.gloss)
	var params := {"base_color": c.darkened(0.04)}
	params.merge(look)
	var key_under := ""
	if finish == "pearl":
		params["pearl_color"] = under if under.a > 0.0 else pearl_shift(c)
		key_under = (params["pearl_color"] as Color).to_html(false)
		params["base_color"] = c.lerp(Color("#f4efe8"), 0.08)  # (the pearl layer lifts the colour a little)
	elif finish == "chrome":
		params["base_color"] = c.lerp(Color("#e9edf0"), 0.45)  # (a mirror: the colour only tints what it reflects)
	elif finish == "candy":
		params["base_color"] = c
	elif finish == "metallic":
		params["base_color"] = c.lightened(0.08)  # (the metal in the paint takes some of the body colour out of it)
	elif finish == "matte":
		params["base_color"] = c.darkened(0.14)  # (flat paint is duller than the same colour with a gloss over it)
	return _car_shader_mat("paint|%s|%s|%s" % [c.to_html(), finish if FINISH_LOOKS.has(finish) else "gloss", key_under], params, false, back)


## Polished chrome: a mirror of the surroundings.
static func _chrome() -> Material:
	return _car_shader_mat("chrome", {"base_color": Color("#d9dde1"), "metallic": 1.0, "roughness": 0.12, "coat": 0.0,
		"reflect_amount": 1.0, "reflect_f0": 0.72, "metal_tint": 1.0, "env_near": 1.0})


## Alloy wheel finish in the rim colour: bright metal, or painted and lacquered.
static func _alloy(c: Color, two_sided := false) -> Material:
	var k2 := "|2s" if two_sided else ""
	if c.to_html(false) == Data.RIM_CHROME.trim_prefix("#"):  # polished chrome: a mirror
		return _car_shader_mat("alloy|chrome" + k2, {"base_color": c, "metallic": 1.0, "roughness": 0.06, "coat": 0.0, "reflect_amount": 1.15,
			"reflect_f0": 0.8, "metal_tint": 0.3, "env_near": 1.0}, two_sided)
	var dark := c.get_luminance() < 0.3
	# (a bright one is a near metal, env_near: its reflection is all its colour, so it is strong)
	return _car_shader_mat("alloy|%s%s" % [c.to_html(), k2], {"base_color": c, "metallic": 0.55 if dark else 0.85, "roughness": 0.3,
		"coat": 0.5 if dark else 0.0, "reflect_amount": 0.9 if dark else 1.1, "reflect_f0": 0.06 if dark else 0.7, "metal_tint": 0.0 if dark else 1.0, "flake": 0.0,
		"env_near": 0.0 if dark else 1.0}, two_sided)


static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "b%s" % size
	if not _meshes.has(key):
		var bm := BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	return _meshes[key]


# ---------------------------------------------------------------- geometry helpers

## Adds a triangle, wound so its front face points along n (Godot: clockwise front faces).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var tv := b
		b = c
		c = tv
		var tn := nb
		nb = nc
		nc = tn
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n, n, n)
	_tri(st, a, c, d, n, n, n)


static func _face_n(a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	return -n if n.dot(hint) < 0.0 else n


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, basis := Basis()) -> void:
	var h := size / 2.0
	var axes := [basis.x, basis.y, basis.z]
	for ax in 3:
		for sgn in [-1.0, 1.0]:
			var n: Vector3 = axes[ax] * sgn
			var u: Vector3 = axes[(ax + 1) % 3] * h[(ax + 1) % 3]
			var v: Vector3 = axes[(ax + 2) % 3] * h[(ax + 2) % 3]
			var c: Vector3 = center + n * h[ax]
			_quad(st, c - u - v, c + u - v, c + u + v, c - u + v, n)


## Cylinder along X (wheels) or Z (exhaust tips), with end caps.
## A flat ring from radius r0 to r1 round `center`, facing `n`.
static func _annulus(st: SurfaceTool, center: Vector3, r0: float, r1: float, n: Vector3, segs := 14) -> void:
	var a := n.normalized()
	var u := Vector3.UP if absf(a.y) < 0.9 else Vector3.FORWARD
	var v := a.cross(u).normalized()
	u = v.cross(a).normalized()
	for i in segs:
		var d0 := u * cos(TAU * i / segs) + v * sin(TAU * i / segs)
		var d1 := u * cos(TAU * (i + 1) / segs) + v * sin(TAU * (i + 1) / segs)
		_tri(st, center + d0 * r0, center + d1 * r0, center + d1 * r1, a, a, a)
		_tri(st, center + d0 * r0, center + d1 * r1, center + d0 * r1, a, a, a)


static func _cyl(st: SurfaceTool, center: Vector3, r: float, length: float, axis: Vector3, segs := 14, caps := true) -> void:
	var a := axis.normalized()
	var u := Vector3.UP if absf(a.y) < 0.9 else Vector3.FORWARD
	var v := a.cross(u).normalized()
	u = v.cross(a).normalized()
	var h := a * length / 2.0
	for i in segs:
		var t0 := TAU * i / segs
		var t1 := TAU * (i + 1) / segs
		var d0 := u * cos(t0) + v * sin(t0)
		var d1 := u * cos(t1) + v * sin(t1)
		var p0 := center + d0 * r
		var p1 := center + d1 * r
		_tri(st, p0 - h, p1 - h, p1 + h, d0, d1, d1)
		_tri(st, p0 - h, p1 + h, p0 + h, d0, d1, d0)
		if caps:
			_tri(st, center + h, p0 + h, p1 + h, a, a, a)
			_tri(st, center - h, p1 - h, p0 - h, -a, -a, -a)


## Wing aerofoil spanning x, centred at c: a cambered section (chord along
## z, leading edge forwards) tilted by `ang`, with closed ends.
static func _aerofoil(st: SurfaceTool, c: Vector3, span: float, chord: float, thick: float, ang: float) -> void:
	var n := 10
	var top: Array = []
	var bot: Array = []
	for i in n + 1:
		var u := 0.5 - 0.5 * cos(PI * i / n)  # close together at the edges
		var t := 5.0 * thick * (0.2969 * sqrt(u) - 0.126 * u - 0.3516 * u * u + 0.2843 * u * u * u - 0.1015 * u * u * u * u)
		var camber := 0.06 * chord * 4.0 * u * (1.0 - u)
		top.append(Vector2(u, camber / chord + t / chord))
		bot.append(Vector2(u, camber / chord - t / chord))
	var rot := Basis(Vector3.RIGHT, ang)
	var pt := func(q: Vector2, x: float) -> Vector3:
		return c + rot * Vector3(x, q.y * chord, -chord * 0.5 + q.x * chord)
	for surface in [top, bot]:
		var up := 1.0 if surface == top else -1.0
		for i in n:
			var a: Vector2 = surface[i]
			var b: Vector2 = surface[i + 1]
			var x0 := -span / 2.0
			var x1 := span / 2.0
			var p0: Vector3 = pt.call(a, x0)
			var p1: Vector3 = pt.call(b, x0)
			var p2: Vector3 = pt.call(b, x1)
			var p3: Vector3 = pt.call(a, x1)
			var nn := _face_n(p0, p1, p2, rot * Vector3(0, up, 0))
			_quad(st, p0, p1, p2, p3, nn)
	for x in [-span / 2.0, span / 2.0]:
		for i in n:
			_tri(st, pt.call(top[i], x), pt.call(top[i + 1], x), pt.call(bot[i + 1], x), Vector3(signf(x), 0, 0), Vector3(signf(x), 0, 0), Vector3(signf(x), 0, 0))
			_tri(st, pt.call(top[i], x), pt.call(bot[i + 1], x), pt.call(bot[i], x), Vector3(signf(x), 0, 0), Vector3(signf(x), 0, 0), Vector3(signf(x), 0, 0))


## Ellipsoid with radii r round c (mirror housings, lamp lenses, nuts).
static func _ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, basis := Basis(), seg_u := 14, seg_v := 8, v0 := 0.0, v1 := PI) -> void:
	for j in seg_v:
		var a0 := lerpf(v0, v1, float(j) / seg_v)
		var a1 := lerpf(v0, v1, float(j + 1) / seg_v)
		for i in seg_u:
			var b0 := TAU * i / seg_u
			var b1 := TAU * (i + 1) / seg_u
			var pts: Array = []
			var nrm: Array = []
			for q in [[a0, b0], [a0, b1], [a1, b1], [a1, b0]]:
				var u := Vector3(sin(q[0]) * cos(q[1]), cos(q[0]), sin(q[0]) * sin(q[1]))
				pts.append(c + basis * (u * r))
				nrm.append((basis * Vector3(u.x / r.x, u.y / r.y, u.z / r.z)).normalized())
			_tri(st, pts[0], pts[1], pts[2], nrm[0], nrm[1], nrm[2])
			_tri(st, pts[0], pts[2], pts[3], nrm[0], nrm[2], nrm[3])


## Cross-section of the lower body at one station: rounded shoulders, tucked sill.
static func _ring(hw: float, top: float) -> Array:
	var b := minf(0.3, top - 0.3)
	var y2 := maxf(top - 0.2, b + 0.16)
	var y1 := minf(b + 0.14, y2 - 0.02)
	var rise := top - y2
	var right := [
		[Vector2(hw * 0.93, b), Vector2(0.3, -1)],
		[Vector2(hw, y1), Vector2(1, -0.2)],
		[Vector2(hw, y2), Vector2(1, 0.05)],
	]
	# rounded shoulder: quarter ellipse from the side up to the top surface
	for deg in [30.0, 60.0, 90.0]:
		var a := deg_to_rad(deg)
		right.append([Vector2(hw * (0.8 + 0.2 * cos(a)), y2 + rise * sin(a)), Vector2(cos(a) / 0.2, sin(a) * hw / maxf(rise, 0.05)).normalized()])
	right.append([Vector2(hw * 0.4, top + 0.014), Vector2(0.06, 1)])  # crowned bonnet and boot lid
	var ring := []
	for p in right:
		ring.append(p)
	for i in range(right.size() - 1, -1, -1):
		var p: Array = right[i]
		ring.append([Vector2(-p[0].x, p[0].y), Vector2(-p[1].x, p[1].y)])
	return ring


## Catmull-Rom resampling of body stations so the profile curves smoothly.
static func _smooth(st: Array, sub := 3) -> Array:
	var out := []
	var n := st.size()
	for i in n - 1:
		var p0: Array = st[maxi(i - 1, 0)]
		var p1: Array = st[i]
		var p2: Array = st[i + 1]
		var p3: Array = st[mini(i + 2, n - 1)]
		for k in sub:
			var t := float(k) / sub
			var row := []
			for c in 3:
				var a: float = p0[c]
				var b: float = p1[c]
				var cc: float = p2[c]
				var d: float = p3[c]
				row.append(0.5 * (2.0 * b + (-a + cc) * t + (2.0 * a - 5.0 * b + 4.0 * cc - d) * t * t + (-a + 3.0 * b - 3.0 * cc + d) * t * t * t))
			out.append(row)
	out.append(st[n - 1])
	return out


## Surface of revolution around X from a profile of (radius, x) points.
static func _lathe(st: SurfaceTool, profile: Array, segs: int) -> void:
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var dr := b.x - a.x
		var dx := b.y - a.y
		var nr := dx
		var nx := -dr
		var nl := sqrt(nr * nr + nx * nx)
		if nl < 0.00001:
			continue
		nr /= nl
		nx /= nl
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var d0 := Vector3(0, cos(t0), sin(t0))
			var d1 := Vector3(0, cos(t1), sin(t1))
			var pa := Vector3(a.y, 0, 0) + d0 * a.x
			var pb := Vector3(a.y, 0, 0) + d1 * a.x
			var pc := Vector3(b.y, 0, 0) + d1 * b.x
			var pd := Vector3(b.y, 0, 0) + d0 * b.x
			var n0 := d0 * nr + Vector3(nx, 0, 0)
			var n1 := d1 * nr + Vector3(nx, 0, 0)
			_tri(st, pa, pb, pc, n0, n1, n1)
			_tri(st, pa, pc, pd, n0, n1, n0)


const RIM_STYLES := ["steel", "5spoke", "multi", "mesh", "turbine", "double", "split", "blade", "aero", "wire", "tri", "star", "vent", "deep"]


## A tapered spoke on the wheel face: from the hub (deeper, so the face is
## concave) out to the rim, twisted by `twist` radians between its ends.
static func _spoke(st: SurfaceTool, side: float, ang: float, twist: float, r0: float, r1: float, x0: float, x1: float,
		w0: float, w1: float, thick: float) -> void:
	var u0 := Vector3(0, cos(ang), sin(ang))
	var u1 := Vector3(0, cos(ang + twist), sin(ang + twist))
	var t0 := Vector3(0, -sin(ang), cos(ang))
	var t1 := Vector3(0, -sin(ang + twist), cos(ang + twist))
	var back := Vector3(-side * thick, 0, 0)
	var f := [Vector3(x0, 0, 0) + u0 * r0 - t0 * w0 / 2.0, Vector3(x0, 0, 0) + u0 * r0 + t0 * w0 / 2.0,
		Vector3(x1, 0, 0) + u1 * r1 + t1 * w1 / 2.0, Vector3(x1, 0, 0) + u1 * r1 - t1 * w1 / 2.0]
	var nf := _face_n(f[0], f[1], f[2], Vector3(side, 0, 0))
	_quad(st, f[0], f[1], f[2], f[3], nf)
	for e in 4:
		var a: Vector3 = f[e]
		var b: Vector3 = f[(e + 1) % 4]
		var mid: Vector3 = (a + b) * 0.5
		var hint: Vector3 = mid - (f[0] + f[1] + f[2] + f[3]) * 0.25
		hint.x = 0.0
		var ns := _face_n(a, b, b + back, hint)
		_quad(st, a, b, b + back, a + back, ns)


## Wheel and tyre, built once per size/design/colour and shared. Big alloy
## rims with concave spokes, centre cap and wheel nuts; a low-profile tyre
## with a rounded sidewall and tread grooves; a brake disc behind the spokes.
## The mesh does not depend on the colour of the rim, so one is made for each size and style and every car that has it
## shares it (a car's own rim colour is the material put on the rim's surface, number 1, of its own wheel: see _rim_mat,
## and build()). It used to be made for each colour too, and the first car with a size, style and colour the session had
## not met stopped the game for several milliseconds to build it: with five styles and five colours that was one
## car in four or five early on.
static func _wheel_mesh(r: float, width: float, style := "5spoke", rim_frac := 0.66, lq := false, dark_rim := false) -> ArrayMesh:
	var key := "wheel%s_%s_%s_%s_%s%s" % [r, width, style, rim_frac, lq, "_dark" if lq and dark_rim else ""]
	if _meshes.has(key):
		return _meshes[key]
	if lq:
		var t1 := PerfProbe.t()
		var lm := _wheel_mesh_lq(key, r, width, rim_frac, style, 0, "", dark_rim)
		PerfProbe.note("wheel mesh (far)", t1)
		return lm
	var t0 := PerfProbe.t()
	var hw := width / 2.0
	var rr := r * rim_frac  # rim radius
	var tire := _new_st()
	var tp: Array = []
	# one side wall from the bead out to the tread shoulder...
	tp.append(Vector2(rr - 0.004, -hw + 0.03))
	tp.append(Vector2(rr + 0.012, -hw - 0.002))
	tp.append(Vector2(lerpf(rr, r, 0.5), -hw - 0.013))
	tp.append(Vector2(r - 0.028, -hw + 0.0))
	tp.append(Vector2(r - 0.007, -hw + 0.022))
	# ...the tread with three grooves...
	for gx in [-0.45, 0.0, 0.45]:
		tp.append(Vector2(r, hw * gx - 0.016))
		tp.append(Vector2(r - 0.009, hw * gx - 0.011))
		tp.append(Vector2(r - 0.009, hw * gx + 0.011))
		tp.append(Vector2(r, hw * gx + 0.016))
	# ...and the other side wall
	tp.append(Vector2(r - 0.007, hw - 0.022))
	tp.append(Vector2(r - 0.028, hw - 0.0))
	tp.append(Vector2(lerpf(rr, r, 0.5), hw + 0.013))
	tp.append(Vector2(rr + 0.012, hw + 0.002))
	tp.append(Vector2(rr - 0.004, hw - 0.03))
	_lathe(tire, tp, 32)
	var rim := _new_st()
	var brake := _new_st()
	var dark := _new_st()
	for side in [-1.0, 1.0]:
		var face: float = side * (hw - 0.012)
		# dark wheel well behind everything, so nothing shows through the spokes
		_cyl(dark, Vector3(face - side * 0.13, 0, 0), rr, 0.01, Vector3.RIGHT, 20)
		# brake disc with its darker hat
		_cyl(brake, Vector3(face - side * 0.085, 0, 0), rr * 0.8, 0.028, Vector3.RIGHT, 24)
		_cyl(dark, Vector3(face - side * 0.07, 0, 0), r * 0.2, 0.03, Vector3.RIGHT, 14)
		# rim lip and barrel
		_lathe(rim, [Vector2(rr - 0.03, face - side * 0.12), Vector2(rr - 0.026, face - side * 0.035), Vector2(rr - 0.016, face - side * 0.008),
			Vector2(rr + 0.004, face), Vector2(rr + 0.01, face - side * 0.012)], 30)
		var x_out: float = face - side * 0.008  # spoke ends at the lip
		var x_in: float = face - side * 0.05    # spoke roots at the hub, set back: a concave face
		var hub := r * 0.16
		match style:
			"steel":
				_lathe(rim, [Vector2(rr - 0.02, face - side * 0.02), Vector2(rr * 0.75, face - side * 0.04), Vector2(rr * 0.4, face - side * 0.03), Vector2(0.001, face - side * 0.012)], 24)
				for k in 6:
					var b := Basis(Vector3.RIGHT, TAU * k / 6.0)
					_cyl(dark, Vector3(face - side * 0.028, 0, 0) + b.y * rr * 0.6, rr * 0.08, 0.014, Vector3.RIGHT, 8)
			"multi":
				for k in 10:
					_spoke(rim, side, TAU * k / 10.0, 0.0, hub, rr - 0.018, x_in, x_out, 0.026, 0.036, 0.03)
			"mesh":
				for k in 10:
					for tw in [-0.32, 0.32]:
						_spoke(rim, side, TAU * k / 10.0, tw, hub, rr - 0.018, x_in, x_out, 0.018, 0.02, 0.026)
			"turbine":
				for k in 14:
					_spoke(rim, side, TAU * k / 14.0, 0.42, hub, rr - 0.018, x_in, x_out, 0.026, 0.05, 0.03)
			"double":  # five pairs of slim spokes
				for k in 5:
					for tw in [-0.11, 0.11]:
						_spoke(rim, side, TAU * k / 5.0 + tw * 0.4, tw * 0.6, hub, rr - 0.018, x_in, x_out, 0.026, 0.036, 0.034)
			"split":  # five Y spokes: a stem that forks near the rim
				var x_mid: float = lerpf(x_in, x_out, 0.55)
				for k in 5:
					var a := TAU * k / 5.0
					_spoke(rim, side, a, 0.0, hub, rr * 0.56, x_in, x_mid, 0.06, 0.044, 0.034)
					for tw in [-0.3, 0.3]:
						_spoke(rim, side, a, tw, rr * 0.54, rr - 0.018, x_mid, x_out, 0.034, 0.05, 0.03)
			"blade":  # seven swept blades
				for k in 7:
					_spoke(rim, side, TAU * k / 7.0, 0.75, hub, rr - 0.018, x_in, x_out, 0.03, 0.085, 0.03)
			"aero":  # a smooth dished disc with radial vents, like a wheel for an electric car
				_lathe(rim, [Vector2(rr - 0.012, face - side * 0.012), Vector2(rr * 0.72, face - side * 0.028), Vector2(rr * 0.3, face - side * 0.045), Vector2(0.001, face - side * 0.05)], 24)
				for k in 8:
					var ba := Basis(Vector3.RIGHT, TAU * k / 8.0)
					_box(dark, Vector3(face - side * 0.026, 0, 0) + ba.y * rr * 0.6, Vector3(0.012, rr * 0.3, rr * 0.075), ba)
			"wire":  # a laced wire wheel
				for k in 28:
					_spoke(rim, side, TAU * k / 28.0, 0.5 if k % 2 == 0 else -0.5, hub * 0.85, rr - 0.012, x_in, x_out, 0.011, 0.012, 0.012)
			"tri":  # three chunky spokes
				for k in 3:
					_spoke(rim, side, TAU * k / 3.0, 0.0, hub, rr - 0.018, x_in, x_out, 0.11, 0.2, 0.04)
			"star":  # eight straight spokes that widen towards the rim
				for k in 8:
					_spoke(rim, side, TAU * k / 8.0, 0.0, hub, rr - 0.018, x_in, x_out, 0.03, 0.08, 0.03)
			"vent":  # a plain disc drilled through with holes
				_lathe(rim, [Vector2(rr - 0.012, face - side * 0.014), Vector2(rr * 0.7, face - side * 0.03), Vector2(rr * 0.3, face - side * 0.04), Vector2(0.001, face - side * 0.045)], 24)
				for k in 12:
					var bo := Basis(Vector3.RIGHT, TAU * k / 12.0)
					_cyl(dark, Vector3(face - side * 0.03, 0, 0) + bo.y * rr * 0.72, rr * 0.075, 0.014, Vector3.RIGHT, 8)
				for k in 6:
					var bi := Basis(Vector3.RIGHT, TAU * k / 6.0 + 0.26)
					_cyl(dark, Vector3(face - side * 0.036, 0, 0) + bi.y * rr * 0.42, rr * 0.06, 0.014, Vector3.RIGHT, 8)
			"deep":  # deep dish: six spokes set well back inside a wide lip
				var x_back: float = face - side * 0.1
				for k in 6:
					_spoke(rim, side, TAU * k / 6.0, 0.0, hub, rr - 0.018, x_back, x_out, 0.06, 0.09, 0.05)
				_lathe(rim, [Vector2(rr - 0.01, face - side * 0.012), Vector2(rr - 0.01, face - side * 0.11)], 30)
			_:  # 5spoke
				for k in 5:
					_spoke(rim, side, TAU * k / 5.0, 0.0, hub, rr - 0.018, x_in, x_out, 0.05, 0.088, 0.036)
		# hub, centre cap and wheel nuts
		_cyl(rim, Vector3(x_in + side * 0.004, 0, 0), hub + 0.006, 0.03, Vector3.RIGHT, 16)
		_cyl(dark, Vector3(x_in + side * 0.02, 0, 0), r * 0.075, 0.012, Vector3.RIGHT, 14)
		for k in 5:
			var b := Basis(Vector3.RIGHT, TAU * k / 5.0 + 0.3)
			_cyl(brake, Vector3(x_in + side * 0.018, 0, 0) + b.y * r * 0.115, r * 0.022, 0.024, Vector3.RIGHT, 6)
	var m := ArrayMesh.new()
	tire.commit(m)
	rim.commit(m)
	brake.commit(m)
	dark.commit(m)
	m.surface_set_material(0, _tyre_mat(Vector4(hw, rr, r, 0.0)))   # (its grooves are modelled)
	m.surface_set_material(1, _rim_mat(style, Color("#c3c8ce")))  # (each car puts its own on: see build())
	m.surface_set_material(2, mat(Color("#77797c"), 0.0, 0.42, 0.85))
	m.surface_set_material(3, mat(Color("#0d0e10"), 0.0, 0.9))
	_meshes[key] = m
	PerfProbe.note("wheel mesh (near) " + style, t0)
	return m


const WHEEL_FAR_SET := 0.03   # how far the far wheel's face is set back into its barrel (metres): _wheel_mesh_lq
const WHEEL_FAR_SET_DARK := 0.045   # ...and a dark rim's (_rim_far_dark), whose near spokes hide in their own depth
const WHEEL_FAR_DARK := Color("#26282b")   # ...and its barrel and the gaps in its face: the near wheels' barrel colour
const WHEEL_FAR_DISH := Vector2(cos(deg_to_rad(30.0)), sin(deg_to_rad(30.0)))   # ...and how far its face's normals lean in at its edge


## The far-away wheel: a plain tyre, the rim's face inside a dark ring (its barrel) round a dark centre, and on a wheel
## with spokes the dark gaps between five of them, so it still reads as a wheel rather than a disc. The face is set back
## into the barrel (WHEEL_FAR_SET), as the near wheel's spokes are: seen from behind or ahead at a glancing angle, the
## barrel's dark inside hides some of it, as it hides the near wheel's spokes, and the far wheel is no lighter there.
## A model's own wheel passes its rim's design (parts.json, from the garage designer), so that the wheel does not change at
## the switch: `n` spokes (n gaps, as open as the near wheel's: wider than the five's above), or on a solid disc ("steel",
## "holes") n dark holes, or ("disc") none; no dark centre, as its hub is the rim's colour, and `cap` "chrome" puts its big
## bright cap there (a fourth surface). (The workshop's designs have far wheels of their own: _wheel_mesh_design_far.)
## `dark_rim`: for a dark rim (_rim_far_dark), whose face is set back further (WHEEL_FAR_SET_DARK). Seen from behind at the
## chase camera's height, the near wheel's dark spokes and the black between them are mostly black, with a few bright
## glints (rim face luminance, mean 23-28, median 12-16), where the far face's lit half still read mid grey (median 28,
## about twice the near). Set deeper, the barrel's dark inside hides more of it at that angle and none of it square on
## (median 10-14, mean 20-23, the side view as it was). A bright rim keeps WHEEL_FAR_SET: set as deep, its far face from
## behind was mostly the barrel's dark, far darker than its near spokes.
static func _wheel_mesh_lq(key: String, r: float, width: float, rim_frac: float, style := "", n := 0, cap := "", dark_rim := false) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var hw := width / 2.0
	var rr := r * rim_frac
	var tire := _new_st()
	_lathe(tire, [Vector2(rr, -hw + 0.02), Vector2(lerpf(rr, r, 0.55), -hw - 0.01), Vector2(r, -hw + 0.03), Vector2(r, hw - 0.03),
		Vector2(lerpf(rr, r, 0.55), hw + 0.01), Vector2(rr, hw - 0.02)], 14)
	var rim := _new_st()
	var dark := _new_st()
	var shine := _new_st()
	var spoked := not ["steel", "aero", "hubcap", "vent", "holes", "disc"].has(style)
	var gaps := n if n > 0 else 5
	var open := [[0.36, -0.2], [0.36, 0.2], [0.8, 0.32], [0.8, -0.32]]   # (radius, half the gap's angle for five spokes)
	if n > 0:
		var pair := 0.75 if style == "split" else 1.0   # (paired spokes leave less open)
		open = [[0.36, -0.55 * PI / gaps * pair], [0.36, 0.55 * PI / gaps * pair], [0.8, 0.75 * PI / gaps * pair],
			[0.8, -0.75 * PI / gaps * pair]]
	for side in [-1.0, 1.0]:
		var sb: float = side * (WHEEL_FAR_SET_DARK if dark_rim else WHEEL_FAR_SET)
		_cyl(rim, Vector3(side * (hw - 0.03) - sb, 0, 0), rr * 0.9, 0.02, Vector3.RIGHT, 14, false)
		# (its face, dished as the near wheel's spokes are: the normals lean in towards the hub further out, so the lower
		# part of the face looks up at the sky and the upper part down at the road, as the spokes do)
		var fc := Vector3(side * (hw - 0.02) - sb, 0, 0)
		for i in 14:
			var d0 := Vector3(0, cos(TAU * i / 14.0), sin(TAU * i / 14.0))
			var d1 := Vector3(0, cos(TAU * (i + 1) / 14.0), sin(TAU * (i + 1) / 14.0))
			var ax := Vector3(side, 0, 0)
			_tri(rim, fc, fc + d0 * rr * 0.9, fc + d1 * rr * 0.9, ax, (ax * WHEEL_FAR_DISH.x - d0 * WHEEL_FAR_DISH.y).normalized(),
				(ax * WHEEL_FAR_DISH.x - d1 * WHEEL_FAR_DISH.y).normalized())
		_cyl(dark, Vector3(side * (hw - 0.04) - sb, 0, 0), rr, 0.02, Vector3.RIGHT, 14)
		for i in 14:   # (the barrel's inside, from the tyre's bead in to the face)
			var d0 := Vector3(0, cos(TAU * i / 14.0), sin(TAU * i / 14.0))
			var d1 := Vector3(0, cos(TAU * (i + 1) / 14.0), sin(TAU * (i + 1) / 14.0))
			var xa := Vector3(side * (hw - 0.02), 0, 0)
			var xb := Vector3(side * (hw - 0.04) - sb, 0, 0)
			_tri(dark, xa + d0 * rr, xa + d1 * rr, xb + d1 * rr, -d0, -d1, -d1)
			_tri(dark, xa + d0 * rr, xb + d1 * rr, xb + d0 * rr, -d0, -d1, -d0)
		if cap == "chrome":
			_cyl(shine, Vector3(side * (hw - 0.018) - sb, 0, 0), minf(0.11, rr * 0.5), 0.006, Vector3.RIGHT, 12)
		elif n == 0:
			_cyl(dark, Vector3(side * (hw - 0.018) - sb, 0, 0), rr * (0.3 if spoked else 0.45), 0.006, Vector3.RIGHT, 10)
		var x: float = side * (hw - 0.0185) - sb
		if spoked:
			for k in gaps:
				var a := TAU * (k + 0.5) / float(gaps)
				var q: Array = []
				for c in open:
					q.append(Vector3(x, cos(a + float(c[1])) * rr * float(c[0]), sin(a + float(c[1])) * rr * float(c[0])))
				_quad(dark, q[0], q[1], q[2], q[3], Vector3(side, 0, 0))
		elif n > 0 and style != "disc":
			var h := rr * 0.12
			for k in n:
				var a := TAU * k / float(n) + 0.3
				var c := Vector3(x, cos(a) * rr * 0.74, sin(a) * rr * 0.74)
				_quad(dark, c + Vector3(0, -h, -h), c + Vector3(0, h, -h), c + Vector3(0, h, h), c + Vector3(0, -h, h), Vector3(side, 0, 0))
	var m := ArrayMesh.new()
	tire.commit(m)
	rim.commit(m)
	dark.commit(m)
	m.surface_set_material(0, _tyre_mat())
	m.surface_set_material(1, _alloy(Color("#c3c8ce")))  # (each car puts its own on: see build())
	m.surface_set_material(2, mat(WHEEL_FAR_DARK, 0.0, 0.9))
	if cap == "chrome":
		shine.commit(m)
		m.surface_set_material(3, _alloy(Color(Data.RIM_CHROME)))
	_meshes[key] = m
	return m


## The far wheel of each of the workshop's designs is drawn from the designer's own numbers for it
## (tools/garage/wheels_core.js DESIGNS, in the designs' units: metres at the size of wheels.json), so that it is the same
## wheel as the near one, only plainer (_wheel_mesh_design_far): its spokes (how many, how wide at the hub and at the rim,
## and their twist), split pairs (sepH and sepR: half the angle between the two at the hub and at the rim), laced spokes
## (tw: their twist each way), forked ones, the holes of a disc (hole: their radius; holeR: how far out), how concave its
## face is (conc), how deep its dish (dish) and its cap. tools/kit_test.gd checks each against its near wheel.
const WHEEL_FAR := {
	"steel": {"style": "steel", "n": 6, "conc": 0.02, "hole": 0.026, "holeR": 0.6},
	"5spoke": {"style": "spoke", "n": 5, "w0": 0.045, "w1": 0.05, "conc": 0.035},
	"multi": {"style": "spoke", "n": 10, "w0": 0.02, "w1": 0.026, "conc": 0.035},
	"mesh": {"style": "mesh", "n": 10, "tw": 0.32, "w0": 0.016, "w1": 0.019, "conc": 0.03},
	"turbine": {"style": "spoke", "n": 14, "w0": 0.012, "w1": 0.02, "twist": 0.5, "conc": 0.045},
	"double": {"style": "split", "n": 5, "w0": 0.022, "w1": 0.026, "sepH": 0.022, "sepR": 0.024, "conc": 0.04},
	"split": {"style": "split", "n": 5, "w0": 0.026, "w1": 0.03, "sepH": 0.035, "sepR": 0.13, "conc": 0.04},
	"blade": {"style": "spoke", "n": 7, "w0": 0.026, "w1": 0.075, "twist": 0.75, "conc": 0.03},
	"aero": {"style": "disc", "n": 10, "conc": 0.02},
	"wire": {"style": "mesh", "n": 16, "tw": 0.55, "w0": 0.007, "w1": 0.008, "conc": 0.025, "cap": "chrome"},
	"tri": {"style": "spoke", "n": 3, "w0": 0.1, "w1": 0.17, "conc": 0.03},
	"star": {"style": "spoke", "n": 8, "w0": 0.026, "w1": 0.07, "conc": 0.035},
	"vent": {"style": "vent", "conc": 0.02},
	"deep": {"style": "classic", "n": 6, "w0": 0.05, "w1": 0.065, "conc": 0.02, "dish": 0.065},
	"y5": {"style": "y", "n": 5, "conc": 0.04},
	"twist10": {"style": "spoke", "n": 10, "w0": 0.018, "w1": 0.024, "twist": 0.32, "conc": 0.04},
	"classic": {"style": "classic", "n": 5, "w0": 0.055, "w1": 0.07, "conc": 0.02, "dish": 0.035},
	"pepper": {"style": "holes", "n": 6, "conc": 0.012, "hole": 0.028, "holeR": 0.6},
	"forged": {"style": "split", "n": 6, "w0": 0.024, "w1": 0.03, "sepH": 0.025, "sepR": 0.09, "twist": 0.28, "conc": 0.05},
	"rally": {"style": "spoke", "n": 6, "w0": 0.05, "w1": 0.055, "conc": 0.006},
	"hubcap": {"style": "steel", "n": 8, "conc": 0.03, "hole": 0.022, "holeR": 0.66, "cap": "chrome"},
	"mono12": {"style": "spoke", "n": 12, "w0": 0.012, "w1": 0.016, "conc": 0.05},
	"directional": {"style": "spoke", "n": 5, "w0": 0.03, "w1": 0.06, "twist": 0.5, "conc": 0.04},
	"track7": {"style": "spoke", "n": 7, "w0": 0.03, "w1": 0.04, "conc": 0.065},
}


## A design's spokes, as the designer lays them (wheels_core.js, and its buildWheel): [angle at the inner end, twist to the
## outer end, width at each end, inner and outer radius], in its units, the angle from its +x towards its +y.
static func _design_strokes(d: Dictionary, r0: float, r1: float) -> Array:
	var out: Array = []
	var n := int(d.get("n", 5))
	var tw := float(d.get("twist", 0.0))
	var w0 := float(d.get("w0", 0.045))
	var w1 := float(d.get("w1", 0.05))
	for k in n:
		var a := TAU * k / n
		match String(d.style):
			"spoke", "classic":
				out.append([a, tw, w0, w1, r0 - 0.005, r1])
			"split":
				var sh := float(d.sepH)
				var sr := float(d.sepR)
				out.append([a - sh, -(sr - sh) + tw, w0, w1, r0 - 0.005, r1])
				out.append([a + sh, (sr - sh) + tw, w0, w1, r0 - 0.005, r1])
			"mesh":
				out.append([a, float(d.tw), w0, w1, r0 - 0.005, r1])
				out.append([a, -float(d.tw), w0, w1, r0 - 0.005, r1])
			"y":
				var rm := lerpf(r0, r1, 0.46)
				out.append([a, 0.0, 0.052, 0.042, r0 - 0.005, rm + 0.012])
				out.append([a - 0.03, -0.26, 0.03, 0.026, rm, r1])
				out.append([a + 0.03, 0.26, 0.03, 0.026, rm, r1])
	return out


## The far wheel of one of the workshop's designs (WHEEL_FAR): the same wheel as the near one (the design's own mesh, see
## wheel_kit), plainer, from the designer's own numbers. Its outer face only (a right-hand wheel is mirrored, as its near
## wheel is: a dark disc closes its back), in a tyre as _wheel_mesh_lq's. A wheel with spokes has them as the design lays
## them, each a straight bar (a twisted one in two or three), its top concave across the face as the design's and its two
## sides as deep (WHEEL_FAR_SPOKE), over the dark that shows between them (the brake disc, the barrel and the black behind:
## on the whole about as dark, square on). Seen from behind at a glancing angle the spokes' sides fill the openings, as the
## near wheel's do, and it is no darker than the near one; it also takes the near one's shade of depth (_cpe2_mesh), the
## hub and the deep parts of the face darker than the lip. A disc is the design's disc with its holes laid on it (squares as
## big). Then the hub, the lip of the rim and its dish, and a chrome cap where the design has one. 250-510 triangles (the
## wire wheel's 32 laced spokes, 700), where the far wheel of a plain style (_wheel_mesh_lq) has about 420.
const WHEEL_FAR_SPOKE := 0.022
const WHEEL_FAR_SPOKED := ["spoke", "classic", "split", "mesh", "y"]   # (the styles with spokes; the rest are discs)
const WHEEL_FAR_FLOOR := 0.05   # (how far behind the hub the disc is, as the design's)
const WHEEL_FAR_DISC := 0.6    # (the shade of the brake disc between the spokes: the design's, as deep as it is)
const WHEEL_FAR_VOID := 0.12   # (...and of the black round it, and the dark barrel)
static func _wheel_mesh_design_far(id: String, r: float, width: float, rim_frac: float) -> ArrayMesh:
	var key := "wheelfar_%s_%s_%s_%s" % [id, r, width, rim_frac]
	if _meshes.has(key):
		return _meshes[key]
	var t0 := PerfProbe.t()
	var d: Dictionary = WHEEL_FAR[id]
	var style := String(d.style)
	var sz := wheel_kit_size()
	var rim0 := float(sz.rim)
	var h := float(sz.width) / 2.0
	var hw := width / 2.0
	var rr := r * rim_frac
	var s := rr / rim0                  # (the design's radii to this wheel's...)
	var ax := width / float(sz.width)   # (...and its depth)
	var conc := float(d.get("conc", 0.035))
	var dish := float(d.get("dish", 0.0))
	var fz := h * 0.8
	var r0 := 0.075
	var r1 := rim0 - 0.009 - dish
	var fzs := fz - dish * 0.6
	var zf := func(rad: float) -> float: return fzs - 0.004 - conc * pow(1.0 - clampf((rad - r0) / (r1 - r0), 0.0, 1.0), 1.4)
	var zh: float = zf.call(r0)
	var spoked := WHEEL_FAR_SPOKED.has(style)
	var dep := WHEEL_FAR_SPOKE if spoked else 0.0
	# a point of the face, from the design's polar coordinates (its angle from its +x towards +y, here from +z towards +y)
	# and its depth (towards the eye)
	var at := func(a: float, rad: float, z: float) -> Vector3: return Vector3(-z * ax, sin(a) * rad * s, cos(a) * rad * s)
	# the way the face leans at a radius (its normals: in towards the hub, as the concave face rises to the lip)
	var lean := func(a: float, rad: float) -> Vector3:
		var t := clampf((rad - r0) / (r1 - r0), 0.0, 1.0)
		var l := atan(conc * 1.4 * pow(1.0 - t, 0.4) / (r1 - r0) * ax / s)
		return Vector3(-cos(l), -sin(a) * sin(l), -cos(a) * sin(l))
	var tire := _new_st()
	_lathe(tire, [Vector2(rr, -hw + 0.02), Vector2(lerpf(rr, r, 0.55), -hw - 0.01), Vector2(r, -hw + 0.03), Vector2(r, hw - 0.03),
		Vector2(lerpf(rr, r, 0.55), hw + 0.01), Vector2(rr, hw - 0.02)], 14)
	var rim := _new_st()
	var dark := _new_st()
	var shine := _new_st()
	if spoked:
		# what shows between the spokes: the brake disc, in the shade of its depth (as _cpe2_mesh shades the design's), and
		# round it the black (the disc's own material, darkened by its vertex colours); then the hub over them
		var disc_r := rim0 * 0.8
		for i in 14:
			var a0 := TAU * i / 14.0
			var a1 := TAU * (i + 1) / 14.0
			dark.set_color(Color(WHEEL_FAR_DISC, WHEEL_FAR_DISC, WHEEL_FAR_DISC))
			_tri(dark, at.call(0.0, 0.0, zh - WHEEL_FAR_FLOOR), at.call(a0, disc_r, zh - WHEEL_FAR_FLOOR), at.call(a1, disc_r, zh - WHEEL_FAR_FLOOR),
				Vector3.LEFT, Vector3.LEFT, Vector3.LEFT)
			dark.set_color(Color(WHEEL_FAR_VOID, WHEEL_FAR_VOID, WHEEL_FAR_VOID))
			_quad(dark, at.call(a0, disc_r, zh - WHEEL_FAR_FLOOR), at.call(a1, disc_r, zh - WHEEL_FAR_FLOOR),
				at.call(a1, r1, float(zf.call(r1)) - dep), at.call(a0, r1, float(zf.call(r1)) - dep), Vector3.LEFT)
			_tri(rim, at.call(0.0, 0.0, zh + 0.016), at.call(a0, 0.082, zh - dep), at.call(a1, 0.082, zh - dep), Vector3.LEFT,
				lean.call(a0, r0), lean.call(a1, r0))
		# the spokes: [angle at the inner end, twist, widths, radii] (as _design_strokes lays them)
		for sk in _design_strokes(d, r0, r1):
			var tw := float(sk[1])
			var bands := 1 if absf(tw) < 0.15 else (2 if absf(tw) < 0.6 else 3)
			var rows: Array = []   # [left top, right top, left bottom, right bottom, the way out from its left side, the face's normal]
			for j in bands + 1:
				var f := float(j) / bands
				var rad := lerpf(float(sk[4]), float(sk[5]), f)
				var a := float(sk[0]) + tw * f
				var hwa := asin(clampf(lerpf(float(sk[2]), float(sk[3]), f) / (2.0 * rad), 0.0, 0.99))
				var z: float = zf.call(rad)
				rows.append([at.call(a - hwa, rad, z), at.call(a + hwa, rad, z), at.call(a - hwa, rad, z - dep), at.call(a + hwa, rad, z - dep),
					Vector3(0, -cos(a), sin(a)), lean.call(a, rad)])
			for j in bands:
				var p: Array = rows[j]
				var q: Array = rows[j + 1]
				_tri(rim, p[0], p[1], q[1], p[5], p[5], q[5])
				_tri(rim, p[0], q[1], q[0], p[5], q[5], q[5])
				_quad(rim, p[0], q[0], q[2], p[2], p[4])
				_quad(rim, p[1], q[1], q[3], p[3], -(p[4] as Vector3))
	else:
		# a disc: concave as the design's (a steel wheel's bulging between the hub and the rim), its holes on it
		var prof: Array = [0.0, r0, r1]
		if style == "steel":
			prof = [0.0, r0, lerpf(r0, r1, 0.5), r1]
		for k in prof.size() - 1:
			var ra: float = prof[k]
			var rb: float = prof[k + 1]
			var za: float = zh + 0.008 if k == 0 else float(zf.call(ra)) + (0.012 if style == "steel" and k == 2 else 0.0)
			var zb: float = float(zf.call(rb)) + (0.012 if style == "steel" and k == 1 else 0.0)
			for i in 14:
				var a0 := TAU * i / 14.0
				var a1 := TAU * (i + 1) / 14.0
				if k == 0:   # (the hub)
					_tri(rim, at.call(0.0, 0.0, za), at.call(a0, rb, zb), at.call(a1, rb, zb), Vector3.LEFT, lean.call(a0, rb), lean.call(a1, rb))
					continue
				_tri(rim, at.call(a0, ra, za), at.call(a1, ra, za), at.call(a1, rb, zb), lean.call(a0, ra), lean.call(a1, ra), lean.call(a1, rb))
				_tri(rim, at.call(a0, ra, za), at.call(a1, rb, zb), at.call(a0, rb, zb), lean.call(a0, ra), lean.call(a1, rb), lean.call(a0, rb))
		var holes: Array = []   # [how many, how far out (0 the hub .. 1 the rim), their radius, the angle of the first]
		match style:
			"steel", "holes":
				holes = [[int(d.n), float(d.holeR), float(d.hole), 0.3]]
			"vent":
				holes = [[12, 0.74, 0.02, 0.0], [6, 0.4, 0.017, 0.26]]
		dark.set_color(Color.BLACK)
		for ring in holes:
			var rad := lerpf(r0, r1, float(ring[1]))
			var hr := float(ring[2]) * 0.886
			var ha := hr / rad
			var z := float(zf.call(rad)) + (0.012 if style == "steel" else 0.0) + 0.002 / ax   # (a hair in front of the face)
			for k in int(ring[0]):
				var a := TAU * k / float(ring[0]) + float(ring[3])
				_quad(dark, at.call(a - ha, rad - hr, z), at.call(a + ha, rad - hr, z), at.call(a + ha, rad + hr, z), at.call(a - ha, rad + hr, z),
					Vector3.LEFT)
	# the lip of the rim (and the dish inside it), from the dark behind the spokes or the edge of the disc
	var lip: Array = [Vector2(r1 * s, -(float(zf.call(r1)) - dep) * ax)]
	if dish > 0.01:
		lip.append(Vector2((rim0 - 0.01 - dish * 0.3) * s, -(fz - 0.004 - dish * 0.5) * ax))
	lip.append_array([Vector2((rim0 - 0.002) * s, -(fz + 0.006) * ax), Vector2((rim0 + 0.013) * s, -(fz - 0.012) * ax)])
	_lathe(rim, lip, 14)
	if String(d.get("cap", "")) == "chrome":
		# (its edge just proud of the face, which the design's cap overhangs between the spokes; a steel wheel's bulges over it)
		var edge: float = zh - 0.01 if style == "steel" else float(zf.call(0.118)) + 0.003
		_lathe(shine, [Vector2(0.0, -(zh + 0.05) * ax), Vector2(0.075 * s, -(zh + 0.036) * ax), Vector2(0.118 * s, -edge * ax)], 12)
	dark.set_color(Color.BLACK)
	for i in 14:   # (the back of the rim: the design's is dark)
		var a0 := TAU * i / 14.0
		var a1 := TAU * (i + 1) / 14.0
		_tri(dark, Vector3(h * 0.55 * ax, 0, 0), Vector3(h * 0.55 * ax, sin(a0) * rr, cos(a0) * rr), Vector3(h * 0.55 * ax, sin(a1) * rr, cos(a1) * rr),
			Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT)
	# the near wheel's shade of depth (_cpe2_mesh): from the back of its spokes (or of its lip) to the front of its lip
	var lo := minf(fz - 0.03, zh - dep)
	var hi := maxf(fz + 0.006, zh + 0.016)
	var rim_a := rim.commit_to_arrays()
	var pv: PackedVector3Array = rim_a[Mesh.ARRAY_VERTEX]
	var shade := PackedColorArray()
	shade.resize(pv.size())
	for i in pv.size():
		var k := lerpf(0.55, 1.0, smoothstep(0.0, 1.0, (-pv[i].x / ax - lo) / (hi - lo)))
		shade[i] = Color(k, k, k)
	rim_a[Mesh.ARRAY_COLOR] = shade
	var m := ArrayMesh.new()
	tire.commit(m)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rim_a)
	dark.commit(m)
	m.surface_set_material(0, _tyre_mat())
	m.surface_set_material(1, _alloy(Color("#c3c8ce")))  # (each car puts its own on: see build())
	m.surface_set_material(2, _disc_mat())
	if String(d.get("cap", "")) == "chrome":
		shine.commit(m)
		m.surface_set_material(3, _alloy(Color(Data.RIM_CHROME)))
	_meshes[key] = m
	PerfProbe.note("wheel mesh (far design) " + id, t0)
	return m


## The workshop's wheel designs, built with the garage designer's own wheel (tools/garage/export_wheels.js) at one size
## (WHEELS_DIR + "wheels.json": a rim of that radius in a tyre of that width) and fitted to each car's own: what turns with
## the wheel (surfaces "rim", "barrel", "void", "disc", "chrome", its face towards -x) and the brake calliper, which does not.
const WHEELS_DIR := "res://assets/models/wheels/"
static var _wheel_kits := {}
static var _wheel_size := {}


## A wheel design: [the turning mesh, the calliper's mesh], or [] if it is not one of them (the truck's steel wheels).
static func wheel_kit(id: String) -> Array:
	if _wheel_kits.has(id):
		return _wheel_kits[id]
	var kit: Array = []
	if FileAccess.file_exists(WHEELS_DIR + id + ".mesh"):
		var turn := _cpe2_mesh(WHEELS_DIR + id + ".mesh", -1.0)   # (a design's face looks to -x)
		var cal: ArrayMesh = null
		if turn != null:
			cal = _cpe2_mesh(WHEELS_DIR + id + "_cal.mesh", -1.0, turn.get_meta("depth", Vector2.ZERO))
		if turn != null:
			kit = [turn, cal]
	_wheel_kits[id] = kit
	return kit


## The size the wheel designs were built at: {r, rim, width}.
static func wheel_kit_size() -> Dictionary:
	if _wheel_size.is_empty():
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(WHEELS_DIR + "wheels.json"))
		_wheel_size = (js as Dictionary).get("size", {}) if js is Dictionary else {}
		if _wheel_size.is_empty():
			_wheel_size = {"r": 0.33, "rim": 0.2286, "width": 0.235}
	return _wheel_size


## Paint a wheel design: the face, lip and cap in the wheel's colour (polished chrome, or an alloy), the barrel dark metal,
## the brake disc bare steel, the wheel nuts chrome; all drawn from both sides (the designer's wheel is).
static func _dress_kit(mi: MeshInstance3D, col: Color) -> void:
	var names: Array = mi.mesh.get_meta("names", [])
	for i in names.size():
		var m: Material
		match String(names[i]):
			"rim":
				m = _alloy(col, true)
			"barrel":
				m = _car_shader_mat("kit|barrel", {"base_color": Color("#26282b"), "metallic": 0.5, "roughness": 0.55, "coat": 0.0,
					"reflect_amount": 0.25, "reflect_f0": 0.2}, true)
			"void":
				m = _car_shader_mat("kit|void", {"base_color": Color("#050506"), "metallic": 0.0, "roughness": 0.95, "coat": 0.0,
					"reflect_amount": 0.02, "reflect_f0": 0.02}, true)
			"disc":
				m = _disc_mat()
			_:
				m = _car_shader_mat("kit|chrome", {"base_color": Color("#e8ebee"), "metallic": 1.0, "roughness": 0.06, "coat": 0.0,
					"reflect_amount": 1.1, "reflect_f0": 0.78, "metal_tint": 0.3, "env_near": 1.0}, true)
		mi.set_surface_override_material(i, m)


## A brake disc, the workshop designs' and the models' own: bare steel, a little duller than the rims (the shade of the
## wheel baked into it, see _cpe2_mesh, keeps it behind the spokes).
static func _disc_mat() -> Material:
	return _car_shader_mat("disc", {"base_color": Color("#6d7075"), "metallic": 1.0, "roughness": 0.4, "coat": 0.0,
		"reflect_amount": 1.0, "reflect_f0": 0.55, "metal_tint": 1.0}, true)


## A tyre of the garage designer's shape for a wheel design: its own outer radius, rim and width (side walls that bulge
## a little, a rounded shoulder, a flat tread with two grooves round it).
static func _designer_tyre(r: float, rim: float, width: float) -> ArrayMesh:
	var key := "dtyre%s_%s_%s" % [r, rim, width]
	if _meshes.has(key):
		return _meshes[key]
	var h := width / 2.0
	var sr := minf(0.04, width * 0.17)
	var zs := h * 0.96 - sr
	var prof: Array = []
	for k in 6:   # the inside wall, from the bead out
		var f := k / 5.0
		prof.append(Vector2(lerpf(rim + 0.004, r - sr, f), -h * (0.86 + 0.12 * sin(PI * minf(1.0, f * 1.15)))))
	for k in range(1, 5):   # its shoulder
		var a := k / 4.0 * PI / 2.0
		prof.append(Vector2(r - sr + sr * sin(a), -(zs + sr * cos(a))))
	for g in [-0.36, 0.36]:   # the tread and its grooves
		var x: float = zs * g
		prof.append_array([Vector2(r, x - 0.009), Vector2(r - 0.007, x - 0.005), Vector2(r - 0.007, x + 0.005), Vector2(r, x + 0.009)])
	for k in 4:   # the other shoulder...
		var a := (1.0 - k / 4.0) * PI / 2.0
		prof.append(Vector2(r - sr + sr * sin(a), zs + sr * cos(a)))
	for k in range(5, -1, -1):   # ...and the outside wall back to the bead
		var f := k / 5.0
		prof.append(Vector2(lerpf(rim + 0.004, r - sr, f), h * (0.86 + 0.12 * sin(PI * minf(1.0, f * 1.15)))))
	var st := _new_st()
	_lathe(st, prof, 48)
	var m := ArrayMesh.new()
	st.commit(m)
	m.surface_set_material(0, _tyre_mat(Vector4(h, rim, r, 0.0)))   # (its two grooves are modelled)
	_meshes[key] = m
	return m


## A dark rim far off (_rim_mat): how much of the sky its flat face mirrors, and how light it is (its luminance: the same
## for every dark rim, as the near ones all read alike, their lacquer's reflections more than their colour).
const RIM_FAR_REFLECT := 0.25
const RIM_FAR_TONE := 0.32


## The material of a wheel's rim (surface 1 of its mesh): the alloy in the rim's colour, or plain steel. The distant wheel
## (`lq`) is a plain disc in the same colour (steel is a grey alloy there). (One of the workshop's designs has its near
## wheel's own finish far off, or for a dark lacquer on spokes a duller one: see build() and _design_far_mat.)
## Whether a rim reads as a dark one far off (its own far material, _rim_mat, and its far wheel set deeper, _wheel_mesh_lq).
static func _rim_far_dark(style: String, col: Color) -> bool:
	return style != "steel" and col.get_luminance() < 0.3


## The finish of one of the workshop's designs far off (_wheel_mesh_design_far): its near wheel's own (_alloy), but for a
## dark lacquer on spokes. In it the far spokes read lighter than the near ones, though they are as deep and shaded the
## same: from behind, the sides of the far ones (and the hub) mirror the sky in a pale grey, by the paint shader's
## reflection and the engine's alike, where the near ones' read black but for their edges and the chrome nuts. So twice
## as light as the near wheel at the hand-over, in the car's shade, from behind (a traffic sedan's black multi-spoke:
## 50 against 27). This one mirrors less of it, more dully (satin, no clear coat): about as dark as the near wheel in
## the shade and in the sun, from behind and from the side. A light rim's reflections are its colour, and a dark disc
## has no spokes' sides: those keep the near finish.
static func _design_far_mat(id: String, col: Color) -> Material:
	if _rim_far_dark("design", col) and WHEEL_FAR_SPOKED.has(String(WHEEL_FAR[id].style)):
		return _car_shader_mat("alloy_fars|" + col.to_html(), {"base_color": col, "metallic": 0.15, "roughness": 0.65, "coat": 0.0,
			"reflect_amount": 0.4, "reflect_f0": 0.06, "metal_tint": 0.0, "flake": 0.0, "env_near": 0.0}, true)
	return _alloy(col, true)


static func _rim_mat(style: String, col: Color, lq := false) -> Material:
	if lq and _rim_far_dark(style, col):
		# (a dark rim far off: its face is one flat disc, side on to the eye from behind, and at that grazing angle the alloy
		# mirrored the sky as a mid grey, where the near wheel's dished spokes and the dark between them read black from the
		# chase camera's height; and seen square on, in the shade, it was black where the near wheel's spokes catch the sky.
		# The near ones read alike whatever their colour, from #1a to #3a: a near-black lacquer shows its reflections, a
		# lighter one its colour. So the far face is one tone for all of them, matt (a satin face still shone at that
		# grazing angle), with a faint reflection; its barrel hides some of it from behind, as the near wheel's does)
		var lum := col.get_luminance()
		return _car_shader_mat("alloy_far|" + col.to_html(), {"base_color": col.lightened(maxf(0.0, (RIM_FAR_TONE - lum) / (1.0 - lum))),
			"metallic": 0.0, "roughness": 0.95, "coat": 0.0, "reflect_amount": RIM_FAR_REFLECT, "reflect_f0": 0.06, "metal_tint": 0.0,
			"flake": 0.0, "env_near": 0.0})
	if lq:
		return _alloy(col if style != "steel" else Color("#6f7378"))
	return _alloy(col) if style != "steel" else mat(Color("#6f7378"), 0.0, 0.5, 0.5)


## Rubber: one dark-grey satin material for every tyre (the models' own, the workshop designs', the plain and the far ones)
## rather than black, so its walls catch the sky and the tyre stands out from the dark wheel arch. `dims`: the tyre's half
## width, bead and tread radii, and 1 to draw grooves round its tread (none modelled), for the paint shader's tyre pattern
## (4); none for a far one.
static func _tyre_mat(dims := Vector4.ZERO) -> Material:
	var key := "tyre" if dims == Vector4.ZERO else "tyre|%.3f|%.3f|%.3f|%d" % [dims.x, dims.y, dims.z, int(dims.w)]
	return _car_shader_mat(key, {"base_color": Color("#2c2d30"), "metallic": 0.0, "roughness": 0.78, "coat": 0.0,
		"reflect_amount": 0.3, "reflect_f0": 0.035, "metal_tint": 0.0, "flake": 0.0, "pattern": 0 if dims == Vector4.ZERO else 4,
		"tyre": dims}, true)


## A model's own wheel (its tyre the surface "part~141519~0.00~..."): the tyre's surface and its size for _tyre_mat, worked
## out once from the mesh: [surface, Vector4(half width, bead radius, tread radius, 1)], or [] if it has none.
static func _factory_tyre(m: ArrayMesh) -> Array:
	if m.has_meta("tyre"):
		return m.get_meta("tyre")
	var out: Array = []
	var names: Array = m.get_meta("names", [])
	for i in names.size():
		if String(names[i]).begins_with("part~141519~0.00"):
			var hw := 0.0
			var r0 := 1e9
			var r1 := 0.0
			for v: Vector3 in m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				hw = maxf(hw, absf(v.x))
				var rv := Vector2(v.y, v.z).length()
				r0 = minf(r0, rv)
				r1 = maxf(r1, rv)
			out = [i, Vector4(snappedf(hw, 0.001), snappedf(r0, 0.001), snappedf(r1, 0.001), 1.0)]
			break
	m.set_meta("tyre", out)
	return out


## The colours of a model's own wheel that are not its rim: the tyre, the barrel, the brake disc, the nuts and cap, the void.
const WHEEL_PARTS := ["141519", "26282b", "6d7075", "eef1f4", "010101"]


## A model's own wheel: its rim's surface and the colour the model gives it, [surface, Color], or [] if it has none.
static func _factory_rim(m: ArrayMesh) -> Array:
	if m.has_meta("rim"):
		return m.get_meta("rim")
	var out: Array = []
	var names: Array = m.get_meta("names", [])
	for i in names.size():
		var p := String(names[i]).split("~")
		if p.size() > 2 and p[0] == "part" and not WHEEL_PARTS.has(p[1]):
			out = [i, Color("#" + p[1])]
			break
	m.set_meta("rim", out)
	return out


## Brake caliper: a block curving round the top of the disc, fixed to the car.
static func _caliper_mesh(r_disc: float, thick: float) -> ArrayMesh:
	var key := "caliper%s_%s" % [r_disc, thick]
	if _meshes.has(key):
		return _meshes[key]
	var st := _new_st()
	var segs := 6
	var a0 := deg_to_rad(-30.0)
	var a1 := deg_to_rad(40.0)
	var ri := r_disc * 0.7
	var ro := r_disc * 1.1
	for i in segs:
		var t0 := lerpf(a0, a1, float(i) / segs)
		var t1 := lerpf(a0, a1, float(i + 1) / segs)
		var u0 := Vector3(0, cos(t0), sin(t0))
		var u1 := Vector3(0, cos(t1), sin(t1))
		for xs in [-thick / 2.0, thick / 2.0]:
			var n := Vector3(signf(xs), 0, 0)
			_quad(st, Vector3(xs, 0, 0) + u0 * ri, Vector3(xs, 0, 0) + u1 * ri, Vector3(xs, 0, 0) + u1 * ro, Vector3(xs, 0, 0) + u0 * ro, n)
		var hx := Vector3(thick / 2.0, 0, 0)
		_quad(st, u0 * ro - hx, u1 * ro - hx, u1 * ro + hx, u0 * ro + hx, (u0 + u1).normalized())
		_quad(st, u0 * ri - hx, u1 * ri - hx, u1 * ri + hx, u0 * ri + hx, -(u0 + u1).normalized())
	for t in [a0, a1]:
		var u := Vector3(0, cos(t), sin(t))
		var tn := Vector3(0, -sin(t), cos(t)) * (1.0 if t == a1 else -1.0)
		_quad(st, u * ri - Vector3(thick / 2.0, 0, 0), u * ro - Vector3(thick / 2.0, 0, 0), u * ro + Vector3(thick / 2.0, 0, 0), u * ri + Vector3(thick / 2.0, 0, 0), tn)
	var m := st.commit()
	_meshes[key] = m
	return m


## Interpolates a body station value (1 = top height, 2 = width scale) at a distance from the rear.
static func _station_at(stations: Array, d: float, idx: int) -> float:
	for i in stations.size() - 1:
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		if d <= b[0]:
			return lerpf(a[idx], b[idx], clampf((d - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0))
	return stations[stations.size() - 1][idx]


## Flat half-annulus (upper half) on a car side: wheel arches.
static func _arch(st: SurfaceTool, x: float, cy: float, cz: float, r0: float, r1: float, n: Vector3) -> void:
	var segs := 12
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var p0 := Vector3(x, cy + sin(a0) * r0, cz + cos(a0) * r0)
		var p1 := Vector3(x, cy + sin(a1) * r0, cz + cos(a1) * r0)
		var q0 := Vector3(x, cy + sin(a0) * r1, cz + cos(a0) * r1)
		var q1 := Vector3(x, cy + sin(a1) * r1, cz + cos(a1) * r1)
		_quad(st, p0, p1, q1, q0, n)


# ---------------------------------------------------------------- per-type kits

## Builds (once) the shared meshes for a vehicle type.
## Body surfaces: 0 paint, 1 glass, 2 dark trim, 3 chrome, 4 plate, 5 headlights.
## Body options that change geometry. Anything else (rims, badges) is per instance.
const KIT_KEYS := ["stripes", "scoop", "intakes", "roofwing", "wiper", "lightbar", "splitter", "vents", "dome", "gills", "split_grille", "ltail", "halo", "lip", "crease", "m_bumper", "quad_diffuser"]


## How high the name goes on the tail of a body, m (a body can say so itself: "badge_y"; otherwise it goes just above the
## number plate).
static func badge_y(shape_id: String) -> float:
	var pr: Dictionary = PROFILES.get(shape_id, {})
	if pr.has("badge_y"):
		return float(pr.badge_y)
	if pr.has("plate_y"):
		return float(pr.plate_y) + 0.135
	if Data.SHAPES.has(shape_id):
		return BodyBuilder.new(shape_id, pr, Data.SHAPES[shape_id], {}).floor_y + 0.29 + 0.135
	return 0.74


static func _kit(id: String, style := {}, lq := false) -> Dictionary:
	var key := id + ("|lq" if lq else "")
	for k in KIT_KEYS:
		if style.get(k, false):
			key += "|" + k
	if _kits.has(key):
		return _kits[key]
	if lq and PROFILES.get(id, {}).has("mesh") and not PROFILES[id].has("mesh_lq"):
		# (a body with no light version of its own is the same body at any distance: building it twice cost as much again)
		var near := _kit(id, style)
		_kits[key] = near
		return near
	var t0 := PerfProbe.t()
	var kit := {}
	if PROFILES.get(id, {}).has("mesh"):
		kit = _mesh_kit(id, PROFILES[id], Data.SHAPES[id], style, lq)
	elif id == "truck":
		kit = _truck_kit()
	else:
		kit = _car_kit(id, style, lq)
	_kits[key] = kit
	PerfProbe.note("kit " + key, t0)
	return kit


static func _new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2.ZERO)
	return st


## Surfaces of a car body mesh, in commit order (empty ones are skipped).
const SURFACES := ["paint", "glass", "glass_solid", "dark", "gloss", "under", "chrome", "plate", "head", "headlens", "grille", "accent"]


static func _car_kit(id: String, style := {}, lq := false) -> Dictionary:
	var sh: Dictionary = Data.SHAPES[id]
	var pr: Dictionary = PROFILES[id]
	if pr.has("mesh"):
		return _mesh_kit(id, pr, sh, style, lq)
	var w: float = sh.w
	var l: float = sh.l
	var S := {}
	for k in SURFACES:
		S[k] = _new_st()
	var paint_st: SurfaceTool = S.paint
	var dark: SurfaceTool = S.dark
	var chrome: SurfaceTool = S.chrome
	var plate: SurfaceTool = S.plate
	var head: SurfaceTool = S.head
	var accent: SurfaceTool = S.accent
	var tails := _new_st()
	tails.set_uv(BodyBuilder.LED_UV)
	var sig_l := _new_st()
	var sig_r := _new_st()
	var bb: BodyBuilder = null
	var stations: Array
	var rear_top: float
	var rear_hw: float
	var front_top: float
	var front_hw: float
	var sill: float
	if pr.has("gh"):
		# smooth one-piece body with glass, lights and grille (scripts/body_builder.gd)
		bb = BodyBuilder.new(id, pr, sh, style, lq)
		bb.emit(S)
		bb.details(S, tails, sig_l, sig_r)
		bb.lights(S, tails, sig_l, sig_r)
		stations = bb.stations
		rear_top = bb.top(0.0)
		rear_hw = bb.hw(0.0)
		front_top = bb.top(l)
		front_hw = bb.hw(l)
		sill = bb.floor_y
	else:
		# vans: a lofted box body
		stations = _smooth(pr.body)
		var rings := []
		for st0 in stations:
			rings.append(_ring(w / 2.0 * st0[2], st0[1]))
		for i in stations.size() - 1:
			var z0: float = -stations[i][0]
			var z1: float = -stations[i + 1][0]
			var r0: Array = rings[i]
			var r1: Array = rings[i + 1]
			for j in r0.size():
				var j2 := (j + 1) % r0.size()
				var a := Vector3(r0[j][0].x, r0[j][0].y, z0)
				var b := Vector3(r0[j2][0].x, r0[j2][0].y, z0)
				var c := Vector3(r1[j2][0].x, r1[j2][0].y, z1)
				var d := Vector3(r1[j][0].x, r1[j][0].y, z1)
				var na := Vector3(r0[j][1].x, r0[j][1].y, 0).normalized()
				var nb := Vector3(r0[j2][1].x, r0[j2][1].y, 0).normalized()
				var nc := Vector3(r1[j2][1].x, r1[j2][1].y, 0).normalized()
				var nd := Vector3(r1[j][1].x, r1[j][1].y, 0).normalized()
				_tri(paint_st, a, b, c, na, nb, nc)
				_tri(paint_st, a, c, d, na, nc, nd)
		for e in [0, stations.size() - 1]:
			var rg: Array = rings[e]
			var z: float = -stations[e][0]
			var n := Vector3(0, 0, 1) if e == 0 else Vector3(0, 0, -1)
			var cy := 0.0
			for q in rg:
				cy += q[0].y
			var ctr := Vector3(0, cy / rg.size(), z)
			for j in rg.size():
				var j2 := (j + 1) % rg.size()
				_tri(paint_st, ctr, Vector3(rg[j][0].x, rg[j][0].y, z), Vector3(rg[j2][0].x, rg[j2][0].y, z), n, n, n)
		rear_top = stations[0][1]
		rear_hw = w / 2.0 * stations[0][2]
		front_top = stations[stations.size() - 1][1]
		front_hw = w / 2.0 * stations[stations.size() - 1][2]
		sill = minf(0.3, rear_top - 0.3)
		var glass: SurfaceTool = S.glass_solid
		var hw2 := w / 2.0
		_quad(glass, Vector3(-hw2 * 0.86, 1.4, 0.006), Vector3(-0.05, 1.4, 0.006), Vector3(-0.05, 2.0, 0.006), Vector3(-hw2 * 0.86, 2.0, 0.006), Vector3.BACK)
		_quad(glass, Vector3(0.05, 1.4, 0.006), Vector3(hw2 * 0.86, 1.4, 0.006), Vector3(hw2 * 0.86, 2.0, 0.006), Vector3(0.05, 2.0, 0.006), Vector3.BACK)
		_box(dark, Vector3(0, 1.2, 0.01), Vector3(0.03, 1.6, 0.02))
		var wn := Vector3(0, 0.88, -0.48).normalized()
		_quad(glass, Vector3(-hw2 * 0.86, 1.45, -4.6), Vector3(hw2 * 0.86, 1.45, -4.6), Vector3(hw2 * 0.86, 2.08, -4.33), Vector3(-hw2 * 0.86, 2.08, -4.33), wn)
		for sd in [-1.0, 1.0]:
			var x: float = sd * (hw2 + 0.006)
			_quad(glass, Vector3(x, 1.45, -3.55), Vector3(x, 1.45, -4.25), Vector3(x, 2.0, -4.25), Vector3(x, 2.0, -3.55), Vector3(sd, 0, 0))
			_box(paint_st, Vector3(sd * (hw2 + 0.1), 1.6, -4.4), Vector3(0.12, 0.2, 0.08))

	# --- rear details
	var bumper_y := sill + 0.07
	var plate_z := 0.012
	if bb:
		# bumpers wrap round the rounded corners: a body-colour bumper standing
		# proud of the tail, a black valance below it, black lower lip and sills
		var wrap_r: float = pr.wheel[1] - bb.R - 0.03
		var wrap_f: float = pr.wheel[2] + bb.R + 0.03
		bb.band(paint_st, 0.0, wrap_r, sill + 0.1, sill + 0.34, 0.028)
		bb.band(dark, 0.0, wrap_r, sill - 0.03, sill + 0.1, 0.014)
		bb.band(dark, l, wrap_f, sill - 0.03, sill + 0.035, 0.022)
		bb.side_strip(dark, pr.wheel[1] + bb.R + 0.02, pr.wheel[2] - bb.R - 0.02, sill - 0.02, sill + 0.055, 0.014)
		plate_z = 0.028 + 0.012
	else:
		_box(paint_st, Vector3(0, bumper_y + 0.05, -0.1), Vector3(rear_hw * 2.0 * 0.98, 0.2, 0.26))
		_box(dark, Vector3(0, bumper_y - 0.07, -0.1), Vector3(rear_hw * 2.0 * 0.9, 0.07, 0.25))
	_box(plate, Vector3(0, bumper_y + 0.2, plate_z), Vector3(0.52, 0.12, 0.02))
	if bb == null:
		var ty0 := 1.05
		var ty1 := 1.3
		var tz := 0.012
		for sd in [-1.0, 1.0]:
			var x0: float = sd * rear_hw * 0.66
			var x1: float = sd * rear_hw * 0.93
			var tcy := (ty0 + ty1) / 2.0
			var th := ty1 - ty0
			_box(dark, Vector3((x0 + x1) / 2.0 - sd * 0.02, tcy, tz - 0.004), Vector3(absf(x1 - x0) + 0.1, th + 0.03, 0.03))
			_box(head, Vector3(sd * rear_hw * 0.61, tcy, tz), Vector3(rear_hw * 0.1, th * 0.9, 0.028))
			_box(tails, Vector3((x0 + x1) / 2.0, tcy, tz + 0.004), Vector3(absf(x1 - x0), th * 0.8, 0.03))
			_box(sig_l if sd < 0 else sig_r, Vector3(sd * rear_hw * 0.5, tcy, tz), Vector3(0.12, th * 0.8, 0.032))
	var ex: int = pr.get("exhaust", 1)
	var ex_x: Array = [-rear_hw * 0.62] if ex == 1 else ([-rear_hw * 0.6, rear_hw * 0.6] if ex == 2 else [-0.22, -0.08, 0.08, 0.22])
	if pr.get("exhaust_pairs", false):
		ex_x = [-rear_hw * 0.66, -rear_hw * 0.66 + 0.12, rear_hw * 0.66 - 0.12, rear_hw * 0.66]
	for x in ex_x:
		# exhaust tips just proud of the valance: polished lip, dark pipe inside
		var r_tip := 0.045 if ex < 4 else 0.04
		_cyl(chrome, Vector3(x, bumper_y - 0.04, 0.015), r_tip, 0.1, Vector3.BACK, 16, false)
		_cyl(chrome, Vector3(x, bumper_y - 0.04, 0.015), r_tip - 0.006, 0.1, Vector3.BACK, 16, false)
		_cyl(dark, Vector3(x, bumper_y - 0.04, 0.03), r_tip - 0.008, 0.06, Vector3.BACK, 12, true)
	if pr.get("diffuser", false):
		for k in 5:
			_box(dark, Vector3(-0.5 + k * 0.25, sill - 0.02, -0.32), Vector3(0.03, 0.1, 0.5))
	match pr.get("spoiler", ""):
		"wing":
			# a real aerofoil on swan-neck mounts, with shaped end plates
			var wt: float = bb.top(0.3) if bb else rear_top
			var span := w - 0.16
			var wc := Vector3(0, wt + 0.34, -0.26)
			_aerofoil(S.gloss, wc, span, 0.4, 0.05, -0.14)
			for sd in [-1.0, 1.0]:
				var px: float = sd * span / 2.0
				var ep: Array = [Vector3(px, wc.y - 0.1, wc.z - 0.22), Vector3(px, wc.y - 0.1, wc.z + 0.24), Vector3(px, wc.y + 0.08, wc.z + 0.26), Vector3(px, wc.y + 0.05, wc.z - 0.2)]
				for q in [0.006, -0.006]:
					var off := Vector3(q, 0, 0)
					_quad(S.gloss, ep[0] + off, ep[1] + off, ep[2] + off, ep[3] + off, Vector3(signf(q) * sd, 0, 0))
				# pylon from the deck up to the wing: a thin blade, raked back
				var mx: float = sd * 0.42
				var deck: float = bb.surf_y(0.3, absf(mx)) if bb else wt
				var bz := wc.z - 0.02
				var pyl: Array = [Vector3(mx, deck, bz - 0.1), Vector3(mx, deck, bz + 0.12), Vector3(mx, wc.y - 0.01, bz + 0.1), Vector3(mx, wc.y - 0.01, bz - 0.02)]
				for q in [0.01, -0.01]:
					var off := Vector3(q, 0, 0)
					_quad(dark, pyl[0] + off, pyl[1] + off, pyl[2] + off, pyl[3] + off, Vector3(signf(q), 0, 0))
		"lip":
			var lt: float = bb.top(0.14) if bb else rear_top
			_box(paint_st, Vector3(0, lt + 0.035, -0.14), Vector3(w * 0.82, 0.05, 0.16), Basis(Vector3.RIGHT, 0.15))
		"ducktail":  # the tail edge kicks up into a short integrated spoiler
			var dt: float = bb.top(0.1) if bb else rear_top
			var dw: float = (bb.hw(0.1) * 2.0 - 0.12) if bb else w * 0.8
			_box(paint_st, Vector3(0, dt + 0.03, -0.1), Vector3(dw, 0.035, 0.2), Basis(Vector3.RIGHT, 0.35))
			_box(dark, Vector3(0, dt + 0.062, -0.012), Vector3(dw - 0.04, 0.012, 0.02))

	# --- front details (the smooth bodies get theirs from BodyBuilder.lights)
	if bb == null:
		var fz := -l - 0.012
		for sd in [-1.0, 1.0]:
			var hx: float = sd * front_hw * 0.68
			var hy := front_top - 0.1
			_box(dark, Vector3(hx, hy, fz + 0.035), Vector3(front_hw * 0.46, 0.13, 0.03))
			_box(head, Vector3(hx, hy, fz + 0.015), Vector3(front_hw * 0.42, 0.08, 0.03))
		_box(chrome, Vector3(0, front_top - 0.13, fz + 0.03), Vector3(front_hw * 0.62, 0.17, 0.03))
		_box(dark, Vector3(0, front_top - 0.13, fz + 0.015), Vector3(front_hw * 0.56, 0.13, 0.03))
		_box(dark, Vector3(0, sill + 0.12, fz + 0.03), Vector3(front_hw * 0.9, 0.14, 0.04))

	var r: float = pr.wheel[0]
	_style_extras(id, style, pr, stations, w, l, sill, rear_top, front_top, paint_st, dark, chrome, accent, S.glass, bb)
	if not lq:
		_details(id, pr, stations, w, l, sill, dark, paint_st, chrome, head, bb)
	if bb == null:
		for sd in [-1.0, 1.0]:
			var n := Vector3(sd, 0, 0)
			for ax in [pr.wheel[1], pr.wheel[2]]:
				var hx: float = w / 2.0 * _station_at(stations, ax, 2)
				_arch(dark, sd * (hx + 0.006), r, -ax, 0.0, r + 0.04, n)
				_arch(dark, sd * (hx + 0.008), r, -ax, r + 0.04, r + 0.085, n)

	var wheels: Array = [[-(w / 2.0 - 0.11), -pr.wheel[1]], [w / 2.0 - 0.11, -pr.wheel[1]], [-(w / 2.0 - 0.11), -pr.wheel[2]], [w / 2.0 - 0.11, -pr.wheel[2]]]
	if bb:
		# tyres sit flush with the (flared) body; sports cars run wider ones, widest at the back
		var tyre: Array = pr.get("tyre", [0.235, 0.225])
		wheels = []
		for k in 2:
			var ax: float = pr.wheel[1 + k]
			var tw: float = tyre[k]
			var x: float = bb.hw(ax) - tw / 2.0 - 0.012
			wheels.append([-x, -ax, tw])
			wheels.append([x, -ax, tw])
	var kit := {
		"tails": tails.commit(), "sig_l": sig_l.commit(), "sig_r": sig_r.commit(),
		"wheels": wheels, "rim_frac": pr.get("rim_frac", 0.66),
		"r": r, "ww": 0.24, "plate_y": bumper_y + 0.2, "plate_z": plate_z + 0.012,
	}
	var body := ArrayMesh.new()
	var names: Array = []
	for k in SURFACES:
		(S[k] as SurfaceTool).index()  # share vertices between neighbouring quads: far less for the GPU to process
		var arr: Array = (S[k] as SurfaceTool).commit_to_arrays()
		var verts: Variant = arr[Mesh.ARRAY_VERTEX]
		if verts == null or (verts as PackedVector3Array).is_empty():
			continue
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		names.append(k)
	kit["body"] = body
	kit["surfaces"] = names
	if bb:
		kit["cabin"] = bb.cabin_mesh()
	return kit


## A car body from an imported model. The converter (see README) has already
## split it into surfaces in car space: paint, glass, dark trim, wheel wells,
## chrome, and the head and tail lamps. Tail lamps go to their own mesh so
## they brighten under braking; the outer ends of the lamps double as the
## indicators. The cabin, wheels and interior come from the profile as usual.
## A PackedVector3Array from `n` vector3s of raw little-endian floats, without going through them one at a time in script
## (which cost as much as everything else in reading a car's mesh from its file; Godot 4.3, which this was written for, had
## no PackedByteArray.to_vector3_array, and the same array comes out of both): the bytes of a variant that is a packed vector3
## array are its type (36) and its length, then the floats.
static func _vec3s(raw: PackedByteArray, n: int) -> PackedVector3Array:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_u32(0, Variant.Type.TYPE_PACKED_VECTOR3_ARRAY)
	bytes.encode_u32(4, n)
	bytes.append_array(raw)
	var out: Variant = bytes_to_var(bytes)
	if out is PackedVector3Array and (out as PackedVector3Array).size() == n:
		return out
	var fl := raw.to_float32_array()  # (the engine reads a vector3 as something other than three floats: the slow way)
	var P := PackedVector3Array()
	P.resize(n)
	for i in n:
		P[i] = Vector3(fl[i * 3], fl[i * 3 + 1], fl[i * 3 + 2])
	return P


## A model's own parts (tools/convert_garage.py writes them): its wheels and brake callipers (each in its own space, about the
## wheel's centre, with where it sits), its interior (in the car's space) and its steering wheel (with where it sits and how it
## is turned). {"wheels": [[ArrayMesh, Vector3]], "calipers": [...], "cabin": ArrayMesh, "steer": [ArrayMesh, Transform3D]}
static var _parts_cache := {}


static func _parts(dir: String) -> Dictionary:
	if _parts_cache.has(dir):
		return _parts_cache[dir]
	var out := {}
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "parts.json"))
	if js is Dictionary:
		var man: Dictionary = js
		for k in ["wheels", "calipers"]:
			var list: Array = []
			for w in man.get(k, []):
				var at := Vector3(float(w.pos[0]), float(w.pos[1]), float(w.pos[2]))
				var dp := Vector2.ZERO   # (a calliper is shaded as deep as its wheel is)
				if k == "calipers" and out.has("wheels"):
					dp = (_nearest_part(out.wheels, at)[0] as ArrayMesh).get_meta("depth", Vector2.ZERO)
				var m := _cpe2_mesh(dir + String(w.file), signf(at.x) if at.x != 0.0 else 1.0, dp)
				if m != null and k == "wheels" and w.has("style"):   # (a wheel keeps its rim's design: the far wheel follows it)
					list.append([m, at, {"style": String(w.style), "n": int(w.get("n", 5)), "cap": String(w.get("cap", "rim"))}])
				elif m != null:
					list.append([m, at])
			if not list.is_empty():
				out[k] = list
		if String(man.get("cabin", "")) != "":
			var cm := _cpe2_mesh(dir + String(man.cabin))
			if cm != null:
				out["cabin"] = cm
		var stw: Dictionary = man.get("steer", {})
		if stw.has("file"):
			var sm := _cpe2_mesh(dir + String(stw.file))
			if sm != null:
				var q: Array = stw.get("rot", [0, 0, 0, 1])
				out["steer"] = [sm, Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3]))), Vector3(float(stw.pos[0]), float(stw.pos[1]), float(stw.pos[2])))]
	_parts_cache[dir] = out
	return out


## A CPE2 file as a mesh whose surfaces are named by their material ("part~RRGGBB~metal~rough"): see material_of.
## A wheel or a brake calliper (`side`: the way the wheel's face looks along x, +1 or -1; 0 for anything else) gets the
## shade of its depth in the wheel baked into its vertex colours, which the paint shader takes as occlusion: from full
## light on the face of the rim (`depth`: x * side there, and at the back of the rim, from the rim's own extent if not
## given) to a little over half of it at the back, so the disc, the barrel, the calliper and the backs of the spokes recede. The tyre
## stays as it is. The mesh keeps the depth it used (meta "depth") for its calliper.
static func _cpe2_mesh(path: String, side := 0.0, depth := Vector2.ZERO) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "CPE2":
		push_error("car part missing: %s" % path)
		return null
	var m := ArrayMesh.new()
	var names: Array = []
	var surfs: Array = []
	for si in f.get_32():
		var sname := f.get_buffer(f.get_32()).get_string_from_utf8()
		var nv := f.get_32()
		var P := _vec3s(f.get_buffer(nv * 12), nv)
		var N := _vec3s(f.get_buffer(nv * 12), nv)
		var idx := f.get_buffer(f.get_32() * 4).to_int32_array()
		surfs.append([sname, P, N, idx])
		if side != 0.0 and depth == Vector2.ZERO and (sname == "rim" or (sname.begins_with("part~") and not WHEEL_PARTS.has(sname.get_slice("~", 1)))):
			var lo := 1e9
			var hi := -1e9
			for v in P:
				lo = minf(lo, v.x * side)
				hi = maxf(hi, v.x * side)
			depth = Vector2(lo, hi)
	if side != 0.0 and depth.y > depth.x:
		m.set_meta("depth", depth)
	for sf in surfs:
		var sname: String = sf[0]
		var P: PackedVector3Array = sf[1]
		var N: PackedVector3Array = sf[2]
		var idx: PackedInt32Array = sf[3]
		var nv := P.size()
		for t in range(0, idx.size(), 3):  # (glTF winds front faces anticlockwise, Godot clockwise)
			var tmp := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = tmp
		var C := PackedColorArray()
		C.resize(nv)
		C.fill(Color.WHITE)
		if m.has_meta("depth") and not sname.begins_with("part~141519"):
			for vi in nv:
				var k := lerpf(0.55, 1.0, smoothstep(0.0, 1.0, (P[vi].x * side - depth.x) / (depth.y - depth.x)))
				C[vi] = Color(k, k, k)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = P
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_keep_arrays(m, Mesh.PRIMITIVE_TRIANGLES, arr)
		names.append(sname)
	m.set_meta("names", names)
	return m


## The material of a surface whose name carries a model's own material ("gloss~0b0c0e~0.00~0.42": its colour, how metallic and
## how rough it is), in the car paint shader so that it reflects the sky as the rest of the car does. null for a plain name.
## `back`: the colour of the inside of a body with its own interior, for the body's materials (see _car_shader_mat).
static func material_of(full: String, back := Color(0, 0, 0, 0)) -> Material:
	var parts := full.split("~")
	if parts.size() < 4:
		return null
	if parts[0] == "glass":   # the model's own glass: its tint, and as much of the cabin showing through as it lets
		var key := "glass|" + full
		if not _mats.has(key):
			var g := (_glass() as ShaderMaterial).duplicate() as ShaderMaterial
			g.set_shader_parameter("tint", Color("#" + parts[1]))
			g.set_shader_parameter("clarity", clampf(1.0 - float(parts[2]), 0.0, 1.0))
			g.set_shader_parameter("reflect_amount", 0.45)   # (a model's tinted glass is dark: the sky in it is faint)
			_mats[key] = g
		return _mats[key]
	var col := Color("#" + parts[1])
	var metal := float(parts[2])
	var rough := float(parts[3])
	var coat := float(parts[4]) if parts.size() > 4 else 0.0
	var coat_r := float(parts[5]) if parts.size() > 5 else 0.05
	var glow := float(parts[7]) if parts.size() > 7 else 0.0
	var pat := int(parts[8]) if parts.size() > 8 else 0   # (the pattern the shader draws on it: a mesh grille, carbon, quilting...)
	var beam := parts.size() > 9 and parts[9] == "1"    # (a lamp lit with the headlights only: a projector, a bulb, a parking lamp)
	var mkey := "model|" + full.substr(full.find("~") + 1)
	if parts[0] == "tail" or parts[0] == "brake":
		return _tail_mat(parts[0] == "brake")   # (every car's tail lamps are the same red: see _tail_mat)
	if full.begins_with(TAIL_LENS):
		return _tail_lens("off")   # (the part of it lit with the lamps is drawn with them: see _mesh_kit)
	if full.begins_with(AMBER_LENS):   # the indicators' lens: amber glass (lit by set_signal: _signals)
		return _car_shader_mat("amber_lens", {"base_color": Color("#7a3a06"), "metallic": 0.0, "roughness": 0.06, "coat": 1.0,
			"coat_roughness": 0.03, "reflect_amount": 1.0, "reflect_f0": 0.04, "metal_tint": 0.0}, true)
	if parts[0] == "dark" and parts[1] == "d8dde2":   # the reversing lamps' lens: clear glass over a bright reflector
		return _car_shader_mat("reverse_lens", {"base_color": Color("#9aa0a6"), "metallic": 0.6, "roughness": 0.12, "coat": 1.0,
			"coat_roughness": 0.03, "reflect_amount": 1.0, "reflect_f0": 0.3, "metal_tint": 0.4}, true)
	if parts[0] == "part" and parts[1] == "141519" and metal == 0.0:   # a model's own tyre (build() gives it its size)
		return _tyre_mat()
	if parts[0] == "part" and parts[1] == "6d7075" and metal == 1.0:   # ...and brake disc
		return _disc_mat()
	if parts[0] == "gloss" and parts[1] == "14171c":   # a headlamp's housing: a smoked chrome reflector round the lenses
		# (its reflection takes the dark grey of the metal: a mirror of the sky would read as blue paint)
		return _car_shader_mat("lamp_housing", {"base_color": Color("#4a5058"), "metallic": 1.0, "roughness": 0.22, "coat": 0.6,
			"coat_roughness": 0.03, "reflect_amount": 1.0, "reflect_f0": 0.18, "metal_tint": 0.8}, true)
	if glow > 0.0 and beam:
		return _beam_lens(mkey, col, Color("#" + parts[6]), glow)
	if glow > 0.0:   # a lamp of the model's: lit in its own colour, as strongly as the model says (a coloured one, as keeps its colour)
		if not _mats.has(mkey):
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.roughness = rough
			m.emission_enabled = true
			m.emission = Color("#" + parts[6])
			m.emission_energy_multiplier = _lamp_energy(m.emission, glow)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mats[mkey] = m
		return _mats[mkey]
	# everything else in the car paint shader, drawn from both sides as the model's materials are, with its clear coat
	# (a bright metal shows only the near surroundings, env_near: what the engine's own sky added to it is left out, in
	# car_paint, so its reflection is a little stronger)
	return _car_shader_mat(mkey, {"base_color": col, "metallic": metal, "roughness": rough, "coat": coat, "coat_roughness": coat_r, "pattern": pat,
		"reflect_amount": 1.25 if metal >= 0.9 else lerpf(maxf(clampf((0.6 - rough) * 1.5, 0.04, 0.9), coat * 0.8), 1.0, metal),
		"reflect_f0": lerpf(0.04, 0.75, metal) * (1.0 - rough * 0.5), "metal_tint": clampf(metal * 2.0, 0.0, 1.0),   # (a metal's reflections take its colour: dark metal stays dark)
		"env_near": 1.0 if metal >= 0.9 else 0.0}, true, back)


## A model's lamps that are lit with the headlights ([material, its full glow, linear]): set_night turns them up at dusk.
static var _beam_lamps: Array = []
const BEAM_DAY := 0.02    # how lit they are by day (a glint of the bulb in the glass)
const AMBER_GLOW := Vector3(1.0, 0.195, 0.0)   # amber light (#ff7a00, linear), as bright as keeps its colour (_lamp_energy)


## A lamp lit with the headlights (a projector, a bulb, an amber parking lamp): glass, in the car paint shader so it shows
## the sky as the lens of a real lamp does, with the lamp's light behind it (lamp_glow): by day only a glint, at dusk as
## bright as the model says (set_night). A projector's lens is dark glass; a bulb's (a warm one: the classic lamps) is
## clear glass over its silvered bowl; amber glass is amber.
static func _beam_lens(mkey: String, col: Color, glow_col: Color, glow: float) -> ShaderMaterial:
	if _mats.has(mkey):
		return _mats[mkey]
	var amber := col.s > 0.4
	var bowl := not amber and col.b < col.r   # (a warm lamp: a bulb in a reflector)
	var lc := glow_col.srgb_to_linear()
	var full := AMBER_GLOW * 1.1 if amber else Vector3(lc.r, lc.g, lc.b) * glow
	# (a projector's dark glass is darker than the smoked housing round it, with a sharp highlight)
	var look := {"base_color": Color("#06080b"), "metallic": 0.0, "roughness": 0.05, "coat": 0.7, "coat_roughness": 0.02,
		"reflect_amount": 1.0, "reflect_f0": 0.03, "metal_tint": 0.0}
	if amber:
		look.merge({"base_color": Color("#b35a0c"), "coat": 1.0, "reflect_f0": 0.05}, true)
	elif bowl:
		look.merge({"base_color": Color("#8d939a"), "metallic": 0.7, "roughness": 0.16, "coat": 1.0, "reflect_f0": 0.3, "metal_tint": 0.25}, true)
	var m := _car_shader_mat(mkey, look, true)
	m.set_shader_parameter("lamp_glow", full * lerpf(0.0 if amber else BEAM_DAY, 1.0, night))
	_beam_lamps.append([m, full, 0.0 if amber else BEAM_DAY])
	return m


## How hard a coloured lamp may glow and keep its colour: tone mapping washes a strong colour out towards white (and a
## red one through orange and peach), so a saturated lamp is held to about 1.1 in its brightest channel. White and
## near-white lamps glow as asked.
static func _lamp_energy(c: Color, glow: float) -> float:
	if c.s <= 0.5:
		return glow
	var lc := c.srgb_to_linear()
	return minf(glow, 1.1 / maxf(maxf(lc.r, lc.g), maxf(lc.b, 0.001)))


## Put the materials on a mesh whose surfaces are named by their material.
static func dress(mi: MeshInstance3D) -> void:
	var names: Array = mi.mesh.get_meta("names", []) if mi.mesh else []
	for i in names.size():
		var mt := material_of(String(names[i]))
		if mt:
			mi.set_surface_override_material(i, mt)


## Of a model's parts ([mesh, where it sits]), the one that sits nearest `at`.
static func _nearest_part(list: Array, at: Vector3) -> Array:
	var best: Array = list[0]
	for e in list:
		if (e[1] as Vector3).distance_to(at) < (best[1] as Vector3).distance_to(at):
			best = e
	return best


## Does the body have wheels of its own (the rim style "factory")?
static func has_factory_wheels(shape_id: String) -> bool:
	return PROFILES.get(shape_id, {}).has("parts")


## Racing stripes, drawn by the paint shader, for the models whose meshes do not have their own (a car's style turns them on
## with "stripes", in its accent colour): each stripe's width and the gap between the two, in metres.
const STRIPES := {"static": [0.2, 0.07], "lastexit": [0.22, 0.08]}


## A paint with racing stripes over it (see STRIPES).
static func _striped(m: ShaderMaterial, col: Color, size: Array) -> ShaderMaterial:
	var key := "striped|%d|%s|%s|%s" % [m.get_instance_id(), col.to_html(false), size[0], size[1]]
	if not _mats.has(key):
		var sm := m.duplicate() as ShaderMaterial
		sm.set_shader_parameter("stripe_color", Color(col, 1.0))
		sm.set_shader_parameter("stripe_size", Vector2(float(size[0]), float(size[1])))
		_mats[key] = sm
	return _mats[key]


## Where the name on the tail of a model goes (x across, y up; its letters as CarLettering lays them), if one of the cars
## has a name of its own on that model; an empty rectangle if not. The tail lamps' lens stays unlit behind it.
static func _name_box(id: String) -> Rect2:
	for c in Data.CARS:
		if String(c.shape) != id:
			continue
		var text := String((c.style as Dictionary).get("badge", ""))
		if text == "" or not CarLettering.has_design(text):
			return Rect2()
		var fr := TailFrames.of(id)
		var sp := CarLettering.spec(text)
		var ps := CarLettering.parts(text, fr)
		if ps.is_empty():
			return Rect2()
		var x0 := float(ps[0].x)
		var x1 := float(ps[ps.size() - 1].x) + float(ps[ps.size() - 1].width)
		var h := float(sp.cap) * 0.6
		return Rect2(x0, float(fr.y) + float(sp.dy) - h, x1 - x0, h * 2.0)
	return Rect2()


## The models' gloss black, their floor pan and trim in one (see _mesh_kit).
const FLOOR_PAN := "gloss~0d0e10~"


## The designer's red tail-lamp lens (its "tl"): lit with the tail lamps (_tail_lens).
const TAIL_LENS := "dark~2a0305"
## ...and its amber lens (indicators and side repeaters): lit by set_signal (_signals).
const AMBER_LENS := "dark~6a3404"
const SIGNAL_AMBER := Color("#ff6a00")


## What of a model's own bodywork hides some of its tail lamps (its "tail" surfaces and its red lens) from behind: some
## models' lamps run on a few millimetres under the paint round them (the Hornet's, under the bars across them), or under
## the clear lens of a reversing lamp or the amber one of an indicator laid over them (a van's). The light body is too
## rough to hide them (its vertices are merged on a grid), so where the detailed lamps are drawn with it (past the body's
## hand-over: build()) all of them showed, and a car's lamps grew by up to three quarters there (the Hornet's); and its far
## quads, as big as the whole lamps, kept them so. Those triangles of the bodywork are laid into the light body's own
## surfaces of the same name, or the nearest in colour (a few dozen to a hundred and seventy, no draw call of their own:
## _light_occluders, _mesh_kit), and the quads are cut down to what is seen of the lamps on each side (_lamp_quads). {"occ": {a surface's full name: [corners, normals], three to a triangle},
## "vis": [how much of the lamps on the left is seen, on the right]}. Baked with the shells (tools/bake_shells.gd) for the
## detailed mesh file, `src`, `size` bytes long: finding them takes a second of script.
const BURY := 0.03          # how near over a lamp bodywork hides it (m)...
const BURY_CELL := 0.02     # ...(what is near it, in cells this big)
static var _buried := {}    # (a detailed mesh file's, for its light body's build: _light_occluders)


static func _buried_lamps(surfs: Array, src: String, size: int) -> Dictionary:
	if bake_mode:
		if baked_now.has(src + "|buried"):
			return baked_now[src + "|buried"]
	elif _buried.has(src):
		return _buried[src]
	else:
		var b := _baked_entry(src + "|buried", size)
		if not b.is_empty():
			_buried[src] = b
			return b
	var lamps: Array = []   # (the surfaces of the lamps)
	var region := AABB()
	for si in surfs.size():
		var full: String = surfs[si][0]
		if full.get_slice("~", 0) == "tail" or full.begins_with(TAIL_LENS):
			for v: Vector3 in surfs[si][1]:
				region = region.expand(v) if not lamps.is_empty() else AABB(v, Vector3.ZERO)
				if lamps.is_empty() or lamps[-1] != si:
					lamps.append(si)
	var occ := {}
	var seen := [0.0, 0.0]   # (of the lamps on each side: how much of them is seen, of how much)
	var whole := [0.0, 0.0]
	if not lamps.is_empty():
		region = region.grow(BURY)
		var grid := {}   # Vector3i(cell) -> the triangles of the rest of the body in it (their numbers in `tris`)
		var tris := PackedVector3Array()   # (three corners each)
		var from: Array = []               # (each one's [surface, first index])
		for si in surfs.size():
			var sname := String(surfs[si][0]).get_slice("~", 0)
			if si in lamps or sname in ["glass", "glass_solid", "brake"]:
				continue
			var P: PackedVector3Array = surfs[si][1]
			var idx: PackedInt32Array = surfs[si][3]
			for t in range(0, idx.size(), 3):
				var pa := P[idx[t]]
				var pb := P[idx[t + 1]]
				var pc := P[idx[t + 2]]
				var lo := pa.min(pb).min(pc)
				var hi := pa.max(pb).max(pc)
				if not AABB(lo, hi - lo).grow(0.0001).intersects(region):
					continue
				var n := from.size()
				tris.append_array([pa, pb, pc])
				from.append(Vector2i(si, t))
				var c0 := Vector3i((lo / BURY_CELL).floor())
				var c1 := Vector3i((hi / BURY_CELL).floor())
				for gx in range(c0.x, c1.x + 1):
					for gy in range(c0.y, c1.y + 1):
						for gz in range(c0.z, c1.z + 1):
							var key := Vector3i(gx, gy, gz)
							if not grid.has(key):
								grid[key] = PackedInt32Array()
							var cell: PackedInt32Array = grid[key]
							cell.append(n)
							grid[key] = cell   # (a packed array in a dictionary is a copy)
		# (looked at from behind, from either rear three-quarter, level and from above, at each face's middle and its corners)
		var dirs: Array = []
		for yaw in [145.0, 180.0, 215.0]:
			for pitch in [0.0, 12.0]:
				dirs.append(Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), -cos(deg_to_rad(yaw)) * cos(deg_to_rad(pitch))))
		var hit_tris := {}
		for si in lamps:
			var P: PackedVector3Array = surfs[si][1]
			var N: PackedVector3Array = surfs[si][2]
			var idx: PackedInt32Array = surfs[si][3]
			for t in range(0, idx.size(), 3):
				var pa := P[idx[t]]
				var pb := P[idx[t + 1]]
				var pc := P[idx[t + 2]]
				var ct := (pa + pb + pc) / 3.0
				var hits := 0
				for p: Vector3 in [ct, pa.lerp(ct, 0.2), pb.lerp(ct, 0.2), pc.lerp(ct, 0.2)]:
					for d: Vector3 in dirs:
						var k := _bury_hit(grid, tris, p, d)
						if k >= 0:
							hits += 1
							hit_tris[k] = true
				# (as the far quads count a lamp: what faces back, high enough to be seen from afar: _lamp_bin)
				if (N[idx[t]] + N[idx[t + 1]] + N[idx[t + 2]]).z >= 1.5 and ct.y >= 0.5:
					var side := 0 if ct.x < 0.0 else 1
					var area := (pb - pa).cross(pc - pa).length() / 2.0
					whole[side] += area
					seen[side] += area * (1.0 - hits / (4.0 * dirs.size()))
		var ks := hit_tris.keys()
		ks.sort()
		var corners := {}   # (a surface's full name -> its triangles' corners, and their normals)
		var normals := {}
		for k: int in ks:
			var si: int = from[k].x
			var t: int = from[k].y
			var full: String = surfs[si][0]
			var N: PackedVector3Array = surfs[si][2]
			var idx: PackedInt32Array = surfs[si][3]
			var cp: PackedVector3Array = corners.get(full, PackedVector3Array())
			var cn: PackedVector3Array = normals.get(full, PackedVector3Array())
			cp.append_array([tris[k * 3], tris[k * 3 + 1], tris[k * 3 + 2]])
			cn.append_array([N[idx[t]], N[idx[t + 1]], N[idx[t + 2]]])
			corners[full] = cp
			normals[full] = cn
		for full: String in corners:
			occ[full] = [corners[full], normals[full]]
	var vis := PackedFloat32Array()
	for side in 2:
		vis.append(seen[side] / whole[side] if whole[side] > 0.0 else 1.0)
	var out := {"occ": occ, "vis": vis}
	if bake_mode:
		var e := out.duplicate()
		e["size"] = size
		baked_now[src + "|buried"] = e
	else:
		_buried[src] = out
	return out


## The triangle of bodywork (`grid`, `tris`: _buried_lamps) nearest in front of `p` looking along `d`, within BURY of it
## (its number), or -1.
static func _bury_hit(grid: Dictionary, tris: PackedVector3Array, p: Vector3, d: Vector3) -> int:
	var o := p + d * 0.0005
	var e := o + d * BURY
	var c0 := Vector3i((o.min(e) / BURY_CELL).floor())
	var c1 := Vector3i((o.max(e) / BURY_CELL).floor())
	var best := BURY
	var bk := -1
	var done := {}
	for gx in range(c0.x, c1.x + 1):
		for gy in range(c0.y, c1.y + 1):
			for gz in range(c0.z, c1.z + 1):
				var T: Variant = grid.get(Vector3i(gx, gy, gz))
				if T == null:
					continue
				for k: int in (T as PackedInt32Array):
					if done.has(k):
						continue
					done[k] = true
					var hit: Variant = Geometry3D.ray_intersects_triangle(o, d, tris[k * 3], tris[k * 3 + 1], tris[k * 3 + 2])
					if hit != null:
						var dd := ((hit as Vector3) - o).length()
						if dd <= best:
							best = dd
							bk = k
	return bk


## What of a model's detailed bodywork hides some of its tail lamps (_buried_lamps), for its light body (pr: its profile;
## `light`: the light body's surfaces, _read_surfs): {a full name of the light body's surfaces: [corners, normals]}. What is
## of a surface the light body has none of (its clear reversing lens or its amber one, merged into its red one) goes into
## the one nearest it in colour of its plain dark, chrome and gloss parts.
static func _light_occluders(pr: Dictionary, light: Array) -> Dictionary:
	var src: String = pr.mesh
	var bur := {}
	if _buried.has(src) and not bake_mode:
		bur = _buried[src]
	elif bake_mode and baked_now.has(src + "|buried"):
		bur = baked_now[src + "|buried"]
	else:
		var f := FileAccess.open(src, FileAccess.READ)
		if f == null or f.get_buffer(4).get_string_from_ascii() != "CPE2":
			return {}
		bur = _baked_entry(src + "|buried", f.get_length())
		if bur.is_empty():
			bur = _buried_lamps(_read_surfs(f), src, f.get_length())
		_buried[src] = bur
	var have := {}
	for sf: Array in light:
		have[String(sf[0])] = true
	var out := {}
	for full: String in bur.occ:
		var into := full
		if not have.has(full):
			var col := Color("#" + full.get_slice("~", 1)) if full.get_slice_count("~") > 1 else Color.BLACK
			var best := INF
			for other: String in have:
				if not other.get_slice("~", 0) in ["dark", "chrome", "gloss"] or other.begins_with(TAIL_LENS) \
						or other.begins_with(AMBER_LENS) or other.get_slice_count("~") < 2:
					continue
				var oc := Color("#" + other.get_slice("~", 1))
				var dc := Vector3(oc.r - col.r, oc.g - col.g, oc.b - col.b).length()
				if dc < best:
					best = dc
					into = other
		if not have.has(into):
			continue
		var pn: Array = bur.occ[full]
		if out.has(into):
			out[into] = [(out[into][0] as PackedVector3Array) + (pn[0] as PackedVector3Array), (out[into][1] as PackedVector3Array) + (pn[1] as PackedVector3Array)]
		else:
			out[into] = pn
	return out


## The surfaces of a car mesh file (`f`, past its tag): [full name, P, N, idx], wound as Godot winds them.
static func _read_surfs(f: FileAccess) -> Array:
	var surfs: Array = []
	for si in f.get_32():
		var full := f.get_buffer(f.get_32()).get_string_from_utf8()
		var nv := f.get_32()
		var P := _vec3s(f.get_buffer(nv * 12), nv)
		var N := _vec3s(f.get_buffer(nv * 12), nv)
		var idx := f.get_buffer(f.get_32() * 4).to_int32_array()
		for t in range(0, idx.size(), 3):  # glTF winds front faces anticlockwise, Godot clockwise
			var tmp := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = tmp
		surfs.append([full, P, N, idx])
	return surfs


## The light body's tail lamp lens is lit with the lamps (build()) only where the detailed lens is (_mesh_kit): not behind
## the car's name, round the third brake light or low on a bumper. Lit whole, it was lit from the hand-over on round a
## third brake light out in the open (the van's, on its roof: 90 cm² of lens), braking or not, and at the foot of the van's
## tall lamps on its bumper (inside a rear window, the light body's glass hides it). Little of it faces a driver behind:
## the van's lit lamps went from 1.35 to 1.31 of the detailed ones' at its hand-over with it, the other cars' not at all.
## Its vertices there take LENS_DARK in their alpha, which car_paint lights no lamp on (the shade of what faces the road
## stays in the colour; a model body's alpha is 0.5): no surface, nor draw call, of its own.
const LENS_DARK := 0.25


static func _lens_dark(C: PackedColorArray, P: PackedVector3Array, idx: PackedInt32Array, id: String, brake_box: AABB) -> void:
	var chmsl := brake_box.grow(0.1)
	var name_box := _name_box(id).grow(0.005)
	var lit := PackedByteArray()   # (each vertex: 0 in no face, 1 only in faces left dark, 2 in a lit face)
	lit.resize(P.size())
	for t in range(0, idx.size(), 3):
		var pa := P[idx[t]]
		var pb := P[idx[t + 1]]
		var pc := P[idx[t + 2]]
		var ct := (pa + pb + pc) / 3.0
		var dark := (name_box.has_area() and (name_box.has_point(Vector2(pa.x, pa.y)) or name_box.has_point(Vector2(pb.x, pb.y))
			or name_box.has_point(Vector2(pc.x, pc.y)))) or (brake_box.size != Vector3.ZERO and chmsl.has_point(ct)) or ct.y < 0.5
		for k in 3:
			var v := idx[t + k]
			lit[v] = 2 if not dark else maxi(lit[v], 1)
	for v in P.size():
		if lit[v] == 1:
			C[v] = Color(C[v].r, C[v].g, C[v].b, LENS_DARK)


## How far back (m) a third brake light (`box`: the lamp) must stand to be seen past the light body's glass (kit_lq: the light
## body's kit), or 0 where that glass is not over it. The light body's glass is opaque (the cabin is not drawn with it) and
## lies a few centimetres out from the detailed glass, so from the hand-over a third brake light inside the rear window was
## gone, and with it most of what braking shows from behind; past there a copy of it stands just out of that glass (build()).
## Baked with the shells (tools/bake_shells.gd) for the detailed mesh file, `src`, `size` bytes long (a few milliseconds).
static func _chmsl_lift(brake: ArrayMesh, kit_lq: Dictionary, src := "", size := -1) -> float:
	if src != "":
		var b := _baked_entry(src + "|lift", size)
		if not b.is_empty():
			return b.lift
	var lift := _chmsl_lift_now(brake, kit_lq)
	if bake_mode and src != "":
		baked_now[src + "|lift"] = {"size": size, "lift": lift}
	return lift


static func _chmsl_lift_now(brake: ArrayMesh, kit_lq: Dictionary) -> float:
	var box := brake.get_aabb()
	var pts := PackedVector3Array()   # (the lamp and the copy of its lens over it: two dozen of their corners at most)
	for sa: Array in pristine(brake):
		var V: PackedVector3Array = sa[1][Mesh.ARRAY_VERTEX]
		for i in range(0, V.size(), maxi(1, V.size() / 12)):
			pts.append(V[i])
	var surfs: Array = pristine(kit_lq.body)
	var names: Array = kit_lq.surfaces
	var near := box.grow(0.15)
	var tris := PackedVector3Array()   # (the glass round it, behind it)
	for s in surfs.size():
		if String(names[s]) != "glass":
			continue
		var a: Array = surfs[s][1]
		var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			var pa := P[I[t]]
			var pb := P[I[t + 1]]
			var pc := P[I[t + 2]]
			if maxf(pa.z, maxf(pb.z, pc.z)) >= box.position.z and AABB(pa, Vector3.ZERO).expand(pb).expand(pc).intersects(near):
				tris.append_array([pa, pb, pc])
	if tris.is_empty():
		return 0.0
	# (looked at from behind as a driver sees it: straight on and from a rear three-quarter, level and from a little above;
	# the light body's glass is rough, so it is moved back till none of it is between the lamp and the eye)
	var dirs: Array = []
	for yaw in [150.0, 180.0, 210.0]:
		for pitch in [0.0, 8.0, 16.0]:
			dirs.append(Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), -cos(deg_to_rad(yaw)) * cos(deg_to_rad(pitch))))
	var lift := 0.0
	for _it in 6:
		var more := 0.0
		for p in pts:
			var o := p + Vector3(0, 0, lift)
			for d: Vector3 in dirs:
				for t in range(0, tris.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(o, d, tris[t], tris[t + 1], tris[t + 2])
					if hit != null:
						more = maxf(more, (hit as Vector3).z - o.z)
		if more <= 0.0:
			break
		lift += more + 0.003
	return lift


## Whether the third brake light (box: its lamp) stands inside the car, behind the glass: some of the glass is right behind
## it (as the car is seen from behind), as most cars' do; a van's stands on its roof, out in the open.
static func _behind_glass(surfs: Array, box: AABB) -> bool:
	var c := box.get_center()
	for sf in surfs:
		if String(sf[0]).get_slice("~", 0) != "glass":
			continue
		for v: Vector3 in sf[1]:
			if absf(v.x - c.x) < 0.15 and absf(v.y - c.y) < 0.12 and v.z > box.end.z:
				return true
	return false


## The indicators of a model, left and right (`surfs`: its surfaces, [full name, P, N, idx]; `ln`: its length): copies laid
## just over its amber lenses (and amber parking lamps), each side's lit together. An end of the car with no amber lens
## flashes the outer third of its own lamps instead (the white lamps at the front, the tail lamps at the back: the US way),
## counting only what is near that end (not a spotlight on a pillar, nor a light strip along the sills).
static func _signals(surfs: Array, ln: float, sig_l: SurfaceTool, sig_r: SurfaceTool) -> void:
	var amber_end := [false, false]   # (front, back)
	var lamps: Array = [[], []]       # (the lamps near each end: [P, N, idx, first index of the triangle, centre])
	for sf in surfs:
		var full: String = sf[0]
		var kind := full.get_slice("~", 0)
		var P: PackedVector3Array = sf[1]
		var N: PackedVector3Array = sf[2]
		var idx: PackedInt32Array = sf[3]
		var lit_col := Color("#" + full.get_slice("~", 1)) if full != kind else Color.WHITE
		var amber := full.begins_with(AMBER_LENS) or (kind == "headlens" and full != kind and lit_col.s > 0.4)
		var white := (kind == "head" or kind == "headlens") and lit_col.s < 0.3
		if not (amber or white or kind == "tail"):
			continue
		for t in range(0, idx.size(), 3):
			var c := (P[idx[t]] + P[idx[t + 1]] + P[idx[t + 2]]) / 3.0
			if amber:
				_signal_tri(sig_l if c.x < 0.0 else sig_r, P, N, idx, t)
				if c.z < -ln + 0.8:
					amber_end[0] = true
				elif c.z > -0.8:
					amber_end[1] = true   # (a side repeater says nothing of either end)
			elif white and c.z < -ln + 0.6:
				lamps[0].append([P, N, idx, t, c])
			elif kind == "tail" and c.z > -0.6:
				lamps[1].append([P, N, idx, t, c])
	for end in 2:
		if amber_end[end]:
			continue
		var lo := [INF, INF]
		var hi := [0.0, 0.0]
		for e in lamps[end]:
			var c: Vector3 = e[4]
			var sd := 0 if c.x < 0.0 else 1
			lo[sd] = minf(lo[sd], absf(c.x))
			hi[sd] = maxf(hi[sd], absf(c.x))
		for e in lamps[end]:
			var c: Vector3 = e[4]
			var sd := 0 if c.x < 0.0 else 1
			if absf(c.x) >= hi[sd] - (hi[sd] - lo[sd]) / 3.0:
				_signal_tri(sig_l if sd == 0 else sig_r, e[0], e[1], e[2], e[3])


## The lorry's indicators, for _signals: the amber lamps on the corners of its cab and the rear ones laid in with its lamp
## clusters (_truck_hardware); the patches of its mesh that these replace (its plain tail boxes, the ragged lamps at the
## front) flash nothing.
static func _truck_signal_surfs(surfs: Array) -> Array:
	var out: Array = []
	for sf in surfs:
		var kind := (sf[0] as String).get_slice("~", 0)
		if not kind in ["tail", "head", "headlens"]:
			out.append(sf)
	for part in ["front_amber", "headlens"]:
		var hw := _truck_hardware(part)
		var hP: PackedVector3Array = hw[Mesh.ARRAY_VERTEX]
		out.append([AMBER_SURFACE, hP, hw[Mesh.ARRAY_NORMAL],
			hw[Mesh.ARRAY_INDEX] if hw[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(hP.size()))])
	return out


## The indicators' light: amber, as bright as keeps it amber (not lemon), over a dark lamp (a lit albedo would add the
## sun to it), fading out with distance as lamp() does.
static func _signal_mat() -> StandardMaterial3D:
	var key := "signal"
	if not _mats.has(key):
		var m := lamp(SIGNAL_AMBER, 1.0).duplicate() as StandardMaterial3D
		m.albedo_color = Color("#3a1800")
		m.emission_energy_multiplier = 1.3
		_mats[key] = m
	return _mats[key]


static func _signal_tri(st: SurfaceTool, P: PackedVector3Array, N: PackedVector3Array, idx: PackedInt32Array, t: int) -> void:
	var na := N[idx[t]]
	var nb := N[idx[t + 1]]
	var nc := N[idx[t + 2]]
	_tri(st, P[idx[t]] + na * 0.003, P[idx[t + 1]] + nb * 0.003, P[idx[t + 2]] + nc * 0.003, na, nb, nc)
## Where a model's tail lamps are, for their far-away stand-ins (_lamp_quads): the corners of the lamp faces that look
## back, gathered into 1 cm strips across the car, each side on its own ([lowest, highest, rearmost] of each strip).
const LAMP_BINS := 160
const LAMP_TAIL := 0      # (what lamp a far quad is: _lamp_quads)
const LAMP_BRAKE := 1
const LAMP_MARKER := 2
const LAMP_WRAPPED := 3
const LAMP_WRAP := 0.025   # how far forward of a lamp's rear plane its back still reaches (more: it wraps round the corner)


static func _lamp_bin(bins: Array, P: PackedVector3Array, N: PackedVector3Array, idx: PackedInt32Array) -> void:
	for t in range(0, idx.size(), 3):
		if (N[idx[t]] + N[idx[t + 1]] + N[idx[t + 2]]).z < 1.5:
			continue   # (only what faces back, half-way at least: a side marker's faces turn back a little, and are not the lamp)
		var lo := INF
		var hi := -INF
		var y0 := INF
		var y1 := -INF
		var z0 := INF
		for k in 3:
			var p := P[idx[t + k]]
			if p.y < 0.5:
				continue   # (a lamp low in the bumper is not what is seen from afar)
			_lamp_put(bins, p.x, p.y, p.y, p.z)
			lo = minf(lo, p.x)
			hi = maxf(hi, p.x)
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
			z0 = minf(z0, p.z)
		# (and the strips between its corners: a big face, a lorry's lamp strip, has no corner of its own in them; taken as
		# far forward as the face goes, so a face that wraps round a corner does not hold its strips at the rear plane)
		var x := lo + 0.01
		while x < hi:
			_lamp_put(bins, x, y0, y1, z0)
			x += 0.01


static func _lamp_put(bins: Array, x: float, ya: float, yb: float, z: float) -> void:
	var i := (0 if x < 0.0 else LAMP_BINS) + clampi(int(absf(x) * 100.0), 0, LAMP_BINS - 1)
	var e: Variant = bins[i]
	bins[i] = Vector3(minf(e.x, ya), maxf(e.y, yb), maxf(e.z, z)) if e != null else Vector3(ya, yb, z)


## The triangles of a body round its tail's corners (within 60 cm of the back, and reaching more than 30 cm out from the
## middle: a lamp's wrapped part starts further out than that), for _body_half_width: three corners each. (Taken only for
## a model whose lamps wrap round the corner, _lamp_quads: it adds to the car's first build, which is a hitch.)
static func _tail_tris(mesh: ArrayMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for sa: Array in pristine(mesh):
		var arrays: Array = sa[1]
		var P: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
		for t in range(0, idx.size() - 2, 3):
			var a := P[idx[t]]
			var b := P[idx[t + 1]]
			var c := P[idx[t + 2]]
			if maxf(a.z, maxf(b.z, c.z)) > -0.6 and maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) > 0.3:
				out.append_array([a, b, c])
	return out


## How far out (towards side `sx`) a body (_tail_tris) reaches between heights y0 and y1, no further forward than z.
static func _body_half_width(tris: PackedVector3Array, sx: float, y0: float, y1: float, z: float) -> float:
	var best := 0.0
	for t in range(0, tris.size(), 3):
		var ta := tris[t]
		var tb := tris[t + 1]
		var tc := tris[t + 2]
		# (what lies wholly above or below the slab, in front of it, or no further out than the best yet, cannot be it)
		if maxf(ta.x * sx, maxf(tb.x * sx, tc.x * sx)) <= best or minf(ta.y, minf(tb.y, tc.y)) > y1 \
				or maxf(ta.y, maxf(tb.y, tc.y)) < y0 or maxf(ta.z, maxf(tb.z, tc.z)) < z:
			continue
		var poly: Array = [ta, tb, tc]
		for pl in [[Vector3.UP, y0], [Vector3.DOWN, -y1], [Vector3.BACK, z]]:   # (clipped to the slab)
			var n: Vector3 = pl[0]
			var d: float = pl[1]
			var cut: Array = []
			for i in poly.size():
				var p: Vector3 = poly[i]
				var q: Vector3 = poly[(i + 1) % poly.size()]
				var dp := p.dot(n) - d
				var dq := q.dot(n) - d
				if dp >= 0.0:
					cut.append(p)
				if (dp >= 0.0) != (dq >= 0.0):
					cut.append(p + (q - p) * (dp / (dp - dq)))
			poly = cut
			if poly.is_empty():
				break
		for p: Vector3 in poly:
			best = maxf(best, p.x * sx)
	return best


## The tail lamps far away: a quad for each lamp (a run of strips with no gap of 8 cm in it), one for the third brake
## light (`chmsl`, lit only while braking) and one for each marker lamp (`markers`, their boxes: a lorry's clearance
## markers, lit with the tail lamps and no brighter braking), drawn by shaders/car_lamp_far.gdshader (and their glow,
## car_lamp_halo). Every vertex of a quad is at its centre; the shader spreads them out. Its colour says what lamp it is:
## alpha 1 the third brake light, green 0 a marker, blue 0 the part of a lamp that wraps round the tail's corner (no glow
## of its own: its lamp's quad glows), whose normal says which way it faces.
## `light`: the light body, which a lamp's wrapped part is kept inside (its triangles round the tail, _tail_tris, taken
## only if a lamp wraps).
static func _lamp_quads(bins: Array, chmsl: AABB, markers: Array = [], light: ArrayMesh = null, vis := PackedFloat32Array()) -> ArrayMesh:
	# [centre, half size, LAMP_TAIL / LAMP_BRAKE / LAMP_MARKER / LAMP_WRAPPED, normal] (and for a wrapped part, the height
	# of its middle and its half height at its inner and outer ends: [inner y, inner h, outer y, outer h, which side])
	var quads: Array = []
	var body := PackedVector3Array()
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var first := -1
		var last := -1
		var box := Vector3.ZERO
		for k in LAMP_BINS + 8:
			var e: Variant = bins[side * LAMP_BINS + k] if k < LAMP_BINS else null
			if e != null:
				if first < 0:
					first = k
					box = e
				box = Vector3(minf(box.x, e.x), maxf(box.y, e.y), maxf(box.z, e.z))
				last = k
			elif first >= 0 and k - last >= 8:
				# (only what of the lamp faces back from its rear plane: the part of a lamp that wraps round the tail's
				# corner turns forward, and taken in, it made the quad wider than the lamp's back, standing out past the
				# body's side in the air)
				var kept := Vector3(INF, -INF, box.z)
				var k0 := -1
				var k1 := -1
				for kb in range(first, last + 1):
					var eb: Variant = bins[side * LAMP_BINS + kb]
					if eb != null and float(eb.z) >= box.z - LAMP_WRAP:
						kept = Vector3(minf(kept.x, eb.x), maxf(kept.y, eb.y), box.z)
						k0 = kb if k0 < 0 else k0
						k1 = kb
				var x0 := k0 / 100.0
				var x1 := (k1 + 1) / 100.0
				# (no taller than a lamp is: 32 cm, the van's tall ones; and only as tall as what is seen of the lamps, `vis`, where
				# the bodywork hides some of them: _buried_lamps)
				var ym := (kept.x + kept.y) / 2.0
				var hy := clampf((kept.y - kept.x) / 2.0 * (vis[side] if vis.size() == 2 else 1.0), 0.02, 0.16)
				quads.append([Vector3(sx * (x0 + x1) / 2.0, ym, box.z + 0.004),
					Vector2(maxf((x1 - x0) / 2.0, 0.02), hy), LAMP_TAIL, Vector3.BACK])
				# the part of it that wraps round the corner: a quad of its own, slanting forward from the end of that one to
				# the lamp's outer end, so the bar runs its full length from behind and round the near corner (where the light
				# body's own strip of it is thinner than a pixel); its end is kept inside the light body at that depth, so it
				# does not stand out past the body's side seen from the other corner
				var wrap := Vector3(INF, -INF, INF)   # (its lowest, highest and most forward strip)
				for kb in range(k1 + 1, last + 1):
					var eb: Variant = bins[side * LAMP_BINS + kb]
					if eb != null:
						wrap = Vector3(minf(wrap.x, eb.x), maxf(wrap.y, eb.y), minf(wrap.z, eb.z))
				if k1 >= 0 and wrap.z < INF and light != null and body.is_empty():
					body = _tail_tris(light)
				if k1 >= 0 and wrap.z < INF and not body.is_empty():
					var xw := minf((last + 1) / 100.0, _body_half_width(body, sx, wrap.x - 0.01, wrap.y + 0.01, wrap.z))
					# (it tapers from its lamp's quad, which it starts just inside of, so no seam shows between them as they
					# grow in, to the lamp's own height at its outer end; and that end is kept inside the body at its top and
					# its bottom as well, where the corner rounds over: the widest of the body across the lamp's height let
					# its top corner stand out past the silhouette)
					var yo := Vector2(wrap.x, wrap.y)
					for it in 2:
						var ke := clampi(ceili(xw * 100.0 - 0.001) - 1, k1 + 1, last)
						yo = Vector2(INF, -INF)
						for kb in range(ke, k1, -1):
							var eb: Variant = bins[side * LAMP_BINS + kb]
							if eb != null:
								yo = Vector2(minf(yo.x, eb.x), maxf(yo.y, eb.y))
								if kb <= ke - 1:
									break   # (the two strips inside the end, or the nearest one with the lamp in it)
						if yo.x == INF:
							yo = Vector2(wrap.x, wrap.y)
						var hc := maxf((yo.y - yo.x) / 2.0, 0.006)
						var yc := (yo.x + yo.y) / 2.0
						yo = Vector2(yc - hc, yc + hc)
						xw = minf(xw, minf(_body_half_width(body, sx, yo.y - 0.004, yo.y, wrap.z), _body_half_width(body, sx, yo.x, yo.x + 0.004, wrap.z)))
					if xw >= x1 and Vector2(xw - x1, box.z - wrap.z).length() > 0.01:   # (it may run on mostly forward, along the flank)
						var a := Vector3(sx * (x1 - 0.015), 0.0, box.z + 0.004)
						var b := Vector3(sx * xw, 0.0, wrap.z + 0.004)
						quads.append([(a + b) / 2.0 + Vector3(0, ym, 0), Vector2(a.distance_to(b) / 2.0, hy), LAMP_WRAPPED,
							Vector3(sx * (a.z - b.z), 0.0, xw - (x1 - 0.015)).normalized(), [ym, hy, (yo.x + yo.y) / 2.0, (yo.y - yo.x) / 2.0, sx]])
				first = -1
	if chmsl.size != Vector3.ZERO:
		var c := chmsl.get_center()
		quads.append([Vector3(c.x, c.y, chmsl.end.z + 0.004), Vector2(maxf(chmsl.size.x / 2.0, 0.02), maxf(chmsl.size.y / 2.0, 0.02)), LAMP_BRAKE,
			Vector3.BACK])
	for mb: AABB in markers:
		var c := mb.get_center()
		quads.append([Vector3(c.x, c.y, mb.end.z + 0.004), Vector2(maxf(mb.size.x / 2.0, 0.02), maxf(mb.size.y / 2.0, 0.02)), LAMP_MARKER,
			Vector3.BACK])
	var V := PackedVector3Array()
	var NN := PackedVector3Array()
	var UV := PackedVector2Array()
	var UV2 := PackedVector2Array()
	var CC := PackedColorArray()
	var bb := AABB()
	for q in quads:
		# (seen from behind, as a lamp is: clockwise)
		for cr in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			if q.size() > 4:   # (a wrapped part: each end at its own height, the outer end the one out towards its side)
				var o := 2 if cr.x * float(q[4][4]) > 0.0 else 0
				V.append(Vector3(q[0].x, q[4][o], q[0].z))
				UV2.append(Vector2(q[1].x, q[4][o + 1]))
			else:
				V.append(q[0])
				UV2.append(q[1])
			NN.append(q[3])
			UV.append(cr)
			CC.append(Color(1, 0.0 if q[2] == LAMP_MARKER else 1.0, 0.0 if q[2] == LAMP_WRAPPED else 1.0, 1.0 if q[2] == LAMP_BRAKE else 0.0))
		bb = bb.merge(AABB(q[0], Vector3.ZERO)) if bb.size != Vector3.ZERO else AABB(q[0], Vector3.ZERO).grow(0.01)
	var m := ArrayMesh.new()
	if V.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = NN
	arr[Mesh.ARRAY_TEX_UV] = UV
	arr[Mesh.ARRAY_TEX_UV2] = UV2
	arr[Mesh.ARRAY_COLOR] = CC
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = bb.grow(0.6)   # (the shader spreads the quads out: a lamp can be half a metre across on screen)
	return m


static func _mesh_kit(id: String, pr: Dictionary, sh: Dictionary, style: Dictionary, lq := false) -> Dictionary:
	var f := FileAccess.open(pr.mesh_lq if lq and pr.has("mesh_lq") else pr.mesh, FileAccess.READ)
	var body := ArrayMesh.new()
	var names: Array = []       # each surface's kind (paint, glass, gloss, ...): what the game makes of it
	var mat_names: Array = []   # ...and its full name, which may carry the model's own material (see material_of)
	var kit := {}
	var sig_l := _new_st()
	var sig_r := _new_st()
	if f == null or f.get_buffer(4).get_string_from_ascii() != "CPE2":
		push_error("car mesh missing: %s" % pr.mesh)
		return {}
	var mesh_path: String = pr.mesh_lq if lq and pr.has("mesh_lq") else pr.mesh
	var mesh_size := f.get_length()
	var surfs := _read_surfs(f)   # [full name, P, N, idx], read first: the tail lamps' lens is sorted by where the third brake light is
	var brake_box := AABB()
	var has_brake := false
	for sf: Array in surfs:
		if String(sf[0]).get_slice("~", 0) == "brake":
			for v: Vector3 in sf[1]:
				brake_box = brake_box.expand(v) if has_brake else AABB(v, Vector3.ZERO)
				has_brake = true
	if pr.get("truck", false) and not lq:
		_truck_slivers(surfs)
	if not lq:
		_signals(_truck_signal_surfs(surfs) if pr.get("truck", false) else surfs, float(sh.l), sig_l, sig_r)
	var lamp_bins: Array = []   # (where the tail lamps are, for their far-away stand-ins: _lamp_bin)
	lamp_bins.resize(LAMP_BINS * 2)
	var lens_arr: Array = []    # (the lit part of the lens: the last surface of the tails, after the lamps themselves)
	var brake_hood: SurfaceTool = null
	var hood_in := false
	var buried: Dictionary = {} if lq or pr.get("truck", false) else _buried_lamps(surfs, mesh_path, mesh_size)
	var occ: Dictionary = _light_occluders(pr, surfs) if lq and pr.has("mesh_lq") and not pr.get("truck", false) else {}
	for sf in surfs:
		var full: String = sf[0]
		var sname := full.get_slice("~", 0)   # ("gloss~0b0c0e~0.00~0.42": a gloss part, drawn in the model's own material)
		var P: PackedVector3Array = sf[1]
		var N: PackedVector3Array = sf[2]
		var idx: PackedInt32Array = sf[3]
		if occ.has(full):   # (the detailed bodywork that hides some of the tail lamps: _buried_lamps)
			var oP: PackedVector3Array = occ[full][0]
			for i in oP.size():
				idx.append(P.size() + i)
			P.append_array(oP)
			N.append_array(occ[full][1])
		var nv := P.size()
		var C := PackedColorArray()
		C.resize(nv)
		C.fill(Color.WHITE)
		if sname != "glass" and sname != "glass_solid":
			# what faces the road is in the shade of the car: the paint shader takes the vertex colour as occlusion (of the
			# sky's light and its reflection; its alpha under 0.75 says so), so the underside of a wing, a mirror, a sill
			# or a bumper's roll-under is not lit like the top
			# (the floor pan, the lowest 15 cm of the gloss black, which showed the sky as a light lip under the sills and
			# bumpers, takes next to none of it)
			var is_pan := full.begins_with(FLOOR_PAN)
			var pan := INF
			if is_pan:
				for v in P:
					pan = minf(pan, v.y)
			for vi in nv:
				var k := 1.0 - 0.75 * smoothstep(0.2, 0.8, -N[vi].y)
				if is_pan:
					k *= lerpf(0.05, 1.0, smoothstep(pan + 0.08, pan + 0.15, P[vi].y))
				C[vi] = Color(k, k, k, 0.5)
		if lq and full.begins_with(TAIL_LENS):
			_lens_dark(C, P, idx, id, brake_box if has_brake else AABB())
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = P
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_INDEX] = idx
		if pr.get("truck", false):
			# the lorry's hardware, laid into its own surfaces (no draw call of its own): see _truck_hardware
			if sname == "tail":
				continue   # (its two plain boxes: the lamp clusters take their place, _truck_lamps)
			if sname == "cargo":
				kit["cargo_box"] = AABB(_aabb_lo(P), _aabb_lo(P, true) - _aabb_lo(P))
			if sname == "plate":
				# (its front plate is a ragged patch on the curve of the cab: a flat plate in its place, on the cab's face)
				var lo := _aabb_lo(P)
				var hi := _aabb_lo(P, true)
				var pst := _new_st()
				_box(pst, Vector3(0, (lo.y + hi.y) / 2.0, lo.z - 0.004), Vector3(0.52, 0.11, 0.024))
				pst.set_color(PLATE_RIM_INK)   # (and a dark holder behind it, a little bigger, over the ragged edge of the patch)
				_box(pst, Vector3(0, (lo.y + hi.y) / 2.0, lo.z), Vector3(0.62, 0.16, 0.02))
				pst.index()
				var pa := pst.commit_to_arrays()
				for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
					arr[k] = pa[k]
				P = arr[Mesh.ARRAY_VERTEX]
				N = arr[Mesh.ARRAY_NORMAL]
				idx = arr[Mesh.ARRAY_INDEX]
			if sname == "head" or sname == "headlens":
				# (its front lamps are ragged patches in the corners of the cab: clean lamps in their place, in housings that
				# cover the patches, _truck_hardware; its amber ones, lit at dusk, are a surface of their own, after these)
				arr[Mesh.ARRAY_VERTEX] = PackedVector3Array()
				arr[Mesh.ARRAY_NORMAL] = PackedVector3Array()
				arr[Mesh.ARRAY_COLOR] = PackedColorArray()
				arr[Mesh.ARRAY_INDEX] = PackedInt32Array()
				if sname == "head":
					_append_arrays(arr, _truck_hardware("front_head"))
					full = TRUCK_HEAD_SURFACE
			var hw := _truck_hardware(sname)
			if not hw.is_empty():
				_append_arrays(arr, hw)
			if sname == "dark" or sname == "gloss":
				_append_arrays(arr, _truck_gaskets(surfs, lq, mesh_path, mesh_size)[sname])
			if sname == "chrome" and lq:
				_append_arrays(arr, _truck_hardware("mirror_far"))
			P = arr[Mesh.ARRAY_VERTEX]
			N = arr[Mesh.ARRAY_NORMAL]
			idx = arr[Mesh.ARRAY_INDEX]
			if sname == "headlens":
				full = AMBER_SURFACE   # (the rear indicators laid in with it are amber: _truck_signal_surfs)
		if sname == "tail":
			if not lq:
				_lamp_bin(lamp_bins, P, N, idx)
			var uv := PackedVector2Array()
			uv.resize(nv)
			uv.fill(BodyBuilder.LED_UV)
			arr[Mesh.ARRAY_TEX_UV] = uv
			var tm: ArrayMesh = kit.get("tails", ArrayMesh.new())   # (every tail lamp surface in it, all lit as one)
			tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_keep_arrays(tm, Mesh.PRIMITIVE_TRIANGLES, arr)
			kit["tails"] = tm
			continue
		if sname == "brake":   # a lamp lit only while braking (the third brake light): shown by set_brake
			var bm: ArrayMesh = kit.get("brake", ArrayMesh.new())
			bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_keep_arrays(bm, Mesh.PRIMITIVE_TRIANGLES, arr)
			kit["brake"] = bm
			continue
		if full.begins_with(TAIL_LENS) and not lq:
			# the tail lamps' red lens: what is of the lamps goes with them (lit with them, and brighter when braking); the
			# third brake light's housing stays on the body, unlit, with a copy just over it lit while braking (inside the
			# rear window the copy stands for it unlit too, drawn after the glass: kit.brake_off); reflectors low on a
			# bumper stay on the body
			var lit_i := PackedInt32Array()
			var keep_i := PackedInt32Array()
			var hood := _new_st()
			var n_hood := 0
			var chmsl := brake_box.grow(0.1)
			var name_box := _name_box(id).grow(0.005)
			var chmsl_in := has_brake and _behind_glass(surfs, brake_box)   # (its housing then goes with the lit copy: below)
			for t in range(0, idx.size(), 3):
				var pa := P[idx[t]]
				var pb := P[idx[t + 1]]
				var pc := P[idx[t + 2]]
				var ct := (pa + pb + pc) / 3.0
				var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
				if name_box.has_area() and (name_box.has_point(Vector2(pa.x, pa.y)) or name_box.has_point(Vector2(pb.x, pb.y))
						or name_box.has_point(Vector2(pc.x, pc.y))):
					keep_i.append_array(tri)   # (behind the car's name, which lies on the lens: the lamp bar's dark middle)
				elif has_brake and chmsl.has_point(ct):
					if not chmsl_in:
						keep_i.append_array(tri)
					_tri(hood, pa + N[idx[t]] * 0.0015, pb + N[idx[t + 1]] * 0.0015, pc + N[idx[t + 2]] * 0.0015, N[idx[t]], N[idx[t + 1]], N[idx[t + 2]])
					n_hood += 1
				elif ct.y < 0.5:
					keep_i.append_array(tri)
				else:
					lit_i.append_array(tri)
			if not lit_i.is_empty():
				_lamp_bin(lamp_bins, P, N, lit_i)
				lens_arr = arr.duplicate()
				lens_arr[Mesh.ARRAY_INDEX] = lit_i
			if n_hood > 0:
				brake_hood = hood
				hood_in = chmsl_in
			if keep_i.is_empty():
				continue
			arr[Mesh.ARRAY_INDEX] = keep_i
		if full == LINE_SURFACE or full.begins_with(LINE_SURFACE + "~"):
			if not lq and line_row(mesh_path) >= 0:
				continue   # (the shut lines: the paint shader draws them, crisply)
		if sname == "headlens":
			sname = "head"
		var chin: Array = []
		if sname == "plate":
			var fit := _plate_fit(arr, float(sh.l))
			chin = fit.chin
			for e in ["front", "rear"]:
				if not (fit[e] as Dictionary).is_empty() and not kit.has(e + "_plate"):
					kit[e + "_plate"] = fit[e]
					if not lq:   # (beyond the light body's distance the frame is narrower than a pixel)
						_plate_frame(arr, fit[e], -1.0 if e == "front" else 1.0)
			if full == sname:
				full = PLATE_SURFACE   # (a plain plate: in a plate's own material, which takes the frame's colour)
			# the number plates: the one at the back is lit at night by its lamp (_plate_lamp), so it is a surface of its own
			# (its frame with it; read from arr, which _plate_fit and _plate_frame have changed)
			var pP: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var pI: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var front_i := PackedInt32Array()
			var back_i := PackedInt32Array()
			for t in range(0, pI.size(), 3):
				var cz := (pP[pI[t]].z + pP[pI[t + 1]].z + pP[pI[t + 2]].z) / 3.0
				(back_i if cz > -float(sh.l) * 0.5 else front_i).append_array(PackedInt32Array([pI[t], pI[t + 1], pI[t + 2]]))
			if not back_i.is_empty():
				var ba := arr.duplicate()
				ba[Mesh.ARRAY_INDEX] = back_i
				body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ba)
				_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, ba)
				names.append(sname)
				mat_names.append(full)
				kit["plate_lamp"] = body.get_surface_count() - 1
			arr[Mesh.ARRAY_INDEX] = front_i
		if not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, arr)
			names.append(sname)
			mat_names.append(full)
		if not chin.is_empty():   # (the pale patch some models wrap under the chin: dark, as the undertray it is)
			body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, chin)
			_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, chin)
			names.append("under")
			mat_names.append(CHIN_SURFACE)
	if pr.get("truck", false):
		var ta := _truck_lamps(kit, body, names, mat_names, lq)
		if not lq:   # (its mirrors' glass, in the cars' mirror glass, and the amber lamps on its cab's corners: surfaces of their own)
			for part in [["mirror", "chrome", MIRROR_SURFACE], ["front_amber", "head", TRUCK_PARK_SURFACE]]:
				var ma := (_truck_hardware(part[0]) as Array).duplicate()
				ma[Mesh.ARRAY_INDEX] = PackedInt32Array(range((ma[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
				body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ma)
				_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, ma)
				names.append(part[1])
				mat_names.append(part[2])
		if not lq:   # (its lamp clusters' lit strips, for the far-away stand-ins as any car's)
			var tP: PackedVector3Array = ta[Mesh.ARRAY_VERTEX]
			_lamp_bin(lamp_bins, tP, ta[Mesh.ARRAY_NORMAL], PackedInt32Array(range(tP.size())))
	if not lens_arr.is_empty():
		var tm: ArrayMesh = kit.get("tails", ArrayMesh.new())
		tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lens_arr)
		_keep_arrays(tm, Mesh.PRIMITIVE_TRIANGLES, lens_arr)
		kit["tails"] = tm
		kit["tail_lens"] = tm.get_surface_count() - 1
	if brake_hood and kit.has("brake"):
		var bm: ArrayMesh = kit.brake
		var ha := brake_hood.commit_to_arrays()
		bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ha)
		_keep_arrays(bm, Mesh.PRIMITIVE_TRIANGLES, ha)
		if hood_in:   # (inside the rear window: the housing, unlit, is the copy too, drawn after the glass: build())
			var hm := ArrayMesh.new()
			hm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ha)
			kit["brake_off"] = hm
	if not lq:   # (the far lamps are drawn with the light body: what of them wraps round a corner is kept inside it)
		var light: ArrayMesh = _kit(id, style, true).body if pr.has("mesh_lq") else body
		var chmsl_far := brake_box if has_brake else AABB()
		if kit.has("brake") and pr.has("mesh_lq"):   # (a third brake light the light body's glass covers stands out of it there)
			var lift := _chmsl_lift(kit.brake, _kit(id, style, true), mesh_path, mesh_size)
			if lift > 0.0:
				kit["brake_lift"] = lift
				chmsl_far.position.z += lift
		kit["tail_far"] = _lamp_quads(lamp_bins, chmsl_far, kit.get("tail_markers", []), light, buried.get("vis", PackedFloat32Array()))
	# number plate on the tail
	var bbm := BodyBuilder.new(id, pr, sh, style)
	var plate_y: float = pr.get("plate_y", bbm.floor_y + 0.29)
	var plate := _new_st()
	var plate_z0: float = pr.get("plate_z", 0.0)   # (where the tail is behind the plate: a body whose bumper stands further back says so)
	var plate_face := plate_z0 + 0.014
	if pr.has("plate_z"):
		plate_face = plate_z0   # (the model has a plate of its own, and that is the plate: the characters go on it)
	else:
		_box(plate, Vector3(0, plate_y, plate_z0 + 0.006), Vector3(0.52, 0.12, 0.016))
		var plate_arrays := plate.commit_to_arrays()
		kit["rear_plate"] = {"x": 0.0, "y": plate_y, "z": plate_face, "w": 0.52, "h": 0.12}
		if not lq:
			_plate_frame(plate_arrays, kit.rear_plate, 1.0)
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plate_arrays)
		_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, plate_arrays)
		names.append("plate")
		mat_names.append(PLATE_SURFACE)
		if not kit.has("plate_lamp"):
			kit["plate_lamp"] = body.get_surface_count() - 1   # (it is the rear plate: lit at night by its lamp, as any car's)
	var tyre: Array = pr.tyre
	var wheels: Array = []
	var axle_ds: Array = [pr.wheel[1], pr.wheel[2]]
	axle_ds.append_array(pr.get("extra_axles", []))
	for k in axle_ds.size():
		var ax: float = axle_ds[k]
		# flush with the (flared) body side unless the model says where
		var x: float = float(pr.wheel_x[mini(k, 1)]) if pr.has("wheel_x") else bbm.hw(ax) - float(tyre[mini(k, 1)]) / 2.0 - 0.012
		wheels.append([-x, -ax, tyre[mini(k, 1)]])
		wheels.append([x, -ax, tyre[mini(k, 1)]])
	if not lq:
		kit["line_row"] = line_row(mesh_path)
	kit.merge({"sig_l": _commit_kept(sig_l), "sig_r": _commit_kept(sig_r), "wheels": wheels, "rim_frac": pr.get("rim_frac", 0.66),
		"r": pr.wheel[0], "ww": tyre[0], "plate_y": plate_y, "plate_z": plate_face + 0.006, "body": body, "surfaces": names, "mat_names": mat_names, "lod_near": float(pr.get("lod_near", 22.0))})
	if pr.get("truck", false):
		kit["truck"] = true
	if not kit.has("tails"):
		kit["tails"] = ArrayMesh.new()
	if pr.has("parts") and not lq:
		kit["parts"] = _parts(String(pr.parts))
	if (kit.get("parts", {}) as Dictionary).has("cabin"):
		kit["cabin"] = kit.parts.cabin   # (the model's own interior)
		_shell_of_file(mesh_path, mesh_size, body, names, sh)   # (the driver's view is still fitted inside the body: see _shell)
	elif not pr.get("no_cabin", false):
		# the simple seats and dash seen through the glass, kept inside the real body
		var cab := bbm.cabin_mesh()
		var shell := _shell_of_file(mesh_path, mesh_size, body, names, sh)
		kit["cabin"] = _clamp_mesh(cab, shell)
	return kit


## Details every car has: bonnet and boot shut lines, fuel filler, roof rails,
## fog lights and the number-plate light.
static func _details(id: String, pr: Dictionary, stations: Array, w: float, l: float, sill: float,
		dark: SurfaceTool, paint_st: SurfaceTool, chrome: SurfaceTool, head: SurfaceTool, bb: BodyBuilder = null) -> void:
	var g: Array = pr.get("gh", [])
	var fz := -l - 0.012
	var front_hw: float = w / 2.0 * stations[stations.size() - 1][2]
	if bb == null:
		for s in [-1.0, 1.0]:
			_box(head, Vector3(s * front_hw * 0.72, sill + 0.1, fz + 0.012), Vector3(0.12, 0.045, 0.02))  # fog lights
		_box(head, Vector3(0, sill + 0.36, 0.03), Vector3(0.12, 0.012, 0.02))  # plate light
	if not g.is_empty():
		var lines := func(d0: float, d1: float, across: float) -> void:
			# shut lines sampled every few centimetres so they hug the curved panel
			# (straight runs between body stations dipped under it and looked dashed)
			var n_seg := maxi(4, int((d1 - d0) / 0.05))
			for k in n_seg:
				var da := lerpf(d0, d1, float(k) / n_seg)
				var db := lerpf(d0, d1, float(k + 1) / n_seg)
				for sx in [-1.0, 1.0]:
					var xa: float = sx * w / 2.0 * _station_at(stations, da, 2) * 0.78
					var xb: float = sx * w / 2.0 * _station_at(stations, db, 2) * 0.78
					var ya: float = (bb.surf_y(da, xa) + 0.004) if bb else (_station_at(stations, da, 1) + 0.006)
					var yb: float = (bb.surf_y(db, xb) + 0.004) if bb else (_station_at(stations, db, 1) + 0.006)
					_quad(dark, Vector3(xa - 0.004, ya, -da), Vector3(xa + 0.004, ya, -da), Vector3(xb + 0.004, yb, -db), Vector3(xb - 0.004, yb, -db), Vector3.UP)
			var hw: float = w / 2.0 * _station_at(stations, across, 2) * 0.78
			for k in 16:
				var xa := lerpf(-hw, hw, k / 16.0)
				var xb := lerpf(-hw, hw, (k + 1) / 16.0)
				var ya: float = (bb.surf_y(across, xa) + 0.004) if bb else (_station_at(stations, across, 1) + 0.015)
				var yb: float = (bb.surf_y(across, xb) + 0.004) if bb else (_station_at(stations, across, 1) + 0.015)
				_quad(dark, Vector3(xa, ya, -across - 0.004), Vector3(xb, yb, -across - 0.004), Vector3(xb, yb, -across + 0.004), Vector3(xa, ya, -across + 0.004), Vector3.UP)
		lines.call(g[1] + 0.06, l - 0.24, l - 0.24)   # bonnet
		if g[0] > 0.5:
			lines.call(0.14, g[0] - 0.06, 0.14)        # boot lid
		# fuel filler on the right rear quarter (BodyBuilder adds its own)
		var fd: float = pr.wheel[1] + pr.wheel[0] + 0.3
		if bb:
			fd = -10.0
		if fd > 0.0:
			var fx: float = w / 2.0 * _station_at(stations, fd, 2)
			_box(dark, Vector3(fx + 0.004, g[4] - 0.17, -fd), Vector3(0.01, 0.15, 0.15))
			_box(paint_st, Vector3(fx + 0.008, g[4] - 0.17, -fd), Vector3(0.01, 0.135, 0.135))
		if id == "suv":
			var hr: float = w / 2.0 * g[7]
			for sx in [-1.0, 1.0]:
				_box(dark, Vector3(sx * (hr - 0.08), g[5] + 0.08, -(g[2] + g[3]) / 2.0), Vector3(0.04, 0.035, g[3] - g[2] - 0.1))
				for t in 3:
					_box(dark, Vector3(sx * (hr - 0.08), g[5] + 0.035, -lerpf(g[2] + 0.1, g[3] - 0.1, t / 2.0)), Vector3(0.05, 0.07, 0.06))
	elif pr.get("van", false):
		for sx in [-1.0, 1.0]:
			_box(dark, Vector3(sx * w * 0.4, 2.33, -2.2), Vector3(0.05, 0.04, 3.6))
			for t in 4:
				_box(dark, Vector3(sx * w * 0.4, 2.28, -0.6 - t * 1.1), Vector3(0.06, 0.08, 0.08))


## Geometry for a car's styling kit: racing stripes, bonnet scoop, side
## intakes, roof spoiler, rear wiper, splitter and skirts, bonnet vents.
static func _style_extras(id: String, style: Dictionary, pr: Dictionary, stations: Array, w: float, l: float, sill: float,
		rear_top: float, front_top: float, paint_st: SurfaceTool, dark: SurfaceTool, chrome: SurfaceTool, accent: SurfaceTool, glass: SurfaceTool, bb: BodyBuilder = null) -> void:
	var g: Array = pr.get("gh", [])
	# body side x at a height (smooth bodies), or the profile width
	var side_x := func(d: float, y: float) -> float:
		return (bb.side_pn(d, y)[0] as Vector3).x if bb else w / 2.0 * _station_at(stations, d, 2)
	var top_at := func(d: float, x: float, lift: float) -> float:
		return bb.surf_y(d, x) + 0.004 if bb else _station_at(stations, d, 1) + lift
	if style.get("stripes", false):
		# twin stripes over boot and bonnet, following the crowned top surface
		for i in stations.size() - 1:
			var a: Array = stations[i]
			var b: Array = stations[i + 1]
			if not g.is_empty() and a[0] >= g[0] - 0.05 and b[0] <= g[1] + 0.05:
				continue  # the greenhouse covers this part
			for sx in [-1.0, 1.0]:
				var ya: float = top_at.call(a[0], 0.17, 0.018)
				var yb: float = top_at.call(b[0], 0.17, 0.018)
				_quad(accent, Vector3(sx * 0.07, ya, -a[0]), Vector3(sx * 0.27, ya, -a[0]),
					Vector3(sx * 0.27, yb, -b[0]), Vector3(sx * 0.07, yb, -b[0]), Vector3.UP)
		for sx in [-1.0, 1.0]:  # down the rear panel
			_box(accent, Vector3(sx * 0.17, rear_top - 0.15, 0.014), Vector3(0.2, 0.3, 0.01))
	if style.get("scoop", false) and not g.is_empty() and bb:
		# the scoop is shaped into the bonnet (BodyBuilder.hood_lift); this is its open mouth
		var d1: float = l - 0.38 - 0.33
		var y0: float = bb.surf_y(d1 + 0.04, 0.0) - 0.004
		var lift := bb.hood_lift(d1 - 0.02, 0.0)
		_quad(dark, Vector3(-0.23, y0, -d1 - 0.012), Vector3(0.23, y0, -d1 - 0.012),
			Vector3(0.23, y0 + lift, -d1 - 0.012), Vector3(-0.23, y0 + lift, -d1 - 0.012), Vector3.FORWARD)
	elif style.get("scoop", false) and not g.is_empty():
		var d: float = g[1] + 0.55
		var top := _station_at(stations, d, 1)
		_box(paint_st, Vector3(0, top + 0.04, -d), Vector3(0.62, 0.08, 0.8))
		_box(dark, Vector3(0, top + 0.05, -d - 0.405), Vector3(0.5, 0.05, 0.02))
	if style.get("dome", false) and not g.is_empty() and bb == null:  # raised power dome down the bonnet
		var d0: float = g[1] + 0.12
		var d1: float = l - 0.4
		var mid := (d0 + d1) / 2.0
		var top := _station_at(stations, mid, 1)
		_box(paint_st, Vector3(0, top + 0.022, -mid), Vector3(0.46, 0.04, d1 - d0), Basis(Vector3.RIGHT, -0.06))
	if style.get("gills", false) and not g.is_empty():  # vents behind the front wheels
		var gd: float = pr.wheel[2] - pr.wheel[0] - 0.22
		for sx in [-1.0, 1.0]:
			var hx: float = side_x.call(gd, g[4] - 0.2)
			_box(chrome, Vector3(sx * (hx + 0.006), g[4] - 0.2, -gd), Vector3(0.012, 0.08, 0.2))
			for k in 2:
				_box(dark, Vector3(sx * (hx + 0.01), g[4] - 0.22 + k * 0.035, -gd), Vector3(0.012, 0.012, 0.17))
	if style.get("crease", false) and not g.is_empty():  # shoulder line running from the front wheel to the tail light
		for sx in [-1.0, 1.0]:
			var d0 := 0.3
			var d1: float = pr.wheel[2] - pr.wheel[0] - 0.05
			var steps := 6
			for k in steps:
				var da := lerpf(d0, d1, float(k) / steps)
				var db := lerpf(d0, d1, float(k + 1) / steps)
				var ya: float = g[4] - 0.11 - 0.03 * float(k) / steps
				var yb2: float = g[4] - 0.11 - 0.03 * float(k + 1) / steps
				var xa: float = sx * (side_x.call(da, ya) + 0.004)
				var xb: float = sx * (side_x.call(db, yb2) + 0.004)
				_quad(dark, Vector3(xa, ya - 0.005, -da), Vector3(xb, yb2 - 0.005, -db), Vector3(xb, yb2 + 0.005, -db), Vector3(xa, ya + 0.005, -da), Vector3(sx, 0, 0))
	if style.get("m_bumper", false):  # deep front bumper: big outer intakes either side of the centre intake
		var fz2 := -l - 0.01
		var fhw: float = bb.hw(l) * 1.0 if bb else w / 2.0 * stations[stations.size() - 1][2]
		for sx in [-1.0, 1.0]:
			_box(dark, Vector3(sx * fhw * 0.66, sill + 0.17, fz2 + 0.02), Vector3(0.24, 0.2, 0.04))
			_box(chrome, Vector3(sx * fhw * 0.66, sill + 0.27, fz2 + 0.025), Vector3(0.24, 0.012, 0.03))
	if style.get("quad_diffuser", false):  # black rear valance framing the four exhausts
		var rhw: float = w / 2.0 * stations[0][2]
		if bb == null:  # smooth bodies already have a black valance
			_box(dark, Vector3(0, sill + 0.03, 0.025), Vector3(rhw * 1.9, 0.14, 0.04))
		for k in 4:
			_box(dark, Vector3(-0.18 + k * 0.12, sill - 0.02, -0.1), Vector3(0.025, 0.08, 0.3))
	if style.get("lip", false) and not g.is_empty():  # small boot-lid spoiler
		var lt: float = bb.top(0.1) if bb else rear_top
		_box(paint_st, Vector3(0, lt + 0.03, -0.1), Vector3(w * 0.7, 0.03, 0.1), Basis(Vector3.RIGHT, 0.18))
	if style.get("vents", false) and not g.is_empty():
		for sx in [-1.0, 1.0]:
			var d2: float = g[1] + 0.35
			for k in 4:
				var t2: float = top_at.call(d2 + k * 0.07, 0.32, 0.012)
				_box(dark, Vector3(sx * 0.32, t2 + 0.002, -d2 - k * 0.07), Vector3(0.3, 0.012, 0.035))
	if style.get("intakes", false):
		var rz: float = pr.wheel[0] + pr.wheel[1] + 0.15
		for sx in [-1.0, 1.0]:
			var hx: float = side_x.call(rz + 0.3, sill + 0.38)
			_box(dark, Vector3(sx * (hx - 0.01), sill + 0.38, -rz - 0.3), Vector3(0.04, 0.24, 0.55))
			for k in 3:
				_box(chrome, Vector3(sx * (hx + 0.005), sill + 0.3 + k * 0.08, -rz - 0.3), Vector3(0.012, 0.012, 0.52))
	if style.get("roofwing", false) and not g.is_empty():
		_box(paint_st, Vector3(0, g[5] + 0.015, -g[2] + 0.06), Vector3(w * 0.78, 0.035, 0.26), Basis(Vector3.RIGHT, -0.12))
		_box(dark, Vector3(0, g[5] - 0.02, -g[2] + 0.12), Vector3(w * 0.7, 0.03, 0.04))
	if style.get("wiper", false) and not g.is_empty():
		var base := Vector3(0, g[4] + 0.1, -g[0] - 0.04)
		var tip := Vector3(-0.42, g[4] + 0.32, -g[0] - 0.12)
		if bb:
			base = Vector3(0, bb.surf_y(g[0] + 0.05, 0.0) + 0.02, -g[0] - 0.05)
			tip = Vector3(-0.42, bb.surf_y(g[0] + 0.12, 0.42) + 0.018, -g[0] - 0.12)
		_strap(dark, base, tip, 0.02, 0.015)
	if style.get("splitter", false):
		if bb:
			# a carbon splitter following the nose, and deeper side skirts
			bb.band(dark, l, pr.wheel[2] + bb.R + 0.03, sill - 0.075, sill - 0.045, 0.075, 0.3)
			bb.side_strip(dark, pr.wheel[1] + bb.R + 0.02, pr.wheel[2] - bb.R - 0.02, sill - 0.05, sill + 0.07, 0.032)
		else:
			_box(dark, Vector3(0, sill - 0.06, -l + 0.12), Vector3(w * 0.96, 0.03, 0.3))
			var a0: float = pr.wheel[1] + pr.wheel[0] + 0.1
			var a1: float = pr.wheel[2] - pr.wheel[0] - 0.1
			for sx in [-1.0, 1.0]:
				var hx3: float = side_x.call((a0 + a1) / 2.0, sill + 0.03)
				_box(dark, Vector3(sx * (hx3 - 0.02), sill + 0.02, -(a0 + a1) / 2.0), Vector3(0.08, 0.09, a1 - a0))


## The designers' lamp materials (the names their models' surfaces carry: see material_of), for the lamps the game adds.
const TAIL_SURFACE := "tail~ff2616~0.00~0.20~0.00~0.00~ff4130~7.0~0~0"     # a tail lamp's lit strip
const LENS_SURFACE := "dark~2a0305~0.00~0.05~1.00~0.03~000000~0.0~0~0"     # ...and the red lens round it
const AMBER_SURFACE := "dark~6a3404~0.00~0.05~1.00~0.03~000000~0.0~0~0"    # an indicator's amber lens
const MIRROR_SURFACE := "chrome~a0a7ae~1.00~0.03~0.00~0.00~000000~0.0~0~0"  # a door mirror's glass


## The corner of the box round points P: the lowest (or with `high`, the highest) x, y and z.
static func _aabb_lo(P: PackedVector3Array, high := false) -> Vector3:
	var out := Vector3(-INF, -INF, -INF) if high else Vector3(INF, INF, INF)
	for p in P:
		out = out.max(p) if high else out.min(p)
	return out


## Add the triangles of `add` (arrays, indexed or not) to the arrays `arr` (changed in place).
static func _append_arrays(arr: Array, add: Array) -> void:
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
	var base := P.size()
	var aP: PackedVector3Array = add[Mesh.ARRAY_VERTEX]
	P.append_array(aP)
	N.append_array(add[Mesh.ARRAY_NORMAL])
	var aC: PackedColorArray = add[Mesh.ARRAY_COLOR] if add[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if aC.size() != aP.size():
		aC.resize(aP.size())
		aC.fill(Color.WHITE)
	C.append_array(aC)
	var aI: PackedInt32Array = add[Mesh.ARRAY_INDEX] if add[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(aP.size()))
	for k in aI:
		idx.append(base + k)
	if arr[Mesh.ARRAY_TEX_UV] != null:
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		uv.resize(P.size())
		arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = idx


## Where the lorry's rear lamp clusters are: on the ends of the under-run bar (x from its inner to its outer end), and how
## far back their lenses stand.
const TRUCK_LAMP_X := [0.665, 1.115]
const TRUCK_LAMP_Y := [0.56, 0.71]
const TRUCK_LENS_Z := 0.0255
## ...and its front lamps (its cab's face is flat to x 0.76, then turns back round the corner): the headlamps' middle (x)
## and the front of their housings (z), where the corner's face is (its middle, on the right) and how it turns (dz/dx).
const TRUCK_HEAD_X := 0.64
const TRUCK_HEAD_U := 0.063   # (each headlamp is two round units, this far either side of its middle...)
const TRUCK_HEAD_R := 0.05    # (...and this big)
const TRUCK_HEAD_Z := -10.957
const TRUCK_CORNER := Vector3(0.8975, 0.81, -10.9245)
const TRUCK_CORNER_TURN := 0.145
const TRUCK_HEAD_SURFACE := "head~fff2d8~0.00~0.20~0.00~0.00~fff1d8~2.6~0~1"       # a bulb in a silvered bowl, lit with the headlights
const TRUCK_HEAD_RING := Color(0.1, 0.1, 0.1)   # (the ring round the bulb, laid in with it: its shade by day)
const TRUCK_PARK_SURFACE := "headlens~ff9a1a~0.00~0.20~0.00~0.00~ffac3b~5.0~0~1"   # amber glass, lit with them


## The lorry's hardware for one of its surfaces (arrays, built once; [] for a surface that gets none). In "dark": the
## housings of its rear lamp clusters and of its front lamps (with the bar that splits each amber lamp in two), a bracket
## behind the number plate, and the cab's mirrors on their arms, each head with a rim standing proud round its glass. In
## "chrome": the reversing lamps and the bright rim of each headlamp's bowl. In "headlens" (amber lenses): the rear
## indicators. "front_head" is the headlamps, two round units each (the "head" surface's, in place of the mesh's own; with
## the ring round each bulb) and "front_amber" the amber lamps on the cab's corners (a surface of their own, near). "mirror"
## is the mirrors' glass, set into the rims (a surface of its own near, in the cars' mirror glass; "mirror_far", for the
## light body, is the same glass darkened in its vertex colour, laid in with the chrome). ~800 triangles.
static var _truck_parts := {}


static func _truck_hardware(sname: String) -> Array:
	if not sname in ["dark", "chrome", "headlens", "mirror", "mirror_far", "front_head", "front_amber"]:
		return []
	if _truck_parts.has(sname):
		return _truck_parts[sname]
	var st := _new_st()
	if sname == "mirror_far":
		st.set_color(Color(0.45, 0.45, 0.45))   # (the chrome's reflection darkened to about the mirror glass's)
	var back := Vector3(0, 0, 1)
	var lx0: float = TRUCK_LAMP_X[0]
	var lx1: float = TRUCK_LAMP_X[1]
	var ly0: float = TRUCK_LAMP_Y[0]
	var ly1: float = TRUCK_LAMP_Y[1]
	for s in [-1.0, 1.0]:
		# the cab's front lamps: a headlamp on the flat of its face, an amber lamp on its corner, which turns back (along
		# `corner`, its face at TRUCK_CORNER), each in a dark housing over the ragged patches the mesh has there
		var corner := Basis(Vector3(1.0, 0.0, s * TRUCK_CORNER_TURN).normalized(), Vector3.UP, Vector3(-s * TRUCK_CORNER_TURN, 0.0, 1.0).normalized())
		var cf := Vector3(s * TRUCK_CORNER.x, TRUCK_CORNER.y, TRUCK_CORNER.z)
		match sname:
			"dark":
				_box(st, Vector3(s * (lx0 + lx1) / 2.0, (ly0 + ly1) / 2.0, 0.01), Vector3(lx1 - lx0, ly1 - ly0, 0.03))
				_box(st, Vector3(s * TRUCK_HEAD_X, TRUCK_CORNER.y, TRUCK_HEAD_Z + 0.015), Vector3(0.28, 0.15, 0.03))
				_box(st, cf + corner.z * 0.005, Vector3(0.29, 0.17, 0.03), corner)   # (1 cm proud of the corner: it curves)
				# (the amber lamp's divider, 3 mm proud of its glass: a side lamp and an indicator in one)
				_box(st, cf - corner.z * 0.014 + corner.x * (s * 0.045), Vector3(0.01, 0.085, 0.004), corner)
				for y in [1.98, 2.32]:   # the mirror's two arms, out from the cab's side
					_box(st, Vector3(s * 1.27, y, -10.4), Vector3(0.24, 0.026, 0.026))
				_box(st, Vector3(s * 1.47, 2.15, -10.42), Vector3(0.22, 0.42, 0.06))   # (its head: a tall lorry mirror)
				for y in [1.9475, 2.3525]:   # (its rim, 1.5 cm wide and 6 mm proud of the head's back)
					_box(st, Vector3(s * 1.47, y, -10.387), Vector3(0.22, 0.015, 0.006))
				for x in [1.3675, 1.5725]:
					_box(st, Vector3(s * x, 2.15, -10.387), Vector3(0.015, 0.39, 0.006))
			"front_head":   # (two round units, 3 mm proud of their housing: a bulb in a silvered bowl)
				for u in [-1.0, 1.0]:
					_cyl(st, Vector3(s * TRUCK_HEAD_X + u * TRUCK_HEAD_U, TRUCK_CORNER.y, TRUCK_HEAD_Z), TRUCK_HEAD_R, 0.006, Vector3.BACK, 16)
					# (and the ring round its bulb, 2 mm proud of the bowl: dark by day in its vertex colour, which the paint
					# shader takes as shade, but lit with the rest at night, as its lamp's light is not shaded: in a surface
					# of its own it stayed dark, and each unit read as a ring with a dot in it)
					st.set_color(TRUCK_HEAD_RING)
					_annulus(st, Vector3(s * TRUCK_HEAD_X + u * TRUCK_HEAD_U, TRUCK_CORNER.y, TRUCK_HEAD_Z - 0.005), 0.012, 0.024, Vector3.FORWARD, 16)
					st.set_color(Color.WHITE)
			"front_amber":
				_box(st, cf - corner.z * 0.0095 + corner.x * (s * 0.02), Vector3(0.21, 0.085, 0.006), corner)
			"mirror", "mirror_far":   # (the glass, inside the rim, 5 mm behind its edge)
				var gz := -10.389
				_quad(st, Vector3(s * 1.375, 1.955, gz), Vector3(s * 1.565, 1.955, gz), Vector3(s * 1.565, 2.345, gz), Vector3(s * 1.375, 2.345, gz), back)
			"chrome":
				for u in [-1.0, 1.0]:   # (the bright rim of each headlamp's bowl, which catches the sky: round the lit bulb, not over its edge)
					_annulus(st, Vector3(s * TRUCK_HEAD_X + u * TRUCK_HEAD_U, TRUCK_CORNER.y, TRUCK_HEAD_Z - 0.0045), TRUCK_HEAD_R - 0.001,
						TRUCK_HEAD_R + 0.008, Vector3.FORWARD, 16)
				_quad(st, Vector3(s * (lx0 + 0.01), 0.6, TRUCK_LENS_Z), Vector3(s * (lx0 + 0.1), 0.6, TRUCK_LENS_Z),
					Vector3(s * (lx0 + 0.1), 0.67, TRUCK_LENS_Z), Vector3(s * (lx0 + 0.01), 0.67, TRUCK_LENS_Z), back)
			"headlens":
				_quad(st, Vector3(s * (lx1 - 0.12), ly0 + 0.012, TRUCK_LENS_Z), Vector3(s * (lx1 - 0.01), ly0 + 0.012, TRUCK_LENS_Z),
					Vector3(s * (lx1 - 0.01), ly1 - 0.012, TRUCK_LENS_Z), Vector3(s * (lx1 - 0.12), ly1 - 0.012, TRUCK_LENS_Z), back)
	if sname == "dark":
		_box(st, Vector3(0, 0.81, -0.015), Vector3(0.56, 0.18, 0.02))   # (the plate's bracket, down to the bar)
	var out := st.commit_to_arrays()
	_truck_parts[sname] = out
	return out


## The lorry cab's windows, which the mesh has ragged at the edges (slivers of glass and paint comb into each other along
## the side windows, the windscreen's top corners go up in steps, and the black band under it is sawtoothed): the outline
## of each, for the dark rubber surround laid over its edge (_truck_gaskets). The windscreen's right half (x, y) seen from
## in front, from the middle of its foot round to the middle of its top; the right side window (z, y), all round.
const TRUCK_SCREEN := [Vector2(0.0, 1.21), Vector2(0.79, 1.21), Vector2(0.8, 1.3), Vector2(0.84, 1.38), Vector2(0.9, 1.44),
	Vector2(0.97, 1.53), Vector2(1.02, 1.62), Vector2(1.06, 1.7), Vector2(1.075, 1.8), Vector2(1.08, 2.0), Vector2(1.08, 2.28),
	Vector2(1.06, 2.35), Vector2(1.02, 2.42), Vector2(0.97, 2.49), Vector2(0.92, 2.53), Vector2(0.84, 2.575), Vector2(0.76, 2.615),
	Vector2(0.64, 2.665), Vector2(0.52, 2.695), Vector2(0.36, 2.725), Vector2(0.2, 2.74), Vector2(0.0, 2.75)]
const TRUCK_SIDE_WINDOW := [Vector2(-10.4, 1.905), Vector2(-10.3, 1.94), Vector2(-10.2, 1.955), Vector2(-10.0, 1.97),
	Vector2(-9.7, 1.985), Vector2(-9.15, 1.995), Vector2(-9.15, 2.575), Vector2(-9.6, 2.585), Vector2(-10.0, 2.585),
	Vector2(-10.1, 2.575), Vector2(-10.2, 2.56), Vector2(-10.3, 2.53), Vector2(-10.4, 2.48)]
const TRUCK_GASKET := [0.03, 0.015]   # half the surround's width: round the windscreen (a black border too), a side window
const TRUCK_GRILLE := Vector4(1.025, 1.215, 0.81, 0.5)   # the panel under the windscreen: from y, to y, half wide, at its foot
const SKIN_CELL := 0.05               # (the cab's skin, bucketed for _skin_depth)
const SKIN_CELL_FAR := 0.12           # (...the light body's, whose triangles are about 11 cm across)


## The lorry's near mesh has slivers of paint combed into the black band under its windscreen and into the glass's lower
## corners, which showed as red specks past the ends of the panel laid over the band and of the windscreen's surround
## (_truck_gaskets). Each goes to the surface round it (`surfs`, changed in place): the band's gloss below the windscreen's
## foot, the glass above it. (A sliver: under 10 cm², on the cab's face, over the band's foot, TRUCK_BAND_FOOT, and up to
## 9 cm over the screen's: below that foot the paint is the cab's face.)
const TRUCK_SLIVER := 0.001
const TRUCK_BAND_FOOT := 1.04
static func _truck_slivers(surfs: Array) -> void:
	var by := {}
	for sf: Array in surfs:
		by[String(sf[0]).get_slice("~", 0)] = sf
	if not (by.has("paint") and by.has("gloss") and by.has("glass")):
		return
	var P: PackedVector3Array = by.paint[1]
	var N: PackedVector3Array = by.paint[2]
	var idx: PackedInt32Array = by.paint[3]
	var keep := PackedInt32Array()
	var band := PackedInt32Array()   # (the slivers' corners in paint's arrays: in the band, and in the glass)
	var glass := PackedInt32Array()
	var foot: float = TRUCK_SCREEN[0].y
	for t in range(0, idx.size(), 3):
		var a := P[idx[t]]
		var b := P[idx[t + 1]]
		var c := P[idx[t + 2]]
		var m := (a + b + c) / 3.0
		if absf(m.x) < TRUCK_GRILLE.w or absf(m.x) > TRUCK_GRILLE.z or m.y < TRUCK_BAND_FOOT or m.y > foot + 0.09 or m.z > -10.9 \
				or (b - a).cross(c - a).length() / 2.0 > TRUCK_SLIVER:
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		elif m.y < foot:
			band.append_array([idx[t], idx[t + 1], idx[t + 2]])
		else:
			glass.append_array([idx[t], idx[t + 1], idx[t + 2]])
	by.paint[3] = keep
	for to: Array in [[by.gloss, band], [by.glass, glass]]:
		var sf: Array = to[0]
		var tP: PackedVector3Array = sf[1]
		var tN: PackedVector3Array = sf[2]
		var tI: PackedInt32Array = sf[3]
		for i: int in to[1]:
			tI.append(tP.size())
			tP.append(P[i])
			tN.append(N[i])
		sf[1] = tP
		sf[2] = tN
		sf[3] = tI


## The surround over the edges of the lorry cab's windows (`surfs`: the near mesh's surfaces), for its "dark" surface (no
## draw of its own): a band round each outline (rounded off), standing 4 mm proud of the cab and following its curve; and
## for its "gloss" (the black trim), a panel over the band under the windscreen, whose ends were ragged with paint.
## The light body (`lq`, laid on its own surfaces) has the same surround, as cheaply as it still lies on its skin: the
## same outlines thinned to the points they need (_thin_outline: within TRUCK_GASKET_THIN, the skin's depth counted), one
## quad across each band (round the windscreen 6 mm proud and over the skin's creases under it, _gasket's `cover`: on the
## corners where the cab turns, the coarse skin hid it in pieces) and the panel in 2 x 4 quads. From 18 m its windows'
## edges were a sawtooth between the red and the glass, as the near one's are up close. ~190 triangles, ~2,600 near.
## The light one is baked (with the shells, tools/bake_shells.gd) for its mesh file, `src`, `size` bytes long: working it
## out is 16 ms of script on a desktop (five times the rest of the light lorry's build), for the same triangles every time.
const TRUCK_GASKET_THIN := 0.003
static func _truck_gaskets(surfs: Array, lq := false, src := "", size := -1) -> Dictionary:
	var key := "gaskets_lq" if lq else "gaskets"
	if _truck_parts.has(key):
		return _truck_parts[key]
	if lq and src != "":
		var b := _baked_entry(src + "|gaskets", size)
		if not b.is_empty():
			_truck_parts[key] = {"dark": b.dark, "gloss": b.gloss}
			return _truck_parts[key]
	var front := PackedVector3Array()   # (the cab's skin round the windows: its paint, glass and black trim)
	var side := PackedVector3Array()
	for sf in surfs:
		if not String(sf[0]).get_slice("~", 0) in ["paint", "glass", "gloss"]:
			continue
		var P: PackedVector3Array = sf[1]
		var idx: PackedInt32Array = sf[3]
		for t in range(0, idx.size(), 3):
			var a := P[idx[t]]
			var b := P[idx[t + 1]]
			var c := P[idx[t + 2]]
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if hi.y < 0.95 or lo.y > 2.85 or lo.z > -9.0:
				continue
			if lo.z < -10.3 and lo.x < 1.2 and hi.x > -1.2:
				front.append_array([a, b, c])
			if (hi.x > 0.95 or lo.x < -0.95) and hi.z > -10.55 and hi.y > 1.75 and lo.y < 2.75:
				side.append_array([a, b, c])
	var st := _new_st()
	# the windscreen: its outline whole (the left half the right's mirror), seen from in front (depth: -z)
	var loop: Array = TRUCK_SCREEN.duplicate()
	for i in range(TRUCK_SCREEN.size() - 2, 0, -1):
		loop.append(Vector2(-TRUCK_SCREEN[i].x, TRUCK_SCREEN[i].y))
	var fgrid := _skin_grid(front, 0, 1, SKIN_CELL_FAR if lq else SKIN_CELL)
	var screen := _chaikin(_densify(loop, 0.1), 1)
	if lq:
		screen = _thin_outline(screen, front, fgrid, 0, 1, 2, -1.0, 10.95)
	_gasket(st, screen, TRUCK_GASKET[0], 1 if lq else 4, front, fgrid, 0, 1, 2, -1.0, 10.95, 0.006 if lq else 0.004, lq)
	# each side window, seen from its side (depth: x outward, the outermost of both sides' skin there)
	var grid := _skin_grid(side, 2, 1, SKIN_CELL_FAR if lq else SKIN_CELL)
	for s in [-1.0, 1.0]:
		var win := _chaikin(_densify(TRUCK_SIDE_WINDOW, 0.06), 1)
		if lq:
			win = _thin_outline(win, side, grid, 2, 1, 0, s, 1.14)
		_gasket(st, win, TRUCK_GASKET[1], 1 if lq else 2, side, grid, 2, 1, 0, s, 1.14)
	# the panel under the windscreen, 3 mm proud of the band (under the surround's foot): narrower at its own foot
	var gl := _new_st()
	var rows := 6
	var cols := 4 if lq else 16
	var ys: Array = []
	for r in rows + 1:
		ys.append(lerpf(TRUCK_GRILLE.x, TRUCK_GRILLE.y, float(r) / rows))
	if lq:   # (the narrow foot, then the rest: the near one's outline, as it widens over its first 5 cm)
		ys = [TRUCK_GRILLE.x, TRUCK_GRILLE.x + 0.05, TRUCK_GRILLE.y]
		rows = 2
	var grid_pts: Array = []
	for r in rows + 1:
		var y: float = ys[r]
		var hw := lerpf(TRUCK_GRILLE.w, TRUCK_GRILLE.z, clampf((y - TRUCK_GRILLE.x) / 0.05, 0.0, 1.0))
		var row: Array = []
		for k in cols + 1:
			var x := hw * (2.0 * k / cols - 1.0)
			row.append(Vector3(x, y, -(_skin_depth(front, fgrid, 0, 1, 2, -1.0, Vector2(x, y), 10.95) + 0.003)))
		grid_pts.append(row)
	for r in rows:
		for k in cols:
			_quad(gl, grid_pts[r][k], grid_pts[r][k + 1], grid_pts[r + 1][k + 1], grid_pts[r + 1][k], Vector3.FORWARD)
	var out := {"dark": st.commit_to_arrays(), "gloss": gl.commit_to_arrays()}
	_truck_parts[key] = out
	if lq and src != "" and bake_mode:
		baked_now[src + "|gaskets"] = {"size": size, "dark": out.dark, "gloss": out.gloss}
	return out


## A closed outline (2D, in the iu/iv axes) with only the points it needs: each one left out lies within
## TRUCK_GASKET_THIN of the line between the kept ones either side of it, with the depth of the skin there (tris, g:
## _skin_grid, as _gasket takes them) counted too, so that a band laid along it still follows the skin's curve.
static func _thin_outline(loop: Array, tris: PackedVector3Array, g: Dictionary, iu: int, iv: int, id: int, sgn: float,
		depth: float) -> Array:
	var n := loop.size()
	var p3: Array = []
	for q: Vector2 in loop:
		p3.append(Vector3(q.x, q.y, _skin_depth(tris, g, iu, iv, id, sgn, q, depth)))
	var out: Array = [loop[0]]
	var i := 0
	while true:
		var j := i + 1   # (the furthest point the line from i can reach with every point between within the tolerance)
		while j < n:
			var a: Vector3 = p3[i]
			var ab: Vector3 = p3[(j + 1) % n] - a
			var ok := true
			for k in range(i + 1, j + 1):
				var t := clampf((p3[k] - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
				if (p3[k] - (a + ab * t)).length() > TRUCK_GASKET_THIN:
					ok = false
					break
			if not ok:
				break
			j += 1
		if j >= n:
			break
		out.append(loop[j])
		i = j
	return out


## A closed outline with a point at least every `step` along it (so that rounding it off rounds only its corners).
static func _densify(loop: Array, step: float) -> Array:
	var out: Array = []
	for i in loop.size():
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % loop.size()]
		var k := maxi(1, ceili(a.distance_to(b) / step))
		for j in k:
			out.append(a.lerp(b, float(j) / k))
	return out


## A closed outline rounded off: each pass cuts every corner (Chaikin).
static func _chaikin(loop: Array, passes: int) -> Array:
	var out := loop
	for k in passes:
		var nxt: Array = []
		for i in out.size():
			var a: Vector2 = out[i]
			var b: Vector2 = out[(i + 1) % out.size()]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		out = nxt
	return out


## The skin's triangles (flat, three points each) bucketed by where they fall seen along an axis (iu, iv: the two axes
## across it), for _skin_depth; in cells `cell` across (a coarse skin's big triangles in bigger ones: each fell in a dozen).
static func _skin_grid(tris: PackedVector3Array, iu: int, iv: int, cell := SKIN_CELL) -> Dictionary:
	var g := {"cell": cell}
	for t in range(0, tris.size(), 3):
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in 3:
			var q := Vector2(tris[t + k][iu], tris[t + k][iv])
			lo = lo.min(q)
			hi = hi.max(q)
		for cu in range(floori(lo.x / cell), floori(hi.x / cell) + 1):
			for cv in range(floori(lo.y / cell), floori(hi.y / cell) + 1):
				var key := Vector2i(cu, cv)
				if not g.has(key):
					g[key] = []
				(g[key] as Array).append(t)
	return g


## How far out the skin is at (u, v), along axis `id` (times `sgn`: the outermost of what is there), or `fallback` where
## nothing is.
static func _skin_depth(tris: PackedVector3Array, g: Dictionary, iu: int, iv: int, id: int, sgn: float, uv: Vector2, fallback: float) -> float:
	var best := -INF
	var cell: float = g.cell
	for t: int in g.get(Vector2i(floori(uv.x / cell), floori(uv.y / cell)), []):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var e1 := Vector2(b[iu] - a[iu], b[iv] - a[iv])
		var e2 := Vector2(c[iu] - a[iu], c[iv] - a[iv])
		var den := e1.x * e2.y - e2.x * e1.y
		if absf(den) < 1e-12:
			continue
		var px := uv.x - a[iu]
		var py := uv.y - a[iv]
		var l1 := (px * e2.y - e2.x * py) / den
		var l2 := (e1.x * py - px * e1.y) / den
		if l1 < -1e-4 or l2 < -1e-4 or l1 + l2 > 1.0001:
			continue
		best = maxf(best, (a[id] + l1 * (b[id] - a[id]) + l2 * (c[id] - a[id])) * sgn)
	return best if best > -INF else fallback


## A band `half_w` either side of a closed outline (2D, in the iu/iv axes), `rows` quads across, each point on the skin
## (tris, g: _skin_grid) `lift` out along axis `id` (`sgn` the outward way, `depth` where the skin is if none is found);
## with `cover`, out from the skin halfway to the points either side of it across the band too, where that stands further.
## (Where the skin turns away under a band one quad across, as at the lorry cab's front corners, its outer row then stands
## up to 3 cm off it. Car materials are drawn from both sides, so there the band's back shows past the cab's outline, a
## dark strip about 1.5 cm wide (under a pixel from 18 m, and the near band shows one too). Keeping that row on its own
## skin let the skin through a quarter of the band seen from in front, and a second row across still 6 %.)
static func _gasket(st: SurfaceTool, loop: Array, half_w: float, rows: int, tris: PackedVector3Array, g: Dictionary, iu: int,
		iv: int, id: int, sgn: float, depth: float, lift := 0.004, cover := false) -> void:
	var n := loop.size()
	var mid := Vector2.ZERO
	for p: Vector2 in loop:
		mid += p
	mid /= n
	var out_n := Vector3.ZERO
	out_n[id] = sgn
	var pts: Array = []
	for i in n:
		var p: Vector2 = loop[i]
		var t: Vector2 = (loop[(i + 1) % n] as Vector2) - (loop[(i - 1 + n) % n] as Vector2)
		var nn := Vector2(t.y, -t.x).normalized()
		if nn.dot(p - mid) < 0.0:
			nn = -nn
		var row: Array = []
		for k in rows + 1:
			var q := p + nn * half_w * (2.0 * k / rows - 1.0)
			var v := Vector3.ZERO
			v[iu] = q.x
			v[iv] = q.y
			var d := _skin_depth(tris, g, iu, iv, id, sgn, q, depth)
			if cover:   # (and over the skin halfway to the points either side across it: a crease between them stays under it)
				for h in [-0.5, 0.5]:
					if k + h >= 0.0 and k + h <= rows:
						d = maxf(d, _skin_depth(tris, g, iu, iv, id, sgn, p + nn * half_w * (2.0 * (k + h) / rows - 1.0), -INF))
			v[id] = (d + lift) * sgn
			row.append(v)
		pts.append(row)
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		for k in rows:
			_quad(st, a[k], b[k], b[k + 1], a[k + 1], out_n)


## The lorry's rear lamps: in each cluster a red lens with a lit strip on it (TAIL_SURFACE), the same materials as every
## other car's tail lamps, and a red clearance marker at each top corner of the box. Near, the lens is the last surface
## of the tail lamps (kit.tail_lens), lit with them and brighter when braking, as a model's lens is, and the markers the
## one before it (kit.tail_keep, which braking leaves at the tail lamps' level; kit.tail_markers their boxes, for their
## far quads). On the light body (`lq`) the lens is a surface of the body (LENS_SURFACE), which build() lights the same,
## and the markers are left to their far quads. Returns the lit strips' arrays (the far lamps are binned from them).
static func _truck_lamps(kit: Dictionary, body: ArrayMesh, names: Array, mat_names: Array, lq := false) -> Array:
	var lx0: float = TRUCK_LAMP_X[0]
	var lx1: float = TRUCK_LAMP_X[1]
	var ly0: float = TRUCK_LAMP_Y[0]
	var ly1: float = TRUCK_LAMP_Y[1]
	var back := Vector3(0, 0, 1)
	var lens := _new_st()
	var lit := _new_st()
	var marks := _new_st()
	var mark_boxes: Array = []
	for s in [-1.0, 1.0]:
		var a := lx0 + 0.11
		var b := lx1 - 0.13
		_quad(lens, Vector3(s * a, ly0 + 0.012, TRUCK_LENS_Z), Vector3(s * b, ly0 + 0.012, TRUCK_LENS_Z), Vector3(s * b, ly1 - 0.012, TRUCK_LENS_Z),
			Vector3(s * a, ly1 - 0.012, TRUCK_LENS_Z), back)
		_box(lit, Vector3(s * (a + b) / 2.0, (ly0 + ly1) / 2.0, TRUCK_LENS_Z + 0.002), Vector3(b - a - 0.03, 0.034, 0.004))
		_box(lit, Vector3(s * (a + b) / 2.0, ly1 - 0.03, TRUCK_LENS_Z + 0.002), Vector3(b - a - 0.03, 0.012, 0.004))
		# the clearance marker on each top corner: a position lamp, lit with the tail lamps and no brighter when the lorry
		# brakes (a glowing red lens, a surface of its own that braking leaves alone; from afar its quad, which braking
		# leaves alone too: _lamp_quads)
		var cb: AABB = kit.get("cargo_box", AABB(Vector3(-1.25, 1.15, -8.5), Vector3(2.5, 2.75, 8.5)))
		var mk := Vector3(s * (cb.end.x - 0.07), cb.end.y - 0.06, cb.end.z + 0.012)
		_box(marks, mk, Vector3(0.1, 0.05, 0.03))
		mark_boxes.append(AABB(mk - Vector3(0.05, 0.025, 0.015), Vector3(0.1, 0.05, 0.03)))
	var ta := lit.commit_to_arrays()
	var uv := PackedVector2Array()
	uv.resize((ta[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	uv.fill(BodyBuilder.LED_UV)
	ta[Mesh.ARRAY_TEX_UV] = uv
	var tm: ArrayMesh = kit.get("tails", ArrayMesh.new())
	tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ta)
	_keep_arrays(tm, Mesh.PRIMITIVE_TRIANGLES, ta)
	var la := lens.commit_to_arrays()
	la[Mesh.ARRAY_INDEX] = PackedInt32Array(range((la[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))   # (the body's surfaces are indexed)
	if lq:
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la)
		_keep_arrays(body, Mesh.PRIMITIVE_TRIANGLES, la)
		names.append("dark")
		mat_names.append(LENS_SURFACE)
	else:
		var ma := marks.commit_to_arrays()   # (the markers: not drawn on the light body, where their quads stand for them)
		tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ma)
		_keep_arrays(tm, Mesh.PRIMITIVE_TRIANGLES, ma)
		kit["tail_keep"] = tm.get_surface_count() - 1
		kit["tail_markers"] = mark_boxes
		tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la)
		_keep_arrays(tm, Mesh.PRIMITIVE_TRIANGLES, la)
		kit["tail_lens"] = tm.get_surface_count() - 1
	kit["tails"] = tm
	kit["tail_name"] = TAIL_SURFACE
	return ta


static func _truck_kit() -> Dictionary:
	# Articulated lorry: a cab-over tractor with a sleeper and roof fairing,
	# pulling a box trailer. Surfaces, in commit order: trailer (box colour),
	# cab (cab colour), glass, dark trim, chrome, plate/reflectors, head lamps,
	# livery stripe (accent), amber marker lamps.
	var sh: Dictionary = Data.SHAPES.truck
	var w: float = sh.w
	var l: float = sh.l
	var hw := w / 2.0
	var box := _new_st()
	var cab := _new_st()
	var glass := _new_st()
	var dark := _new_st()
	var chrome := _new_st()
	var plate := _new_st()
	var head := _new_st()
	var accent := _new_st()
	var amber := _new_st()
	var tails := _new_st()
	tails.set_uv(BodyBuilder.LED_UV)
	var sig_l := _new_st()
	var sig_r := _new_st()

	# --- trailer: a box on a chassis, from the rear bumper to just behind the cab
	var tf := -(l - 3.05)  # trailer front
	var tl := -tf
	var floor := 1.22
	var top: float = sh.t
	_box(box, Vector3(0, (floor + top) / 2.0, tf / 2.0), Vector3(w, top - floor, tl))
	for k in int(tl / 0.55):  # corrugated side posts
		for s in [-1.0, 1.0]:
			_box(box, Vector3(s * (hw + 0.012), (floor + top) / 2.0, -0.3 - k * 0.55), Vector3(0.025, top - floor - 0.12, 0.07))
	for s in [-1.0, 1.0]:
		_box(chrome, Vector3(s * (hw + 0.02), top - 0.04, tf / 2.0), Vector3(0.05, 0.08, tl))     # top rail
		_box(dark, Vector3(s * (hw + 0.02), floor + 0.04, tf / 2.0), Vector3(0.06, 0.1, tl))      # bottom rail
		_box(accent, Vector3(s * (hw + 0.03), floor + 0.75, tf / 2.0 - 0.3), Vector3(0.012, 0.42, tl - 0.8))  # livery band
		# side guard between the landing legs and the rear wheels
		_box(dark, Vector3(s * (hw - 0.06), floor - 0.35, -4.6), Vector3(0.04, 0.42, 3.6))
		for k in 4:
			_box(dark, Vector3(s * (hw - 0.25), floor - 0.35, -3.0 - k * 1.1), Vector3(0.36, 0.05, 0.05))
		# landing legs and their feet
		_box(dark, Vector3(s * 0.85, 0.75, tf + 1.0), Vector3(0.12, 0.95, 0.12))
		_box(dark, Vector3(s * 0.85, 0.27, tf + 1.0), Vector3(0.3, 0.06, 0.3))
		# mud flaps behind the trailer wheels
		_box(dark, Vector3(s * (hw - 0.3), 0.55, -0.55), Vector3(0.55, 0.6, 0.02))
		# reflective tape along the sides, red and white
		for k in int(tl / 1.2):
			_box(tails if k % 2 == 0 else plate, Vector3(s * (hw + 0.034), floor + 0.22, -0.5 - k * 1.2), Vector3(0.01, 0.06, 0.55))
	_box(dark, Vector3(0, floor - 0.12, tf / 2.0), Vector3(w - 0.3, 0.22, tl))  # chassis under the box
	# rear: split doors, hinges, lock bars, lamps, reflectors and the underride bar
	_box(dark, Vector3(0, (floor + top) / 2.0, 0.012), Vector3(0.035, top - floor - 0.1, 0.02))
	for x in [-0.95, -0.55, 0.55, 0.95]:
		_box(chrome, Vector3(x, (floor + top) / 2.0, 0.035), Vector3(0.035, top - floor - 0.3, 0.035))
		for y in [floor + 0.45, top - 0.45]:
			_box(chrome, Vector3(x, y, 0.045), Vector3(0.09, 0.07, 0.03))
	for s in [-1.0, 1.0]:
		for y in [floor + 0.3, (floor + top) / 2.0, top - 0.3]:
			_box(dark, Vector3(s * (hw - 0.04), y, 0.03), Vector3(0.08, 0.16, 0.04))   # hinges
	for k in 10:
		var x := -hw + 0.12 + k * (w - 0.24) / 9.0
		_box(tails if k % 2 == 0 else plate, Vector3(x, floor + 0.05, 0.026), Vector3(0.2, 0.05, 0.01))
	_box(dark, Vector3(0, 0.58, 0.05), Vector3(w - 0.3, 0.12, 0.12))
	for s in [-1.0, 1.0]:
		_box(dark, Vector3(s * 0.8, 0.85, 0.02), Vector3(0.08, 0.45, 0.08))
		_box(dark, Vector3(s * (hw - 0.32), 0.98, 0.03), Vector3(0.46, 0.24, 0.04))
		_box(tails, Vector3(s * (hw - 0.36), 0.98, 0.05), Vector3(0.24, 0.16, 0.02))
		_box(sig_l if s < 0 else sig_r, Vector3(s * (hw - 0.17), 0.98, 0.05), Vector3(0.1, 0.16, 0.02))
	_box(plate, Vector3(0, 0.82, 0.04), Vector3(0.5, 0.12, 0.02))

	# --- tractor chassis, wheels' mudguards, fuel tanks and the fifth wheel
	var cf := -l          # cab front
	var cb := -l + 2.25   # cab back
	_box(dark, Vector3(0, 0.95, (cb + tf) / 2.0 - 0.5), Vector3(0.95, 0.25, absf(tf - cb) + 3.0))
	_box(dark, Vector3(0, 1.12, tf + 1.8), Vector3(1.2, 0.08, 1.2))
	for s in [-1.0, 1.0]:
		_cyl(chrome, Vector3(s * (hw - 0.38), 0.72, cb + 0.85), 0.3, 1.2, Vector3.BACK, 16)      # fuel tank
		for dz in [-0.4, 0.4]:
			_box(dark, Vector3(s * (hw - 0.38), 0.72, cb + 0.85 + dz), Vector3(0.64, 0.64, 0.05))
		_box(dark, Vector3(s * (hw - 0.3), 1.1, -6.0), Vector3(0.62, 0.05, 2.0))                # mudguard over the drive axles
		_box(dark, Vector3(s * (hw - 0.3), 0.95, -7.05), Vector3(0.62, 0.35, 0.05))

	# --- cab: raked windscreen, sleeper and a roof fairing up to the trailer
	var cab_top := 3.15
	var y0 := 0.95
	var rake := 0.3  # the windscreen leans back this far
	var p := [Vector3(-hw + 0.06, y0, cf), Vector3(hw - 0.06, y0, cf), Vector3(hw - 0.06, 2.0, cf), Vector3(-hw + 0.06, 2.0, cf)]
	_quad(cab, p[0], p[1], p[2], p[3], Vector3.FORWARD)                                       # lower front
	var wn := Vector3(0, rake, -(cab_top - 2.0)).normalized()
	var wtl := Vector3(-hw + 0.06, cab_top, cf + rake)
	var wtr := Vector3(hw - 0.06, cab_top, cf + rake)
	_quad(cab, p[3], p[2], wtr, wtl, wn)                                                      # windscreen frame
	for s in [-1.0, 1.0]:  # two panes either side of a slim pillar
		var x0: float = s * 0.04
		var x1: float = s * (hw - 0.16)
		_quad(glass, Vector3(x0, 2.1, cf - 0.006 + rake * 0.09), Vector3(x1, 2.1, cf - 0.006 + rake * 0.09),
			Vector3(x1, cab_top - 0.12, cf - 0.006 + rake * 0.9), Vector3(x0, cab_top - 0.12, cf - 0.006 + rake * 0.9), wn)
	_box(cab, Vector3(0, (y0 + cab_top) / 2.0, (cf + rake + cb) / 2.0), Vector3(w - 0.12, cab_top - y0, cb - cf - rake))  # cab sides and back
	for s in [-1.0, 1.0]:  # the lower front corners carry round onto the sides
		var sx: float = s * (hw - 0.06)
		_box(cab, Vector3(sx, (y0 + 2.0) / 2.0, cf + rake / 2.0), Vector3(0.02, 2.0 - y0, rake))
		_tri(cab, Vector3(sx, 2.0, cf), Vector3(sx, cab_top, cf + rake), Vector3(sx, 2.0, cf + rake), Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0))
	_box(cab, Vector3(0, cab_top + 0.04, (cf + rake + cb) / 2.0), Vector3(w - 0.2, 0.08, cb - cf - rake - 0.1))
	# fairing: a wedge from the cab roof to the trailer's top edge
	var fz0: float = cf + rake + 0.5
	var fz1: float = tf - 0.3
	var fl := [Vector3(-hw + 0.12, cab_top, fz0), Vector3(hw - 0.12, cab_top, fz0), Vector3(hw - 0.08, top - 0.05, fz1), Vector3(-hw + 0.08, top - 0.05, fz1)]
	_quad(cab, fl[0], fl[1], fl[2], fl[3], Vector3(0, 0.9, -0.4).normalized())
	for s in [-1.0, 1.0]:
		var x: float = s * (hw - 0.1)
		_tri(cab, Vector3(x, cab_top, fz0), Vector3(x, top - 0.05, fz1), Vector3(x, cab_top, fz1), Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0))
		# side fairing on the sleeper, closing the gap to the trailer
		_box(cab, Vector3(s * (hw - 0.04), 2.1, (cb + tf) / 2.0), Vector3(0.04, 2.0, absf(tf - cb) - 0.05))
	_box(cab, Vector3(0, (cab_top + top) / 2.0 - 0.1, fz1 + 0.02), Vector3(w - 0.2, top - cab_top - 0.1, 0.04))
	# grille, lamps, bumper, steps
	_box(chrome, Vector3(0, 1.45, cf - 0.02), Vector3(1.5, 0.95, 0.04))
	_box(dark, Vector3(0, 1.45, cf - 0.035), Vector3(1.38, 0.83, 0.03))
	for k in 6:
		_box(chrome, Vector3(0, 1.1 + k * 0.14, cf - 0.05), Vector3(1.36, 0.035, 0.03))
	for s in [-1.0, 1.0]:
		_box(dark, Vector3(s * (hw - 0.32), 1.12, cf - 0.025), Vector3(0.48, 0.3, 0.05))
		_box(head, Vector3(s * (hw - 0.36), 1.12, cf - 0.05), Vector3(0.36, 0.2, 0.02))
		_box(sig_l if s < 0 else sig_r, Vector3(s * (hw - 0.1), 1.12, cf - 0.05), Vector3(0.1, 0.2, 0.03))
		_box(dark, Vector3(s * (hw - 0.02), 0.55, cf + 0.75), Vector3(0.12, 0.05, 0.42))   # steps
		_box(dark, Vector3(s * (hw - 0.02), 0.85, cf + 0.75), Vector3(0.12, 0.05, 0.42))
		# door: window, outline and handle
		var dx: float = s * (hw - 0.055)
		_quad(glass, Vector3(dx + s * 0.003, 2.05, cf + 0.45), Vector3(dx + s * 0.003, 2.05, cf + 1.45),
			Vector3(dx + s * 0.003, 2.9, cf + 1.4), Vector3(dx + s * 0.003, 2.9, cf + 0.65), Vector3(s, 0, 0))
		_box(dark, Vector3(dx, 1.5, cf + 1.5), Vector3(0.015, 1.45, 0.02))
		_box(chrome, Vector3(dx + s * 0.01, 1.85, cf + 1.35), Vector3(0.02, 0.04, 0.18))
		# big mirrors on arms
		_strap(dark, Vector3(dx, 2.6, cf + 0.35), Vector3(s * (hw + 0.32), 2.75, cf + 0.25), 0.04, 0.04)
		_box(dark, Vector3(s * (hw + 0.36), 2.55, cf + 0.25), Vector3(0.1, 0.55, 0.26))
		_box(chrome, Vector3(s * (hw + 0.36), 2.55, cf + 0.385), Vector3(0.08, 0.5, 0.01))
		# exhaust stack behind the cab
		_cyl(chrome, Vector3(s * (hw - 0.22), 2.6, cb + 0.15), 0.08, 2.6, Vector3.UP, 12)
	_box(dark, Vector3(0, 0.72, cf + 0.05), Vector3(w + 0.04, 0.42, 0.22))        # bumper
	for s in [-1.0, 1.0]:
		_box(head, Vector3(s * 0.85, 0.72, cf - 0.065), Vector3(0.2, 0.08, 0.02))  # fog lamps
	_box(plate, Vector3(0, 0.72, cf - 0.065), Vector3(0.5, 0.12, 0.02))
	_box(dark, Vector3(0, cab_top - 0.04, cf + rake - 0.08), Vector3(w - 0.1, 0.06, 0.22))  # sun visor
	for k in 5:  # amber marker lamps along the roof
		_box(amber, Vector3(-0.6 + k * 0.3, cab_top + 0.1, cf + rake + 0.05), Vector3(0.12, 0.06, 0.06))

	var body := ArrayMesh.new()
	for st in [box, cab, glass, dark, chrome, plate, head, accent, amber]:
		st.commit(body)
	# wheels: steer axle, twin drive axles, twin trailer axles (x, z, tyre width)
	var wheels := []
	for z in [-(l - 0.95), -6.55, -5.45, -2.55, -1.35]:
		for s in [-1.0, 1.0]:
			wheels.append([s * (hw - 0.3), z, 0.5])
	return {"body": body, "tails": tails.commit(), "sig_l": sig_l.commit(), "sig_r": sig_r.commit(),
		"wheels": wheels, "r": 0.5, "ww": 0.5, "truck": true, "rim_frac": 0.62}


# ---------------------------------------------------------------- instance

var shape: Dictionary
var _tails: MeshInstance3D
var _body_mi: MeshInstance3D      # the shell's detailed mesh (and its light version, _far_mi): what a crash dents
var _far_mi: MeshInstance3D
var _surface_names: Array = []
var _surface_names_far: Array = []
var _tail_lens_i := -1                  # which surface of _tails is the lit part of the tail lamps' lens (-1: none)
var _tail_keep_i := -1                  # ...and which is marker lamps, lit with them and no brighter braking (the lorry's)
var _far_lens_i := -1                   # ...and of the light body, its lens
var _tails_lq: ArrayMesh                # the light body's own tail lamps (when it has them)...
var _tails_far: MeshInstance3D          # ...drawn past where the detailed ones hand over
var _brake_mi: MeshInstance3D           # a model's lamps lit only while braking (its third brake light)
var _brake_off: MeshInstance3D          # ...and its housing while it is not lit, where it stands inside the rear window
var _brake_far: MeshInstance3D          # ...and past the hand-over, where it stands behind the light body's glass, it out of it
var _lamp_far: MeshInstance3D           # the tail lamps seen from afar (_lamp_quads)
var _lamp_halo: MeshInstance3D          # ...and their glow after dark, near and far (_lamp_halo_mat)
var _lamp_box_c := Vector3.ZERO         # ...which grow in by the distance to this, the centre of the lamps' box (_share_lamp_box)
var _own_cabin := false        # the cabin seen through the glass is the model's own interior (see set_inside)
var _own_steer: MeshInstance3D  # ...and its steering wheel
var _own_steer_base := Transform3D()
var _cockpit_parts: Array = []   # what build_interior added: the driver's view, shown only from inside when the model has its own interior
var _front_plate_label: Node3D   # the front plate's characters (CarLettering.plate, turned round), when the model has a front plate
var _plate_label: Node3D         # the number plate's characters (a Label3D, or lettering standing off the plate)
var _badge_parts: Array[MeshInstance3D] = []   # the letters of the car's name
var _calipers: Array = []         # by wheel: its brake caliper (or null)
var _gone: Array[bool] = []       # by wheel: it has come off
var _cracks := 0
var _glass_cracked: ShaderMaterial   # this car's own glass once a window of it has cracked (see crack_glass)
var _crack_vals: Array = [Vector4.ZERO, Vector4.ZERO]  # where the two cracked windows were hit and how badly (see crack_glass)
var _plate_lost := false
var _glass_cracked_key := ""
var _lamps_out := false
var _smoke_fx: CPUParticles3D
var _fire_fx: CPUParticles3D
var dmg: CarDamage                # what crashes have done to it (null while untouched)
var paint_color := Color(0.8, 0.8, 0.82)  # its body colour (the bits that fly off in a crash take it)
var _sig_l: MeshInstance3D
var _sig_r: MeshInstance3D
var _body: Node3D
var _wheels: Array[Node3D] = []     # by wheel: its knuckle (where its hub is; the front ones steer), which holds its calliper
var _spinners: Array[Node3D] = []   # ...and what turns with the wheel, on the knuckle
var _wheel_rs: Array[float] = []    # ...and its radius (a model with bigger tyres at the back has two)
var _wheel_steer := 0.0  # road-wheel angle of the front wheels, radians (+ = right)
var _wheel_r := 0.32
var _spin := 0.0
var _wheel_front: Array[bool] = []  # which of the wheels steer
var _axles := Vector2(0.9, 2.6)     # the rear axle's distance forward of the rear bumper and the wheelbase, m (axles())
var _applied_spin := INF            # what the wheels were last turned to
var _applied_steer := INF
var _road := 0.0
var _phase := randf() * TAU
var _braking := false
var _shape_id := ""
var _needles: Array[Node3D] = []
var _needle_shadows: Array[Node3D] = []
var _steer_node: Node3D
var _display: Label3D          # the speed, big, in the window between the dials
var _display_gear: Label3D
var _display_unit: Label3D
var _screen: Label3D
var _lever: Node3D
var _lever_base := Vector3.ZERO
var _lever_target := Vector3.ZERO
var _last_screen := ""
var _d_gear := -1          # what the gear display and the infotainment screen were last built from
var _d_speed := ""
var _d_unit := ""
var _screen_id := ""
var _screen_name := ""
var _screen_trip: Variant = null
var _cabin_mi: MeshInstance3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _msg: Label3D
var _msg_until := 0
var _shadow_mi: MeshInstance3D


## What a kit's meshes were made from, kept (by the mesh's instance id) so that the damage can press dents into private copies
## of them without reading them back from the graphics card, which stops the game until the card is done (in the middle
## of a crash, which is when it was done): [[primitive type, arrays], ...] for each of a mesh's surfaces.
static var _pristine := {}


## The shut lines of every body (tools/body_lines.py), as the rows of one float texture the paint shader reads
## (shaders/car_paint.gdshader: car_lines). Made the first time a car asks; mesh path -> row.
static var _line_rows: Dictionary = {}
static var _line_tex: ImageTexture
const LINE_FILE := "res://assets/models/body_lines.json"
const LINE_TEXELS := 512   # a row: 24 texels of header, then two per line (244 lines at most)
const LINE_SURFACE := "dark~050506"   # the surface the converter put a texture's shut lines in: drawn by the shader instead


## The row of the shut lines of the body in `mesh_path`, or -1 if it has none.
static func line_row(mesh_path: String) -> int:
	if _line_tex == null:
		_line_atlas()
	return int(_line_rows.get(mesh_path, -1))


static func _line_atlas() -> void:
	var data: Variant = null
	if FileAccess.file_exists(LINE_FILE):
		data = JSON.parse_string(FileAccess.get_file_as_string(LINE_FILE))
	var bodies: Array = []
	if data is Dictionary:
		for k in (data as Dictionary).keys():
			if String(k).begins_with("res://") and data[k] is Dictionary:
				bodies.append(k)
	bodies.sort()
	var img := Image.create(LINE_TEXELS, maxi(bodies.size(), 1), false, Image.FORMAT_RGBAF)
	for r in bodies.size():
		var e: Dictionary = data[bodies[r]]
		var segs: Array = e.get("seg", [])
		var bins: Array = e.get("bins", [])
		if 24 + segs.size() * 2 > LINE_TEXELS or bins.size() != 17:
			push_warning("body lines: too many for %s" % bodies[r])
			continue
		for b in 17:
			img.set_pixel(b, r, Color(float(bins[b]), 0, 0, 0))
		img.set_pixel(17, r, Color(float(e.z0), float(e.bin), float(segs.size()), 1.0 if e.has("flap") else 0.0))
		if e.has("flap"):
			var f: Array = e.flap
			img.set_pixel(18, r, Color(f[0], f[1], f[2], f[3]))
			img.set_pixel(19, r, Color(f[4], f[5], f[6], 0.0))
		for i in segs.size():
			var sg: Array = segs[i]
			img.set_pixel(24 + 2 * i, r, Color(sg[0], sg[1], sg[2], sg[3]))
			img.set_pixel(25 + 2 * i, r, Color(sg[4], sg[5], sg[6], sg[7]))
		_line_rows[bodies[r]] = r
	_line_tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("car_lines", _line_tex)


static func _keep_arrays(mesh: ArrayMesh, prim: int, arrays: Array) -> void:
	var id := mesh.get_instance_id()
	if not _pristine.has(id):
		_pristine[id] = []
	(_pristine[id] as Array).append([prim, arrays])


## The arrays a mesh's surfaces were made from (read back the slow way, once, if they were not kept).
static func pristine(mesh: ArrayMesh) -> Array:
	var id := mesh.get_instance_id()
	if not _pristine.has(id):
		var out: Array = []
		for si in mesh.get_surface_count():
			out.append([mesh.surface_get_primitive_type(si), mesh.surface_get_arrays(si)])
		_pristine[id] = out
	return _pristine[id]


## Like SurfaceTool.commit(), keeping what the mesh is made from (see pristine()).
static func _commit_kept(st: SurfaceTool) -> ArrayMesh:
	var m := ArrayMesh.new()
	var arrays := st.commit_to_arrays()
	var v: Variant = arrays[Mesh.ARRAY_VERTEX]
	if v == null or (v as PackedVector3Array).is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_keep_arrays(m, Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


const CHIN_SURFACE := "under~0a0a0b~0.00~0.85~0.00~0.00~000000~0.0~0~0"   # (the undertray's own material)
const PLATE_SURFACE := "plate~d8dbd4~0.00~0.45~0.50~0.03~000000~0.0~0~0"   # (a plate's own material, for a plate the game makes)
const PLATE_RIM := 0.075        # the plate's dark frame: how wide, against the plate's height (8 mm on a full-size plate)...
const PLATE_RIM_PROUD := 0.002  # ...how far it stands off the plate, m
const PLATE_RIM_INK := Color(0.055, 0.056, 0.062)   # ...and how dark (the plate's material, in the vertex colour: no draw call of its own)


## A model's "plate" surface (its arrays, changed in place) made fit for a plate. Of the part at the nose (the car is `l` long)
## the faces that look down (a pale patch some models wrap under the chin) are taken out, as arrays of their own: "chin" ([] when
## there is none). The faces that look ahead stand 2.5 mm proud, so that the plate no longer flickers with the grille it was laid
## on. "front" and "rear": where the plates are ({x, y, z: the middle of the plate and its face, w, h}; {} when there is none:
## only the faces that look straight out are a plate, so characters do not hang in the air under a chin).
static func _plate_fit(arr: Array, l: float) -> Dictionary:
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nose := -l * 0.75
	var tail := -l * 0.25
	for i in P.size():
		if P[i].z < nose and N[i].z < -0.85:
			P[i] += N[i] * 0.0025
	arr[Mesh.ARRAY_VERTEX] = P
	var keep := PackedInt32Array()
	var down := PackedInt32Array()
	var ends := [[Vector3(INF, INF, INF), Vector3(-INF, -INF, -INF), 0.0], [Vector3(INF, INF, INF), Vector3(-INF, -INF, -INF), 0.0]]
	for t in range(0, idx.size(), 3):
		var a := P[idx[t]]
		var b := P[idx[t + 1]]
		var c := P[idx[t + 2]]
		var cz := (a.z + b.z + c.z) / 3.0
		var cr := (b - a).cross(c - a)
		if cr.dot(N[idx[t]] + N[idx[t + 1]] + N[idx[t + 2]]) < 0.0:
			cr = -cr   # (its outside, as the model's normals say)
		var n := cr.normalized() if cr.length() > 1e-9 else Vector3.ZERO
		if cz < nose and n.y < -0.5:
			down.append_array([idx[t], idx[t + 1], idx[t + 2]])
			continue
		keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		var e := 0 if cz < nose and n.z < -0.85 else (1 if cz > tail and n.z > 0.85 else -1)
		if e >= 0:
			ends[e][0] = (ends[e][0] as Vector3).min(a).min(b).min(c)
			ends[e][1] = (ends[e][1] as Vector3).max(a).max(b).max(c)
			ends[e][2] = float(ends[e][2]) + cr.length() * 0.5
	var out := {"chin": [], "front": {}, "rear": {}}
	for e in 2:
		var lo: Vector3 = ends[e][0]
		var hi: Vector3 = ends[e][1]
		if float(ends[e][2]) >= 0.03 and hi.x - lo.x > 0.25 and hi.y - lo.y > 0.06:
			out["front" if e == 0 else "rear"] = {"x": (lo.x + hi.x) / 2.0, "y": (lo.y + hi.y) / 2.0, "z": lo.z if e == 0 else hi.z,
				"w": hi.x - lo.x, "h": hi.y - lo.y}
	if not down.is_empty():
		arr[Mesh.ARRAY_INDEX] = keep
		var chin := arr.duplicate()
		chin[Mesh.ARRAY_INDEX] = down
		out.chin = chin
	return out


## A thin dark frame round a plate (`r`: see _plate_fit; `facing`: -1 the front plate, 1 the rear), added to the plate's own
## arrays: a raised rim, a little wider at the bottom as a plate holder is, that keeps a pale plate on a pale car a plate.
## 24 triangles; dark by its vertex colour, so it costs no draw call of its own.
static func _plate_frame(arr: Array, r: Dictionary, facing: float) -> void:
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if C.size() < P.size():
		var c0 := C.size()
		C.resize(P.size())
		for i in range(c0, P.size()):
			C[i] = Color.WHITE
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
	var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
	var b := float(r.h) * PLATE_RIM
	var x0 := float(r.x) - float(r.w) / 2.0 - 0.003   # (a hair over the plate's edge)
	var x1 := float(r.x) + float(r.w) / 2.0 + 0.003
	var y0 := float(r.y) - float(r.h) / 2.0 - 0.003
	var y1 := float(r.y) + float(r.h) / 2.0 + 0.003
	var outer := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
	var inner := [Vector2(x0 + b, y0 + b * 1.4), Vector2(x1 - b, y0 + b * 1.4), Vector2(x1 - b, y1 - b), Vector2(x0 + b, y1 - b)]
	var zf := float(r.z) + facing * PLATE_RIM_PROUD   # the rim's face
	var zb := float(r.z) - facing * PLATE_RIM_PROUD   # (its outer edge reaches back past the plate's face)
	var quad := func(q: Array, n: Vector3) -> void:
		var base := P.size()
		for v: Vector3 in q:
			P.append(v)
			N.append(n)
			C.append(PLATE_RIM_INK)
		var tri := [0, 1, 2, 0, 2, 3]
		if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
			tri = [0, 2, 1, 0, 3, 2]   # (Godot's front faces wind clockwise)
		for k in tri:
			idx.append(base + k)
	var front := Vector3(0, 0, facing)
	for i in 4:
		var j := (i + 1) % 4
		var o0: Vector2 = outer[i]
		var o1: Vector2 = outer[j]
		var i0: Vector2 = inner[i]
		var i1: Vector2 = inner[j]
		quad.call([Vector3(o0.x, o0.y, zf), Vector3(o1.x, o1.y, zf), Vector3(i1.x, i1.y, zf), Vector3(i0.x, i0.y, zf)], front)
		var side := Vector3(o1.y - o0.y, o0.x - o1.x, 0.0).normalized()   # (out of the frame: the outline runs anticlockwise)
		quad.call([Vector3(o0.x, o0.y, zb), Vector3(o1.x, o1.y, zb), Vector3(o1.x, o1.y, zf), Vector3(o0.x, o0.y, zf)], side)
		quad.call([Vector3(i0.x, i0.y, float(r.z)), Vector3(i1.x, i1.y, float(r.z)), Vector3(i1.x, i1.y, zf), Vector3(i0.x, i0.y, zf)], -side)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = idx
	if uv != null:
		var u: PackedVector2Array = uv
		u.resize(P.size())
		arr[Mesh.ARRAY_TEX_UV] = u


## Cars further away than this are fully hidden by haze, so they are not drawn.
const DRAW_DISTANCE := 360.0
## Beyond this a car is a few dozen pixels wide: the light body and wheels take over.
const LOD_NEAR := 40.0
## How far past a car's hand-over its far tail lamps grow in (shaders/car_lamp_far.gdshader, car_lamp_halo: `near` + 6 m),
## and so how much further its detailed tail lamps are drawn, under them.
const LAMP_GROW := 6.0
## The names on the cars show within this many metres (a letter is two pixels high beyond it).
const BADGE_RANGE := 32.0


## style (optional): {"rim", "rim_color", "caliper", "accent", "badge", "plate"} plus
## any KIT_KEYS flags. Traffic passes only a rim; the player and bosses get full kits.
func build(shape_id: String, color: Color, cab_color := Color("#b5322a"), style := {}) -> void:
	shape = Data.SHAPES[shape_id]
	_shape_id = shape_id
	paint_color = color
	var kit := _kit(shape_id, style)
	_body = Node3D.new()
	add_child(_body)

	var body := MeshInstance3D.new()
	body.mesh = kit.body
	_body_mi = body
	var M := {}
	if kit.has("surfaces"):
		# a model with its own interior: the inside of its body, seen through the glass, is drawn in the lining's colour
		var back := Color(String(PROFILES[shape_id].back)) if PROFILES.get(shape_id, {}).has("back") else Color(0, 0, 0, 0)
		# (a body with nothing inside it, the lorry's cab, has dark solid glass, near and far: clear glass would show the
		# road through it)
		var hollow := back.a == 0.0 and bool(PROFILES.get(shape_id, {}).get("no_cabin", false))
		M = {
			"paint": paint(color, String(style.get("finish", "gloss")), Color(String(style.pearl)) if String(style.get("pearl", "")) != "" else Color(0, 0, 0, 0), back),
			"glass": _glass_solid() if hollow else _glass(), "glass_solid": _glass_solid(),
			"dark": mat(Color("#18191b"), 0.0, 0.6), "gloss": _gloss(), "under": mat(Color("#0b0c0e"), 0.0, 0.95),
			"chrome": _chrome(), "plate": mat(Color("#e8e6dc"), 0.0, 0.6),
			"head": lamp(Color("#fff6d8"), 2.0), "headlens": _headlens_mat(style.get("halo", false)), "grille": _grille_mat(),
			"accent": paint(Color(style.get("accent", "#f3f5ef"))),
		}
		var pr_look: Dictionary = PROFILES.get(shape_id, {})
		if String(style.get("finish", "gloss")) == "gloss" and pr_look.has("paint_pbr"):
			# the factory finish of a model that says what its paint is: as the model has it
			var pb: Array = pr_look.paint_pbr
			M["paint"] = material_of("paint~%s~%.2f~%.2f~%.2f~%.2f~000000~0.0" % [color.to_html(false), float(pb[0]), float(pb[1]),
				float(pb[2]) if pb.size() > 2 else 0.0, float(pb[3]) if pb.size() > 3 else 0.05], back)
		if style.get("stripes", false) and STRIPES.has(shape_id) and M.paint is ShaderMaterial:
			M["paint"] = _striped(M.paint, Color(String(style.get("accent", "#f3f5ef"))), STRIPES[shape_id])
		M["cargo"] = M.paint
		if kit.get("truck", false):
			M["paint"] = paint(cab_color)  # tractor unit; the box keeps the main colour
		if kit.has("cargo_box"):
			M["cargo"] = trailer_paint(M.cargo, kit.cargo_box)   # (the box's panelling, doors and tape)
		if String(style.get("livery", "")) == "police":
			M["paint"] = police_paint(M.paint, shape_id)   # (black wings, bonnet and boot; the doors and roof in the paint)
		var names: Array = kit.surfaces
		_surface_names = names
		var full: Array = kit.get("mat_names", names)
		for i in names.size():
			var own := material_of(String(full[i]), back)   # (a part in the model's own material)
			if i == int(kit.get("plate_lamp", -1)):
				own = _plate_lamp(String(full[i]))
			body.set_surface_override_material(i, own if own else M[names[i]])
			if String(names[i]) in ["paint", "accent"]:
				var pm := body.get_surface_override_material(i) as ShaderMaterial
				if pm:
					pm.set_shader_parameter("panel_lines", true)   # (only on the body that says which lines: see line_row)
		if int(kit.get("line_row", -1)) >= 0:
			body.set_instance_shader_parameter("line_row", float(kit.line_row))
		# the light version of the body takes over beyond LOD_NEAR
		var kit_lq := _kit(shape_id, style, true)
		_tails_lq = kit_lq.tails if (kit_lq.tails as ArrayMesh).get_surface_count() > 0 else null
		var far := MeshInstance3D.new()
		_far_mi = far
		far.mesh = kit_lq.body
		var names_lq: Array = kit_lq.surfaces
		_surface_names_far = names_lq
		var full_lq: Array = kit_lq.get("mat_names", names_lq)
		for i in names_lq.size():
			var own_lq := material_of(String(full_lq[i]), back)
			if String(full_lq[i]).begins_with(TAIL_LENS):
				own_lq = _tail_lens("lit")   # (the light body's lens is lit with the tail lamps: from afar it is the lamp)
				_far_lens_i = i
			elif i == int(kit_lq.get("plate_lamp", -1)):
				own_lq = _plate_lamp(String(full_lq[i]))
			if back.a > 0.0 and String(names_lq[i]) == "glass":
				# (a model's interior is drawn only as far as its detailed body: past that the glass is dark)
				own_lq = _glass_far(color, PROFILES.get(shape_id, {}).get("glass_body", []))
			far.set_surface_override_material(i, own_lq if own_lq else M[names_lq[i]])
		var near: float = kit.get("lod_near", LOD_NEAR)  # detailed imported/forged bodies hand over sooner
		_lod(body, 0.0, near)
		_lod(far, near, DRAW_DISTANCE)
		_body.add_child(far)
	else:
		var mats: Array[Material] = [mat(color, 0.0, 0.55, 0.1), paint(cab_color), _glass_solid(), mat(Color("#18191b"), 0.0, 0.7),
			_chrome(), mat(Color("#e8e6dc"), 0.0, 0.6), lamp(Color("#fff6d8"), 2.0), paint(Color(style.get("accent", "#f3f5ef"))),
			lamp(Color("#ffaa18"), 3.0)]
		for i in mats.size():
			body.set_surface_override_material(i, mats[i])
	_body.add_child(body)
	var own_parts: Dictionary = kit.get("parts", {})
	if kit.has("cabin"):
		_cabin_mi = MeshInstance3D.new()
		_cabin_mi.mesh = kit.cabin
		if own_parts.has("cabin"):
			dress(_cabin_mi)   # the model's own interior, in its own materials
			_own_cabin = true
		else:
			_cabin_mi.material_override = mat(Color("#222327"), 0.0, 0.85)
		_cabin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(_cabin_mi)
		if _own_cabin:
			# only as far as the detailed body: the light one past it is too rough to keep the interior inside it (its
			# vertices are merged on a 6 cm grid), and its glass is dark there (see above). tools/interior_check.py
			_lod(_cabin_mi, 0.0, float(kit.get("lod_near", LOD_NEAR)))
	if own_parts.has("steer"):   # ...and its steering wheel, which turns with the car's
		_own_steer = MeshInstance3D.new()
		_own_steer.mesh = own_parts.steer[0]
		dress(_own_steer)
		_own_steer_base = own_parts.steer[1]
		_own_steer.transform = _own_steer_base
		_own_steer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(_own_steer)
		_lod(_own_steer, 0.0, float(kit.get("lod_near", LOD_NEAR)))   # (with the interior)

	# the tail lamps: the lamps themselves, and the lit part of their red lens (the last surface, when the model has one)
	var lnear := float(kit.get("lod_near", LOD_NEAR))
	_tail_lens_i = int(kit.get("tail_lens", -1))
	_tail_keep_i = int(kit.get("tail_keep", -1))
	_tails = _light(kit.tails, null)
	if _tail_lens_i >= 0 and _tails_lq:   # (past that, the light body's own lamps, lit the same)
		_tails_far = _light(_tails_lq, null)
		_lod(_tails_far, lnear + LAMP_GROW, DRAW_DISTANCE)
	_dress_tails(false)
	if _tail_lens_i >= 0:
		# (past that, the light body's own lens and lamps, lit the same, and the far lamps; the detailed lamps stay till the
		# far lamps have grown in over them: the light body's are a tenth of their triangles, and of most cars' lamps a few
		# scraps, so at the hand-over the lamps shrank to a dot from behind and blinked out from the rear three-quarter)
		_lod(_tails, 0.0, lnear + LAMP_GROW if _tails_far else lnear)
	if kit.has("brake"):   # the third brake light (and a copy of its housing's lens), lit only while braking
		_brake_mi = _light(kit.brake, null)
		var nb := (kit.brake as ArrayMesh).get_surface_count()
		for i in nb:   # (the lamp, and over it the copy of its lens: all of it lights, in front of the glass)
			_brake_mi.set_surface_override_material(i, _chmsl_mat())
		_brake_mi.visible = false
		var lift := float(kit.get("brake_lift", 0.0))
		if lift > 0.0:
			# (past the hand-over the light body's opaque glass covers it: there a copy of it stands just out of that glass,
			# _chmsl_lift; the two hand over with the body, by its box)
			_brake_far = _light(kit.brake, null)
			for i in nb:
				_brake_far.set_surface_override_material(i, _chmsl_mat())
			_brake_far.position.z = lift
			_brake_far.visible = false
			var bb: AABB = body.mesh.get_aabb()
			_brake_mi.custom_aabb = bb
			_brake_far.custom_aabb = AABB(bb.position - Vector3(0, 0, lift), bb.size)
			_lod(_brake_mi, 0.0, lnear)
			_lod(_brake_far, lnear, DRAW_DISTANCE)
	if kit.has("brake_off"):   # (its housing, unlit, where it stands inside the rear window: with the detailed body)
		_brake_off = _light(kit.brake_off, _chmsl_off_mat())
		_lod(_brake_off, 0.0, float(kit.get("lod_near", LOD_NEAR)))
		_brake_off.custom_aabb = body.mesh.get_aabb()   # (so it hands over with the body, not by its own middle)
	var tf: ArrayMesh = kit.get("tail_far")
	if tf and tf.get_surface_count() > 0:   # the tail lamps from afar: never less than a pixel or two
		_lamp_far = _light(tf, _lamp_far_mat())
		# (they grow in over 6 m where the light body has lamps of its own to show till then; where it has only their
		# lens, they are there whole from the hand-over)
		_lamp_far.set_instance_shader_parameter("near", lnear if _tails_far else lnear - 6.0)
		_lod(_lamp_far, lnear, DRAW_DISTANCE)
		_lamp_halo = _light(tf, _lamp_halo_mat())   # (on the same quads: shown only after dark, as the beams are)
		_lamp_halo.set_instance_shader_parameter("near", lnear if _tails_far else lnear - 6.0)   # (its braking boost comes in with them)
		_lamp_halo.extra_cull_margin = 1.0   # (a far lamp's glow reaches a few pixels round it)
		_lamp_halo.visible = night > 0.01
		_lamp_halo.add_to_group("car_halos")
	_share_lamp_box()
	_sig_l = _light(kit.sig_l, _signal_mat())
	_sig_r = _light(kit.sig_r, _signal_mat())
	_sig_l.visible = false
	_sig_r.visible = false

	_wheel_r = kit.r
	var rim_style: String = style.get("rim", "steel" if kit.get("truck", false) else "5spoke")
	var rim_col := Color(style.get("rim_color", "#c3c8ce"))
	var rim_frac: float = kit.get("rim_frac", 0.66)
	var cal_col: String = style.get("caliper", "#55595e")
	var own_wheels: Array = own_parts.get("wheels", [])
	var factory := rim_style == "factory" and not own_wheels.is_empty()   # the model's own wheels and brake callipers
	if rim_style == "factory" and not factory:
		rim_style = "5spoke"
	if factory and not style.has("rim_color"):   # (the model's own wheels in the colour it gives them, near and far)
		var own_rim := _factory_rim(own_wheels[0][0])
		if not own_rim.is_empty():
			rim_col = own_rim[1]
	var wkit: Array = [] if factory or kit.get("truck", false) else wheel_kit(rim_style)   # (one of the workshop's designs; the lorry keeps its own)
	# the model's own wheels and the workshop's designs are as detailed as the body: past where it hands over, a plain wheel
	var wnear: float = float(kit.get("lod_near", LOD_NEAR)) if factory or not wkit.is_empty() else LOD_NEAR
	for p in kit.wheels:
		var ww: float = p[2] if p.size() > 2 else kit.ww
		var wr := float(kit.r)        # this wheel's own radius...
		var w_frac := rim_frac        # ...and its rim's, as a fraction of it
		# the knuckle: where the wheel's hub is, turning with the steering (the front axle) and holding the brake calliper;
		# what turns with the wheel is on `sp`
		var wn := Node3D.new()
		wn.position = Vector3(p[0], kit.r, p[1])
		var sp := Node3D.new()
		wn.add_child(sp)
		var rim_r: float = float(kit.r) * rim_frac
		var mirror := 1.0 if float(p[0]) < 0.0 else -1.0   # (a design's face looks to -x: the outside of a left wheel)
		var mi := MeshInstance3D.new()
		var far_rim: Dictionary = {}   # (the design of a model's own rim, which its far wheel follows: parts.json)
		if factory:
			# the model's own wheel, where the model has it: a car with bigger tyres at the back has its front hubs lower and its
			# rear ones higher than the average the profile gives, and each tyre then stands on the road
			var own: Array = _nearest_part(own_wheels, wn.position)
			if own.size() > 2:
				far_rim = own[2]
			mi.mesh = own[0]
			wn.position = own[1]
			dress(mi)
			var ft := _factory_tyre(mi.mesh as ArrayMesh)
			if not ft.is_empty():
				mi.set_surface_override_material(ft[0], _tyre_mat(ft[1]))
				var dims: Vector4 = ft[1]
				wr = dims.z
				ww = dims.x * 2.0
				w_frac = dims.y / dims.z
			# the rim in the car's wheel finish, as the workshop's designs are: a lacquered alloy (a dark one keeps its
			# sheen and the horizon in it rather than going black) or polished chrome
			var fr := _factory_rim(mi.mesh as ArrayMesh)
			if not fr.is_empty():
				mi.set_surface_override_material(fr[0], _alloy(rim_col, true))
			sp.add_child(mi)
		elif not wkit.is_empty():
			# one of the workshop's designs, fitted to this car's own rims and tyre width, in a tyre made for it
			var sz := wheel_kit_size()
			var s_r := rim_r / float(sz.rim)
			mi.mesh = wkit[0]
			mi.scale = Vector3(ww / float(sz.width) * mirror, s_r, s_r)
			_dress_kit(mi, rim_col)
			sp.add_child(mi)
			var ty := MeshInstance3D.new()
			ty.mesh = _designer_tyre(float(kit.r), rim_r, ww)
			sp.add_child(ty)
			_lod(ty, 0.0, wnear)
		else:
			mi.mesh = _wheel_mesh(kit.r, ww, rim_style, rim_frac)
			mi.set_surface_override_material(1, _rim_mat(rim_style, rim_col))
			sp.add_child(mi)
		var mf := MeshInstance3D.new()   # (the far wheel: this one's size, in its colour)
		if not wkit.is_empty() and WHEEL_FAR.has(rim_style):
			# one of the workshop's designs: the same wheel, plainer (its outer face only: mirrored on the right, as its near
			# one is), in its near wheel's own finish: as deep and shaded the same, it reads alike in it from every side (a
			# dark lacquer on spokes mirrors less: _design_far_mat; the plain styles' and the models' own far wheels have
			# _rim_mat's far finishes)
			mf.mesh = _wheel_mesh_design_far(rim_style, snappedf(wr, 0.005), snappedf(ww, 0.005), snappedf(w_frac, 0.01))
			mf.scale = Vector3(mirror, 1.0, 1.0)
			mf.set_surface_override_material(1, _design_far_mat(rim_style, rim_col))
		else:
			var far_dark := _rim_far_dark(rim_style, rim_col)
			if far_rim.is_empty():
				mf.mesh = _wheel_mesh(snappedf(wr, 0.005), snappedf(ww, 0.005), rim_style, snappedf(w_frac, 0.01), true, far_dark)
			else:   # (a model's own wheel: its design's spokes or holes, and its chrome cap)
				var fr := [snappedf(wr, 0.005), snappedf(ww, 0.005), snappedf(w_frac, 0.01), String(far_rim.style), int(far_rim.n), String(far_rim.cap)]
				mf.mesh = _wheel_mesh_lq("wheel%s_%s_%s_%s_true_%s_%s%s" % [fr[0], fr[1], fr[3], fr[2], fr[4], fr[5], "_dark" if far_dark else ""],
					fr[0], fr[1], fr[2], fr[3], fr[4], fr[5], far_dark)
			mf.set_surface_override_material(1, _rim_mat(rim_style, rim_col, true))
		sp.add_child(mf)
		_lod(mi, 0.0, wnear)
		_lod(mf, wnear, DRAW_DISTANCE)
		add_child(wn)  # wheels stay level when the body rolls
		_wheels.append(wn)
		_spinners.append(sp)
		_wheel_rs.append(wr)
		_gone.append(false)
		_calipers.append(null)
		# the brake calliper is on the knuckle: it steers with the wheel, but does not turn with it
		if factory and own_parts.has("calipers"):
			var cp: Array = _nearest_part(own_parts.calipers, wn.position)
			var mc := MeshInstance3D.new()
			mc.mesh = cp[0]
			dress(mc)
			mc.position = (cp[1] as Vector3) - wn.position
			_lod(mc, 0.0, wnear)
			wn.add_child(mc)
			_calipers[_calipers.size() - 1] = mc
		elif not wkit.is_empty() and wkit[1] != null:
			# the design's own brake calliper, where its disc is
			var kc := MeshInstance3D.new()
			kc.mesh = wkit[1]
			kc.material_override = _car_shader_mat("caliper|" + cal_col, {"base_color": Color(cal_col), "metallic": 0.1,
				"roughness": 0.3, "coat": 0.8, "reflect_amount": 0.7, "reflect_f0": 0.05})
			var csz := wheel_kit_size()
			kc.scale = Vector3(ww / float(csz.width) * mirror, rim_r / float(csz.rim), rim_r / float(csz.rim))
			_lod(kc, 0.0, wnear)
			wn.add_child(kc)
			_calipers[_calipers.size() - 1] = kc
		elif not kit.get("truck", false):
			# brake caliper: curving round the disc behind the spokes
			var cal := MeshInstance3D.new()
			cal.mesh = _caliper_mesh(kit.r * rim_frac * 0.8, 0.055)
			cal.material_override = _car_shader_mat("caliper|" + cal_col, {"base_color": Color(cal_col), "metallic": 0.1,
				"roughness": 0.3, "coat": 0.8, "reflect_amount": 0.7, "reflect_f0": 0.05})
			var outward := signf(p[0])
			cal.position = Vector3(outward * (ww / 2.0 - 0.012 - 0.085 + 0.045), 0.0, 0.0)
			cal.rotation.x = 0.35
			_lod(cal, 0.0, LOD_NEAR)
			wn.add_child(cal)
			_calipers[_calipers.size() - 1] = cal

	if style.has("plate") or style.has("badge"):
		var py: float = kit.get("plate_y", 0.6)
		if style.has("plate"):
			if CarLettering.has_design(String(style.get("badge", ""))) and not kit.get("truck", false):
				# a car of the garage, a boss or the police has one plate for good: its characters stand off the plate
				# (sized to the plate, and in the middle of the opening of its frame, which is wider at the bottom)
				var rp: Dictionary = kit.get("rear_plate", {})
				var pm := CarLettering.plate(String(style.plate), float(rp.y) + float(rp.h) * PLATE_RIM * 0.2 if not rp.is_empty() else py,
					float(kit.get("plate_z", 0.02)) - 0.0055, CarLettering.plate_cap(float(rp.get("h", 0.1))))
				_body.add_child(pm)
				_lod(pm, 0.0, 45.0)
				_plate_label = pm
				# ...and the same characters on the front plate, where the model has one (it was a blank white
				# rectangle, the first thing you see of your car in the garage)
				var fp: Dictionary = kit.get("front_plate", {})
				if not fp.is_empty():
					var fm := CarLettering.plate(String(style.plate), float(fp.y) + float(fp.h) * PLATE_RIM * 0.2, 0.0, CarLettering.plate_cap(float(fp.h)))
					fm.rotation.y = PI
					fm.position.z = float(fp.z) - 0.0005   # (standing off the plate as the rear's do)
					_body.add_child(fm)
					_lod(fm, 0.0, 45.0)
					_front_plate_label = fm
			else:
				# (the traffic's plates are new for every car: printed)
				var pl := Label3D.new()
				pl.text = style.plate
				pl.font = Fonts.file(CarLettering.PLATE_FONT)
				pl.font_size = 48
				pl.pixel_size = 0.0019
				pl.modulate = Color("#1b2a4a")
				pl.outline_size = 0
				pl.position = Vector3(0, py, kit.get("plate_z", 0.024))
				if kit.get("truck", false) and kit.has("rear_plate"):
					pl.position = Vector3(0, float(kit.rear_plate.y), float(kit.rear_plate.z) + 0.003)   # (on the plate's face)
				_body.add_child(pl)
				_plate_label = pl
				_lod(pl, 0.0, 45.0)
				var fp: Dictionary = kit.get("front_plate", {})
				if not fp.is_empty():   # ...and on the front plate, where the body has an upright one
					var fl := pl.duplicate() as Label3D
					fl.rotation.y = PI
					fl.position = Vector3(float(fp.x), float(fp.y), float(fp.z) - 0.004)
					_body.add_child(fl)
					_front_plate_label = fl
					_lod(fl, 0.0, BADGE_RANGE)
		if style.has("badge"):
			# the car's name: real letters, set into the tail (CarLettering)
			for mi: MeshInstance3D in CarLettering.badge(shape_id, String(style.badge)):
				_body.add_child(mi)
				_lod(mi, 0.0, BADGE_RANGE)
				_badge_parts.append(mi)
	if String(style.get("livery", "")) == "police" and POLICE_LIVERY.has(shape_id):
		# POLICE along the front doors, on both sides
		var lv: Dictionary = POLICE_LIVERY[shape_id]
		var side := _side_x(body.mesh as ArrayMesh, _surface_names, float(lv.name_y), float(lv.name_z))
		for mi: MeshInstance3D in CarLettering.door("POLICE", side, float(lv.name_y), float(lv.name_z)):
			_body.add_child(mi)
			_lod(mi, 0.0, 60.0)
			_badge_parts.append(mi)
	if style.has("fleet") and kit.get("truck", false):
		# the haulier's name along both sides of the trailer
		var acc := Color(style.get("accent", "#f3f5ef"))
		var ink := acc.lightened(0.2) if acc.get_luminance() < 0.5 else Color("#1b1e23")
		for mi: MeshInstance3D in CarLettering.fleet(String(style.fleet), ink, shape.w / 2.0 + 0.026, 2.95, -3.9):
			_body.add_child(mi)
			_lod(mi, 0.0, 90.0)

	# soft contact shadow so cars sit on the road even beyond the shadow distance
	var sh := MeshInstance3D.new()
	sh.mesh = _shadow()
	sh.material_override = _shadow_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.scale = Vector3(shape.w + 0.7, 1.0, shape.l + 0.9)
	sh.position = Vector3(0, 0.02, -shape.l / 2.0)
	add_child(sh)
	_shadow_mi = sh
	# headlight pool on the road ahead, shown at dusk (shared material, see set_night)
	var beam := MeshInstance3D.new()
	beam.mesh = _beam()
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.scale = Vector3(shape.w * 6.5, 1.0, 36.0)
	beam.position = Vector3(0, 0.035, -shape.l + 0.1)  # starts at the lamps, reaches forward
	beam.visible = night > 0.01
	beam.add_to_group("car_beams")
	add_child(beam)
	_set_draw_distance(self)
	_axles = _find_axles()


## Where the axles are, from the wheels' hubs as built (the knuckles): x the rear axle's distance forward of the rear
## bumper (the model's origin), y the distance from it to the front axle (the wheelbase), m. The drift tune's car turns
## about its centre of mass, which lies between them (DriftModel.cg_b).
func axles() -> Vector2:
	return _axles


func _find_axles() -> Vector2:
	if _wheels.is_empty():
		return Vector2(0.9, shape.get("l", 4.4) * 0.6)
	var back := -INF   # (the body runs forward to -l: the rear wheels have the biggest z)
	var front := INF
	for wn in _wheels:
		back = maxf(back, wn.position.z)
		front = minf(front, wn.position.z)
	var zr := 0.0
	var zf := 0.0
	var nr := 0
	var nf := 0
	for wn in _wheels:   # (the pair at each end: a hub or two a few mm off the other's line is the same axle)
		if wn.position.z > back - 0.3:
			zr += wn.position.z
			nr += 1
		if wn.position.z < front + 0.3:
			zf += wn.position.z
			nf += 1
	zr /= float(nr)
	zf /= float(nf)
	return Vector2(-zr, zr - zf)


static func _beam() -> ArrayMesh:
	if _beam_mesh == null:
		# a flat strip from the front bumper (z = 0, v = 0) forward to z = -1
		# (v = 1); scaled per car. UVs set by hand so the cone's narrow end is
		# always at the lamps.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var vs := [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 0, -1), Vector3(-0.5, 0, -1)]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uvs[k])
			st.add_vertex(vs[k])
		_beam_mesh = st.commit()
		# soft beam: fades out to both sides and towards the far end, brightest
		# a few metres ahead of the bumper
		var img := Image.create(64, 256, false, Image.FORMAT_RGBA8)
		for y in 256:
			var along := float(y) / 255.0  # image row = v: 0 at the lamps .. 1 at the far end
			var fz := smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.55, 1.0, along))
			var half := lerpf(0.1, 1.0, pow(along, 0.6))  # a cone: narrow at the lamps, fanning out ahead
			for x in 64:
				var across := absf(float(x) / 63.0 - 0.5) * 2.0
				var fx := 1.0 - smoothstep(half * 0.45, half, across)
				img.set_pixel(x, y, Color(1.0, 0.92, 0.76, 0.42 * fx * fz))
		var tex := ImageTexture.create_from_image(img)
		_beam_mat = StandardMaterial3D.new()
		_beam_mat.albedo_texture = tex
		_beam_mat.albedo_color = Color(1, 1, 1, night)
		_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _beam_mesh


const DAY_ENV := {"env_zenith": Color(0.16, 0.33, 0.58), "env_horizon": Color(0.93, 0.9, 0.84)}
const DUSK_ENV := {"env_zenith": Color(0.1, 0.11, 0.22), "env_horizon": Color(0.86, 0.48, 0.32)}


## Dusk for every car at once: k = 0 (day) .. 1 (dusk). Headlights and tail
## lights glow brighter, light pools appear on the road ahead of every car,
## and the paint and glass reflect a dusk sky. sun_dir points at the sun.
static var _sun_dir := Vector3(-0.545, 0.53, 0.65)


static var _env_zenith: Color = DAY_ENV.env_zenith
static var _env_horizon: Color = DAY_ENV.env_horizon


static func _dusk_params(m: ShaderMaterial) -> void:
	if m.shader == null or not (m.shader in [_paint_shader, _paint_shader_2s, _glass_shader, _glass_cracked_shader]):
		return   # (a model's materials are the two-sided paint shader: they follow the sky too)
	m.set_shader_parameter("env_zenith", _env_zenith)
	m.set_shader_parameter("env_horizon", _env_horizon)
	m.set_shader_parameter("env_sun_dir", _sun_dir)


## The time of day for every car at once: k = how far the lights are on
## (0 day .. 1 night), sun_dir points at the sun (or moon), and the paint and
## glass reflect a sky of zenith/horizon colours.
static func set_night(k: float, sun_dir: Vector3, zenith: Color = DAY_ENV.env_zenith, horizon: Color = DAY_ENV.env_horizon) -> void:
	var was_on := night > 0.01
	night = k
	_sun_dir = sun_dir
	_env_zenith = zenith
	_env_horizon = horizon
	_beam()
	_beam_mat.albedo_color = Color(1, 1, 1, k)
	lamp(Color("#fff6d8"), 2.0).emission_energy_multiplier = lerpf(2.0, 7.0, k)
	for on in [false, true]:
		_tail_mat(on)   # (each takes up `night` itself)
	_chmsl_mat()
	for blue in [false, true]:   # (a police light bar's lit lamps, red and blue, if there are any)
		if _mats.has("lightbar|lamp|%s|lit" % blue):
			_bar_lamp(blue, "lit")
	for lv in LENS_GLOW:
		_tail_lens(lv)
	for key in _mats:
		if String(key).begins_with("plate_lamp|"):
			(_mats[key] as ShaderMaterial).set_shader_parameter("lamp_glow", PLATE_LAMP * k)
	_lamp_far_mat()
	_lamp_halo_mat()
	for halo in [false, true]:
		_headlens_mat(halo).emission_energy_multiplier = lerpf(2.2, 6.0, k)
	for bl in _beam_lamps:
		(bl[0] as ShaderMaterial).set_shader_parameter("lamp_glow", (bl[1] as Vector3) * lerpf(float(bl[2]), 1.0, k))
	if _mirror_mat:
		_mirror_mat.albedo_color = Color.WHITE.lerp(Color(0.22, 0.22, 0.25), k)
	for key in _mats:
		var m: Variant = _mats[key]
		if m is ShaderMaterial:
			_dusk_params(m as ShaderMaterial)
			if (m as ShaderMaterial).shader == _inner_shader:
				(m as ShaderMaterial).set_shader_parameter("dim", lerpf(1.0, 0.2, k))
	if was_on != (k > 0.01):
		var tree := Engine.get_main_loop() as SceneTree
		if tree:
			for n in tree.get_nodes_in_group("car_beams") + tree.get_nodes_in_group("car_halos"):
				(n as Node3D).visible = k > 0.01


## Keep the full-detail body and wheels at any distance (the player's car:
## the replay's trackside camera zooms in on it from far away).
func force_detail() -> void:
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and n.has_meta("lod"):
			var gi := n as GeometryInstance3D
			if gi.visibility_range_begin > 0.0:
				gi.visible = false  # the light version is never needed
			else:
				gi.visibility_range_end = DRAW_DISTANCE
		for c in n.get_children():
			stack.append(c)


const FLEETS := ["NORTHLINE FREIGHT", "PRAIRIE HAULAGE", "BLUE RIDGE LOGISTICS", "IRONWAY CARGO", "COASTAL MOVERS", "SUMMIT EXPRESS", "REDROCK TRANSPORT"]
const MAKES := ["ARCO", "NOVA", "CIVITA", "LUMEN", "VEGA", "ORIX", "TERRA", "KITE", "MERIT", "AXON"]


# The rims a traffic vehicle may have (repeats make a style more likely), by body type: what traffic_style picks from, and
# what warm_wheels makes the wheels of before they are needed.
const TRAFFIC_RIMS_CAR := ["hubcap", "5spoke", "5spoke", "multi", "multi", "double", "aero", "twist10", "y5"]
const TRAFFIC_RIMS_VAN := ["steel", "hubcap"]


## The rim styles a traffic vehicle of this body type can have, each once.
static func traffic_rims(shape: String) -> Array:
	var all: Array = ["steel"] if shape == "truck" else (TRAFFIC_RIMS_VAN if shape == "van" else TRAFFIC_RIMS_CAR)
	var out: Array = []
	for r in all:
		if not out.has(r):
			out.append(r)
	return out


## Make the body kit of a kind of car (and its distant light version) now, so that it is there when the first one is built.
static func warm_kit(shape: String, style := {}) -> void:
	_kit(shape, style, false)
	_kit(shape, style, true)


## Make what the police car adds to its body now (where its light bar and door lettering go, the bar itself, the lettering),
## so that a pursuit does not build them in the middle of a race.
static func warm_police(shape := "sedan") -> void:
	var kit := _kit(shape)
	var spot := _roof_spot(kit.body as ArrayMesh, kit.surfaces)
	_lightbar_mesh(float(spot.y) - float(spot.foot))
	for blue in [false, true]:
		for level in ["lit", "dim", "off"]:
			_bar_lamp(blue, level)
	if POLICE_LIVERY.has(shape):
		var lv: Dictionary = POLICE_LIVERY[shape]
		_side_x(kit.body as ArrayMesh, kit.surfaces, float(lv.name_y), float(lv.name_z))
	CarLettering.warm_door("POLICE")


## Make the wheel meshes (near and far) of a body in one rim style now. `style` is the car's own style, for a body (a boss's
## car) whose kit and rims come from it; traffic has the plain kit.
static func warm_wheels(shape: String, rim: String, style := {}) -> void:
	var kit := _kit(shape, style)
	if rim == "factory":
		rim = "5spoke"   # (a body with wheels of its own: they came with its kit; this is the stand-in if it has none)
	# (a workshop design: loaded now, its tyre made for this car; not on the lorry, which keeps its own steel wheels, as
	# build() has it)
	var designed := not bool(kit.get("truck", false)) and not wheel_kit(rim).is_empty() and WHEEL_FAR.has(rim)
	var seen := {}
	for p in kit.get("wheels", []):
		var ww: float = p[2] if p.size() > 2 else float(kit.ww)
		var frac := float(kit.get("rim_frac", 0.66))
		if not seen.has(ww):
			seen[ww] = true
			# (the far wheel as build() asks for it: its sizes rounded so that cars of about one size share one)
			if designed:
				_designer_tyre(float(kit.r), float(kit.r) * frac, ww)
				_wheel_mesh_design_far(rim, snappedf(float(kit.r), 0.005), snappedf(ww, 0.005), snappedf(frac, 0.01))
			else:
				_wheel_mesh(float(kit.r), ww, rim, frac)
				_wheel_mesh(snappedf(float(kit.r), 0.005), snappedf(ww, 0.005), rim, snappedf(frac, 0.01), true)


## The look of one traffic vehicle: its wheels, number plate and badge (and
## a haulier's livery on lorries), so no two cars on the road are identical.
static func traffic_style(shape: String) -> Dictionary:
	var letters := "ABCDEFGHJKLMNPRSTUVWXYZ"
	var plate_text := ""
	for k in 3:
		plate_text += letters[randi() % letters.length()]
	plate_text += " %03d" % (randi() % 1000)
	var st := {"plate": plate_text}
	match shape:
		"truck":
			st.rim = "steel"
			st.accent = ["#f3f5ef", "#d9a21b", "#b5322a", "#1f4e8c", "#2e7d32", "#1b1e23"].pick_random()
			st.fleet = FLEETS.pick_random()
		"van":
			st.rim = TRAFFIC_RIMS_VAN.pick_random()
			st.badge = MAKES.pick_random()
		_:
			st.rim = TRAFFIC_RIMS_CAR.pick_random()
			st.rim_color = ["#c3c8ce", "#c3c8ce", "#9aa0a6", "#2a2c30", "#d6d9dc", "#5b5f64"].pick_random()
			st.caliper = ["#55595e", "#55595e", "#2a2c30", "#9b1c1c"].pick_random()
			st.badge = MAKES.pick_random()
	return st


## The tail lamps hand over from the detailed ones (_tails) to the light body's (_tails_far) and the far quads (_lamp_far)
## at one distance: Godot measures a visibility range from the centre of each instance's box, and the detailed lamps' box
## (every vertex of the lens, the third brake light's hood with them) sat half a metre forward of the far ones', so
## between the two hand-overs neither was drawn and every car's lamps blinked dim as it passed 23-25 m. One box for all
## three (it holds each of them, so none is culled early): tools/lamp_test.gd checks they switch together.
## The far quads (and their glow) grow in by the distance to that box's centre, _lamp_box_c, as the hand-over is measured.
func _share_lamp_box() -> void:
	var box := AABB()
	var gis: Array[GeometryInstance3D] = []
	for gi: GeometryInstance3D in [_tails, _tails_far, _lamp_far]:
		if gi == null or (gi as MeshInstance3D).mesh == null:
			continue
		var m := (gi as MeshInstance3D).mesh
		var b: AABB = (m as ArrayMesh).custom_aabb if m is ArrayMesh and (m as ArrayMesh).custom_aabb.has_volume() else m.get_aabb()
		box = b if gis.is_empty() else box.merge(b)
		gis.append(gi)
	if gis.size() >= 2:
		for gi in gis:
			gi.custom_aabb = box
	if _lamp_far:   # (one of gis: alone, the box is its own)
		_lamp_box_c = box.get_center()
		for mi in [_lamp_far, _lamp_halo]:
			if mi:
				mi.set_instance_shader_parameter("box", _lamp_box_c)


## Draw gi only between `begin` and `end` metres from the camera.
func _lod(gi: GeometryInstance3D, begin: float, end: float) -> void:
	gi.visibility_range_begin = begin
	gi.visibility_range_end = end
	gi.set_meta("lod", true)


func _set_draw_distance(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and not c.has_meta("lod"):
			var gi := c as GeometryInstance3D
			gi.visibility_range_end = DRAW_DISTANCE
			gi.visibility_range_end_margin = 0.0  # fully hidden by the depth fog there anyway
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_set_draw_distance(c)


func _light(m: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)
	return mi


## Tinted car glass: see-through head-on, a mirror of the sky at an angle.
static func _glass() -> Material:
	var key := "glass"
	if not _mats.has(key):
		if _glass_shader == null:
			_glass_shader = load("res://shaders/car_glass.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _glass_shader
		_mats[key] = m
	return _mats[key]


## The light body's glass, in a car with its own interior (build): opaque, as the light body has no cabin to see into,
## and toned as the detailed body's glass looks at the hand-over (a model's tinted glass, material_of: the dark cabin
## through it head-on, and the sky in it, reflect_amount 0.45 in car_glass, no stronger). _glass_solid, a van's and the
## lorry's, mirrored about twice as much of the sky at a slant and showed no cabin, so the glass darkened and turned blue as
## a car went past the hand-over. (Its reflection: about car_glass's, min(0.1 + 1.25 f, 1) x 0.45, as the paint shader's
## Fresnel from 0.14, x 0.5, with no clear coat: measured on the Comet's rear and side windows at 20 and 25 m.)
## What shows through the detailed glass it cannot show, but where a model's side windows show its own bodywork at a slant
## (its profile's "glass_body": [how much, from how far out across the body the side windows are, |x| in metres]; the
## Widowmaker's low, narrow cabin, through which its far side's door tops and buttress show), the side windows turn
## towards the paint's colour as they turn away from the eye (the shader's pearl, there only, cached per paint colour): a
## white Widowmaker's side window was dark grey from afar where up close it shows white. Its rear window and the glass
## over its engine, inside that, stay dark, as they are up close: at a slant from behind, they turn away from the eye as
## much as the side windows do.
static func _glass_far(paint := Color(0, 0, 0, 0), body: Array = []) -> Material:
	var params := {"base_color": Color("#1b1e23"), "metallic": 0.0, "roughness": 0.05, "coat": 0.0, "reflect_amount": 0.5, "reflect_f0": 0.14}
	if body.size() < 2 or float(body[0]) <= 0.0:
		return _car_shader_mat("glass_far", params)
	params["pearl"] = clampf(float(body[0]), 0.0, 1.0)
	params["pearl_from"] = float(body[1])
	params["pearl_color"] = paint.darkened(GLASS_BODY_SHADE)   # (seen through the tinted glass and across the cabin's shade)
	return _car_shader_mat("glass_far|%s|%.2f|%.2f" % [paint.to_html(false), float(body[0]), float(body[1])], params)


const GLASS_BODY_SHADE := 0.3


## Opaque dark glass for vans and trucks, whose bodies are closed boxes.
static func _glass_solid() -> Material:
	return _car_shader_mat("glass_solid", {"base_color": Color("#0c1116"), "metallic": 0.0, "roughness": 0.05, "coat": 0.5,
		"reflect_amount": 1.25, "reflect_f0": 0.07})


static var _shells := {}
const SHELL_STEP := 0.04


## The inside of an imported body, measured from its mesh: for each spot on
## the floor plan the lowest roof (or glass) overhead, and for each height
## along the car how far out the side walls are. Used to keep the cockpit
## inside bodywork it was not built for.
static func _shell(id: String) -> Dictionary:
	if _shells.has(id):
		return _shells[id]
	var pr: Dictionary = PROFILES.get(id, {})
	if pr.has("mesh") and not bake_mode:
		var f := FileAccess.open(pr.mesh, FileAccess.READ)  # (a baked shell needs no kit: it used to build one, with none of the car's flags, to measure)
		var b := _baked_shell(pr.mesh, f.get_length() if f else -1, Data.SHAPES[id])
		if not b.is_empty():
			_shells[id] = b
			return b
	var kit := _kit(id, {})
	var shell := _shell_of(kit.body, kit.surfaces, Data.SHAPES[id])
	_shells[id] = shell
	return shell


## Every vertex of a mesh moved inside a measured shell.
static func _clamp_mesh(m: ArrayMesh, shell: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for vi in vs.size():
			vs[vi] = _inside_shell(vs[vi], shell)
		arr[Mesh.ARRAY_VERTEX] = vs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_keep_arrays(out, Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## The measured shells of the imported bodies (see _shell_of), made once, here, by tools/bake_shells.gd and shipped with the
## game: measuring one means reading a body's whole mesh back from the graphics card and going over every one of its
## triangles in script, which took 60 to 150 ms for each body (a boss's: 0.2 to 0.7 s on a phone, in the middle of a race).
## A shell is for a mesh file and the size of the car (what it was measured for), and is only used if the file is the size
## it was when it was measured. The far lorry's window surround is baked with them (_truck_gaskets: 16 ms of script).
const SHELLS_FILE := "res://assets/models/car_shells.shells"
const SHELLS_VERSION := 1
static var bake_mode := false      # tools/bake_shells.gd: measure every shell (and surround) afresh, noted in baked_now
static var baked_now := {}
static var _baked := {}
static var _baked_ready := false


static func _shell_key(mesh_path: String, sh: Dictionary) -> String:
	return "%s|%.3f|%.3f" % [mesh_path, float(sh.l), float(sh.w)]


## The baked shell of a mesh file (`size` bytes long) for a car of this size, or {} if there is none to be trusted.
static func _baked_shell(mesh_path: String, size: int, sh: Dictionary) -> Dictionary:
	return _baked_entry(_shell_key(mesh_path, sh), size)


## What is baked under `key` for a mesh file `size` bytes long, or {} if nothing is to be trusted (or when baking).
static func _baked_entry(key: String, size: int) -> Dictionary:
	if bake_mode:
		return {}
	if not _baked_ready:
		_baked_ready = true
		var f := FileAccess.open_compressed(SHELLS_FILE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f != null:
			var d: Variant = f.get_var()
			if d is Dictionary and int((d as Dictionary).get("version", 0)) == SHELLS_VERSION:
				_baked = (d as Dictionary).get("shells", {})
	var e: Variant = _baked.get(key)
	if e is Dictionary and int((e as Dictionary).get("size", -1)) == size:
		return e
	return {}


## The shell of a body made from a mesh file: the baked one, or measured now (and noted, when baking).
static func _shell_of_file(mesh_path: String, size: int, body: ArrayMesh, names: Array, sh: Dictionary) -> Dictionary:
	var b := _baked_shell(mesh_path, size, sh)
	if not b.is_empty():
		return b
	var shell := _shell_of(body, names, sh)
	if bake_mode:
		var e := shell.duplicate()
		e["size"] = size
		baked_now[_shell_key(mesh_path, sh)] = e
	return shell


static func _shell_of(body: ArrayMesh, names: Array, sh: Dictionary) -> Dictionary:
	var L: float = sh.l
	var hw: float = sh.w / 2.0
	var nd := int(L / SHELL_STEP) + 2
	var nx := int(hw / SHELL_STEP) + 2
	var ny := int(2.4 / SHELL_STEP) + 2
	var top := PackedFloat32Array()
	top.resize(nd * nx)
	top.fill(99.0)
	var side := PackedFloat32Array()
	side.resize(nd * ny)
	side.fill(99.0)
	var back := PackedFloat32Array()  # per (x, height): where the tail panel or rear window is
	back.resize(nx * ny)
	back.fill(-99.0)
	for si in body.get_surface_count():
		if not names[si] in ["paint", "cargo", "glass", "gloss", "dark"]:
			continue  # wheel wells, lamps and plates are not cabin walls
		var arr := body.surface_get_arrays(si)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var Nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			var a := V[I[t]]
			var b := V[I[t + 1]]
			var c := V[I[t + 2]]
			var n := (Nn[I[t]] + Nn[I[t + 1]] + Nn[I[t + 2]]).normalized()
			var ymin := minf(a.y, minf(b.y, c.y))
			var ymax := maxf(a.y, maxf(b.y, c.y))
			if ymax < 0.7:
				continue
			var d0 := int(-maxf(a.z, maxf(b.z, c.z)) / SHELL_STEP)
			var d1 := int(-minf(a.z, minf(b.z, c.z)) / SHELL_STEP) + 1
			if n.y > 0.55:  # roof, windscreen and bonnet seen from inside (side glass is a wall)
				var x0 := int(minf(absf(a.x), minf(absf(b.x), absf(c.x))) / SHELL_STEP)
				var x1 := int(maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) / SHELL_STEP) + 1
				for di in range(maxi(d0, 0), mini(d1, nd - 1) + 1):
					for xi in range(maxi(x0, 0), mini(x1, nx - 1) + 1):
						var k := di * nx + xi
						top[k] = minf(top[k], ymin)
			if n.z > 0.4 and d1 * SHELL_STEP < 1.3:  # tail panel and rear window, seen from inside
				var dmax := -minf(a.z, minf(b.z, c.z))
				var bx0 := int(minf(absf(a.x), minf(absf(b.x), absf(c.x))) / SHELL_STEP)
				var bx1 := int(maxf(absf(a.x), maxf(absf(b.x), absf(c.x))) / SHELL_STEP) + 1
				var by0 := int(ymin / SHELL_STEP)
				var by1 := int(ymax / SHELL_STEP) + 1
				for xi in range(maxi(bx0, 0), mini(bx1, nx - 1) + 1):
					for yi in range(maxi(by0, 0), mini(by1, ny - 1) + 1):
						var k3 := xi * ny + yi
						back[k3] = maxf(back[k3], dmax)
			if absf(n.x) > 0.45:  # side walls and side glass
				var ax := minf(absf(a.x), minf(absf(b.x), absf(c.x)))
				var y0 := int(ymin / SHELL_STEP)
				var y1 := int(ymax / SHELL_STEP) + 1
				for di in range(maxi(d0, 0), mini(d1, nd - 1) + 1):
					for yi in range(maxi(y0, 0), mini(y1, ny - 1) + 1):
						var k2 := di * ny + yi
						side[k2] = minf(side[k2], ax)
	return {"top": top, "side": side, "back": back, "nd": nd, "nx": nx, "ny": ny}


## The lowest roof or glass overhead within `r` of a point `x` across the car and
## `d` from the rear bumper (99 where there is none).
static func _top_over(shell: Dictionary, x: float, d: float, r := 0.1) -> float:
	var top: PackedFloat32Array = shell.top
	var nx: int = shell.nx
	var nd: int = shell.nd
	var best := 99.0
	for di in range(maxi(int((d - r) / SHELL_STEP), 0), mini(int((d + r) / SHELL_STEP) + 1, nd - 1) + 1):
		for xi in range(maxi(int((absf(x) - r) / SHELL_STEP), 0), mini(int((absf(x) + r) / SHELL_STEP) + 1, nx - 1) + 1):
			best = minf(best, top[di * nx + xi])
	return best


## How far in the side wall (or window) is, within `r` of height `y`, `d` from the rear.
static func _side_at(shell: Dictionary, d: float, y: float, r := 0.1) -> float:
	var side: PackedFloat32Array = shell.side
	var ny: int = shell.ny
	var nd: int = shell.nd
	var best := 99.0
	for di in range(maxi(int((d - r) / SHELL_STEP), 0), mini(int((d + r) / SHELL_STEP) + 1, nd - 1) + 1):
		for yi in range(maxi(int((y - r) / SHELL_STEP), 0), mini(int((y + r) / SHELL_STEP) + 1, ny - 1) + 1):
			best = minf(best, side[di * ny + yi])
	return best


## A cockpit point moved inside the measured shell (with a little clearance).
static func _inside_shell(v: Vector3, shell: Dictionary, m := 0.025) -> Vector3:
	var nd: int = shell.nd
	var nx: int = shell.nx
	var ny: int = shell.ny
	var di := clampi(int(-v.z / SHELL_STEP), 0, nd - 1)
	var xi := clampi(int(absf(v.x) / SHELL_STEP), 0, nx - 1)
	var t: float = (shell.top as PackedFloat32Array)[di * nx + xi]
	if t < 90.0 and v.y > t - m:
		v.y = t - m
	var yi := clampi(int(v.y / SHELL_STEP), 0, ny - 1)
	var sd: float = (shell.side as PackedFloat32Array)[di * ny + yi]
	if sd < 90.0 and absf(v.x) > sd - m:
		v.x = signf(v.x) * maxf(sd - m, 0.0)
	# and in front of the tail panel / rear window
	var xi2 := clampi(int(absf(v.x) / SHELL_STEP), 0, nx - 1)
	var bk: float = (shell.back as PackedFloat32Array)[xi2 * ny + yi]
	if bk > -90.0 and -v.z < bk + m + 0.005 and -v.z < 1.3:
		v.z = -(bk + m + 0.005)
	return v


## Gloss-black trim: window surrounds, B-pillars, mirror arms.
static func _gloss() -> Material:
	return _car_shader_mat("gloss", {"base_color": Color("#0b0c0e"), "metallic": 0.0, "roughness": 0.18, "coat": 0.8,
		"coat_roughness": 0.04, "reflect_amount": 1.0, "reflect_f0": 0.05})


## Textured lamp lens (CarTextures) that glows and fades out with distance.
static func _lens(key: String, tex: Array, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex[0]
	m.emission_enabled = true
	m.emission_texture = tex[1]
	m.emission = Color.WHITE
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY  # glow only where the texture has LEDs
	m.emission_energy_multiplier = energy
	# satin lens: a glossy one mirrors the bright sky and washes the colour out to white
	m.roughness = 0.35
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 230.0
	m.distance_fade_max_distance = 110.0
	_mats[key] = m
	return m


static func _headlens_mat(halo := false) -> StandardMaterial3D:
	return _lens("headlens%s" % halo, CarTextures.headlight(halo), 2.2)


static func _grille_mat() -> StandardMaterial3D:
	var key := "grille"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = CarTextures.grille()[0]
		m.roughness = 0.45
		m.metallic = 0.35
		_mats[key] = m
	return _mats[key]


## The tail lamps' light: one red for every car's tail lamps, one brighter while braking (and the third brake light).
## Pure red, with no green in it: the tone mapping turns a red with any green in it orange, then peach, then white, the
## brighter it is. So a lamp is only so bright, and braking shows mostly as more of it lighting (its whole lens: _tail_lens).
## set_night turns both up after dark, enough to glow. Even pure red slides orange past about 1.2, and after dark the glow
## (_lamp_halo_mat) adds to the lamp where it is brightest: so braking is only a little brighter by day, and at night
## hardly at all, both low enough that a braking lamp, glow and all, stays red (its green under a fifth of its red).
## Braking shows as its whole lens lighting brighter and a wider glow round it.
const TAIL_RED := Color(1.0, 0.0, 0.015)
const TAIL_GLOW := [0.6, 0.9]     # the tail lamps by day, at night
const BRAKE_GLOW := [1.15, 0.95]   # ...and braking
const LENS_GLOW := {"off": [0.0, 0.0], "lit": [0.1, 0.5], "brake": [0.85, 0.75]}   # their lens (_tail_lens)
const FAR_GLOW := [[0.55, 1.0], [1.6, 1.2]]   # the far lamps (_lamp_far_mat): tail, braking; by day, at night (as the near ones look)


static func _tail_mat(on: bool) -> StandardMaterial3D:
	var key := "tail_lamp|%s" % on
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#4a060c")   # (dark red: the sun does not lift it to orange; its light is its own)
		m.roughness = 0.2
		m.emission_enabled = true
		m.emission = TAIL_RED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	var g: Array = BRAKE_GLOW if on else TAIL_GLOW
	(_mats[key] as StandardMaterial3D).emission_energy_multiplier = lerpf(g[0], g[1], night)
	return _mats[key]


## The third brake light (the lamp and the lit copy of its lens over it): the braking red, drawn after the glass. Many
## stand just inside the rear window, and drawn before it they took its tint and the sky in it over them (and the lens
## its own sky), and read pink by day. As a see-through material (that it is not: alpha 1) it is drawn after the glass,
## which leaves no depth, and still behind the roof that does.
static func _chmsl_mat() -> StandardMaterial3D:
	var key := "tail_lamp|chmsl"
	if not _mats.has(key):
		var m := _tail_mat(true).duplicate() as StandardMaterial3D
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 1
		_mats[key] = m
	(_mats[key] as StandardMaterial3D).emission_energy_multiplier = _tail_mat(true).emission_energy_multiplier
	return _mats[key]


## The third brake light's housing while it is not lit, where it stands inside the rear window (_brake_off: the same copy
## of its lens that lights while braking): a dark red lens, drawn after the glass as the lit one is. Drawn before it, on
## the body, the glass's tint and the sky in it lay over the lens and it read as a mauve line under the roof's edge by day.
static func _chmsl_off_mat() -> StandardMaterial3D:
	var key := "tail_lamp|chmsl_off"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#3c0509")
		m.roughness = 0.3
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 1
		_mats[key] = m
	return _mats[key]


## The tail lamps' lens: red glass (in the car paint shader, so it mirrors the sky as glass does) with the lamp's light
## behind it: "off" never lit (the third brake light's housing, reflectors low on a bumper), "lit" with the tail lamps
## (a faint glow by day, a glowing lamp at night), "brake" while braking. Shared by every car.
static func _tail_lens(level: String) -> ShaderMaterial:
	var m := _car_shader_mat("tail_lens|" + level, {"base_color": Color("#640812"), "metallic": 0.0, "roughness": 0.08, "coat": 1.0,
		"coat_roughness": 0.03, "reflect_amount": 1.0, "reflect_f0": 0.04, "metal_tint": 0.0}, true)
	var g: Array = LENS_GLOW[level]
	m.set_shader_parameter("lamp_glow", Vector3(TAIL_RED.r, TAIL_RED.g, TAIL_RED.b) * lerpf(g[0], g[1], night))
	return m


## The rear number plate of a model, lit at night by the plate lamp over it (the model's own plate material, glowing a warm
## white as the headlights come on: set_night).
const PLATE_LAMP := Vector3(1.0, 0.9, 0.75) * 0.35


static func _plate_lamp(full: String) -> Material:
	var key := "plate_lamp|" + full
	if not _mats.has(key):
		var src := material_of(full)
		if not src is ShaderMaterial:
			return src
		_mats[key] = (src as ShaderMaterial).duplicate()
	(_mats[key] as ShaderMaterial).set_shader_parameter("lamp_glow", PLATE_LAMP * night)
	return _mats[key]


## The far tail lamps' material (shaders/car_lamp_far.gdshader), shared; each car says whether it is braking.
static func _lamp_far_mat() -> ShaderMaterial:
	var key := "lamp_far"
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/car_lamp_far.gdshader")
		m.set_shader_parameter("lamp_color", Vector3(TAIL_RED.r, TAIL_RED.g, TAIL_RED.b))
		_mats[key] = m
	var lm := _mats[key] as ShaderMaterial
	lm.set_shader_parameter("level_tail", lerpf(FAR_GLOW[0][0], FAR_GLOW[0][1], night))
	lm.set_shader_parameter("level_brake", lerpf(FAR_GLOW[1][0], FAR_GLOW[1][1], night))
	return lm


## The glow round lit tail lamps after dark (shaders/car_lamp_halo.gdshader), shared: none by day, and braking brings
## more of it and further out rather than a brighter (and, tone mapped, oranger) lamp. It is brightest on the lamp, so it
## adds to the lamp's own light there: enough to read as a lamp's light, not so much that a braking lamp slides orange.
const HALO_GLOW := [0.15, 0.28]   # at night: on the tail lamps, braking


static func _lamp_halo_mat() -> ShaderMaterial:
	var key := "lamp_halo"
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/car_lamp_halo.gdshader")
		m.set_shader_parameter("lamp_color", Vector3(TAIL_RED.r, TAIL_RED.g, TAIL_RED.b))
		_mats[key] = m
	var hm := _mats[key] as ShaderMaterial
	hm.set_shader_parameter("level_tail", HALO_GLOW[0] * night)
	hm.set_shader_parameter("level_brake", HALO_GLOW[1] * night)
	return hm


static func _shadow() -> PlaneMesh:
	if _shadow_mesh == null:
		_shadow_mesh = PlaneMesh.new()
		_shadow_mesh.size = Vector2(1, 1)
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.62))
		g.set_color(1, Color(0, 0, 0, 0.0))
		g.add_point(0.55, Color(0, 0, 0, 0.45))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_texture = tex
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return _shadow_mesh


func set_brake(on: bool) -> void:
	if on == _braking:
		return
	_braking = on
	if _lamps_out:
		return   # (smashed lamps stay dark: break_lamps)
	_dress_tails(on)
	if _brake_mi:
		_brake_mi.visible = on
	if _brake_far:
		_brake_far.visible = on
	if _brake_off:
		_brake_off.visible = not on
	for mi in [_lamp_far, _lamp_halo]:
		if mi:
			mi.set_instance_shader_parameter("lit", 1.0 if on else 0.0)


## The tail lamps' materials, lit or braking: the lamps and their lens, near and (the lens) on the light body.
func _dress_tails(on: bool) -> void:
	var lens := _tail_lens("brake" if on else "lit")
	for i in _tails.mesh.get_surface_count():
		_tails.set_surface_override_material(i, lens if i == _tail_lens_i else _tail_mat(on and i != _tail_keep_i))
	if _tails_far:
		_tails_far.material_override = _tail_mat(on)
	if _far_mi and _far_lens_i >= 0:
		_far_mi.set_surface_override_material(_far_lens_i, lens)


## dir: -1 left, 1 right, 0 off. lit toggles the blink phase.
func set_signal(dir: int, lit: bool) -> void:   # (dir 2: both, the hazard lights)
	var l := (dir < 0 or dir == 2) and lit
	var r := dir > 0 and lit
	if l != _sig_l.visible:
		_sig_l.visible = l
	if r != _sig_r.visible:
		_sig_r.visible = r


## Lean the body (not the wheels) for a sense of weight when steering.
var _roll := 0.0
var _pitch := 0.0
var _bob := 0.0
var _droop := Vector2.ZERO  # (pitch, roll) the body sags by when a wheel is missing
var _body_xf := Transform3D(Basis(Vector3.INF, Vector3.INF, Vector3.INF), Vector3.INF)  # what the body node was last given (nothing yet)


func set_roll(r: float) -> void:
	_roll = r
	_pose_body()


## Roll and pitch about the car's middle at wheel-hub height (like real
## suspension), so the arches stay round the wheels instead of the whole
## body swinging about its rear bumper on the ground.
func _pose_body() -> void:
	if _body == null or shape.is_empty():
		return
	var xf: Transform3D
	var pitch := _pitch + _droop.x
	var roll := _roll + _droop.y
	if pitch == 0.0 and roll == 0.0:
		xf = Transform3D(Basis.IDENTITY, Vector3(0, _bob, 0))  # (what the general case comes to, without the trigonometry: traffic never leans)
	else:
		var pivot := Vector3(0.0, _wheel_r, -float(shape.l) * 0.5)
		var b := Basis.from_euler(Vector3(-pitch, 0.0, roll))
		xf = Transform3D(b, pivot - b * pivot + Vector3(0, _bob, 0))
	if xf != _body_xf:  # a car standing still is not moved again every frame
		_body_xf = xf
		_body.transform = xf


var _tag_pop: Label3D
var _tag_tween: Tween


## A boss's score message, floating above its name tag.
func show_tag_pop(text: String) -> void:
	if _tag_pop == null:
		_tag_pop = Label3D.new()
		_tag_pop.font = Fonts.display()
		_tag_pop.font_size = 56
		_tag_pop.pixel_size = 0.011
		_tag_pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag_pop.no_depth_test = true
		_tag_pop.modulate = Color("#ffb347")
		_tag_pop.outline_modulate = Color("#3a0d0d")
		_tag_pop.outline_size = 14
		add_child(_tag_pop)
	_tag_pop.text = text
	_tag_pop.position = Vector3(0, shape.t + 2.3, -shape.l / 2.0)
	_tag_pop.modulate.a = 1.0
	_tag_pop.outline_modulate.a = 1.0
	if _tag_tween:
		_tag_tween.kill()
	_tag_tween = create_tween()
	_tag_tween.tween_interval(0.9)
	_tag_tween.tween_property(_tag_pop, "modulate:a", 0.0, 0.5)
	_tag_tween.parallel().tween_property(_tag_pop, "outline_modulate:a", 0.0, 0.5)


## Crash pose: the car on its wheels, turned about its middle by `heading`
## (radians, + = nose to the right) wherever it slides, with its body rolled
## (`roll`, + = right side up) and pitched (`pitch`, + = nose down) on its
## springs (Wreck works out both). `x` is where the middle of the car is across
## the road and `z0` where its rear bumper is along the scene's z (0 for the
## player, who is always at the origin).
func set_crash_pose(x: float, heading: float, z0 := 0.0, roll := 0.0, pitch := 0.0) -> void:
	var b := Basis(Vector3.UP, -heading)
	var mid := Vector3(0.0, 0.0, -float(shape.l) / 2.0)
	transform = Transform3D(b, Vector3(x, 0.0, z0 - float(shape.l) / 2.0) - b * mid)
	_roll = roll
	_pitch = pitch
	_pose_body()


## Straight again after a crash pose.
func clear_crash_pose() -> void:
	rotation = Vector3.ZERO
	clear_lean()


## The body level on its springs again (a wreck's lean taken off, as when the replay goes back to before it was hit).
func clear_lean() -> void:
	if _roll != 0.0 or _pitch != 0.0:
		_roll = 0.0
		_pitch = 0.0
		_pose_body()


## World positions of the four tyre contact patches.
func wheel_contacts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in _wheels.size():
		if not _gone[i]:
			out.append(_wheels[i].global_position - global_transform.basis.y * _wheel_rs[i])
	return out


# ---------------------------------------------------------------- damage

## The meshes of the shell that a crash dents (the body, its light version, the tail and signal lamps).
func damage_targets() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in [_body_mi, _far_mi, _tails, _tails_far, _sig_l, _sig_r, _cabin_mi]:
		if mi != null and is_instance_valid(mi):
			out.append(mi)
	# the lettering is pressed in with the panel it stands on, and does not hang in the air over a dent
	for mi in _badge_parts:
		if is_instance_valid(mi):
			out.append(mi)
	if _plate_label is MeshInstance3D and is_instance_valid(_plate_label):
		out.append(_plate_label as MeshInstance3D)
	if _front_plate_label is MeshInstance3D and is_instance_valid(_front_plate_label):
		out.append(_front_plate_label as MeshInstance3D)
	return out


## What crashes have done to this car (made at the first knock).
func damage() -> CarDamage:
	if dmg == null:
		dmg = CarDamage.new(self)
	return dmg


## Where the glass is, in the car's space: "front" (the windscreen), "rear" or "side" (+1 right, -1 left).
func glass_spot(which: String, side := 1.0) -> Vector3:
	var pr: Dictionary = PROFILES.get(_shape_id, {})
	var w: float = shape.w
	var l: float = shape.l
	var t: float = shape.t
	if pr.has("gh"):
		var g: Array = pr.gh
		var mid: float = (float(g[4]) + float(g[5])) * 0.5
		match which:
			"front":
				return Vector3(0.0, mid - 0.04, -(float(g[1]) - 0.4))
			"rear":
				return Vector3(0.0, float(g[4]) + 0.14, -(float(g[0]) + 0.1))
			_:
				return Vector3(side * w * 0.5 * float(g[6]), mid, -(float(g[0]) + float(g[1])) * 0.5)
	match which:
		"front":
			return Vector3(0.0, t * 0.78, -l * 0.4)
		"rear":
			return Vector3(0.0, t * 0.78, -l * 0.12)
		_:
			return Vector3(side * w * 0.5, t * 0.75, -l * 0.28)


## A window cracks round `p` (0.2 a star, 1 shattered). Two can be cracked at once (the cracked-glass shader draws
## both). The first crack gives this car glass of its own, with the cracked-glass shader; until then every car's glass
## is the one plain shared material, with no per-car parameters in it.
func crack_glass(p: Vector3, amount: float) -> void:
	if _glass_cracked == null:
		if _glass_cracked_shader == null:
			_glass_cracked_shader = load("res://shaders/car_glass_cracked.gdshader")
		_glass_cracked = ShaderMaterial.new()
		_glass_cracked.shader = _glass_cracked_shader
		_dusk_params(_glass_cracked)  # (the sky it reflects is the one the shared glass reflects now)
		_glass_cracked_key = "glass_cracked|%d" % get_instance_id()
		_mats[_glass_cracked_key] = _glass_cracked  # (so set_night keeps its sky up to date)
		for pair in [[_body_mi, _surface_names], [_far_mi, _surface_names_far]]:
			var mi: MeshInstance3D = pair[0]
			if mi == null:
				continue
			var names: Array = pair[1]
			for i in names.size():
				if String(names[i]) == "glass":
					mi.set_surface_override_material(i, _glass_cracked)
	var slot := "crack_a" if _cracks % 2 == 0 else "crack_b"
	var cv := Vector4(p.x, p.y, p.z, clampf(amount, 0.0, 1.0))
	_crack_vals[_cracks % 2] = cv
	_cracks += 1
	_glass_cracked.set_shader_parameter(slot, cv)


func _exit_tree() -> void:
	if _glass_cracked_key != "":
		_mats.erase(_glass_cracked_key)


func _enter_tree() -> void:
	if _glass_cracked_key != "":
		_mats[_glass_cracked_key] = _glass_cracked


## A smashed front: the headlamps and the tail lamps go dark and dull.
func break_lamps() -> void:
	if _lamps_out:
		return
	_lamps_out = true
	var dull := mat(Color("#2a1f1c"), 0.0, 0.5)
	for pair in [[_body_mi, _surface_names], [_far_mi, _surface_names_far]]:
		var mi: MeshInstance3D = pair[0]
		if mi == null:
			continue
		var names: Array = pair[1]
		for i in names.size():
			if String(names[i]) in ["head", "headlens"]:
				mi.set_surface_override_material(i, dull)
	if _tails:
		_tails.material_override = mat(Color("#3a1210"), 0.0, 0.5)
	if _tails_far:
		_tails_far.material_override = mat(Color("#3a1210"), 0.0, 0.5)
	if _far_mi and _far_lens_i >= 0:
		_far_mi.set_surface_override_material(_far_lens_i, mat(Color("#3a1210"), 0.0, 0.5))
	if _brake_mi:
		_brake_mi.visible = false
	if _brake_far:
		_brake_far.visible = false
	if _brake_off:
		_brake_off.visible = true
	for mi in [_lamp_far, _lamp_halo]:
		if mi:
			mi.set_instance_shader_parameter("lit", -1.0)


## The number plate comes off with a hard knock.
func lose_plate() -> void:
	_plate_lost = true
	if _plate_label:
		_plate_label.visible = false


## What crashes have done to this car, as plain numbers that can be saved: the dents, the cracked windows, whether
## the lamps are out and the number plate gone, and which wheels have come off. (Empty: not a mark on it.)
func damage_state() -> Dictionary:
	var out := {}
	if dmg != null and not dmg.dents.is_empty():
		out["dents"] = dmg.state()
	var cracks: Array = []
	for cv: Vector4 in _crack_vals:
		if cv.w > 0.0:
			cracks.append([CarDamage._q(cv.x), CarDamage._q(cv.y), CarDamage._q(cv.z), CarDamage._q(cv.w)])
	if not cracks.is_empty():
		out["glass"] = cracks
	if _lamps_out:
		out["lamps"] = true
	if _plate_lost:
		out["plate"] = true
	var gone: Array = []
	for i in _gone.size():
		if _gone[i]:
			gone.append(i)
	if not gone.is_empty():
		out["wheels"] = gone
	return out


## Put saved damage back on a freshly built car (a record as Save keeps it: damage_state's numbers and `wear`). The
## dents are pressed in on the worker threads, so they show a moment after the car does. `smoke`: a badly damaged
## car smokes under the bonnet (for a car that is about to drive).
func restore_damage(rec: Dictionary, smoke := false) -> void:
	if rec.is_empty():
		return
	var wear := clampf(CarDamage.num(rec.get("wear")), 0.0, 1.0)
	if rec.get("dents") is Array:
		var d := damage()
		d.restore(rec.dents as Array)
		d.level = maxf(d.level, wear * 2.0)
	if rec.get("glass") is Array:
		for row in (rec.glass as Array):
			if row is Array and (row as Array).size() >= 4:
				var f: Array = row
				crack_glass(Vector3(CarDamage.num(f[0]), CarDamage.num(f[1]), CarDamage.num(f[2])), clampf(CarDamage.num(f[3]), 0.0, 1.0))
	if rec.get("lamps", false):
		break_lamps()
	if rec.get("plate", false):
		lose_plate()
	if rec.get("wheels") is Array:
		for i in (rec.wheels as Array):
			if i is float or i is int:
				set_wheel_gone(int(i))
	if smoke and wear >= 0.6:
		start_smoke(false)


func wheel_count() -> int:
	return _wheels.size()


func wheel_gone(i: int) -> bool:
	return i >= 0 and i < _gone.size() and _gone[i]


## The wheel nearest a point in the car's space (-1 if they have all come off).
func nearest_wheel(p: Vector3) -> int:
	var best := -1
	var best_d := 1e9
	for i in _wheels.size():
		if _gone[i]:
			continue
		var d := Vector2(_wheels[i].position.x - p.x, _wheels[i].position.z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


## Take wheel i off the car. Returns it (a node with its tyre and rim, in the car's own space, its world
## transform kept) for the game to fling down the road, or null. The car sags at that corner.
func detach_wheel(i: int) -> Node3D:
	if i < 0 or i >= _wheels.size() or _gone[i]:
		return null
	var wn := _wheels[i]
	var gone_front: bool = wn.position.z < -float(shape.l) * 0.5
	var side := signf(wn.position.x)
	_gone[i] = true
	var xf := wn.global_transform
	remove_child(wn)
	if _calipers[i]:
		(_calipers[i] as Node3D).visible = false
	# the body sags towards the corner that has lost its wheel
	_droop += Vector2((-0.03 if gone_front else 0.03), side * 0.035)
	_pose_body()
	wn.transform = xf  # (outside the tree: the game puts it in the world and keeps this transform)
	return wn


## A wheel that came off in an earlier crash (see restore_damage): out of sight, and the car sags at that corner.
func set_wheel_gone(i: int) -> void:
	if i < 0 or i >= _wheels.size() or _gone[i]:
		return
	var wn := _wheels[i]
	var gone_front: bool = wn.position.z < -float(shape.l) * 0.5
	var side := signf(wn.position.x)
	_gone[i] = true
	wn.visible = false
	if _calipers[i]:
		(_calipers[i] as Node3D).visible = false
	_droop += Vector2((-0.03 if gone_front else 0.03), side * 0.035)
	_pose_body()


## Smoke (and, when badly damaged, flames) from under the bonnet.
func start_smoke(heavy: bool) -> void:
	if _smoke_fx == null:
		_smoke_fx = _make_engine_smoke()
		add_child(_smoke_fx)
		_smoke_fx.position = Vector3(0.0, float(shape.t) * 0.66, -float(shape.l) * 0.78)
	_smoke_fx.emitting = true
	if heavy and _fire_fx == null:
		_fire_fx = _make_engine_fire()
		add_child(_fire_fx)
		_fire_fx.position = _smoke_fx.position
		_fire_fx.emitting = true


static var _puff_tex: Texture2D


static func _puff() -> Texture2D:
	if _puff_tex == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		g.width = 64
		g.height = 64
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		g.gradient = gr
		_puff_tex = g
	return _puff_tex


func _make_engine_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.7
	p.local_coords = false  # the smoke is left behind as the car drives on
	p.direction = Vector3(0, 1, 0.5)
	p.spread = 18.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, 0.9, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(1.0, 1.7))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.16, 0.17, 0.7))
	grad.set_color(1, Color(0.35, 0.35, 0.36, 0.0))
	p.color_ramp = grad
	var m := QuadMesh.new()
	m.size = Vector2(1.1, 1.1)
	p.mesh = m
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _puff()
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.billboard_keep_scale = true
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	p.material_override = mt
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_engine_fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.55
	p.local_coords = true
	p.direction = Vector3(0, 1, 0.2)
	p.spread = 14.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.7
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.78, 0.25, 0.95))
	grad.add_point(0.45, Color(1.0, 0.36, 0.08, 0.7))
	grad.set_color(1, Color(0.2, 0.05, 0.02, 0.0))
	p.color_ramp = grad
	var m := QuadMesh.new()
	m.size = Vector2(0.8, 0.8)
	p.mesh = m
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _puff()
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.billboard_keep_scale = true
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	p.material_override = mt
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Pitch the body: positive dips the nose (braking), negative squats (accelerating).
func set_pitch(p: float) -> void:
	_pitch = p
	_pose_body()


## Turn the wheels for a car travelling at v m/s.
func spin(v: float, dt: float) -> void:
	_spin = fmod(_spin - v / _wheel_r * dt, TAU)
	if _body:
		_road += v * dt
		var k := minf(v / 30.0, 1.0)
		_bob = (0.005 * sin(_road * 1.3 + _phase) + 0.0025 * sin(_road * 4.1 + _phase * 2.0)) * k
		_pose_body()
	if _wheel_front.size() != _wheels.size():
		var front_z := 0.0  # the wheels at the front axle are the ones that steer
		for wn in _wheels:
			front_z = minf(front_z, wn.position.z)
		_wheel_front.clear()
		for wn in _wheels:
			_wheel_front.append(wn.position.z < front_z + 0.6)
	if _spin == _applied_spin and _wheel_steer == _applied_steer:
		return  # nothing turned since last time
	_applied_spin = _spin
	# the wheels turn on their knuckles, and the front knuckles steer (with the brake callipers on them)
	var b_spin := Basis(Vector3.RIGHT, _spin)
	var steered := _wheel_steer != _applied_steer
	_applied_steer = _wheel_steer
	var b_steer := Basis(Vector3.UP, -_wheel_steer)
	for i in _wheels.size():
		if _gone[i]:
			continue
		_spinners[i].basis = b_spin
		if steered and _wheel_front[i]:
			_wheels[i].basis = b_steer


## Turn the front wheels to a road-wheel angle (radians, + = right).
func set_wheel_steer(a: float) -> void:
	_wheel_steer = a


# ---------------------------------------------------------------- first-person

## The body node, which carries roll and pitch. First-person cameras ride on it.
func body_node() -> Node3D:
	return _body


var _eye_cache := Vector3.INF


## Driver's eye position in car space. The seat goes where the roof is highest
## and the head just clears it (with room to spare for the body to pitch), as
## far forward as it takes to see a good stretch of road over the dash.
func cockpit_eye() -> Vector3:
	if _eye_cache != Vector3.INF:
		return _eye_cache
	var pr: Dictionary = PROFILES.get(_shape_id, PROFILES.sedan)
	if pr.has("eye") and _own_cabin:   # (a model with its own interior: where its seat and steering wheel put the driver's eyes)
		_eye_cache = Vector3(float(pr.eye[0]), float(pr.eye[1]), float(pr.eye[2]))
		return _eye_cache
	if not pr.has("gh"):
		return Vector3(-0.42, 1.72, -3.95)
	var g: Array = pr.gh
	var ex: float = -0.36 * float(shape.w) / 1.84
	var shell := _shell(_shape_id)
	var best := Vector3.INF
	var best_score := -1e9
	for k in 36:
		var dist := 0.9 + 0.05 * (k % 12)            # from the eye to the windscreen base
		var xs: float = [1.0, 0.85, 0.7][k / 12]     # seat a little towards the middle if the roof is domed
		var d: float = g[1] - dist                   # from the rear bumper
		var roof := _top_over(shell, ex * xs, d, 0.11)
		if roof > 90.0:
			continue
		var y_head := roof - 0.15                    # the head is 10 cm above the eye, with 5 cm to spare
		var y_cowl: float = float(g[4]) - 0.03 + tan(deg_to_rad(6.5)) * dist  # eye height for a 6.5 degree view over the cowl
		# in a low car sit as high as the roof allows (1 cm to spare for the head) rather than lose the road behind the dash
		var y := y_head if y_head >= y_cowl else minf(y_cowl, roof - 0.11)
		var score: float = y - 3.0 * maxf(y_cowl - y, 0.0) - 0.2 * absf(dist - 1.15) - 1.2 * (1.0 - xs) * absf(ex)
		if score > best_score:
			best_score = score
			best = Vector3(ex * xs, y, -d)
	if best == Vector3.INF:
		var y: float = float(pr.eye_y) + 0.035 if pr.has("eye_y") else minf(g[4] + 0.38, g[5] - 0.16)
		best = Vector3(ex, y, -(g[1] - float(pr.get("eye_back", 1.2))))
	# and clear of the door and pillar beside it
	var sd := _side_at(shell, -best.z, best.y, 0.1)
	if sd < 90.0 and absf(best.x) > sd - 0.14:
		best.x = -maxf(sd - 0.14, 0.25)
	_eye_cache = best
	return best


## Bonnet camera position in car space.
func hood_eye() -> Vector3:
	var pr: Dictionary = PROFILES.get(_shape_id, PROFILES.sedan)
	if not pr.has("gh"):
		return Vector3(0, 1.62, -4.75)
	var d: float = pr.gh[1] + 0.3
	return Vector3(0, _station_at(pr.body, d, 1) + 0.2, -d)


## A prism along x: the convex polygon `pts` (z, y pairs) swept from x0 to x1, closed at both ends.
static func _prism(st: SurfaceTool, pts: Array, x0: float, x1: float) -> void:
	var n := pts.size()
	var c := Vector2.ZERO
	for p in pts:
		c += p as Vector2
	c /= n
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var e := b - a
		var nz := Vector2(e.y, -e.x)
		if nz.dot((a + b) / 2.0 - c) < 0.0:
			nz = -nz
		nz = nz.normalized()
		_quad(st, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x), Vector3(0, nz.y, nz.x))
	var p0: Vector2 = pts[0]
	for k in range(1, n - 1):
		var pa: Vector2 = pts[k]
		var pb: Vector2 = pts[k + 1]
		_tri(st, Vector3(x0, p0.y, p0.x), Vector3(x0, pa.y, pa.x), Vector3(x0, pb.y, pb.x), Vector3.LEFT, Vector3.LEFT, Vector3.LEFT)
		_tri(st, Vector3(x1, p0.y, p0.x), Vector3(x1, pa.y, pa.x), Vector3(x1, pb.y, pb.x), Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT)


## An arched hood over the instrument dials: a squared-off arch (a superellipse)
## standing on y0, swept from z_near (the face the dials sit on) back to z_far,
## its crown at top_near / top_far.
static func _pod(st: SurfaceTool, cx: float, hw: float, z_near: float, z_far: float, y0: float, top_near: float, top_far: float) -> void:
	var rings := 4
	var segs := 14
	var prev: Array = []
	for r in rings + 1:
		var f := float(r) / rings
		var z := lerpf(z_near, z_far, f)
		var h := maxf(lerpf(top_near, top_far, f) - y0, 0.02)
		var ring: Array = []
		for s in segs + 1:
			var th := PI * s / segs
			var cs := cos(th)
			ring.append(Vector3(cx + hw * signf(cs) * pow(absf(cs), 0.571), y0 + h * pow(sin(th), 0.571), z))
		if r == 0:  # the face the dials sit on
			for s in segs:
				_tri(st, Vector3(cx, y0, z), ring[s], ring[s + 1], Vector3.BACK, Vector3.BACK, Vector3.BACK)
		else:
			for s in segs:
				var a: Vector3 = prev[s]
				var b: Vector3 = prev[s + 1]
				var c: Vector3 = ring[s + 1]
				var d: Vector3 = ring[s]
				var mid := (a + b + c + d) / 4.0
				_quad(st, a, b, c, d, Vector3((mid.x - cx) / hw, (mid.y - y0) / h, 0.0).normalized())
		prev = ring


## Box oriented along a segment (seat belts, levers).
static func _strap(st: SurfaceTool, a: Vector3, b: Vector3, w: float, t: float) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	_box(st, (a + b) / 2.0, Vector3(w, (b - a).length(), t), Basis(x, y, z))


## Each car's own cabin (by body type). Colours: leather, insert (seat
## centres), stitch, ambient (light lines), trim (door cards and console),
## dash, strip (the dash trim strip: aluminium, wood, carbon...), carpet,
## liner (headliner), accent (cage, wheel marker). seats: "comfort" or
## "bucket". wheel: "round", "flat" (flat-bottomed) or "yoke" (flat top and
## bottom); spokes = spoke angles; hub = "box" or "round". screen: "wide",
## "tablet" (a tall floating tablet) or "retro" (a small radio); pods = small
## extra gauges on the dash top; two_tone = lower dash in the leather colour;
## cage = a roll hoop behind the seats. dials = [accent (rings, mph scale), numerals, needle]. vents: "rect", "round"
## or "strip"; strip_kind: the finish of the dash strip ("brushed", "carbon", "wood" or "paint"); bezel: "chrome" or "dark"
## dial rings. The dial faces and the screen's map are baked art (tools/make_cockpit_art.py), the rest is CabinParts.
## Imported cars keep the cabin style of the generated body they replaced.
const CABIN_ALIAS := {"kestrel": "hatch", "bruiser": "muscle", "copperhead": "fastback", "halcyon": "super", "static": "rcoupe", "marshal": "msedan", "lastexit": "hyper", "vanta": "sedan"}
const CABINS := {
	"hot_hatch": {"vents": "round", "strip_kind": "carbon", "leather": "#23262b", "insert": "#2f62b0", "stitch": "#5a9bff", "ambient": "#3d8bff", "strip": "#3b4047", "wheel": "flat", "screen": "tablet",
		"dials": ["#5a9bff", "#e6e6e6", "#ff4a2a"], "accent": "#5a9bff"},
	"sport_sedan": {"vents": "round", "strip_kind": "brushed", "leather": "#1b1b1d", "insert": "#2a2a2d", "stitch": "#d0202a", "ambient": "#ff3b30", "strip": "#8d939a", "wheel": "round", "marker": "#d0202a", "screen": "wide",
		"dials": ["#ff3b30", "#e6e6e6", "#ff3b30"], "seats": "bucket", "accent": "#d0202a"},
	"compact": {"vents": "round", "strip_kind": "paint", "leather": "#1c1c1e", "insert": "#d9a21b", "stitch": "#f5c52e", "ambient": "#f5c52e", "strip": "#d9a21b", "wheel": "flat", "marker": "#f5c52e", "screen": "wide",
		"dials": ["#f5c52e", "#f5c52e", "#ffffff"], "seats": "bucket", "accent": "#f5c52e"},
	"coupe": {"vents": "round", "strip_kind": "brushed", "leather": "#1c1c1e", "insert": "#3a3b3f", "stitch": "#c41a1a", "ambient": "#ff3b30", "strip": "#4a4e55", "trim": "#232427", "wheel": "round", "marker": "#c41a1a",
		"screen": "wide", "dials": ["#e6e6e6", "#e6e6e6", "#ff3b30"], "seats": "bucket", "liner": "#2a2b2e", "accent": "#c41a1a"},
	"hatch": {"vents": "rect", "strip_kind": "paint", "leather": "#4a4e55", "insert": "#6a7078", "stitch": "#2aa198", "ambient": "#2aa198", "strip": "#5a5f66", "trim": "#3a3d42", "dash": "#25272b", "wheel": "round", "spokes": [0.35, 2.79, 1.5708, 1.5708],
		"screen": "retro", "dials": ["#e6e6e6", "#e6e6e6", "#ff4a2a"], "liner": "#7a7c80"},
	"sedan": {"vents": "rect", "strip_kind": "wood", "bezel": "chrome", "leather": "#b8a488", "insert": "#c8b69a", "stitch": "#8a7458", "ambient": "#fff2d8", "strip": "#6b4a2e", "trim": "#8a7860", "carpet": "#3a3228", "wheel": "round", "spokes": [0.3, 2.84, 1.2, 1.94], "hub": "round",
		"screen": "wide", "dials": ["#fff2d8", "#fff2d8", "#ff4a2a"], "two_tone": true, "liner": "#a8a090"},
	"muscle": {"vents": "round", "strip_kind": "brushed", "bezel": "chrome", "leather": "#161616", "insert": "#1e1e1e", "stitch": "#e8e8e8", "ambient": "#ffb02e", "strip": "#c9ced3", "wheel": "round", "spokes": [0.0, 3.14159, 1.5708], "spoke_metal": true, "hub": "round", "thin_rim": true,
		"screen": "retro", "pods": 3, "dials": ["#e8e8e8", "#e8e8e8", "#ff3b2a"], "accent": "#e8e8e8"},
	"super": {"vents": "strip", "strip_kind": "carbon", "leather": "#d8dce2", "insert": "#aab8c8", "stitch": "#2ad0e8", "ambient": "#2ad0e8", "strip": "#1c1e22", "trim": "#2a2d32", "wheel": "flat", "marker": "#2ad0e8", "screen": "tablet",
		"dials": ["#2ad0e8", "#e6e6e6", "#2ad0e8"], "seats": "bucket", "liner": "#3a3c40", "accent": "#2ad0e8"},
	"fastback": {"vents": "round", "strip_kind": "brushed", "bezel": "chrome", "leather": "#6a3a1e", "insert": "#7c4826", "stitch": "#f08a2a", "ambient": "#f08a2a", "strip": "#3a3d42", "trim": "#2c2420", "wheel": "round", "spokes": [0.0, 3.14159, 1.5708], "spoke_metal": true, "hub": "round",
		"screen": "retro", "pods": 3, "dials": ["#f08a2a", "#e8e8e8", "#ff3b2a"], "accent": "#f08a2a"},
	"msedan": {"vents": "strip", "strip_kind": "carbon", "leather": "#17181b", "insert": "#22252b", "stitch": "#2f7fe8", "ambient": "#2f7fe8", "strip": "#1c1e22", "wheel": "flat", "marker": "#2f7fe8", "screen": "wide",
		"dials": ["#e6e6e6", "#e6e6e6", "#ff3b2a"], "seats": "bucket", "accent": "#2f7fe8"},
	"rcoupe": {"vents": "strip", "strip_kind": "paint", "leather": "#1a1b1e", "insert": "#1f8fe8", "stitch": "#1fa3ff", "ambient": "#1fa3ff", "strip": "#1fa3ff", "wheel": "flat", "marker": "#f3f5ef", "screen": "tablet", "pods": 1,
		"dials": ["#1fa3ff", "#f3f5ef", "#f3f5ef"], "seats": "bucket", "liner": "#2a2c30", "accent": "#1fa3ff"},
	"hyper": {"vents": "round", "strip_kind": "carbon", "leather": "#8e1420", "insert": "#1a1a1c", "stitch": "#e8c84a", "ambient": "#ff2a2a", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "yoke", "marker": "#e8c84a", "screen": "tablet",
		"dials": ["#ff2a2a", "#e8c84a", "#e8c84a"], "seats": "bucket", "cage": true, "liner": "#1e1f22", "accent": "#b0122a"},
	# the ten bosses added last: each its own, after the colours of its own interior (tools/garage/boss_cars.js)
	"overdrive": {"vents": "round", "strip_kind": "brushed", "leather": "#26272a", "insert": "#3a3c40", "stitch": "#c8c8c8", "ambient": "#ff8a2a", "strip": "#3a3d42", "trim": "#232427", "wheel": "round", "spokes": [0.0, 3.14159, 1.5708], "hub": "round",
		"screen": "retro", "pods": 3, "dials": ["#f2f2ee", "#e8e8e8", "#ff5a1a"], "seats": "bucket", "accent": "#c62828"},
	"blackice": {"vents": "rect", "strip_kind": "carbon", "leather": "#1a1a1c", "insert": "#2a1416", "stitch": "#c8102e", "ambient": "#ff2a2a", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "flat", "marker": "#c8102e", "screen": "wide",
		"dials": ["#ff2a2a", "#e8e8e8", "#ff2a2a"], "seats": "bucket", "accent": "#c8102e"},
	"risingsun": {"vents": "round", "strip_kind": "carbon", "bezel": "chrome", "leather": "#1c1c1e", "insert": "#2a2b2e", "stitch": "#c8102e", "ambient": "#ff3b30", "strip": "#1c1e22", "trim": "#232427", "wheel": "round", "marker": "#c8102e", "screen": "wide",
		"pods": 3, "dials": ["#ff3b30", "#e8e8e8", "#ff3b30"], "seats": "bucket", "accent": "#c8102e"},
	"kingpin": {"vents": "rect", "strip_kind": "carbon", "leather": "#141416", "insert": "#3a2c0c", "stitch": "#e8b10f", "ambient": "#e8b10f", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "flat", "marker": "#e8b10f", "screen": "tablet",
		"dials": ["#e8b10f", "#e8e8e8", "#e8b10f"], "seats": "bucket", "accent": "#e8b10f"},
	"knightfall": {"vents": "round", "strip_kind": "carbon", "bezel": "chrome", "leather": "#5a3a22", "insert": "#4a2e1a", "stitch": "#c9a227", "ambient": "#f0c060", "strip": "#1c1e22", "trim": "#2c2420", "wheel": "flat", "marker": "#c9a227", "screen": "wide",
		"dials": ["#c9a227", "#e8e8e8", "#e8e8e8"], "seats": "bucket", "accent": "#c9a227"},
	"silverarrow": {"vents": "round", "strip_kind": "carbon", "leather": "#1a1b1e", "insert": "#2a2b2e", "stitch": "#f5c400", "ambient": "#f5c400", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "flat", "marker": "#f5c400", "screen": "wide",
		"dials": ["#f5c400", "#e8e8e8", "#f5c400"], "seats": "bucket", "cage": true, "liner": "#1e1f22", "accent": "#f5c400"},
	"widowmaker": {"vents": "round", "strip_kind": "carbon", "leather": "#1a1a1c", "insert": "#232325", "stitch": "#f5c400", "ambient": "#f5c400", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "round", "marker": "#f5c400", "screen": "retro",
		"pods": 3, "dials": ["#e8e8e8", "#e8e8e8", "#ff5a1a"], "seats": "bucket", "cage": true, "liner": "#1e1f22", "accent": "#c8102e"},
	"sidewinder": {"vents": "strip", "strip_kind": "carbon", "leather": "#1a1a1c", "insert": "#5a0d10", "stitch": "#d4351c", "ambient": "#ff3b30", "strip": "#1c1e22", "trim": "#1e1f22", "wheel": "flat", "marker": "#d4351c", "screen": "tablet",
		"dials": ["#ff3b30", "#e8e8e8", "#ff3b30"], "seats": "bucket", "accent": "#d4351c"},
	"oldflame": {"vents": "round", "strip_kind": "carbon", "leather": "#a1121a", "insert": "#a1121a", "stitch": "#1a1a1a", "ambient": "#ff8a2a", "strip": "#1c1f23", "trim": "#1c1f23", "dash": "#262628", "wheel": "round", "spokes": [0.0, 3.14159, 1.5708], "hub": "round",
		"screen": "retro", "pods": 3, "dials": ["#e8e8e8", "#e8e8e8", "#ff8a2a"], "seats": "bucket", "accent": "#c4161c"},
	"apex": {"vents": "round", "strip_kind": "brushed", "bezel": "chrome", "leather": "#1d2a4a", "insert": "#16213a", "stitch": "#8aa8e8", "ambient": "#5a9bff", "strip": "#c9ced3", "trim": "#24314f", "wheel": "flat", "marker": "#c9ccd1", "screen": "wide",
		"dials": ["#8aa8e8", "#e8e8e8", "#ffffff"], "seats": "bucket", "accent": "#c9ccd1"},
}


## A swept tube along a closed loop in the wheel's plane: the steering-wheel
## rim. "flat" squares off the bottom, "yoke" the top as well.
static func _rim_mesh(kind: String, thin := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	var m := 8
	var rr := 0.012 if thin else 0.0165
	var path: Array[Vector3] = []
	for i in n:
		var th := TAU * i / n
		var p := Vector3(cos(th), 0, sin(th)) * 0.172
		if kind == "flat" or kind == "yoke":
			p.z = minf(p.z, 0.118)
		if kind == "yoke":
			p.z = maxf(p.z, -0.105)
		path.append(p)
	for i in n:
		var p0 := path[i]
		var p1 := path[(i + 1) % n]
		var t0 := (path[(i + 1) % n] - path[(i - 1 + n) % n]).normalized()
		var t1 := (path[(i + 2) % n] - path[i]).normalized()
		var b0 := t0.cross(Vector3.UP).normalized()
		var b1 := t1.cross(Vector3.UP).normalized()
		for j in m:
			var a0 := TAU * j / m
			var a1 := TAU * (j + 1) / m
			var n00 := b0 * cos(a0) + Vector3.UP * sin(a0)
			var n01 := b0 * cos(a1) + Vector3.UP * sin(a1)
			var n10 := b1 * cos(a0) + Vector3.UP * sin(a0)
			var n11 := b1 * cos(a1) + Vector3.UP * sin(a1)
			_tri(st, p0 + n00 * rr, p0 + n01 * rr, p1 + n11 * rr, n00, n01, n11)
			_tri(st, p0 + n00 * rr, p1 + n11 * rr, p1 + n10 * rr, n00, n11, n10)
	return st.commit()


## A full cabin for the player's car, built for the driver's-eye view. The roof,
## pillars and door tops are the body's own inner faces (see _inner_shell), so
## they sit exactly where the bodywork is. Everything else is laid out from the
## driver's eye so the road stays in view: the dash ends at the cowl's sight
## line, the instrument pod sits under that line and the wheel under the pod.
func build_interior() -> void:
	var pr: Dictionary = PROFILES.get(_shape_id, {})
	if pr.is_empty() or not pr.has("gh") or _steer_node:
		return
	var before := {}
	for c in _body.get_children():
		before[c] = true
	if _cabin_mi and not _own_cabin:  # the simple see-through cabin is replaced by the real one
		_cabin_mi.queue_free()
		_cabin_mi = null
	_build_interior()
	if _own_cabin:   # (the model's own interior stays, and is what shows from outside: see set_inside)
		_cockpit_parts.clear()
		for c in _body.get_children():
			if not before.has(c):
				_cockpit_parts.append(c)
		_inside = true
		set_inside(false)


func _build_interior() -> void:
	var pr: Dictionary = PROFILES.get(_shape_id, {})
	var g: Array = pr.gh
	var w: float = shape.w
	var hb: float = w / 2.0 * g[6] - 0.03     # inner half-width of the cabin
	var yb: float = g[4]                       # belt line
	var yr: float = g[5]                       # roof
	var rear_top: float = pr.body[0][1]
	var floor_y: float = minf(0.3, rear_top - 0.3) + 0.08
	var eye := cockpit_eye()
	var ex := eye.x
	var ez := eye.z
	var dz: float = -(g[1] - 0.05)            # windscreen base
	var zr: float = -g[0]                     # rear of the cabin
	var shell := _shell(_shape_id)
	# the real roof (or glass) height overhead at (x, z), measured from the body mesh
	var roof_at := func(x: float, z: float) -> float:
		var t := _top_over(shell, x, -z, 0.05)
		return t if t < 90.0 else yr

	var S := {}
	var cab: Dictionary = CABINS.get(CABIN_ALIAS.get(_shape_id, _shape_id), {})
	var bucket: bool = cab.get("seats", "comfort") == "bucket"
	var scr: String = cab.get("screen", "wide")
	var keys := ["carpet", "trim", "dash", "pad", "leather", "insert", "chrome", "alu", "vent", "screen", "red", "stitch", "ambient", "map", "route", "accent"]
	for k in keys:
		S[k] = _new_st()

	# --- shell: floor, firewall, rear wall, door cards
	_quad(S.carpet, Vector3(-hb, floor_y, zr), Vector3(hb, floor_y, zr), Vector3(hb, floor_y, dz + 0.15), Vector3(-hb, floor_y, dz + 0.15), Vector3.UP)
	_quad(S.carpet, Vector3(-hb, floor_y, dz + 0.15), Vector3(hb, floor_y, dz + 0.15), Vector3(hb, yb - 0.2, dz + 0.15), Vector3(-hb, yb - 0.2, dz + 0.15), Vector3.BACK)
	_quad(S.trim, Vector3(-hb, floor_y, zr - 0.01), Vector3(hb, floor_y, zr - 0.01), Vector3(hb, yb + 0.02, zr - 0.01), Vector3(-hb, yb + 0.02, zr - 0.01), Vector3.FORWARD)
	for sd in [-1.0, 1.0]:
		var x: float = sd * hb
		var inward := Vector3(-sd, 0, 0)
		_quad(S.trim, Vector3(x, floor_y, zr), Vector3(x, floor_y, dz + 0.1), Vector3(x, yb + 0.02, dz + 0.1), Vector3(x, yb + 0.02, zr), inward)
		_box(S.leather, Vector3(x - sd * 0.02, yb - 0.02, (zr + dz) / 2.0), Vector3(0.07, 0.09, absf(dz - zr)))      # upper door trim
		_box(S.leather, Vector3(x - sd * 0.05, yb - 0.27, ez + 0.05), Vector3(0.1, 0.05, 0.6))                      # armrest
		_box(S.dash, Vector3(x - sd * 0.075, yb - 0.24, ez - 0.12), Vector3(0.05, 0.02, 0.16))                      # window switches
		_box(S.chrome, Vector3(x - sd * 0.02, yb - 0.12, ez - 0.32), Vector3(0.03, 0.04, 0.12))                     # door handle
		_box(S.alu, Vector3(x - sd * 0.005, yb - 0.17, (ez + dz) / 2.0 + 0.2), Vector3(0.01, 0.015, absf(dz - ez) * 0.9))  # trim line
		_cyl(S.vent, Vector3(x - sd * 0.008, floor_y + 0.2, ez - 0.45), 0.09, 0.012, Vector3.RIGHT, 14)                  # speaker

	# --- dashboard
	var D := ez - dz                               # eye to the windscreen base
	var ypad := yb - 0.035                         # top of the dash where it meets the windscreen
	var zf := maxf(ez - 0.72, dz + 0.18)           # the instrument panel's face, towards the driver
	var yd := ypad - 0.14                          # level of the panel's fittings
	var hd: float = minf(hb, float(pr.get("dash_hw", hb)))
	var pad_y := func(z: float) -> float:
		return ypad - 0.07 * clampf((z - dz) / (zf - dz), 0.0, 1.0)
	var lower: SurfaceTool = S.leather if cab.get("two_tone", false) else S.dash
	# a soft-touch pad on top, sloping down towards the driver, over the dash body
	_prism(S.pad, [Vector2(dz, ypad), Vector2(zf, ypad - 0.07), Vector2(zf, ypad - 0.115), Vector2(dz, ypad - 0.045)], -hd, hd)
	_prism(S.dash, [Vector2(dz, ypad - 0.045), Vector2(zf, ypad - 0.115), Vector2(zf, ypad - 0.46), Vector2(dz, ypad - 0.46)], -hd, hd)
	var zs: float = dz + (zf - dz) * 0.9
	_box(S.stitch, Vector3(0, pad_y.call(zs) + 0.003, zs), Vector3(hd * 2.0 - 0.06, 0.004, 0.006))
	_box(lower, Vector3(0, yd - 0.3, zf - 0.2), Vector3(hb * 2.0, 0.18, 0.4))                  # lower dash
	CabinParts.trim_strip(_body, String(cab.get("strip_kind", "paint")), Color(String(cab.get("strip", "#8d939a"))), Vector3(0, yd - 0.11, zf + 0.005), Vector3(hb * 2.0 - 0.1, 0.025, 0.012))      # trim strip
	_box(S.ambient, Vector3(0, yd - 0.126, zf + 0.007), Vector3(hb * 2.0 - 0.12, 0.004, 0.006))  # ambient light line
	for sd in [-1.0, 1.0]:
		_box(S.ambient, Vector3(sd * (hb - 0.062), yd - 0.07, (zr + dz) / 2.0), Vector3(0.004, 0.004, absf(dz - zr) * 0.9))
	# infotainment: a wide screen in the dash, a tall floating tablet, or a small radio
	var sw := 0.25
	var shh := 0.145
	var sy := yd - 0.13
	var sz := zf + 0.021
	if scr == "tablet":
		sw = 0.17
		shh = 0.25
		sy = yd - 0.085
		sz = zf + 0.032
		_box(S.dash, Vector3(0, sy, sz - 0.008), Vector3(sw + 0.03, shh + 0.03, 0.014))  # the tablet's body, proud of the dash
	elif scr == "retro":
		sw = 0.17
		shh = 0.06
		sy = yd - 0.12
		for sd in [-1.0, 1.0]:  # tuning and volume knobs
			_cyl(S.chrome, Vector3(sd * 0.115, sy, sz + 0.012), 0.017, 0.024, Vector3.BACK, 12)
		for k in 5:  # preset buttons
			_box(S.chrome, Vector3(-0.064 + k * 0.032, sy - 0.05, sz + 0.004), Vector3(0.024, 0.014, 0.008))
	_box(S.trim, Vector3(-ex, yd - 0.3, zf - 0.04), Vector3(0.46, 0.16, 0.02))               # glovebox lid
	_box(S.chrome, Vector3(-ex + 0.17, yd - 0.25, zf - 0.025), Vector3(0.06, 0.015, 0.015))  # glovebox latch
	for sd in [-1.0, 1.0]:
		_box(S.dash, Vector3(sd * 0.36, yd - 0.32, zf - 0.02), Vector3(0.34, 0.14, 0.08))      # knee bolsters
	var vent_kind: String = cab.get("vents", "rect")
	if vent_kind == "strip":  # one slim vent right across the dash
		CabinParts.vent_strip(S, -(hb - 0.12), hb - 0.12, yd - 0.015, zf + 0.005)
	else:
		for vx in [-0.1, 0.1, -(hb - 0.14), hb - 0.14]:
			var c := Vector3(vx, yd - 0.02, zf + 0.005)
			if vent_kind == "round":
				CabinParts.vent_round(S, c, 0.04)
			else:
				CabinParts.vent_rect(S, c, 0.16, 0.075)
	CabinParts.defrost(S, hd - 0.12, pad_y.call(dz + 0.075) + 0.001, dz + 0.075)  # the demister slot against the windscreen
	# centre stack with screen, climate knobs and hazard switch
	_box(S.dash, Vector3(0, yd - 0.27, zf - 0.06), Vector3(0.32, 0.44, 0.16))
	_box(S.chrome, Vector3(0, sy, sz), Vector3(sw + 0.02, shh + 0.02, 0.004))
	CabinParts.screen(_body, Vector3(0, sy, sz + 0.0056), Vector2(sw, shh), _shape_id)  # the lit glass: a map, and the card the radio text prints on
	var knob_y := yd - 0.33 if scr != "tablet" else yd - 0.36
	for k in 3:
		CabinParts.knob(S, Vector3(-0.08 + k * 0.08, knob_y, zf + 0.025), 0.026)
	CabinParts.button_row(S, 0.0, knob_y - 0.065, zf + 0.022, 5, 0.052)
	_box(S.red, Vector3(0, knob_y + 0.075 if scr != "tablet" else knob_y + 0.05, zf + 0.024), Vector3(0.04, 0.025, 0.01))
	# extra gauges in small pods on the dash top (oil, volts, boost), kept low
	var pods: int = cab.get("pods", 0)
	for k in pods:
		var px := (k - (pods - 1) / 2.0) * 0.07
		var pz := zf - 0.1
		var pc := Vector3(px, pad_y.call(pz) + 0.004, pz)
		_cyl(S.dash, pc, 0.026, 0.05, Vector3.BACK, 14)
		_cyl(S.chrome, pc + Vector3(0, 0, 0.026), 0.025, 0.004, Vector3.BACK, 14)
		_cyl(S.vent, pc + Vector3(0, 0, 0.028), 0.021, 0.004, Vector3.BACK, 14)
		_box(S.red, pc + Vector3(0.005, 0.005, 0.032), Vector3(0.003, 0.018, 0.002), Basis(Vector3.BACK, -0.6 + k * 0.5))

	# --- the instrument pod: an arch over the dials, never rising above the sight
	# line from the eye over the cowl, so it cannot hide the road or the bonnet
	var tan_c := maxf((eye.y - ypad) / D, 0.06)
	var sight := func(z: float) -> float:
		return eye.y - tan_c * (ez - z) - 0.014
	var pod_y0: float = pad_y.call(zf) - 0.03
	_pod(S.dash, ex, 0.25, zf, zf - 0.3, pod_y0, sight.call(zf), sight.call(zf - 0.3))
	var y_dial: float = minf(eye.y - 0.72 * 0.33, float(sight.call(zf)) - 0.052 - 0.012)  # about 18 degrees below the eye
	var dial_tilt := atan2(eye.y - y_dial, ez - zf)   # the dials face the driver's eye
	# the steering column, rising from the dash to the wheel hub
	var hub := Vector3(ex, eye.y - 0.30 - (0.05 if cab.get("wheel", "round") == "yoke" else 0.0), ez - 0.55)  # (a yoke sits lower, so its top bar does not hide the speed readout)
	_strap(S.dash, Vector3(ex, ypad - 0.2, zf + 0.01), hub + Vector3(0, -0.04, -0.03), 0.1, 0.1)
	for sd in [-1.0, 1.0]:
		_strap(S.dash, hub + Vector3(sd * 0.05, -0.09, 0.0), hub + Vector3(sd * 0.17, -0.07, 0.03), 0.018, 0.018)  # stalks
	for k in 3:
		_box(S.alu, Vector3(ex - 0.12 + k * 0.1, floor_y + 0.12, ez - 0.7), Vector3(0.07, 0.1, 0.02), Basis(Vector3.RIGHT, -0.5))

	# --- centre console
	var cz0: float = zf + 0.02
	var cz1: float = ez + 0.5
	_box(S.trim, Vector3(0, (floor_y + yb - 0.42) / 2.0, (cz0 + cz1) / 2.0), Vector3(0.24, yb - 0.42 - floor_y, absf(cz1 - cz0)))
	_box(S.alu, Vector3(0, yb - 0.415, (cz0 + cz1) / 2.0), Vector3(0.25, 0.01, absf(cz1 - cz0)))
	_box(S.leather, Vector3(0, yb - 0.36, ez + 0.28), Vector3(0.22, 0.09, 0.42))  # armrest lid
	for k in 2:
		_cyl(S.vent, Vector3(-0.045 + k * 0.09, yb - 0.405, cz0 + 0.14), 0.035, 0.01, Vector3.UP, 12)  # cup holders
	_box(S.leather, Vector3(0, yb - 0.39, ez - 0.32), Vector3(0.13, 0.04, 0.16))  # shifter boot
	_strap(S.dash, Vector3(0.0, yb - 0.4, ez - 0.02), Vector3(0.0, yb - 0.3, ez + 0.16), 0.045, 0.06)  # handbrake
	_box(S.chrome, Vector3(0.0, yb - 0.27, ez + 0.2), Vector3(0.02, 0.02, 0.03))

	# --- front seats
	var cushion_top: float = floor_y + 0.27
	for sx in [ex, -ex]:
		_box(S.dash, Vector3(sx, floor_y + 0.06, ez + 0.05), Vector3(0.4, 0.06, 0.45))                      # rails and base
		_box(S.leather, Vector3(sx, cushion_top - 0.07, ez + 0.03), Vector3(0.46, 0.14, 0.5))
		_box(S.insert, Vector3(sx, cushion_top + 0.005, ez + 0.03), Vector3(0.28, 0.01, 0.44))               # insert
		for q in 5:  # quilting
			_box(S.stitch, Vector3(sx, cushion_top + 0.011, ez - 0.17 + q * 0.1), Vector3(0.28, 0.002, 0.006))
		for sd in [-1.0, 1.0]:
			_box(S.leather, Vector3(sx + sd * 0.21, cushion_top - 0.01 + (0.025 if bucket else 0.0), ez + 0.03),
				Vector3(0.07, 0.17 if bucket else 0.12, 0.48))  # cushion bolster (deeper on bucket seats)
		var back := Basis(Vector3.RIGHT, 0.2)
		# fit the seat under the roof or rear window: the backrest and headrest shrink on low cars
		var room: float = minf(yr - 0.08, float(roof_at.call(sx, ez + 0.46)) - 0.05) - cushion_top
		var hh: float = clampf(room * 0.27, 0.1, 0.19)
		var bh: float = clampf(room - hh - 0.08, 0.3, 0.62)
		var bc := Vector3(sx, cushion_top + bh / 2.0 - 0.01, ez + 0.3)
		_box(S.leather, bc, Vector3(0.48, bh, 0.12), back)
		_box(S.insert, bc + back.z * -0.065, Vector3(0.28, bh - 0.12, 0.01), back)
		for q in 6:
			_box(S.stitch, bc + back.z * -0.071 + back.y * (-bh / 2.0 + 0.08 + q * (bh - 0.16) / 5.0), Vector3(0.28, 0.006, 0.002), back)
		for sd in [-1.0, 1.0]:
			_box(S.leather, bc + back.x * sd * 0.22 + back.z * (-0.075 if bucket else -0.05), Vector3(0.07, bh - 0.06, 0.15 if bucket else 0.1), back)  # back bolster
		var top: Vector3 = bc + back.y * (bh / 2.0)
		if bucket:
			# one-piece shell: the headrest grows out of the backrest, with harness slots and shoulder wings
			_box(S.leather, top + back.y * (hh / 2.0 + 0.01), Vector3(0.3, hh + 0.04, 0.11), back)
			_box(S.insert, top + back.y * (hh / 2.0 + 0.01) + back.z * -0.058, Vector3(0.18, hh - 0.03, 0.006), back)
			for sd in [-1.0, 1.0]:
				_box(S.vent, top + back.y * -0.05 + back.x * sd * 0.085 + back.z * -0.068, Vector3(0.06, 0.03, 0.012), back)
				_box(S.leather, top + back.y * -0.1 + back.x * sd * 0.25 + back.z * -0.06, Vector3(0.05, 0.16, 0.13), back)
		else:
			for sd in [-1.0, 1.0]:
				_box(S.chrome, top + back.y * 0.035 + Vector3(sd * 0.07, 0, 0), Vector3(0.012, 0.07, 0.012), back)
			_box(S.leather, top + back.y * (0.06 + hh / 2.0), Vector3(0.26, hh, 0.1), back)                       # headrest
	# seat belt across the (empty) driver seat, from the B-pillar to the buckle
	var belt_top := minf(yb + 0.32, float(roof_at.call(hb - 0.08, ez + 0.4)) - 0.1)  # anchored below the roof on low cars
	_strap(S.dash, Vector3(signf(ex) * (hb - 0.08), belt_top, ez + 0.4), Vector3(ex - signf(ex) * 0.22, cushion_top + 0.05, ez + 0.1), 0.045, 0.006)

	# --- rear bench, tucked under the rear window (the cabin runs from zr forward to -z)
	var glass_z := func(h: float) -> float:
		return -(g[0] + (g[2] - g[0]) * clampf((h - yb) / (yr - yb), 0.0, 1.0))
	var rb := Basis(Vector3.RIGHT, 0.22)
	var back_top: float = cushion_top + 0.46
	var back_z: float = minf(zr - 0.16, glass_z.call(back_top + 0.15) - 0.13)
	var cush_z: float = back_z - 0.3
	if cush_z - 0.2 > ez + 0.27:  # only if there is legroom behind the front seats
		_box(S.leather, Vector3(0, cushion_top - 0.1, cush_z), Vector3(hb * 2.0 - 0.06, 0.14, 0.4))
		_box(S.insert, Vector3(0, cushion_top - 0.025, cush_z), Vector3(hb * 2.0 - 0.3, 0.01, 0.34))
		_box(S.leather, Vector3(0, cushion_top + 0.2, back_z), Vector3(hb * 2.0 - 0.06, 0.46, 0.12), rb)
		for k in 3:
			var hx: float = (k - 1) * hb * 0.62
			_box(S.leather, Vector3(hx, back_top + 0.07, back_z + 0.06), Vector3(0.22, 0.12, 0.09), rb)
		# parcel shelf behind the bench, at the base of the rear window
		var shelf_len: float = absf(back_z - zr) - 0.02
		if shelf_len > 0.06:
			_box(S.trim, Vector3(0, yb - 0.01, (zr + back_z) / 2.0 + 0.01), Vector3(hb * 2.0, 0.03, shelf_len))

	if cab.get("cage", false):
		# roll hoop behind the seats, braced back to the rear bulkhead
		var hz: float = ez + 0.62
		var hx: float = hb - 0.1
		var htop: float = minf(yr - 0.06, float(roof_at.call(hx, hz)) - 0.07)
		for sd in [-1.0, 1.0]:
			_strap(S.accent, Vector3(sd * hx, floor_y, hz), Vector3(sd * (hx - 0.06), htop, hz), 0.045, 0.045)
			_strap(S.accent, Vector3(sd * (hx - 0.06), htop - 0.02, hz), Vector3(sd * (hx - 0.1), yb - 0.1, minf(zr - 0.06, hz + 0.5)), 0.04, 0.04)
		_box(S.accent, Vector3(0, htop, hz), Vector3((hx - 0.06) * 2.0, 0.045, 0.045))
		_strap(S.accent, Vector3(-(hx - 0.08), floor_y + 0.25, hz), Vector3(hx - 0.08, htop - 0.05, hz), 0.035, 0.035)

	var interior := ArrayMesh.new()
	var cc := func(key: String, def: String) -> Color: return Color(String(cab.get(key, def)))
	var strip_col: Color = cc.call("strip", "#8d939a")
	var mats := {
		"carpet": mat(cc.call("carpet", "#232427"), 0.0, 1.0), "trim": mat(cc.call("trim", "#34363a"), 0.0, 0.62),
		"dash": mat(cc.call("dash", "#1d1f23"), 0.0, 0.5), "pad": mat(cc.call("dash", "#1d1f23").lightened(0.06), 0.0, 0.46),
		"leather": mat(cc.call("leather", "#2b2624"), 0.0, 0.55), "insert": mat(cc.call("insert", "#3a3a3d"), 0.0, 0.85),
		"chrome": mat(Color("#c9ced3"), 0.0, 0.3, 0.35),
		# the dash strip: bright metal, or dark gloss for wood and carbon
		"alu": mat(strip_col, 0.0, 0.3 if strip_col.get_luminance() < 0.2 else 0.45, 0.25), "vent": mat(Color("#0d0e10"), 0.0, 0.8),
		"screen": mat(Color("#20425e"), 1.2, 0.2), "red": mat(Color("#d02a1a"), 1.0), "stitch": mat(cc.call("stitch", "#b3462c"), 0.0, 0.6),
		"ambient": mat(cc.call("ambient", "#ff7a3a"), 1.4), "map": mat(Color("#0c1a26"), 0.6), "route": mat(Color("#f5b52e"), 2.5),
		"accent": mat(cc.call("accent", "#b5322a"), 0.0, 0.4, 0.2),
	}
	var order: Array = []
	for k in keys:
		var arrays: Array = (S[k] as SurfaceTool).commit_to_arrays()
		if arrays[Mesh.ARRAY_VERTEX] == null or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		# squash anything that would cross the real roof or sides of the body
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vi in vs.size():
			vs[vi] = _inside_shell(vs[vi], shell)
		arrays[Mesh.ARRAY_VERTEX] = vs
		interior.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		order.append(k)
	var mi := MeshInstance3D.new()
	mi.mesh = interior
	for i in order.size():
		mi.set_surface_override_material(i, mats[order[i]])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)

	# the roof, pillars and door tops, seen from the driver's seat
	var liner := Color(String(cab.get("liner", "#5c5e63")))
	# (a model with its own interior draws the inside of its body itself, in its lining's colour: see the paint shader's
	# back_color. The prepared shell is for the older models split by their texture, whose window edges are ragged.)
	_inner = null if pr.has("back") else _inner_shell(liner)
	if _inner:
		_inner.visible = false
		_body.add_child(_inner)

	# soft bounce light inside the cabin, as daylight would reflect off the seats and dash
	var fill := OmniLight3D.new()
	fill.light_color = Color("#ffeedd")
	fill.light_energy = 0.7
	fill.omni_range = 1.9
	fill.omni_attenuation = 1.4
	fill.shadow_enabled = false
	fill.light_specular = 0.2
	fill.position = Vector3(0, yr - 0.25, ez - 0.25)
	_body.add_child(fill)

	# rear-view mirror, hung from the top of the windscreen and turned towards the driver
	var md: float = float(pr.get("mirror_d", g[3] - 0.08))
	var mt := _top_over(shell, 0.0, md, 0.03)
	var m_top: float = mt if mt < 90.0 else yr
	var mpos := Vector3(0, m_top - 0.105, -md)
	var mirror := Node3D.new()
	mirror.position = mpos
	mirror.basis = Basis.from_euler(Vector3(atan2(mpos.y - eye.y, absf(ez - mpos.z)), atan2(ex - mpos.x, ez - mpos.z) * 0.8, 0.0))
	_body.add_child(mirror)
	var housing := MeshInstance3D.new()
	housing.mesh = box_mesh(Vector3(0.2, 0.055, 0.028))
	housing.material_override = mats.dash
	mirror.add_child(housing)
	var glassm := MeshInstance3D.new()
	glassm.mesh = box_mesh(Vector3(0.185, 0.043, 0.004))
	glassm.material_override = _mirror_glass()
	glassm.position = Vector3(0, 0, 0.0145)
	mirror.add_child(glassm)
	var stem := MeshInstance3D.new()
	stem.mesh = box_mesh(Vector3(0.02, 0.06, 0.02))
	stem.material_override = mats.dash
	stem.position = mpos + Vector3(0, 0.05, -0.012)  # joins the mirror to the roof above it
	_body.add_child(stem)

	# instrument cluster: the baked panel (numbered dials, redline, warning lamps) with real needles standing off it,
	# and the gear and speed readout in the window between the dials
	var dial_cols: Array = cab.get("dials", ["#f5b52e", "#e6e6e6", "#ff4a2a"])
	var cluster_node := CabinParts.cluster(_body, Vector3(ex, y_dial, zf + 0.012), dial_tilt, _shape_id, cab, _needles, _needle_shadows)
	var readout := Color(String(dial_cols[0])).lightened(0.3)
	_display = Label3D.new()
	_display.font = Fonts.mono()  # (the readouts of the cluster and the screen are in the game's own faces: see Fonts)
	_display.font_size = 64
	_display.pixel_size = 0.00033
	_display.modulate = Color(String(dial_cols[1])).lerp(Color.WHITE, 0.35)
	_display.outline_size = 0
	_display.position = Vector3(0.0, 0.0, 0.0035)
	_display.text = "0"
	cluster_node.add_child(_display)
	_display_gear = Label3D.new()
	_display_gear.font = Fonts.mono()
	_display_gear.font_size = 30
	_display_gear.pixel_size = 0.00033
	_display_gear.modulate = readout
	_display_gear.outline_size = 0
	_display_gear.position = Vector3(0.0, 0.0158, 0.0035)
	cluster_node.add_child(_display_gear)
	_display_unit = Label3D.new()
	_display_unit.font = Fonts.mono()
	_display_unit.font_size = 30
	_display_unit.pixel_size = 0.00033
	_display_unit.modulate = readout
	_display_unit.outline_size = 0
	_display_unit.position = Vector3(0.0, -0.0185, 0.0035)
	cluster_node.add_child(_display_unit)
	_screen = Label3D.new()
	_screen.font = Fonts.display()
	_screen.font_size = 30
	_screen.pixel_size = 0.0008
	_screen.modulate = Color("#cfe8ff")
	_screen.outline_size = 0
	_screen.position = Vector3(0, sy + shh * 0.281, sz + 0.0085)  # on the card at the top of the screen's art
	_screen.font_size = 26
	_screen.pixel_size = 0.0006
	if scr == "tablet":
		_screen.position.y = sy + shh * 0.311
	elif scr == "retro":
		_screen.pixel_size = 0.00042
		_screen.modulate = Color("#ffd49a")
		_screen.position.y = sy + 0.006
	_body.add_child(_screen)

	# steering wheel: tilted column with a spinning rim, spokes, airbag hub and paddles
	var tilt := Node3D.new()
	tilt.position = hub
	tilt.rotation.x = 1.15  # wheel face points back at the driver and up
	_body.add_child(tilt)
	_steer_node = Node3D.new()
	tilt.add_child(_steer_node)
	var wheel_kind: String = cab.get("wheel", "round")
	var spoke_mat: Material = mat(Color("#8a9098"), 0.0, 0.34, 0.9) if cab.get("spoke_metal", false) else mats.dash
	CabinParts.wheel(_steer_node, cab, mats.leather, spoke_mat, mats.chrome, mats.vent, mats.stitch)


	# gear lever on an H-pattern gate
	_lever = Node3D.new()
	_lever_base = Vector3(0, yb - 0.37, ez - 0.32)
	_lever.position = _lever_base
	_body.add_child(_lever)
	var rod := MeshInstance3D.new()
	rod.mesh = box_mesh(Vector3(0.018, 0.14, 0.018))
	rod.position = Vector3(0, 0.07, 0)
	rod.material_override = mats.chrome
	_lever.add_child(rod)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.03
	km.height = 0.06
	knob.mesh = km
	knob.position = Vector3(0, 0.15, 0)
	knob.material_override = mats.leather
	_lever.add_child(knob)


var _inner: MeshInstance3D
static var _inner_data := {}
static var _inner_shader: Shader


## Show the roof, pillars and door tops from inside: only in the cockpit view.
func set_cabin_view(on: bool) -> void:
	if _inner and _inner.visible != on:
		_inner.visible = on


## The body's own inner faces around the cabin, drawn from the driver's side:
## the back faces of the roof, pillars and door panels, in headliner and trim.
## Because they are the real bodywork they sit exactly where the car has them,
## whatever the model, so nothing can poke through the roof or leave a gap.
## tools/make_inner.py prepares the mesh and, for each of the three openings the
## driver looks out of (windscreen and the two front side windows), a signed
## distance field of a clean shape (the glass patch's convex hull, rounded at the
## corners), so the shell is cut open along straight edges and round corners with a
## crisp edge, and a rubber seal drawn along it, not along the ragged edge of the
## model's glass.
func _inner_shell(liner: Color) -> MeshInstance3D:
	if not _inner_data.has(_shape_id):
		_inner_data[_shape_id] = _inner_load(_shape_id)
	var data: Dictionary = _inner_data[_shape_id]
	if data.is_empty():
		return null
	if _inner_shader == null:
		_inner_shader = Shader.new()
		_inner_shader.code = """shader_type spatial;
render_mode cull_front, unshaded;
// (Colour defaults are sRGB: Godot 4.4 and newer turn them into linear, as they do a colour set from a script. Godot 4.3, which these were set on, used them as written, so they are the sRGB forms of the numbers set then.)
uniform vec3 roof : source_color = vec3(0.5371, 0.5371, 0.5371);
uniform vec3 wall : source_color = vec3(0.3811, 0.3811, 0.3811);
uniform float dim = 1.0;
uniform vec3 wc[3];
uniform vec3 wn[3];
uniform vec3 wu[3];
uniform vec3 wv[3];
uniform vec4 wr[3];
uniform sampler2D mask0 : filter_linear, repeat_disable;
uniform sampler2D mask1 : filter_linear, repeat_disable;
uniform sampler2D mask2 : filter_linear, repeat_disable;
const float RANGE = 0.06;   // how far (metres) the opening fields count either side of the edge (make_inner.py RANGE)
const float SEAL = 0.03;    // how wide the rubber seal along the edge of an opening is, metres
const float PILLAR = 0.055;  // the least pillar left between two openings, metres (where their edges meet or cross); less than RANGE, which is what a missing opening reads
varying vec3 lp;
varying vec3 nrm;
void vertex() { lp = VERTEX; nrm = NORMAL; }
// how far inside the opening the point is, metres (negative outside it): the field is 0.5 at the edge
float opening(sampler2D m, vec3 p, int i) {
	vec3 q = p - wc[i];
	if (abs(dot(q, wn[i])) > 0.12) { return -1.0; }
	vec2 t = vec2((dot(q, wu[i]) - wr[i].x) * wr[i].z, (dot(q, wv[i]) - wr[i].y) * wr[i].w);
	if (t.x < 0.0 || t.y < 0.0 || t.x > 1.0 || t.y > 1.0) { return -1.0; }
	return (textureLod(m, t, 0.0).r - 0.5) * (2.0 * RANGE);
}
void fragment() {
	float s0 = opening(mask0, lp, 0);
	float s1 = opening(mask1, lp, 1);
	float s2 = opening(mask2, lp, 2);
	// an opening is cut only where no other opening's edge is within PILLAR of it: the A-pillar is never thinner than that
	float sd = max(min(s0, min(-PILLAR - s1, -PILLAR - s2)), max(min(s1, min(-PILLAR - s0, -PILLAR - s2)), min(s2, min(-PILLAR - s0, -PILLAR - s1))));
	if (sd > 0.0) { discard; }                              // a window opening
	float seal = mix(0.35, 1.0, smoothstep(0.0, SEAL, -sd)); // dark where the shell meets the glass: a rubber seal, crisp at the edge
	float rf = abs(normalize(nrm).y);                       // about 1 on the roof, 0 on the pillars and doors (smooth over the shell)
	vec3 base = mix(wall, roof, smoothstep(0.42, 0.62, rf));  // headliner above, pillar and door trim below, a clean seam between
	float lit = 0.8 + 0.25 * (1.0 - smoothstep(-3.2, -0.8, lp.z));  // brighter towards the windscreen
	lit *= 0.82 + 0.18 * smoothstep(0.7, 1.15, lp.y);       // darker down by the door sills
	lit *= 1.0 - 0.22 * smoothstep(0.3, 0.75, abs(lp.x));   // and towards the roof rails: the roof curves away
	ALBEDO = pow(base * lit, vec3(0.72)) * dim * seal;      // lifted a little (the tone mapping crushes dark trim to black), dimmed at night
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _inner_shader
	sm.set_shader_parameter("roof", liner)
	sm.set_shader_parameter("wall", liner.darkened(0.45))
	sm.set_shader_parameter("dim", lerpf(1.0, 0.2, night))
	_mats["inner|%s" % _shape_id] = sm  # set_night dims it with the daylight
	var wc := PackedVector3Array()
	var wn := PackedVector3Array()
	var wu := PackedVector3Array()
	var wv := PackedVector3Array()
	var wr := PackedVector4Array()
	for k in 3:
		var w = data.win[k]
		if w == null:
			wc.append(Vector3.ZERO)
			wn.append(Vector3.ZERO)
			wu.append(Vector3.ZERO)
			wv.append(Vector3.ZERO)
			wr.append(Vector4.ZERO)
			sm.set_shader_parameter("mask%d" % k, _blank_mask())
		else:
			wc.append(w.c)
			wn.append(w.n)
			wu.append(w.u)
			wv.append(w.v)
			wr.append(w.r)
			sm.set_shader_parameter("mask%d" % k, w.tex)
	sm.set_shader_parameter("wc", wc)
	sm.set_shader_parameter("wn", wn)
	sm.set_shader_parameter("wu", wu)
	sm.set_shader_parameter("wv", wv)
	sm.set_shader_parameter("wr", wr)
	var mi := MeshInstance3D.new()
	mi.mesh = data.mesh
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static var _mirror_mat: StandardMaterial3D


## The interior mirror's glass: pale sky over a dark road, with the horizon between.
static func _mirror_glass() -> Material:
	if _mirror_mat == null:
		var img := Image.create(8, 24, false, Image.FORMAT_RGB8)
		for y in 24:
			var t := float(y) / 23.0
			var c := Color("#8fa0b0").lerp(Color("#b4bec6"), t / 0.5) if t < 0.5 else Color("#4a4e54").lerp(Color("#2a2d32"), (t - 0.5) / 0.5)
			if absf(t - 0.5) < 0.03:
				c = Color("#8e979c")
			for x in 8:
				img.set_pixel(x, y, c)
		_mirror_mat = StandardMaterial3D.new()
		_mirror_mat.albedo_texture = ImageTexture.create_from_image(img)
		_mirror_mat.albedo_color = Color.WHITE.lerp(Color(0.22, 0.22, 0.25), night)
		_mirror_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _mirror_mat


static var _blank: ImageTexture


static func _blank_mask() -> ImageTexture:
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_R8))
	return _blank


## Loads a car's prepared inner shell (assets/models/inner/NAME.inner): its mesh
## (with smooth normals) and the three opening fields. Empty if the file is missing.
static func _inner_load(id: String) -> Dictionary:
	var path := "res://assets/models/inner/%s.inner" % String(PROFILES[id].mesh).get_file().get_basename()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("inner shell missing: %s" % path)
		return {}
	var nv := f.get_32()
	var ni := f.get_32()
	var pf := f.get_buffer(nv * 12).to_float32_array()
	var nb := f.get_buffer(nv * 3)
	var P := PackedVector3Array()
	P.resize(nv)
	var N := PackedVector3Array()
	N.resize(nv)
	for i in nv:
		P[i] = Vector3(pf[i * 3], pf[i * 3 + 1], pf[i * 3 + 2])
		N[i] = Vector3(nb[i * 3] / 127.5 - 1.0, nb[i * 3 + 1] / 127.5 - 1.0, nb[i * 3 + 2] / 127.5 - 1.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = P
	arrays[Mesh.ARRAY_NORMAL] = N
	arrays[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var wins: Array = []
	for k in 3:
		if f.get_32() == 0:
			wins.append(null)
			continue
		var v: PackedFloat32Array = PackedFloat32Array()
		for j in 16:
			v.append(f.get_float())
		var w := f.get_16()
		var h := f.get_16()
		var img := Image.create_from_data(w, h, false, Image.FORMAT_R8, f.get_buffer(w * h))
		wins.append({"c": Vector3(v[0], v[1], v[2]), "n": Vector3(v[3], v[4], v[5]), "u": Vector3(v[6], v[7], v[8]), "v": Vector3(v[9], v[10], v[11]),
			"r": Vector4(v[12], v[13], 1.0 / v[14], 1.0 / v[15]), "tex": ImageTexture.create_from_image(img)})
	return {"mesh": m, "win": wins}


## speed and rpm as 0..1 fractions of full scale.
func set_gauges(speed_frac: float, rpm_frac: float) -> void:
	if _needles.size() < 2:
		return
	var a0 := lerpf(2.2, -2.2, clampf(speed_frac, 0.0, 1.0))
	var a1 := lerpf(2.2, -2.2, clampf(rpm_frac, 0.0, 1.0))
	_needles[0].rotation.z = a0
	_needles[1].rotation.z = a1
	if _needle_shadows.size() >= 2:
		_needle_shadows[0].rotation.z = a0
		_needle_shadows[1].rotation.z = a1


## Steering wheel angle in radians (positive turns right).
func set_steer(angle: float) -> void:
	if _steer_node:
		_steer_node.rotation.y = -angle
	if _own_steer:   # (the model's own steering wheel turns about its column)
		_own_steer.transform = _own_steer_base * Transform3D(Basis(Vector3.BACK, -angle), Vector3.ZERO)


## Seen from inside (the cockpit camera) or from outside. A car with an interior of its own shows it from outside, and the
## driver's view (build_interior: the working gauges and the wheel) only from inside.
func set_inside(on: bool) -> void:
	if not _own_cabin or _inside == on:
		return
	_inside = on
	for n in _cockpit_parts:
		if is_instance_valid(n):
			(n as Node3D).visible = on
	if _cabin_mi:
		_cabin_mi.visible = not on
	if _own_steer:
		_own_steer.visible = not on


var _inside := true


## The police black-and-white, by body (its paint shader's livery: see car_paint.gdshader): where the doors are ("door": the
## front door's leading edge z, the rear door's trailing edge z, the same below the height where it meets the wheel arch, that
## height; from the body's shut lines, assets/models/body_lines.json), the roof ("roof": the waist height, above which the
## pillars and roof keep the paint colour, from z to z), and where POLICE goes on the front doors ("name_y", "name_z").
const POLICE_LIVERY := {
	"sedan": {"door": [-2.95, -0.92, -1.43, 0.68], "roof": [0.86, -3.05, -0.5], "name_y": 0.615, "name_z": -2.36},
}
const POLICE_BLACK := Color("#16181c")   # the livery's black: the game's black paint (Black Ice's), so its panels keep their form


## Paint `base` (a car paint shader material) in the police black-and-white for body `shape_id` (kept: built once).
static func police_paint(base: Material, shape_id: String) -> Material:
	if not (base is ShaderMaterial) or not POLICE_LIVERY.has(shape_id):
		return base
	var key := "livery|police|%s|%d" % [shape_id, base.get_instance_id()]
	if not _mats.has(key):
		var lv: Dictionary = POLICE_LIVERY[shape_id]
		var m := (base as ShaderMaterial).duplicate() as ShaderMaterial
		var d: Array = lv.door
		var r: Array = lv.roof
		m.set_shader_parameter("livery", 1)
		m.set_shader_parameter("livery_door", Vector4(d[0], d[1], d[2], d[3]))
		m.set_shader_parameter("livery_roof", Vector3(r[0], r[1], r[2]))
		m.set_shader_parameter("livery_color", POLICE_BLACK)
		_mats[key] = m
	return _mats[key]


## Paint `base` (a car paint shader material) as a box trailer of the size `box` (its panelling: see car_paint.gdshader).
static func trailer_paint(base: Material, box: AABB) -> Material:
	if not (base is ShaderMaterial):
		return base
	var key := "trailer|%d|%s" % [base.get_instance_id(), box]
	if not _mats.has(key):
		var m := (base as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_shader_parameter("trailer", true)
		m.set_shader_parameter("trailer_lo", box.position)
		m.set_shader_parameter("trailer_hi", box.end)
		_mats[key] = m
	return _mats[key]


## How far out the right side of a body is (m from the middle) at height y, z: the outermost of its paint within 4 cm (kept).
static var _sides := {}


static func _side_x(mesh: ArrayMesh, names: Array, y: float, z: float) -> float:
	var key := "%d|%.3f|%.3f" % [mesh.get_instance_id() if mesh else 0, y, z]
	if _sides.has(key):
		return _sides[key]
	var x := 0.0
	var kept: Array = _pristine.get(mesh.get_instance_id() if mesh else 0, [])
	for i in mini(names.size(), kept.size()):
		if String(names[i]) != "paint":
			continue
		for p: Vector3 in ((kept[i] as Array)[1] as Array)[Mesh.ARRAY_VERTEX]:
			if absf(p.y - y) < 0.04 and absf(p.z - z) < 0.3:
				x = maxf(x, absf(p.x))
	_sides[key] = x
	return x


var _bar: MeshInstance3D   # the police light bar (add_lightbar): its surfaces are the housing, the red and blue lamps, the lenses

const BAR_LONG := 1.2    # the light bar's length, m
const BAR_DEEP := 0.3    # ...and its depth, front to back
const BAR_FOOT_X := 0.42 # where its two feet stand either side of the middle
const BAR_RED := Color(1.0, 0.0, 0.015)   # its lamps' light: pure primaries (as TAIL_RED), so lit they stay red and blue,
const BAR_BLUE := Color(0.0, 0.2, 1.0)    # never peach and lilac (a touch of green keeps the blue from violet)
const BAR_GLOW := [1.1, 1.8]   # ...lit, by day and at night (held low, as every coloured lamp is: _lamp_energy)
const BAR_TINT := [Color(0.5, 0.03, 0.04), Color(0.04, 0.09, 0.5)]   # the lenses over the red and the blue lamps


## Police light bar, standing on its two feet on the roof (where the roof is: measured on the body, see _roof_spot): a dark
## housing, red and blue lamp units under red and blue lenses (the lamps flash: flash_lightbar), a dark section in the middle.
func add_lightbar() -> void:
	if _bar != null:
		return
	var spot := _roof_spot(_body_mi.mesh as ArrayMesh, _surface_names)
	_bar = MeshInstance3D.new()
	_bar.mesh = _lightbar_mesh(float(spot.y) - float(spot.foot))
	_bar.set_surface_override_material(0, _car_shader_mat("lightbar|housing", {"base_color": Color("#15171a"), "metallic": 0.15,
		"roughness": 0.4, "coat": 0.35, "coat_roughness": 0.1, "reflect_amount": 0.55, "reflect_f0": 0.05}))
	_bar.set_surface_override_material(3, _lightbar_lens())
	_bar.position = Vector3(0, float(spot.y), float(spot.z))
	_body.add_child(_bar)
	flash_lightbar(0.0)


## Where a light bar stands on a body: {z: its middle, y: the underside of its housing, foot: the roof under its feet}.
## The front of the roof's highest stretch, measured once for each body on a band either side of the middle (an aerial
## or a fin can stand on the middle).
static var _roof_spots := {}


static func _roof_spot(mesh: ArrayMesh, names: Array) -> Dictionary:
	var id := mesh.get_instance_id() if mesh else 0
	if _roof_spots.has(id):
		return _roof_spots[id]
	var pts := PackedVector3Array()
	var kept: Array = _pristine.get(id, [])
	for i in mini(names.size(), kept.size()):
		if String(names[i]) in ["paint", "glass"]:
			pts.append_array(((kept[i] as Array)[1] as Array)[Mesh.ARRAY_VERTEX])
	var band := {}   # 5 cm along the car: the highest point 0.3-0.45 m out from the middle
	for p in pts:
		if absf(p.x) >= 0.3 and absf(p.x) <= 0.45:
			var k := floori(p.z / 0.05)
			band[k] = maxf(band.get(k, -INF), p.y)
	var top := -INF
	for k in band:
		top = maxf(top, band[k])
	var front := INF
	var back := -INF
	for k in band:
		if band[k] >= top - 0.012:
			front = minf(front, k * 0.05)
			back = maxf(back, (k + 1) * 0.05)
	var z := minf(front + 0.04 + BAR_DEEP / 2.0, (front + back) / 2.0) if front < INF else -2.0
	var crown := -INF   # the roof under the housing
	var foot := -INF    # ...and under its feet
	for p in pts:
		if absf(p.z - z) < BAR_DEEP / 2.0 + 0.02 and absf(p.x) < BAR_LONG / 2.0:
			crown = maxf(crown, p.y)
			if absf(absf(p.x) - BAR_FOOT_X) < 0.05 and absf(p.z - z) < 0.12:
				foot = maxf(foot, p.y)
	if crown == -INF:
		crown = 1.4
	if foot == -INF:
		foot = crown
	var out := {"z": z, "y": crown + 0.025, "foot": foot}
	_roof_spots[id] = out
	return out


## The light bar's mesh (built once for each height of its feet, `feet` m): its surfaces are 0 the housing (a chamfered base,
## the feet, the middle section), 1 the red lamp units (left), 2 the blue ones (right), 3 the lenses over them (tinted red and
## blue in their vertex colour). ~170 triangles. Its origin is the middle of the housing's underside.
static func _lightbar_mesh(feet: float) -> ArrayMesh:
	var key := "lightbar|%.3f" % feet
	if _meshes.has(key):
		return _meshes[key]
	var m := ArrayMesh.new()
	var hl := BAR_LONG / 2.0
	var hd := BAR_DEEP / 2.0
	var st := _new_st()
	_prism(st, [Vector2(-hd, 0.0), Vector2(hd, 0.0), Vector2(hd, 0.028), Vector2(hd - 0.015, 0.045), Vector2(-hd + 0.015, 0.045),
		Vector2(-hd, 0.028)], -hl, hl)
	for s in [-1.0, 1.0]:
		_box(st, Vector3(s * BAR_FOOT_X, -feet / 2.0 + 0.002, 0), Vector3(0.06, feet + 0.004, BAR_DEEP - 0.08))
	_box(st, Vector3(0, 0.075, 0), Vector3(0.1, 0.06, BAR_DEEP - 0.1))   # (the middle: the siren's speaker)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	for s in [-1.0, 1.0]:   # three lamp units a side, each lit through the lens front and back
		var lu := _new_st()
		for k in 3:
			_box(lu, Vector3(s * (0.13 + k * 0.165), 0.077, 0), Vector3(0.145, 0.052, BAR_DEEP - 0.13))
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lu.commit_to_arrays())
	var lens := _new_st()
	var lp := [Vector2(-hd + 0.025, 0.045), Vector2(hd - 0.025, 0.045), Vector2(hd - 0.025, 0.088), Vector2(hd - 0.05, 0.112),
		Vector2(-hd + 0.05, 0.112), Vector2(-hd + 0.025, 0.088)]
	lens.set_color(BAR_TINT[0])
	_prism(lens, lp, -hl + 0.02, -0.055)
	lens.set_color(BAR_TINT[1])
	_prism(lens, lp, 0.055, hl - 0.02)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lens.commit_to_arrays())
	_meshes[key] = m
	return m


## The light bar's polycarbonate lenses, tinted red and blue (their vertex colour): the lamps show through them, the sky
## glints on them (a little: a strong sheen over the whole bar pales it to a milky box).
static func _lightbar_lens() -> Material:
	var key := "lightbar|lens"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1, 0.3)
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# (0.08 until Godot 4.8: a material like this one is lit by the engine itself, which on most phones works in 16-bit
		# floats, and a smoother highlight overflows them, showing as black specks: see shaders/light_43.gdshaderinc)
		m.roughness = 0.089
		m.metallic_specular = 0.5
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_mats[key] = m
	return _mats[key]


## A light bar's lamp units (shared by every police car): "lit", "dim" (between their flashes) or "off" (switched off). A
## dark body, its colour from the light it gives (a lamp's own colour in its albedo pales in the sun); switched off, a deep
## red or blue behind the lens.
static func _bar_lamp(blue: bool, level: String) -> StandardMaterial3D:
	var key := "lightbar|lamp|%s|%s" % [blue, level]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		if level == "off":
			m.albedo_color = Color("#081448") if blue else Color("#3a0508")
			m.roughness = 0.2
		else:
			m.albedo_color = Color("#02061e") if blue else Color("#1a0204")
			m.roughness = 0.3
			m.emission_enabled = true
			m.emission = BAR_BLUE if blue else BAR_RED
		_mats[key] = m
	var m := _mats[key] as StandardMaterial3D
	if level == "lit":
		m.emission_energy_multiplier = lerpf(BAR_GLOW[0], BAR_GLOW[1], night)
	elif level == "dim":
		m.emission_energy_multiplier = 0.12
	return m


## The light bar switched off, its lamps dull behind the lenses (a patrol car parked at the roadside).
func lightbar_off() -> void:
	if _bar == null:
		return
	_bar.set_surface_override_material(1, _bar_lamp(false, "off"))
	_bar.set_surface_override_material(2, _bar_lamp(true, "off"))


## The lamps flashing: each side twice in quick succession, then the other side (only the lamp units light, under the lenses).
func flash_lightbar(t: float) -> void:
	if _bar == null:
		return
	var c := fmod(t * 1.6, 1.0)   # (a cycle of 0.62 s)
	var on_l := c < 0.11 or (c > 0.18 and c < 0.29)
	var on_r := (c > 0.5 and c < 0.61) or (c > 0.68 and c < 0.79)
	_bar.set_surface_override_material(1, _bar_lamp(false, "lit" if on_l else "dim"))
	_bar.set_surface_override_material(2, _bar_lamp(true, "lit" if on_r else "dim"))


## Invulnerability glow: a soft amber halo pulsing on the road under the car.
func set_ghost(on: bool, t: float) -> void:
	if not on:
		if _halo:
			_halo.visible = false
		return
	if _halo == null:
		_shadow()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.6))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_halo_mat = StandardMaterial3D.new()
		_halo_mat.albedo_texture = tex
		_halo_mat.albedo_color = Color(1.0, 0.72, 0.2, 0.0)
		_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_halo = MeshInstance3D.new()
		_halo.mesh = _shadow_mesh
		_halo.material_override = _halo_mat
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.scale = Vector3(shape.w + 1.8, 1.0, shape.l + 2.2)
		_halo.position = Vector3(0, 0.03, -shape.l / 2.0)
		add_child(_halo)
	_halo.visible = true
	_halo_mat.albedo_color = Color(1.0, 0.72, 0.2, 0.55 + 0.35 * sin(t * 7.0))


## Shows a scoring or crash message on the infotainment screen for a moment.
func show_message(text: String, kind := "") -> void:
	if _screen == null:
		return
	if _msg == null:
		_msg = Label3D.new()
		_msg.font = Fonts.display()
		_msg.font_size = 32
		_msg.pixel_size = 0.0007
		_msg.outline_size = 0
		_msg.width = 300
		_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_msg.position = _screen.position + Vector3(0, 0.004, 0.002)
		_body.add_child(_msg)
	_msg.text = text
	_msg.modulate = Color("#f5b52e") if kind == "hot" else (Color("#ff5a45") if kind == "bad" else Color("#ffffff"))
	_msg.visible = true
	_screen.visible = false
	_msg_until = Time.get_ticks_msec() + 1500


## Cockpit readouts: gear and speed on the cluster, radio and trip on the screen.
func set_display(gear: int, speed: String, unit: String, trip: String) -> void:
	if _msg and _msg.visible and Time.get_ticks_msec() > _msg_until:
		_msg.visible = false
		_screen.visible = true
	if _display and (gear != _d_gear or speed != _d_speed or unit != _d_unit):  # (only when it shows something different)
		_d_gear = gear
		_d_speed = speed
		_d_unit = unit
		_display.text = speed
		_display_gear.text = "GEAR %d" % gear
		_display_unit.text = unit
	if _screen:
		var sid: String = Save.data.selected
		if sid != _screen_id:
			_screen_id = sid
			_screen_name = Data.car_by_id(sid).name
			_screen_trip = null  # (the screen is built again below)
		if trip != _screen_trip:
			_screen_trip = trip
			var t := "REDLINE FM  98.4\n%s\nTrip %s" % [_screen_name, trip]
			if t != _last_screen:
				_last_screen = t
				_screen.text = t


## Moves the gear lever through an H pattern (1-2 left, 3-4 middle, 5-6 right).
func set_gear(gear: int, dt: float) -> void:
	if _lever == null:
		return
	var col := (clampi(gear, 1, 6) - 1) / 2
	var fwd := gear % 2 == 1
	_lever_target = _lever_base + Vector3((col - 1) * 0.035, 0, -0.035 if fwd else 0.035)
	_lever.position = _lever.position.lerp(_lever_target, minf(1.0, dt * 14.0))
	_lever.rotation.x = (-0.25 if fwd else 0.25)
