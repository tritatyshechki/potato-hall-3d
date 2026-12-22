extends Node3D
class_name PeelController

signal potato_completed()
signal progress_changed(pct: float)

const TEX_W := 192
const TEX_H := 96
const FIB_COUNT := 260
const COMPLETE_PCT := 92.0

var peel_potato: MeshInstance3D
var peel_body: StaticBody3D
var peel_pivot: Node3D
var peel_tool_node: Node3D
var ribbon_root: Node3D

var skin_src: Image
var flesh_src: Image
var work_img: Image
var work_tex: ImageTexture
var peel_mat: StandardMaterial3D

var fib_dirs: Array = []
var fib_done: PackedByteArray = PackedByteArray()
var peeled_count := 0
var pixel_dirs: Array = []

var eye_nodes: Array = []
var eye_dirs: Array = []
var eye_alive: PackedByteArray = PackedByteArray()

var ribbons: Array = []
var current_variety := 0
var current_tool_lv := 0
var current_seed := 1
var active := false
var pct := 0.0

var sfx_peel: AudioStreamPlayer
var sfx_eye: AudioStreamPlayer
var sfx_complete: AudioStreamPlayer
var last_peel_sfx := 0.0

func _ready() -> void:
	visible = false
	_load_source_images()
	_precompute_sphere_tables()
	peel_pivot = Node3D.new()
	add_child(peel_pivot)
	peel_potato = MeshInstance3D.new()
	peel_pivot.add_child(peel_potato)
	peel_body = StaticBody3D.new()
	peel_body.collision_layer = 4
	peel_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.255
	cs.shape = sp
	peel_body.add_child(cs)
	peel_pivot.add_child(peel_body)
	ribbon_root = Node3D.new()
	add_child(ribbon_root)

func set_audio(p_peel: AudioStreamPlayer, p_eye: AudioStreamPlayer, p_comp: AudioStreamPlayer) -> void:
	sfx_peel = p_peel
	sfx_eye = p_eye
	sfx_complete = p_comp

func _load_source_images() -> void:
	var sk_tex: Texture2D = load("res://assets/textures/potato_skin_albedo.png")
	var sk: Image = sk_tex.get_image() if sk_tex else null
	if sk != null and (not sk.is_compressed() or sk.decompress() == OK):
		sk.convert(Image.FORMAT_RGBA8)
		sk.resize(TEX_W, TEX_H, Image.INTERPOLATE_BILINEAR)
		skin_src = sk
	else:
		skin_src = Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
		var rn := RandomNumberGenerator.new()
		rn.seed = 9
		for y in range(TEX_H):
			for x in range(TEX_W):
				var v := rn.randf_range(-0.07, 0.07)
				skin_src.set_pixel(x, y, Color(clampf(0.62 + v, 0, 1), clampf(0.45 + v * 0.8, 0, 1), clampf(0.26 + v * 0.6, 0, 1), 1.0))

	var fl_tex: Texture2D = load("res://assets/textures/potato_flesh_albedo.png")
	var fl: Image = fl_tex.get_image() if fl_tex else null
	if fl != null and (not fl.is_compressed() or fl.decompress() == OK):
		fl.convert(Image.FORMAT_RGBA8)
		fl.resize(TEX_W, TEX_H, Image.INTERPOLATE_BILINEAR)
		flesh_src = fl
	else:
		flesh_src = Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
		flesh_src.fill(Color(0.96, 0.89, 0.58, 1.0))

func _precompute_sphere_tables() -> void:
	fib_dirs.clear()
	var golden := PI * (3.0 - sqrt(5.0))
	for i in range(FIB_COUNT):
		var y := 1.0 - (float(i) / float(FIB_COUNT - 1)) * 2.0
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var theta := golden * float(i)
		fib_dirs.append(Vector3(cos(theta) * r, y, sin(theta) * r))
	# Match build_potato_mesh UV parametrization: x = sin(phi)*sin(theta), y = cos(phi), z = sin(phi)*cos(theta)
	pixel_dirs.clear()
	pixel_dirs.resize(TEX_W * TEX_H)
	for py in range(TEX_H):
		var v := (float(py) + 0.5) / float(TEX_H)
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		for px in range(TEX_W):
			var u := (float(px) + 0.5) / float(TEX_W)
			var theta := u * TAU
			pixel_dirs[py * TEX_W + px] = Vector3(sp * sin(theta), cp, sp * cos(theta))

