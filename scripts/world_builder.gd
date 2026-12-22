extends RefCounted
class_name WorldBuilder

const HEAP_FULL_100K_VISUAL := false
const HEAP_SHELL_PREVIEW := 4500

static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

static func make_pbr_mat(albedo_path: String, normal_path: String = "", uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.85, metallic: float = 0.0, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if albedo_path != "":
		m.albedo_texture = load_tex(albedo_path)
	if normal_path != "":
		m.normal_enabled = true
		m.normal_texture = load_tex(normal_path)
		m.normal_scale = 0.9
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

static func make_color_mat(color: Color, roughness: float = 0.7, metallic: float = 0.0, emission_strength: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_strength > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_strength
	return m

static func add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, collide: bool = true, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.position = pos
		sb.rotation_degrees = rot_deg
		sb.add_child(cs)
		parent.add_child(sb)
	return mi

static func add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, segs: int = 16, rot_deg: Vector3 = Vector3.ZERO, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(top_r, bot_r)
		cyl.height = h
		cs.shape = cyl
		sb.position = pos
		sb.add_child(cs)
		parent.add_child(sb)
	return mi

static func add_sign(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, font_size: int = 40, pixel_size: float = 0.005, color: Color = Color(0.98, 0.96, 0.88), outline: Color = Color(0.08, 0.12, 0.08), billboard_y: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation_degrees = rot_deg
	l.font = load("res://assets/fonts/NotoSans-Bold.ttf")
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = outline
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if billboard_y else BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(l)
	return l

static func build_potato_mesh(seed_val: int = 1, radius_xyz: Vector3 = Vector3(0.24, 0.175, 0.185), lat_segs: int = 20, lon_segs: int = 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ph1 := float(seed_val) * 1.73
	var ph2 := float(seed_val) * 2.91
	var grid: Array = []
	for i in range(lat_segs + 1):
		var v := float(i) / float(lat_segs)
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		var row: Array = []
		for j in range(lon_segs + 1):
			var u := float(j) / float(lon_segs)
			var theta := u * TAU
			var dx := sp * sin(theta)
			var dy := cp
			var dz := sp * cos(theta)
			var bump := 1.0 + 0.065 * sin(dx * 3.8 + ph1) * cos(dz * 3.2 - ph2) + 0.045 * sin(dy * 4.5 + dz * 2.7 + ph2) - 0.03 * cos(dx * 6.0 - dy * 4.0)
			var p := Vector3(dx * radius_xyz.x * bump, dy * radius_xyz.y * bump, dz * radius_xyz.z * bump)
			row.append({"pos": p, "uv": Vector2(u, v), "nrm": Vector3(dx / radius_xyz.x, dy / radius_xyz.y, dz / radius_xyz.z).normalized()})
		grid.append(row)
	for i in range(lat_segs):
		for j in range(lon_segs):
			var a: Dictionary = grid[i][j]
			var b: Dictionary = grid[i][j + 1]
			var c: Dictionary = grid[i + 1][j + 1]
			var d: Dictionary = grid[i + 1][j]
			# Godot CW front-face winding from outside
			st.set_normal(a["nrm"]); st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_normal(b["nrm"]); st.set_uv(b["uv"]); st.add_vertex(b["pos"])
			st.set_normal(c["nrm"]); st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_normal(a["nrm"]); st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_normal(c["nrm"]); st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_normal(d["nrm"]); st.set_uv(d["uv"]); st.add_vertex(d["pos"])
	return st.commit()

static func build_potato_lowpoly_mesh(radius_xyz: Vector3 = Vector3(0.105, 0.072, 0.085)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_p := Vector3(0.0, radius_xyz.y, 0.0)
	var bot_p := Vector3(0.0, -radius_xyz.y, 0.0)
	var top_n := Vector3(0.0, 1.0, 0.0)
	var bot_n := Vector3(0.0, -1.0, 0.0)
	var ring_pos: Array[Vector3] = []
	var ring_nrm: Array[Vector3] = []
	var ring_uv: Array[Vector2] = []
	var segs := 5
	for j in range(segs + 1):
		var jj := j % segs
		var u := float(j) / float(segs)
		var theta := float(jj) * TAU / float(segs)
		var dx := sin(theta)
		var dz := cos(theta)
		var bump := 1.0 + 0.09 * sin(theta * 2.0 + 0.6)
		var py := 0.010 * cos(theta * 3.0)
		ring_pos.append(Vector3(dx * radius_xyz.x * bump, py, dz * radius_xyz.z * bump))
		ring_nrm.append(Vector3(dx / radius_xyz.x, 0.0, dz / radius_xyz.z).normalized())
		ring_uv.append(Vector2(u, 0.5))
	for j in range(segs):
		var tu := (float(j) + 0.5) / float(segs)
		# Top cap: CW winding from outside (top -> ring[j+1] -> ring[j])
		st.set_normal(top_n); st.set_uv(Vector2(tu, 0.0)); st.add_vertex(top_p)
		st.set_normal(ring_nrm[j + 1]); st.set_uv(ring_uv[j + 1]); st.add_vertex(ring_pos[j + 1])
		st.set_normal(ring_nrm[j]); st.set_uv(ring_uv[j]); st.add_vertex(ring_pos[j])
		# Bottom cap: CW winding from outside (ring[j] -> ring[j+1] -> bot)
		st.set_normal(ring_nrm[j]); st.set_uv(ring_uv[j]); st.add_vertex(ring_pos[j])
		st.set_normal(ring_nrm[j + 1]); st.set_uv(ring_uv[j + 1]); st.add_vertex(ring_pos[j + 1])
		st.set_normal(bot_n); st.set_uv(Vector2(tu, 1.0)); st.add_vertex(bot_p)
	return st.commit()

# Handle-first 3D tool! Origin (0,0,0) = inside player's palm grip.
# Handle goes +0.09 (pommel) .. -0.05 (front), guard at -0.055, BLADE extends strictly forward along -Z!
static func build_tool_mesh(tool_lv: int, include_hand: bool = true) -> Node3D:
	var cfg: Dictionary = GameData.TOOLS[clampi(tool_lv, 0, GameData.TOOLS.size() - 1)]
	var root := Node3D.new()
	var handle_mat := make_color_mat(cfg["handle"], 0.72, 0.08)
	var blade_metal := 0.85 if tool_lv != 4 else 0.12
	var blade_rough := 0.22 if tool_lv != 0 else 0.65
	var blade_em := 0.22 if tool_lv == 6 else 0.0
	var blade_mat := make_color_mat(cfg["color"], blade_rough, blade_metal, blade_em)
	var bolster_mat := make_color_mat(Color(0.76, 0.78, 0.82), 0.30, 0.90)
	var rivet_mat := make_color_mat(Color(0.90, 0.92, 0.95), 0.25, 0.92)

	# Handle (pommel at +0.095 -> front at -0.05)
	add_box(root, Vector3(0.0, 0.0, 0.022), Vector3(0.026, 0.032, 0.145), handle_mat, false, Vector3.ZERO, false)
	add_cyl(root, Vector3(0.0, 0.0, 0.092), 0.017, 0.017, 0.024, bolster_mat, 12, Vector3(90, 0, 0), false)
	for rz in [0.055, 0.015, -0.025]:
		add_cyl(root, Vector3(0.0, 0.0, rz), 0.004, 0.004, 0.029, rivet_mat, 8, Vector3(0, 0, 90), false)

	# Metal guard / bolster separating grip from blade
	add_box(root, Vector3(0.0, 0.0, -0.056), Vector3(0.034, 0.050, 0.018), bolster_mat, false, Vector3.ZERO, false)

	var blen: float = float(cfg["len"])
	var bwid: float = float(cfg["width"])
	if tool_lv == 0:
		# Rusty spoon: narrow neck + cupped bowl pointing -Z
		add_box(root, Vector3(0.0, 0.0, -0.105), Vector3(0.010, 0.006, 0.095), blade_mat, false, Vector3.ZERO, false)
		var bowl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.030; sm.height = 0.020; sm.radial_segments = 14; sm.rings = 8
		bowl.mesh = sm
		bowl.scale = Vector3(0.88, 0.45, 1.38)
		bowl.position = Vector3(0.0, -0.002, -0.185)
		bowl.material_override = blade_mat
		bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bowl)
	elif tool_lv == 2:
		# Y-peeler: sturdy fork + crosswise blade
		add_box(root, Vector3(-0.024, 0.0, -0.125), Vector3(0.008, 0.008, 0.130), bolster_mat, false, Vector3(0, -14, 0), false)
		add_box(root, Vector3(0.024, 0.0, -0.125), Vector3(0.008, 0.008, 0.130), bolster_mat, false, Vector3(0, 14, 0), false)
		add_box(root, Vector3(0.0, 0.0, -0.185), Vector3(bwid, 0.004, 0.014), blade_mat, false, Vector3.ZERO, false)
	else:
		# Crisp knife blade extending along -Z with subtle spine taper
		add_box(root, Vector3(0.0, 0.004, -0.065 - blen * 0.42), Vector3(0.005, bwid, blen * 0.84), blade_mat, false, Vector3.ZERO, false)
		var tip := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(bwid, blen * 0.30, 0.005)
		tip.mesh = pm
		tip.rotation_degrees = Vector3(-90, 90, 0)
		tip.position = Vector3(0.0, 0.004, -0.065 - blen * 0.84 - blen * 0.14)
		tip.material_override = blade_mat
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tip)
		# Shining cutting edge highlight
		var edge_mat := make_color_mat(Color(0.96, 0.98, 1.0), 0.12, 0.95, 0.15 if tool_lv >= 5 else 0.0)
		add_box(root, Vector3(0.0, 0.004 - bwid * 0.48, -0.065 - blen * 0.42), Vector3(0.003, 0.004, blen * 0.86), edge_mat, false, Vector3.ZERO, false)

	if include_hand:
		var skin_mat := make_color_mat(Color(0.90, 0.71, 0.56), 0.78)
		var sleeve_mat := make_color_mat(Color(0.20, 0.32, 0.48), 0.86)
		# Right palm gripping handle at z = 0.0
		add_box(root, Vector3(0.022, -0.005, 0.006), Vector3(0.036, 0.056, 0.072), skin_mat, false, Vector3(0, 0, 8), false)
		# Curled fingers wrapping left side of handle
		for fi in range(4):
			var fz := -0.022 + float(fi) * 0.018
			add_box(root, Vector3(-0.015, -0.002, fz), Vector3(0.024, 0.044, 0.015), skin_mat, false, Vector3(0, 0, -10), false)
		# Thumb resting along top-right side behind guard
		add_box(root, Vector3(0.012, 0.027, -0.022), Vector3(0.019, 0.018, 0.042), skin_mat, false, Vector3(12, 10, 0), false)
		# Wrist + cuff
		add_box(root, Vector3(0.032, -0.018, 0.082), Vector3(0.050, 0.052, 0.085), skin_mat, false, Vector3(-10, -12, 0), false)
		add_box(root, Vector3(0.048, -0.034, 0.165), Vector3(0.068, 0.068, 0.115), sleeve_mat, false, Vector3(-12, -16, 0), false)
	return root

# Builds the carried raw potato prop for slot 1 (bare hands OR bought bucket/tub/cart!)
static func build_carry_prop(carrier_lv: int, count: int, is_peeled: bool, variety_lv: int) -> Node3D:
	var root := Node3D.new()
	if count <= 0:
		return root
	var var_cfg: Dictionary = GameData.VARIETIES[clampi(variety_lv, 0, GameData.VARIETIES.size() - 1)]
	var p_mat := make_pbr_mat(
		"res://assets/textures/potato_flesh_albedo.png" if is_peeled else "res://assets/textures/potato_skin_albedo.png",
		"" if is_peeled else "res://assets/textures/potato_skin_normal.png",
		Vector3.ONE,
		0.55 if is_peeled else 0.92,
		0.0,
		var_cfg["flesh"] if is_peeled else var_cfg["skin"]
	)
	var mini_mesh := build_potato_mesh(variety_lv + 7, Vector3(0.058, 0.042, 0.046), 8, 12)

	if is_peeled:
		# Clean wooden tray/crate with peeled golden potatoes!
		var tray_mat := make_pbr_mat("res://assets/textures/wood_albedo.png", "", Vector3(2, 2, 1), 0.78)
		add_box(root, Vector3(0.0, -0.05, 0.0), Vector3(0.32, 0.025, 0.24), tray_mat, false, Vector3.ZERO, false)
		add_box(root, Vector3(0.0, -0.015, -0.11), Vector3(0.32, 0.065, 0.02), tray_mat, false, Vector3.ZERO, false)
		add_box(root, Vector3(0.0, -0.015, 0.11), Vector3(0.32, 0.065, 0.02), tray_mat, false, Vector3.ZERO, false)
		add_box(root, Vector3(-0.15, -0.015, 0.0), Vector3(0.02, 0.065, 0.22), tray_mat, false, Vector3.ZERO, false)
		add_box(root, Vector3(0.15, -0.015, 0.0), Vector3(0.02, 0.065, 0.22), tray_mat, false, Vector3.ZERO, false)
		var show := mini(count, 10)
		for i in range(show):
			var mi := MeshInstance3D.new()
			mi.mesh = mini_mesh
			mi.material_override = p_mat
			var col := i % 3
			var row := (i / 3) % 2
			var layer := i / 6
			mi.position = Vector3(-0.08 + col * 0.08, -0.01 + layer * 0.055, -0.04 + row * 0.085)
			mi.rotation_degrees = Vector3(float(i * 19 % 40 - 20), float(i * 47 % 180), float(i * 13 % 20 - 10))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		return root

	var c_cfg: Dictionary = GameData.CARRIERS[clampi(carrier_lv, 0, GameData.CARRIERS.size() - 1)]
	var kind: String = str(c_cfg["kind"])
	if kind == "hands":
		# BARE HANDS carrying up to 5 raw potatoes in a cupped armful (NO bucket!)
		var skin_mat := make_color_mat(Color(0.90, 0.71, 0.56), 0.78)
		add_box(root, Vector3(-0.10, -0.04, 0.02), Vector3(0.09, 0.032, 0.13), skin_mat, false, Vector3(0, 18, -14), false)
		add_box(root, Vector3(0.10, -0.04, 0.02), Vector3(0.09, 0.032, 0.13), skin_mat, false, Vector3(0, -18, 14), false)
		var offsets := [
			Vector3(0.0, 0.0, 0.0),
			Vector3(-0.072, 0.012, -0.02),
			Vector3(0.072, 0.012, -0.02),
			Vector3(-0.035, 0.046, 0.028),
			Vector3(0.038, 0.046, -0.028),
		]
		for i in range(mini(count, 5)):
			var mi := MeshInstance3D.new()
			mi.mesh = mini_mesh
			mi.material_override = p_mat
			mi.position = offsets[i]
			mi.rotation_degrees = Vector3(float(i * 23 % 30 - 15), float(i * 51 % 180), 0.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	else:
		# Bought Bucket / Tub / Cart with tubers visible inside!
		var b_mat := make_color_mat(c_cfg["color"], 0.45, 0.65 if kind == "tub" else 0.25)
		var r_top := 0.16 if carrier_lv == 1 else (0.20 if carrier_lv == 2 else (0.26 if kind == "tub" else 0.28))
		var r_bot := r_top * 0.78
		var bh := 0.24 if kind == "bucket" else 0.16
		add_cyl(root, Vector3(0.0, -0.08, 0.0), r_top, r_bot, bh, b_mat, 18)
		# Rim
		var rim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r_top - 0.012; tm.outer_radius = r_top + 0.012; tm.rings = 18; tm.ring_segments = 8
		rim.mesh = tm
		rim.material_override = make_color_mat(Color(0.84, 0.86, 0.88), 0.28, 0.85)
		rim.position = Vector3(0.0, -0.08 + bh * 0.5, 0.0)
		root.add_child(rim)
		# Dark interior bottom + tubers rising with count
		var dark_mat := make_color_mat(Color(0.14, 0.12, 0.10), 0.95)
		add_cyl(root, Vector3(0.0, -0.08 + bh * 0.42, 0.0), r_top * 0.92, r_top * 0.90, 0.01, dark_mat, 16)
		var fill_y := -0.06 + bh * 0.45
		var show := mini(count, 12)
		for i in range(show):
			var ang := float(i) * 2.39996
			var rad := sqrt(float(i + 1) / float(show)) * (r_top * 0.62)
			var mi := MeshInstance3D.new()
			mi.mesh = mini_mesh
			mi.material_override = p_mat
			mi.position = Vector3(cos(ang) * rad, fill_y + (0.04 if i > 5 else 0.0), sin(ang) * rad)
			mi.rotation_degrees = Vector3(float(i * 17 % 30 - 15), float(i * 61 % 180), float(i * 11 % 20 - 10))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	return root

static func build_npc(shirt_col: Color, apron_col: Color, hat_col: Color, is_female: bool = false) -> Node3D:
	var n := Node3D.new()
	var skin := make_color_mat(Color(0.91, 0.74, 0.58), 0.78)
	var shirt := make_color_mat(shirt_col, 0.85)
	var pants := make_color_mat(Color(0.18, 0.20, 0.24), 0.88)
	var apron := make_color_mat(apron_col, 0.80)
	var hat := make_color_mat(hat_col, 0.82)
	var hair := make_color_mat(Color(0.24, 0.16, 0.10), 0.90)
	var eye := make_color_mat(Color(0.08, 0.08, 0.10), 0.30)

	# Legs
	add_box(n, Vector3(-0.11, 0.42, 0.0), Vector3(0.14, 0.82, 0.14), pants, false)
	add_box(n, Vector3(0.11, 0.42, 0.0), Vector3(0.14, 0.82, 0.14), pants, false)
	# Torso + apron
	add_box(n, Vector3(0.0, 1.12, 0.0), Vector3(0.42, 0.62, 0.24), shirt, false)
	add_box(n, Vector3(0.0, 0.94, 0.13), Vector3(0.38, 0.72, 0.04), apron, false)
	# Arms
	add_box(n, Vector3(-0.28, 1.12, 0.08), Vector3(0.12, 0.46, 0.12), shirt, false, Vector3(-22, 0, 0))
	add_box(n, Vector3(0.28, 1.12, 0.08), Vector3(0.12, 0.46, 0.12), shirt, false, Vector3(-22, 0, 0))
	# Head + eyes + hair/hat
	add_box(n, Vector3(0.0, 1.62, 0.0), Vector3(0.28, 0.30, 0.28), skin, false)
	add_box(n, Vector3(-0.07, 1.65, 0.145), Vector3(0.045, 0.045, 0.02), eye, false, Vector3.ZERO, false)
	add_box(n, Vector3(0.07, 1.65, 0.145), Vector3(0.045, 0.045, 0.02), eye, false, Vector3.ZERO, false)
	if is_female:
		add_box(n, Vector3(0.0, 1.72, -0.02), Vector3(0.32, 0.16, 0.30), hair, false)
		add_cyl(n, Vector3(0.0, 1.84, 0.0), 0.16, 0.17, 0.08, hat, 14)
	else:
		add_box(n, Vector3(0.0, 1.78, 0.0), Vector3(0.30, 0.10, 0.30), hat, false)
		add_box(n, Vector3(0.0, 1.74, 0.18), Vector3(0.26, 0.03, 0.14), hat, false)
	return n

# Builds the entire school gym, open double doors, sunny yard, potato heap, stations, automation & gothic watcher alcove!
static func build_world(root: Node3D) -> Dictionary:
	var refs := {}

	# Materials
	var mat_parquet := make_pbr_mat("res://assets/textures/parquet_albedo.png", "res://assets/textures/parquet_normal.png", Vector3(6, 5, 1), 0.42, 0.04)
	var mat_cream := make_pbr_mat("res://assets/textures/wall_cream_albedo.png", "res://assets/textures/wall_plaster_normal.png", Vector3(5, 2, 1), 0.90)
	var mat_green := make_pbr_mat("res://assets/textures/wall_green_albedo.png", "res://assets/textures/wall_plaster_normal.png", Vector3(6, 1, 1), 0.62)
	var mat_brick := make_pbr_mat("res://assets/textures/brick_albedo.png", "res://assets/textures/brick_normal.png", Vector3(5, 2.5, 1), 0.92)
	var mat_wood := make_pbr_mat("res://assets/textures/wood_albedo.png", "res://assets/textures/wood_normal.png", Vector3(2, 2, 1), 0.68)
	var mat_asphalt := make_pbr_mat("res://assets/textures/asphalt_albedo.png", "res://assets/textures/asphalt_normal.png", Vector3(8, 6, 1), 0.92)
	var mat_grass := make_pbr_mat("res://assets/textures/grass_albedo.png", "res://assets/textures/grass_normal.png", Vector3(14, 14, 1), 0.96)
	var mat_gothic := make_pbr_mat("res://assets/textures/gothic_stone_albedo.png", "res://assets/textures/gothic_stone_normal.png", Vector3(2.2, 2.2, 1), 0.90)
	var mat_ceiling := make_color_mat(Color(0.90, 0.89, 0.85), 0.92)
	var mat_beam := make_color_mat(Color(0.68, 0.67, 0.64), 0.82)
	var mat_trim := make_color_mat(Color(0.36, 0.24, 0.14), 0.72)
	var mat_steel := make_color_mat(Color(0.68, 0.72, 0.76), 0.34, 0.86)
	var mat_dark_iron := make_color_mat(Color(0.18, 0.19, 0.22), 0.55, 0.75)
	var mat_white_line := make_color_mat(Color(0.95, 0.94, 0.88), 0.55)
	var mat_red_line := make_color_mat(Color(0.78, 0.22, 0.18), 0.55)
	var mat_window := make_color_mat(Color(0.86, 0.94, 1.0), 0.12, 0.0, 1.1)
	var mat_lamp := make_color_mat(Color(1.0, 0.96, 0.84), 0.2, 0.0, 2.6)
	var mat_potato_skin := make_pbr_mat("res://assets/textures/potato_skin_albedo.png", "res://assets/textures/potato_skin_normal.png", Vector3.ONE, 0.92)
	var mat_potato_flesh := make_pbr_mat("res://assets/textures/potato_flesh_albedo.png", "", Vector3.ONE, 0.55)

	# --- ENVIRONMENT & LIGHTING ---
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.52, 0.88)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.96)
	sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.20)
	sky_mat.ground_horizon_color = Color(0.58, 0.66, 0.56)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.76, 0.82, 0.88)
	env.fog_density = 0.0085
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	refs["env"] = env
	refs["sky_mat"] = sky_mat

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 40.0
	root.add_child(sun)
	refs["sun"] = sun

	# --- SCHOOL HALL FLOOR & COURT MARKINGS (18x14m) ---
	add_box(root, Vector3(0.0, -0.1, 0.0), Vector3(18.4, 0.2, 14.4), mat_parquet, true)
	# Painted gym court lines slightly above floor (y = 0.008)
	add_box(root, Vector3(0.0, 0.008, -6.1), Vector3(14.8, 0.006, 0.12), mat_white_line, false, Vector3.ZERO, false)
	add_box(root, Vector3(0.0, 0.008, 6.1), Vector3(14.8, 0.006, 0.12), mat_white_line, false, Vector3.ZERO, false)
	add_box(root, Vector3(-7.4, 0.008, 0.0), Vector3(0.12, 0.006, 12.2), mat_white_line, false, Vector3.ZERO, false)
	add_box(root, Vector3(7.4, 0.008, 0.0), Vector3(0.12, 0.006, 12.2), mat_white_line, false, Vector3.ZERO, false)
	add_box(root, Vector3(0.0, 0.008, 0.0), Vector3(14.8, 0.006, 0.10), mat_red_line, false, Vector3.ZERO, false)
	var center_ring := MeshInstance3D.new()
	var crt := TorusMesh.new()
	crt.inner_radius = 1.65; crt.outer_radius = 1.78; crt.rings = 32; crt.ring_segments = 6
	center_ring.mesh = crt
	center_ring.scale = Vector3(1.0, 0.12, 1.0)
	center_ring.position = Vector3(0.0, 0.009, 0.0)
	center_ring.material_override = mat_red_line
	center_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(center_ring)

	# --- HALL WALLS (lower green oil wainscot 0..1.9m, rail 1.9..2.0m, upper cream 2.0..6.2m) ---
	# South wall (Z = +7.0)
	add_box(root, Vector3(0.0, 0.95, 7.0), Vector3(18.0, 1.9, 0.35), mat_green, true)
	add_box(root, Vector3(0.0, 1.96, 6.86), Vector3(18.0, 0.12, 0.12), mat_trim, false)
	add_box(root, Vector3(0.0, 4.10, 7.0), Vector3(18.0, 4.2, 0.35), mat_cream, true)
	# East wall (X = +9.0)
	add_box(root, Vector3(9.0, 0.95, 0.0), Vector3(0.35, 1.9, 14.0), mat_green, true)
	add_box(root, Vector3(8.86, 1.96, 0.0), Vector3(0.12, 0.12, 14.0), mat_trim, false)
	add_box(root, Vector3(9.0, 4.10, 0.0), Vector3(0.35, 4.2, 14.0), mat_cream, true)
	# West wall (X = -9.0) with bright school windows
	add_box(root, Vector3(-9.0, 0.95, 0.0), Vector3(0.35, 1.9, 14.0), mat_green, true)
	add_box(root, Vector3(-8.86, 1.96, 0.0), Vector3(0.12, 0.12, 14.0), mat_trim, false)
	add_box(root, Vector3(-9.0, 4.10, 0.0), Vector3(0.35, 4.2, 14.0), mat_cream, true)
	for wz in [-2.6, 0.9, 4.4]:
		# Window glow frame + sill + mullions + radiator beneath
		add_box(root, Vector3(-8.78, 3.6, wz), Vector3(0.06, 2.5, 2.1), mat_window, false, Vector3.ZERO, false)
		add_box(root, Vector3(-8.72, 3.6, wz - 1.08), Vector3(0.16, 2.65, 0.12), mat_white_line, false)
		add_box(root, Vector3(-8.72, 3.6, wz + 1.08), Vector3(0.16, 2.65, 0.12), mat_white_line, false)
		add_box(root, Vector3(-8.70, 2.30, wz), Vector3(0.26, 0.12, 2.32), mat_white_line, false)
		add_box(root, Vector3(-8.72, 4.88, wz), Vector3(0.16, 0.14, 2.28), mat_white_line, false)
		add_box(root, Vector3(-8.72, 3.6, wz), Vector3(0.10, 2.5, 0.07), mat_white_line, false)
		add_box(root, Vector3(-8.72, 3.9, wz), Vector3(0.10, 0.07, 2.1), mat_white_line, false)
		# Cast-iron radiator
		for ri in range(6):
			add_box(root, Vector3(-8.72, 0.65, wz - 0.55 + ri * 0.22), Vector3(0.14, 0.72, 0.09), mat_white_line, false)

	# North wall (Z = -7.0) with WIDE OPEN DOUBLE DOORS (X = -2.0 .. +2.0, Y = 0 .. 3.2)
	add_box(root, Vector3(-5.5, 0.95, -7.0), Vector3(7.0, 1.9, 0.35), mat_green, true)
	add_box(root, Vector3(-5.5, 1.96, -6.86), Vector3(7.0, 0.12, 0.12), mat_trim, false)
	add_box(root, Vector3(-5.5, 4.10, -7.0), Vector3(7.0, 4.2, 0.35), mat_cream, true)
	add_box(root, Vector3(5.5, 0.95, -7.0), Vector3(7.0, 1.9, 0.35), mat_green, true)
	add_box(root, Vector3(5.5, 1.96, -6.86), Vector3(7.0, 0.12, 0.12), mat_trim, false)
	add_box(root, Vector3(5.5, 4.10, -7.0), Vector3(7.0, 4.2, 0.35), mat_cream, true)
	# Transom above doorway
	add_box(root, Vector3(0.0, 4.70, -7.0), Vector3(4.0, 3.0, 0.35), mat_cream, true)
	# Exterior brick facade clad onto North wall facing courtyard
	add_box(root, Vector3(-5.5, 3.1, -7.24), Vector3(7.2, 6.2, 0.14), mat_brick, false)
	add_box(root, Vector3(5.5, 3.1, -7.24), Vector3(7.2, 6.2, 0.14), mat_brick, false)
	add_box(root, Vector3(0.0, 4.7, -7.24), Vector3(4.1, 3.0, 0.14), mat_brick, false)
	# Open double doors swung outward into courtyard!
	add_box(root, Vector3(-2.0, 1.62, -7.0), Vector3(0.18, 3.24, 0.44), mat_trim, true)
	add_box(root, Vector3(2.0, 1.62, -7.0), Vector3(0.18, 3.24, 0.44), mat_trim, true)
	add_box(root, Vector3(0.0, 3.26, -7.0), Vector3(4.2, 0.20, 0.44), mat_trim, false)
	# Left & Right door leaves swung wide open (~105°)
	add_box(root, Vector3(-2.35, 1.55, -8.05), Vector3(0.10, 3.08, 1.90), mat_wood, true, Vector3(0, 18, 0))
	add_box(root, Vector3(2.35, 1.55, -8.05), Vector3(0.10, 3.08, 1.90), mat_wood, true, Vector3(0, -18, 0))
	# Doorway header sign
	add_box(root, Vector3(0.0, 3.85, -6.78), Vector3(3.8, 0.62, 0.08), make_color_mat(Color(0.12, 0.30, 0.22), 0.78), false)
	add_sign(root, "ВЫХОД ВО ДВОР • КАРТОШКА ↑", Vector3(0.0, 3.85, -6.72), Vector3.ZERO, 30, 0.0052, Color(0.98, 0.90, 0.56))

	# --- CEILING, BEAMS & SUSPENDED SCHOOL LAMPS ---
	add_box(root, Vector3(0.0, 6.28, 0.0), Vector3(18.6, 0.22, 14.6), mat_ceiling, false, Vector3.ZERO, false)
	var hall_lights: Array = []
	for bz in [-4.0, 0.0, 4.0]:
		add_box(root, Vector3(0.0, 5.95, bz), Vector3(18.0, 0.42, 0.36), mat_beam, false)
		for lx in [-4.4, 0.0, 4.4]:
			add_cyl(root, Vector3(lx, 5.75, bz), 0.025, 0.025, 0.55, mat_dark_iron, 6)
			add_box(root, Vector3(lx, 5.45, bz), Vector3(1.55, 0.12, 0.34), mat_lamp, false, Vector3.ZERO, false)
	# Key warm overhead hall lights (only 2 OmniLights for crisp mobile perf!)
	for lpos in [Vector3(2.8, 4.8, -1.6), Vector3(-2.5, 4.8, 2.5)]:
		var ol := OmniLight3D.new()
		ol.position = lpos
		ol.light_color = Color(1.0, 0.95, 0.84)
		ol.light_energy = 1.65
		ol.omni_range = 15.0
		ol.omni_attenuation = 1.15
		ol.shadow_enabled = false
		root.add_child(ol)
		hall_lights.append(ol)
	refs["hall_lights"] = hall_lights

	# --- SCHOOL GYM PROPS ---
	# 1. Wall Bars (Шведская стенка) on South wall
	var mat_bars := make_color_mat(Color(0.80, 0.62, 0.36), 0.62)
	for bay in range(3):
		var bx := -5.4 + bay * 1.45
		add_box(root, Vector3(bx - 0.58, 2.0, 6.62), Vector3(0.10, 4.0, 0.18), mat_bars, true)
		add_box(root, Vector3(bx + 0.58, 2.0, 6.62), Vector3(0.10, 4.0, 0.18), mat_bars, true)
		for ri in range(13):
			add_cyl(root, Vector3(bx, 0.45 + ri * 0.28, 6.62), 0.025, 0.025, 1.12, mat_bars, 8, Vector3(0, 0, 90))
	# 2. Basketball Backboard + Rim on South wall (center)
	add_box(root, Vector3(0.4, 3.65, 6.52), Vector3(1.9, 1.2, 0.08), mat_white_line, false)
	add_box(root, Vector3(0.4, 3.65, 6.47), Vector3(1.78, 1.08, 0.02), mat_red_line, false)
	add_box(root, Vector3(0.4, 3.65, 6.45), Vector3(1.66, 0.96, 0.02), mat_white_line, false)
	add_box(root, Vector3(0.4, 3.38, 6.43), Vector3(0.58, 0.44, 0.02), mat_red_line, false)
	add_box(root, Vector3(0.4, 3.38, 6.41), Vector3(0.48, 0.34, 0.02), mat_white_line, false)
	var rim := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.24; rt.outer_radius = 0.28; rt.rings = 16; rt.ring_segments = 8
	rim.mesh = rt
	rim.material_override = make_color_mat(Color(0.90, 0.36, 0.10), 0.42, 0.65)
	rim.position = Vector3(0.4, 3.16, 6.08)
	root.add_child(rim)
	# 3. Gym wooden benches along West wall & South wall
	for bpos in [Vector3(-7.7, 0.0, 2.2), Vector3(-7.7, 0.0, 5.2)]:
		add_box(root, bpos + Vector3(0.0, 0.44, 0.0), Vector3(0.46, 0.06, 2.6), mat_wood, true)
		add_box(root, bpos + Vector3(0.0, 0.21, -1.05), Vector3(0.40, 0.42, 0.10), mat_wood, false)
		add_box(root, bpos + Vector3(0.0, 0.21, 1.05), Vector3(0.40, 0.42, 0.10), mat_wood, false)
	# 4. Chalkboard ("ДЕЖУРСТВО В ЗАЛЕ") on North wall right of door
	add_box(root, Vector3(5.2, 2.9, -6.78), Vector3(3.4, 1.75, 0.08), mat_trim, false)
	add_box(root, Vector3(5.2, 2.9, -6.73), Vector3(3.2, 1.55, 0.04), make_color_mat(Color(0.11, 0.27, 0.19), 0.88), false)
	add_sign(root, "ДЕЖУРСТВО В ЗАЛЕ\n1. Набери картошку во дворе\n2. Почисти на столе\n3. Сдай в столовую!", Vector3(5.2, 2.92, -6.68), Vector3.ZERO, 26, 0.0048, Color(0.95, 0.96, 0.92), Color(0.04, 0.10, 0.06))
	# 5. Wall Clock above East-South corner
	add_cyl(root, Vector3(4.6, 4.4, 6.76), 0.48, 0.48, 0.10, mat_dark_iron, 20, Vector3(90, 0, 0))
	add_cyl(root, Vector3(4.6, 4.4, 6.70), 0.42, 0.42, 0.04, mat_white_line, 20, Vector3(90, 0, 0))
	add_box(root, Vector3(4.6, 4.52, 6.66), Vector3(0.04, 0.26, 0.02), mat_dark_iron, false)
	add_box(root, Vector3(4.71, 4.40, 6.66), Vector3(0.24, 0.04, 0.02), mat_red_line, false)

	# --- SUNNY OUTDOOR SCHOOL COURTYARD (Z < -7.0) ---
	add_box(root, Vector3(0.0, -0.14, -15.0), Vector3(56.0, 0.20, 42.0), mat_grass, true, Vector3.ZERO, false)
	add_box(root, Vector3(0.0, -0.05, -16.5), Vector3(34.0, 0.12, 19.0), mat_asphalt, true, Vector3.ZERO, false)
	# Concrete apron right outside doorway
	add_box(root, Vector3(0.0, -0.02, -8.3), Vector3(6.8, 0.08, 2.6), make_color_mat(Color(0.68, 0.67, 0.65), 0.92), false)
	# Perimeter fence with brick posts
	var mat_fence := make_color_mat(Color(0.20, 0.26, 0.24), 0.55, 0.65)
	for fx in range(-16, 17, 4):
		add_box(root, Vector3(float(fx), 1.15, -24.5), Vector3(0.45, 2.3, 0.45), mat_brick, true)
		if fx < 16:
			add_box(root, Vector3(float(fx) + 2.0, 0.95, -24.5), Vector3(3.6, 0.08, 0.08), mat_fence, true)
			add_box(root, Vector3(float(fx) + 2.0, 1.85, -24.5), Vector3(3.6, 0.08, 0.08), mat_fence, false)
			for p in range(6):
				add_box(root, Vector3(float(fx) + 0.55 + p * 0.58, 1.25, -24.5), Vector3(0.05, 1.5, 0.05), mat_fence, false)
	for fz in [-11, -15, -19, -23]:
		add_box(root, Vector3(-16.0, 1.15, float(fz)), Vector3(0.45, 2.3, 0.45), mat_brick, true)
		add_box(root, Vector3(16.0, 1.15, float(fz)), Vector3(0.45, 2.3, 0.45), mat_brick, true)
	# Side fence bars
	add_box(root, Vector3(-16.0, 1.0, -16.0), Vector3(0.10, 2.0, 17.0), mat_fence, true)
	add_box(root, Vector3(16.0, 1.0, -16.0), Vector3(0.10, 2.0, 17.0), mat_fence, true)
	# Trees framing courtyard
	var mat_trunk := make_color_mat(Color(0.38, 0.24, 0.14), 0.94)
	var mat_leaf1 := make_color_mat(Color(0.22, 0.48, 0.18), 0.88)
	var mat_leaf2 := make_color_mat(Color(0.30, 0.58, 0.22), 0.88)
	for tp in [Vector3(-10.5, 0, -18.5), Vector3(10.8, 0, -17.5), Vector3(-6.2, 0, -26.5), Vector3(5.5, 0, -27.2), Vector3(13.5, 0, -22.5), Vector3(-13.8, 0, -22.0)]:
		add_cyl(root, tp + Vector3(0, 1.8, 0), 0.22, 0.34, 3.6, mat_trunk, 10)
		var c1 := MeshInstance3D.new()
		var sm1 := SphereMesh.new(); sm1.radius = 2.0; sm1.height = 3.2; sm1.radial_segments = 12; sm1.rings = 8
		c1.mesh = sm1; c1.position = tp + Vector3(0, 4.4, 0); c1.material_override = mat_leaf1
		root.add_child(c1)
		var c2 := MeshInstance3D.new()
		var sm2 := SphereMesh.new(); sm2.radius = 1.45; sm2.height = 2.3; sm2.radial_segments = 10; sm2.rings = 6
		c2.mesh = sm2; c2.position = tp + Vector3(0.65, 5.1, 0.35); c2.material_override = mat_leaf2
		root.add_child(c2)

	# --- OUTDOOR GIANT POTATO HEAP: EXACTLY 100,000 POTATOES (0.0, 0.0, -16.8) ---
	var heap_center := Vector3(0.0, 0.0, -16.8)
	var heap_node := Node3D.new()
	heap_node.position = heap_center
	root.add_child(heap_node)
	# Wide wooden pallet & burlap tarp
	add_box(heap_node, Vector3(0.0, 0.07, 0.0), Vector3(8.8, 0.14, 8.0), mat_wood, true)
	add_box(heap_node, Vector3(0.0, 0.15, 0.0), Vector3(8.4, 0.04, 7.6), make_color_mat(Color(0.58, 0.46, 0.30), 0.96), false)

	# Mound collider (disabled automatically in main.gd when heap reaches 0)
	var heap_col_body := StaticBody3D.new()
	heap_col_body.collision_layer = 1
	heap_col_body.collision_mask = 0
	var heap_col_shape := CollisionShape3D.new()
	var hc := CylinderShape3D.new()
	hc.radius = 3.85
	hc.height = 1.9
	heap_col_shape.shape = hc
	heap_col_shape.position = Vector3(0.0, 1.0, 0.0)
	heap_col_body.add_child(heap_col_shape)
	heap_node.add_child(heap_col_body)

	# Material optimized for 100,000 instanced tubers (albedo + per-instance color shading)
	var mat_potato_heap := StandardMaterial3D.new()
	mat_potato_heap.albedo_texture = load_tex("res://assets/textures/potato_skin_albedo.png")
	mat_potato_heap.albedo_color = Color.WHITE
	mat_potato_heap.vertex_color_use_as_albedo = true
	mat_potato_heap.roughness = 0.92
	mat_potato_heap.metallic = 0.0
	mat_potato_heap.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var max_r := 4.2
	var max_h := 2.0
	var visual_total := GameData.HEAP_TOTAL if HEAP_FULL_100K_VISUAL else HEAP_SHELL_PREVIEW
	var layers := 20 if HEAP_FULL_100K_VISUAL else 14

	var p_mesh_heap := build_potato_lowpoly_mesh(Vector3(0.105, 0.072, 0.085))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = p_mesh_heap
	mm.instance_count = visual_total
	mm.visible_instance_count = visual_total

	var weights: Array[float] = []
	var w_sum := 0.0
	for l in range(layers):
		var t := float(l) / float(layers)
		var rl := max_r * (1.0 - t * 0.88)
		var w := rl * rl
		weights.append(w)
		w_sum += w

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var idx := 0
	var remaining := visual_total
	for l in range(layers):
		var t := float(l) / float(layers)
		var rl := max_r * (1.0 - t * 0.88)
		var cnt := remaining if l == layers - 1 else int(round(float(visual_total) * weights[l] / w_sum))
		cnt = mini(cnt, remaining)
		remaining -= cnt
		var y_base := 0.21 + t * max_h
		for i in range(cnt):
			var frac := (float(i) + 0.5) / float(maxi(cnt, 1))
			var ang := float(i) * 2.39996323 + float(l) * 0.71
			var rad := sqrt(frac) * rl if HEAP_FULL_100K_VISUAL else (0.72 + 0.28 * frac) * rl
			# Strictly layered bottom -> top so reducing visible_instance_count removes tubers from the peak!
			var py := y_base + (1.0 - frac) * 0.025 + rng.randf_range(-0.014, 0.014)
			var pos := Vector3(cos(ang) * rad, py, sin(ang) * rad * 0.88)
			var sc := rng.randf_range(0.86, 1.18) if HEAP_FULL_100K_VISUAL else rng.randf_range(1.65, 2.2)
			var basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.50, 0.50),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.40, 0.40)
			)).scaled(Vector3(sc, sc, sc))
			mm.set_instance_transform(idx, Transform3D(basis, pos))
			var shade := rng.randf_range(0.72, 1.0)
			var warm := rng.randf_range(-0.04, 0.04)
			mm.set_instance_color(idx, Color(
				clampf(shade + warm, 0.55, 1.0),
				clampf(shade * 0.96, 0.52, 1.0),
				clampf(shade * 0.88 - warm, 0.45, 1.0)
			))
			idx += 1

	var heap_mmi := MultiMeshInstance3D.new()
	heap_mmi.multimesh = mm
	heap_mmi.material_override = mat_potato_heap
	heap_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heap_node.add_child(heap_mmi)

	# Optional light-mode interior core (unused when HEAP_FULL_100K_VISUAL == true)
	var heap_core: MeshInstance3D = null
	if not HEAP_FULL_100K_VISUAL:
		heap_core = MeshInstance3D.new()
		var core_m := SphereMesh.new()
		core_m.radius = 3.45; core_m.height = 3.3; core_m.radial_segments = 16; core_m.rings = 8
		heap_core.mesh = core_m
		heap_core.scale = Vector3(1.0, 0.56, 0.88)
		heap_core.position = Vector3(0.0, 0.25, 0.0)
		heap_core.material_override = mat_potato_skin
		heap_node.add_child(heap_core)

	var heap_sign := add_sign(
		heap_node,
		"КУЧА КАРТОШКИ\n%s / %s шт.\n[Нажми «ВЗЯТЬ»]" % [GameData.format_int(GameData.HEAP_TOTAL), GameData.format_int(GameData.HEAP_TOTAL)],
		Vector3(0.0, 3.15, 0.0),
		Vector3.ZERO,
		34,
		0.0055,
		Color(1.0, 0.94, 0.62),
		Color(0.16, 0.09, 0.03),
		true
	)
	refs["heap_pos"] = heap_center
	refs["heap_mmi"] = heap_mmi
	refs["heap_core"] = heap_core
	refs["heap_col_body"] = heap_col_body
	refs["heap_sign"] = heap_sign
	refs["heap_visual_total"] = visual_total

	# --- CUTTING TABLE STATION (3.3, 0.0, -2.5) ---
	var table := Node3D.new()
	table.position = Vector3(3.3, 0.0, -2.5)
	root.add_child(table)
	add_box(table, Vector3(0.0, 0.84, 0.0), Vector3(2.4, 0.08, 1.2), mat_wood, true)
	for lx in [-1.06, 1.06]:
		for lz in [-0.48, 0.48]:
			add_box(table, Vector3(lx, 0.41, lz), Vector3(0.10, 0.82, 0.10), mat_dark_iron, true)
	# Oak cutting board right on center
	add_box(table, Vector3(0.0, 0.90, 0.0), Vector3(1.10, 0.05, 0.72), make_pbr_mat("res://assets/textures/wood_albedo.png", "res://assets/textures/wood_normal.png", Vector3(1.2, 1.0, 1), 0.56, 0.0, Color(1.12, 1.02, 0.88)), false)
	# Decorative side bowls / trays on table showing hopper contents!
	add_cyl(table, Vector3(-0.84, 0.95, 0.0), 0.24, 0.19, 0.14, mat_steel, 16)
	add_cyl(table, Vector3(0.84, 0.95, 0.0), 0.24, 0.19, 0.14, make_color_mat(Color(0.88, 0.90, 0.92), 0.35, 0.45), 16)
	var table_raw_grp := Node3D.new()
	table_raw_grp.position = Vector3(-0.84, 1.03, 0.0)
	table.add_child(table_raw_grp)
	var table_peeled_grp := Node3D.new()
	table_peeled_grp.position = Vector3(0.84, 1.03, 0.0)
	table.add_child(table_peeled_grp)
	var t_mini := build_potato_mesh(11, Vector3(0.065, 0.048, 0.052), 8, 12)
	for i in range(6):
		var rmi := MeshInstance3D.new()
		rmi.mesh = t_mini; rmi.material_override = mat_potato_skin
		rmi.position = Vector3(cos(i * 1.1) * 0.085, (0.045 if i > 3 else 0.0), sin(i * 1.1) * 0.085)
		rmi.visible = false
		table_raw_grp.add_child(rmi)
		var pmi := MeshInstance3D.new()
		pmi.mesh = t_mini; pmi.material_override = mat_potato_flesh
		pmi.position = Vector3(cos(i * 1.1) * 0.085, (0.045 if i > 3 else 0.0), sin(i * 1.1) * 0.085)
		pmi.visible = false
		table_peeled_grp.add_child(pmi)
	add_sign(table, "РАЗДЕЛОЧНЫЙ СТОЛ", Vector3(0.0, 1.72, 0.0), Vector3.ZERO, 30, 0.005, Color(1.0, 0.96, 0.80), Color(0.14, 0.09, 0.04), true)
	refs["table_pos"] = Vector3(3.3, 0.0, -2.5)
	refs["board_world_pos"] = Vector3(3.3, 1.13, -2.5)
	refs["table_raw_grp"] = table_raw_grp
	refs["table_peeled_grp"] = table_peeled_grp

	# --- AUTO-PEELER MACHINE SLOT (5.5, 0.0, -2.5) ---
	var peeler_root := Node3D.new()
	peeler_root.position = Vector3(5.5, 0.0, -2.5)
	root.add_child(peeler_root)
	# Floor mat visible before purchase
	var peeler_pad := add_box(peeler_root, Vector3(0.0, 0.015, 0.0), Vector3(1.15, 0.03, 1.15), make_color_mat(Color(0.28, 0.30, 0.32), 0.92), false)
	var peeler_locked_lbl := add_sign(peeler_root, "КАРТОФЕЛЕЧИСТКА\n(купи в магазине)", Vector3(0.0, 0.95, 0.0), Vector3.ZERO, 24, 0.0046, Color(0.84, 0.86, 0.90), Color(0.08, 0.08, 0.10), true)
	var peeler_machine := Node3D.new()
	peeler_machine.visible = false
	peeler_root.add_child(peeler_machine)
	add_box(peeler_machine, Vector3(0.0, 0.35, 0.0), Vector3(0.95, 0.70, 0.95), mat_dark_iron, true)
	add_cyl(peeler_machine, Vector3(0.0, 1.05, 0.0), 0.42, 0.42, 0.78, mat_steel, 20)
	add_box(peeler_machine, Vector3(-0.46, 0.92, 0.0), Vector3(0.32, 0.16, 0.32), mat_steel, false, Vector3(0, 0, -20))
	var peeler_rotor := Node3D.new()
	peeler_rotor.position = Vector3(0.0, 1.48, 0.0)
	peeler_machine.add_child(peeler_rotor)
	add_box(peeler_rotor, Vector3(0.0, 0.0, 0.0), Vector3(0.62, 0.08, 0.10), make_color_mat(Color(0.94, 0.68, 0.16), 0.35, 0.65), false)
	add_box(peeler_rotor, Vector3(0.0, 0.0, 0.0), Vector3(0.10, 0.08, 0.62), make_color_mat(Color(0.94, 0.68, 0.16), 0.35, 0.65), false)
	var peeler_led := add_cyl(peeler_machine, Vector3(0.38, 1.44, 0.32), 0.055, 0.055, 0.09, make_color_mat(Color(0.24, 0.95, 0.40), 0.25, 0.0, 2.2), 10)
	add_sign(peeler_machine, "АВТО-ЧИСТКА", Vector3(0.0, 1.92, 0.0), Vector3.ZERO, 26, 0.0046, Color(0.55, 0.98, 0.68), Color(0.05, 0.14, 0.08), true)
	refs["peeler_pad"] = peeler_pad
	refs["peeler_locked_lbl"] = peeler_locked_lbl
	refs["peeler_machine"] = peeler_machine
	refs["peeler_rotor"] = peeler_rotor
	refs["peeler_led"] = peeler_led

	# --- CAFETERIA COUNTER («СТОЛОВАЯ») (6.7, 0.0, 2.8) ---
	var counter := Node3D.new()
	counter.position = Vector3(6.7, 0.0, 2.8)
	root.add_child(counter)
	add_box(counter, Vector3(0.0, 0.50, 0.0), Vector3(1.15, 1.0, 4.4), make_color_mat(Color(0.90, 0.88, 0.82), 0.48), true)
	add_box(counter, Vector3(-0.08, 1.03, 0.0), Vector3(1.32, 0.08, 4.55), mat_wood, true)
	# Overhead awning + sign
	add_box(counter, Vector3(-0.45, 2.85, 0.0), Vector3(0.24, 0.68, 4.5), make_color_mat(Color(0.76, 0.24, 0.18), 0.68), false)
	add_cyl(counter, Vector3(-0.45, 1.92, -2.0), 0.05, 0.05, 1.85, mat_steel, 8)
	add_cyl(counter, Vector3(-0.45, 1.92, 2.0), 0.05, 0.05, 1.85, mat_steel, 8)
	add_sign(counter, "СТОЛОВАЯ • СДАЧА", Vector3(-0.60, 2.85, 0.0), Vector3(0, -90, 0), 34, 0.0052, Color(1.0, 0.94, 0.66), Color(0.22, 0.05, 0.03))
	# Brass bell & cash register
	add_cyl(counter, Vector3(-0.35, 1.12, -0.7), 0.075, 0.095, 0.08, make_color_mat(Color(0.96, 0.78, 0.22), 0.22, 0.92), 14)
	add_box(counter, Vector3(-0.22, 1.24, 0.9), Vector3(0.42, 0.34, 0.46), mat_dark_iron, false)
	# Cook NPC behind counter facing -X
	var cook := build_npc(Color(0.95, 0.95, 0.96), Color(0.86, 0.34, 0.32), Color(0.98, 0.98, 0.99), true)
	cook.position = Vector3(1.15, 0.0, 0.0)
	cook.rotation_degrees = Vector3(0, -90, 0)
	counter.add_child(cook)
	add_sign(counter, "ПРОДАЖА КАРТОШКИ", Vector3(-0.65, 1.85, 0.0), Vector3(0, -90, 0), 28, 0.0048, Color(1.0, 0.92, 0.46), Color(0.14, 0.08, 0.02), true)
	refs["sell_pos"] = Vector3(5.6, 0.0, 2.8)
	refs["cook_npc"] = cook

	# --- HELPER NPC («ДЕЖУРНЫЙ») ---
	var helper := build_npc(Color(0.20, 0.46, 0.74), Color(0.26, 0.56, 0.32), Color(0.95, 0.80, 0.24), false)
	helper.position = Vector3(1.8, 0.0, -3.5)
	helper.visible = false
	root.add_child(helper)
	add_sign(helper, "ДЕЖУРНЫЙ", Vector3(0.0, 2.15, 0.0), Vector3.ZERO, 24, 0.0042, Color(0.68, 0.88, 1.0), Color(0.04, 0.08, 0.16), true)
	refs["helper_npc"] = helper

	# --- GOTHIC CORNER ALCOVE & WATCHER (-7.3, 0.0, -5.3) ---
	var alcove := Node3D.new()
	alcove.position = Vector3(-7.35, 0.0, -5.35)
	alcove.rotation_degrees = Vector3(0, 45, 0)
	root.add_child(alcove)
	# Dark stone pedestal & gothic archway framing the watcher
	add_box(alcove, Vector3(0.0, 0.12, -0.55), Vector3(3.1, 0.24, 2.1), mat_gothic, true)
	add_box(alcove, Vector3(0.0, 2.1, -1.52), Vector3(3.2, 4.2, 0.30), mat_gothic, true)
	add_box(alcove, Vector3(-1.38, 2.0, -0.75), Vector3(0.46, 4.0, 1.6), mat_gothic, true)
	add_box(alcove, Vector3(1.38, 2.0, -0.75), Vector3(0.46, 4.0, 1.6), mat_gothic, true)
	add_box(alcove, Vector3(0.0, 3.85, -0.75), Vector3(3.25, 0.62, 1.7), mat_gothic, false)
	# Flickering corner torches
	var torch_lights: Array = []
	var torch_flames: Array = []
	var mat_flame := make_color_mat(Color(1.0, 0.56, 0.14), 0.2, 0.0, 4.5)
	for tx in [-1.18, 1.18]:
		add_cyl(alcove, Vector3(tx, 1.95, 0.10), 0.055, 0.035, 0.55, mat_dark_iron, 8)
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new(); fm.radius = 0.11; fm.height = 0.32; fm.radial_segments = 8; fm.rings = 6
		flame.mesh = fm; flame.position = Vector3(tx, 2.34, 0.10); flame.material_override = mat_flame
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		alcove.add_child(flame)
		torch_flames.append(flame)
		var tl := OmniLight3D.new()
		tl.position = Vector3(tx, 2.55, 0.38)
		tl.light_color = Color(1.0, 0.52, 0.16)
		tl.light_energy = 1.95
		tl.omni_range = 6.2
		tl.shadow_enabled = false
		alcove.add_child(tl)
		torch_lights.append(tl)

	# Watcher standing pivot — faces player's XZ every single frame!
	var watcher_pivot := Node3D.new()
	watcher_pivot.position = Vector3(-7.15, 0.24, -5.15)
	root.add_child(watcher_pivot)
	var portrait_mat := StandardMaterial3D.new()
	portrait_mat.albedo_texture = load_tex("res://assets/textures/watcher_portrait.jpg")
	portrait_mat.roughness = 0.65
	portrait_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	portrait_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	portrait_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var w_quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.88, 2.50)
	w_quad.mesh = qm
	w_quad.position = Vector3(0.0, 1.32, 0.0)
	w_quad.material_override = portrait_mat
	w_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watcher_pivot.add_child(w_quad)
	# Ornate thin dark-iron backplate frame right behind the portrait so it reads as solid 3D figure from angles
	var frame_mat := make_color_mat(Color(0.14, 0.10, 0.12), 0.52, 0.78)
	add_box(watcher_pivot, Vector3(0.0, 1.32, -0.05), Vector3(1.98, 2.60, 0.06), frame_mat, false, Vector3.ZERO, false)
	var w_bubble := add_sign(watcher_pivot, "", Vector3(0.0, 2.95, 0.0), Vector3.ZERO, 40, 0.0056, Color(1.0, 0.86, 0.56), Color(0.28, 0.02, 0.02), true)
	w_bubble.visible = false
	refs["watcher_pivot"] = watcher_pivot
	refs["watcher_quad"] = w_quad
	refs["watcher_bubble"] = w_bubble
	refs["torch_lights"] = torch_lights
	refs["torch_flames"] = torch_flames

	# --- OUTDOOR RAIN STREAKS (toggled during «ЛИВЕНЬ НА ДВОРЕ» event!) ---
	var rain_grp := Node3D.new()
	rain_grp.visible = false
	root.add_child(rain_grp)
	var rain_mat := make_color_mat(Color(0.72, 0.85, 1.0, 0.55), 0.2, 0.0, 0.4)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(60):
		var drop := MeshInstance3D.new()
		var dm := BoxMesh.new(); dm.size = Vector3(0.02, 0.85, 0.02)
		drop.mesh = dm; drop.material_override = rain_mat
		drop.position = Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(0.5, 9.0), rng.randf_range(-21.0, -7.8))
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rain_grp.add_child(drop)
	refs["rain_grp"] = rain_grp

	return refs