func begin_potato(board_world_pos: Vector3, variety_lv: int, tool_lv: int) -> void:
	global_position = board_world_pos
	current_variety = clampi(variety_lv, 0, GameData.VARIETIES.size() - 1)
	current_tool_lv = clampi(tool_lv, 0, GameData.TOOLS.size() - 1)
	current_seed += 1
	active = true
	visible = true

	var var_cfg: Dictionary = GameData.VARIETIES[current_variety]
	var skin_tint: Color = var_cfg["skin"]
	var flesh_tint: Color = var_cfg["flesh"]

	# Build tinted working albedo image (starts 100% skin)
	work_img = Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
	var sk_mod := Color(skin_tint.r / 0.62, skin_tint.g / 0.46, skin_tint.b / 0.28)
	for py in range(TEX_H):
		for px in range(TEX_W):
			var c := skin_src.get_pixel(px, py)
			work_img.set_pixel(px, py, Color(clampf(c.r * sk_mod.r, 0, 1), clampf(c.g * sk_mod.g, 0, 1), clampf(c.b * sk_mod.b, 0, 1), 1.0))

	if work_tex == null:
		work_tex = ImageTexture.create_from_image(work_img)
	else:
		work_tex.update(work_img)

	# Keep flesh tint cached in flesh_mod
	peel_mat = StandardMaterial3D.new()
	peel_mat.albedo_texture = work_tex
	peel_mat.normal_enabled = true
	peel_mat.normal_texture = WorldBuilder.load_tex("res://assets/textures/potato_skin_normal.png")
	peel_mat.normal_scale = 0.72
	peel_mat.roughness = 0.78
	peel_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	peel_potato.mesh = WorldBuilder.build_potato_mesh(current_seed, Vector3(0.26, 0.19, 0.21), 20, 32)
	peel_potato.material_override = peel_mat
	peel_pivot.rotation = Vector3(0.18, 0.25, 0.0)

	# Reset Fibonacci tracker
	fib_done.resize(FIB_COUNT)
	fib_done.fill(0)
	peeled_count = 0
	pct = 0.0
	emit_signal("progress_changed", pct)

	# Rebuild dark 3D potato eyes
	for en in eye_nodes:
		if is_instance_valid(en):
			en.queue_free()
	eye_nodes.clear()
	eye_dirs.clear()
	eye_alive.resize(5)
	eye_alive.fill(1)
	var eye_mat := WorldBuilder.make_color_mat(Color(0.22, 0.13, 0.08), 0.90)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + current_seed * 17
	for ei in range(5):
		var d := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.4, 0.85), rng.randf_range(-0.9, 0.9)).normalized()
		var em := MeshInstance3D.new()
		var es := SphereMesh.new(); es.radius = 0.022; es.height = 0.028; es.radial_segments = 8; es.rings = 6
		em.mesh = es; em.material_override = eye_mat
		em.position = Vector3(d.x * 0.255, d.y * 0.188, d.z * 0.205)
		peel_pivot.add_child(em)
		eye_nodes.append(em)
		eye_dirs.append(d)

	# Rebuild handle-first 3D peeling tool!
	rebuild_tool(current_tool_lv)
	# Idle resting pose right beside potato (held by handle!)
	if peel_tool_node:
		peel_tool_node.position = Vector3(0.30, 0.18, 0.26)
		peel_tool_node.look_at(global_position + Vector3(0.06, 0.06, 0.06), Vector3.UP)


func rebuild_tool(tool_lv: int) -> void:
	current_tool_lv = tool_lv
	if peel_tool_node and is_instance_valid(peel_tool_node):
		peel_tool_node.queue_free()
	peel_tool_node = WorldBuilder.build_tool_mesh(tool_lv, true)
	add_child(peel_tool_node)

func stop_peeling() -> void:
	active = false
	visible = false

func rotate_potato(dx: float, dy: float) -> void:
	if not active:
		return
	peel_pivot.rotate_y(dx * 0.011)
	peel_pivot.rotate_x(dy * 0.008)

func auto_turn_quarter() -> void:
	if not active:
		return
	peel_pivot.rotate_y(PI * 0.55)
	peel_pivot.rotate_x(0.22)

func peel_at_screen(cam: Camera3D, screen_pos: Vector2, boost_active: bool) -> bool:
	if not active:
		return false
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 4.5, 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var world_p: Vector3 = hit["position"]
	var local_dir := peel_pivot.to_local(world_p).normalized()

	var t_cfg: Dictionary = GameData.TOOLS[clampi(current_tool_lv, 0, GameData.TOOLS.size() - 1)]
	var brush_rad := float(t_cfg["radius"]) * (1.28 if boost_active else 1.0)
	var cos_t := cos(brush_rad)
	var var_cfg: Dictionary = GameData.VARIETIES[current_variety]
	var flesh_tint: Color = var_cfg["flesh"]
	var fl_mod := Color(flesh_tint.r / 0.96, flesh_tint.g / 0.89, flesh_tint.b / 0.60)

	# Paint only latitude band around hit point for instant mobile updates!
	var phi_c := acos(clampf(local_dir.y, -1.0, 1.0))
	var lat_min := maxi(0, int(floor(((phi_c - brush_rad) / PI) * float(TEX_H))) - 1)
	var lat_max := mini(TEX_H - 1, int(ceil(((phi_c + brush_rad) / PI) * float(TEX_H))) + 1)
	var changed := false
	for py in range(lat_min, lat_max + 1):
		var row_off := py * TEX_W
		for px in range(TEX_W):
			var d: Vector3 = pixel_dirs[row_off + px]
			if d.dot(local_dir) >= cos_t:
				var fc := flesh_src.get_pixel(px, py)
				var old_c := work_img.get_pixel(px, py)
				var nr := clampf(fc.r * fl_mod.r, 0, 1)
				var ng := clampf(fc.g * fl_mod.g, 0, 1)
				var nb := clampf(fc.b * fl_mod.b, 0, 1)
				if absf(old_c.r - nr) > 0.04:
					changed = true
					work_img.set_pixel(px, py, Color(nr, ng, nb, 1.0))
	if changed:
		work_tex.update(work_img)

	# Update Fibonacci sphere progress
	for i in range(FIB_COUNT):
		if fib_done[i] == 0 and (fib_dirs[i] as Vector3).dot(local_dir) >= cos_t:
			fib_done[i] = 1
			peeled_count += 1

	# Pop nearby 3D potato eyes!
	for ei in range(eye_nodes.size()):
		if eye_alive[ei] == 1 and (eye_dirs[ei] as Vector3).dot(local_dir) >= cos(brush_rad + 0.14):
			eye_alive[ei] = 0
			(eye_nodes[ei] as Node3D).visible = false
			if sfx_eye:
				sfx_eye.play()
			_spawn_ribbon(world_p, Color(0.24, 0.14, 0.08))

	# Move handle-first 3D tool so BLADE touches exact hit_pos while HANDLE faces player right hand!
	if peel_tool_node:
		var tool_len := float(t_cfg["len"])
		var to_cam := (cam.global_position - world_p).normalized()
		var side := cam.global_transform.basis.x * 0.42 + Vector3(0, 0.18, 0)
		var back_dir := (to_cam + side).normalized()
		peel_tool_node.global_position = world_p + back_dir * (0.065 + tool_len * 0.65)
		peel_tool_node.look_at(world_p, Vector3.UP)

	if changed:
		_spawn_ribbon(world_p, var_cfg["skin"])
		var now := Time.get_ticks_msec() / 1000.0
		if sfx_peel and now - last_peel_sfx > 0.11:
			last_peel_sfx = now
			sfx_peel.pitch_scale = randf_range(0.92, 1.12)
			sfx_peel.play()

	pct = minf(100.0, (float(peeled_count) / float(FIB_COUNT)) * 100.0)
	emit_signal("progress_changed", pct)
	if pct >= COMPLETE_PCT:
		if sfx_complete:
			sfx_complete.play()
		emit_signal("potato_completed")
	return true

func _spawn_ribbon(world_pos: Vector3, col: Color) -> void:
	if ribbons.size() > 26:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.036, 0.008, 0.085)
	mi.mesh = bm
	mi.material_override = WorldBuilder.make_color_mat(col, 0.85)
	mi.global_position = world_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon_root.add_child(mi)
	var vel := Vector3(randf_range(-0.9, 0.9), randf_range(0.9, 1.8), randf_range(-0.9, 0.9))
	ribbons.append({"node": mi, "vel": vel, "life": 0.65, "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})

func _process(delta: float) -> void:
	if not active and ribbons.is_empty():
		return
	var i := ribbons.size() - 1
	while i >= 0:
		var r: Dictionary = ribbons[i]
		r["life"] = float(r["life"]) - delta
		var nd: Node3D = r["node"]
		var v: Vector3 = r["vel"]
		v.y -= 5.2 * delta
		r["vel"] = v
		nd.global_position += v * delta
		nd.rotation += (r["spin"] as Vector3) * delta
		if float(r["life"]) <= 0.0 or nd.global_position.y < global_position.y - 0.25:
			nd.queue_free()
			ribbons.remove_at(i)
		i -= 1
