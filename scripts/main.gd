extends Node3D

enum Mode { TITLE, WALK, PEEL, MODAL }

var state: Dictionary
var mode := Mode.TITLE
var active_slot := 0 # 0 = empty hands, 1 = raw, 2 = tool, 3 = peeled, 4 = compote

# Player & strict zero-roll camera
var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var held_anchor: Node3D
var held_prop: Node3D
var cam_yaw := 0.0
var cam_pitch := -0.05
var bob_time := 0.0

# World refs & peeling controller
var world: Dictionary
var peel_ctrl: PeelController
var peel_saved_pos := Vector3.ZERO
var peel_saved_yaw := 0.0
var peel_saved_pitch := 0.0

# UI refs
var ui: Dictionary
var toast_timer := 0.0

# Touch & mouse input tracking
var joy_finger := -1
var joy_center := Vector2.ZERO
var joy_vec := Vector2.ZERO
var look_finger := -1
var look_last := Vector2.ZERO
var peel_finger := -1
var rot_finger := -1
var rot_last := Vector2.ZERO
var mouse_drag_look := false
var mouse_drag_peel := false
var mouse_drag_rot := false
var mouse_last := Vector2.ZERO

# Audio players
var sfx_pickup: AudioStreamPlayer
var sfx_peel: AudioStreamPlayer
var sfx_eye: AudioStreamPlayer
var sfx_sell: AudioStreamPlayer
var sfx_buy: AudioStreamPlayer
var sfx_slot: AudioStreamPlayer
var sfx_complete: AudioStreamPlayer
var sfx_event: AudioStreamPlayer
var sfx_watcher: AudioStreamPlayer

# Automation timers
var helper_phase := 0 # 0=to_heap, 1=loading, 2=to_table, 3=unloading
var helper_timer := 0.0
var peeler_accum := 0.0
var seller_accum := 0.0

# Boost & Events
var boost_timer := 0.0
var event_id := ""
var event_timer := 0.0
var next_event_cd := 42.0
var inspection_sold := 0

# Watcher state
var watcher_cd := 32.0
var watcher_banner_timer := 0.0
var watcher_phrase_idx := 0
var watcher_bob_t := 0.0
var watcher_vignette_alpha := 0.0
var reset_armed := false

# Contextual action state
var current_action := ""

func _ready() -> void:
	state = GameData.load_state()
	_setup_audio()
	world = WorldBuilder.build_world(self)
	_setup_player()
	peel_ctrl = PeelController.new()
	add_child(peel_ctrl)
	peel_ctrl.set_audio(sfx_peel, sfx_eye, sfx_complete)
	peel_ctrl.potato_completed.connect(_on_potato_completed)
	peel_ctrl.progress_changed.connect(_on_peel_progress)
	ui = UIBuilder.build_hud(self)
	_wire_ui()
	_apply_settings_to_world()
	_rebuild_held_prop()
	_refresh_automation_visuals()
	_sync_heap_visuals()
	_refresh_hud()

func _make_sfx(path: String, vol_db: float = -4.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = vol_db
	add_child(p)
	return p

func _setup_audio() -> void:
	sfx_pickup = _make_sfx("res://assets/sfx/pickup.wav", -3.0)
	sfx_peel = _make_sfx("res://assets/sfx/peel.wav", -5.0)
	sfx_eye = _make_sfx("res://assets/sfx/eye_pop.wav", -4.0)
	sfx_sell = _make_sfx("res://assets/sfx/sell.wav", -2.0)
	sfx_buy = _make_sfx("res://assets/sfx/buy.wav", -2.0)
	sfx_slot = _make_sfx("res://assets/sfx/slot.wav", -6.0)
	sfx_complete = _make_sfx("res://assets/sfx/complete.wav", -2.0)
	sfx_event = _make_sfx("res://assets/sfx/event.wav", -3.0)
	sfx_watcher = _make_sfx("res://assets/sfx/watcher_chime.wav", 0.0)

func _setup_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0.0, 0.0, 2.5)
	player.collision_layer = 2
	player.collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	cs.shape = cap
	cs.position = Vector3(0.0, 0.85, 0.0)
	player.add_child(cs)
	add_child(player)

	# Head rotates strictly on X (pitch), Player rotates strictly on Y (yaw), Z ALWAYS 0.0!
	head = Node3D.new()
	head.position = Vector3(0.0, 1.62, 0.0)
	player.add_child(head)

	cam = Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.05
	cam.far = 140.0
	cam.current = true
	head.add_child(cam)

	# First-person held prop anchor attached to camera (empty hands at start!)
	held_anchor = Node3D.new()
	held_anchor.position = Vector3(0.0, 0.0, 0.0)
	cam.add_child(held_anchor)

func _wire_ui() -> void:
	(ui["play_btn"] as Button).pressed.connect(func():
		mode = Mode.WALK
		(ui["title_overlay"] as Control).visible = false
		_show_toast("Выйди во двор через двери и набери картошку!")
		_refresh_hud()
	)
	(ui["shop_btn"] as Button).pressed.connect(_open_shop)
	(ui["shop_close"] as Button).pressed.connect(_close_modals)
	(ui["set_btn"] as Button).pressed.connect(_open_settings)
	(ui["set_close"] as Button).pressed.connect(_close_modals)
	(ui["action_btn"] as Button).pressed.connect(_trigger_action)
	(ui["turn_btn"] as Button).pressed.connect(func(): peel_ctrl.auto_turn_quarter())
	(ui["exit_peel_btn"] as Button).pressed.connect(_exit_peel_mode)

	var slot_btns: Array = ui["slot_btns"]
	for i in range(4):
		var idx := i + 1
		(slot_btns[i] as Button).pressed.connect(func(): _select_slot(idx))

	(ui["tts_btn"] as Button).pressed.connect(func():
		state["watcher_tts"] = not bool(state.get("watcher_tts", true))
		GameData.save_state(state)
		_refresh_settings_ui()
	)
	(ui["test_watcher_btn"] as Button).pressed.connect(func():
		_close_modals()
		_trigger_watcher_phrase(true)
	)
	(ui["shad_btn"] as Button).pressed.connect(func():
		state["shadows"] = not bool(state.get("shadows", true))
		GameData.save_state(state)
		_apply_settings_to_world()
		_refresh_settings_ui()
	)
	(ui["sens_slider"] as HSlider).value_changed.connect(func(v: float):
		state["look_sens"] = v
		(ui["sens_lbl"] as Label).text = "Чувствительность камеры: %.1fx" % v
		GameData.save_state(state)
	)
	(ui["reset_btn"] as Button).pressed.connect(func():
		if not reset_armed:
			reset_armed = true
			(ui["reset_btn"] as Button).text = "Точно сбросить? Нажми ещё раз"
		else:
			reset_armed = false
			state = GameData.default_state()
			active_slot = 0
			boost_timer = 0.0
			event_id = ""
			event_timer = 0.0
			GameData.save_state(state)
			_rebuild_held_prop()
			_refresh_automation_visuals()
			_sync_heap_visuals()
			_apply_settings_to_world()
			_close_modals()
			_refresh_hud()
			_show_toast("Сохранение сброшено")
	)

func _apply_settings_to_world() -> void:
	var sun: DirectionalLight3D = world["sun"]
	sun.shadow_enabled = bool(state.get("shadows", true))

func _refresh_settings_ui() -> void:
	(ui["tts_btn"] as Button).text = "Озвучка наблюдателя (TTS): " + ("ВКЛ" if bool(state.get("watcher_tts", true)) else "ВЫКЛ")
	(ui["shad_btn"] as Button).text = "Тени: " + ("ВКЛ" if bool(state.get("shadows", true)) else "ВЫКЛ")
	var s := float(state.get("look_sens", 1.0))
	(ui["sens_slider"] as HSlider).value = s
	(ui["sens_lbl"] as Label).text = "Чувствительность камеры: %.1fx" % s
	reset_armed = false
	(ui["reset_btn"] as Button).text = "Сбросить сохранение"

func _open_shop() -> void:
	if mode == Mode.PEEL:
		_exit_peel_mode()
	if mode == Mode.TITLE:
		return
	mode = Mode.MODAL
	_build_shop_items()
	(ui["shop_modal"] as Control).visible = true
	(ui["set_modal"] as Control).visible = false
	_release_all_touches()

func _open_settings() -> void:
	if mode == Mode.PEEL:
		_exit_peel_mode()
	if mode == Mode.TITLE:
		return
	mode = Mode.MODAL
	_refresh_settings_ui()
	(ui["set_modal"] as Control).visible = true
	(ui["shop_modal"] as Control).visible = false
	_release_all_touches()

func _close_modals() -> void:
	(ui["shop_modal"] as Control).visible = false
	(ui["set_modal"] as Control).visible = false
	if mode == Mode.MODAL:
		mode = Mode.WALK
	_refresh_hud()

func _release_all_touches() -> void:
	joy_finger = -1
	look_finger = -1
	peel_finger = -1
	rot_finger = -1
	joy_vec = Vector2.ZERO
	mouse_drag_look = false
	mouse_drag_peel = false
	mouse_drag_rot = false
	(ui["joy_knob"] as Control).position = Vector2(40, 40)

func _select_slot(slot_num: int) -> void:
	if mode == Mode.MODAL or mode == Mode.TITLE:
		return
	if slot_num == 4 and int(state["compote"]) > 0 and active_slot == 4:
		_drink_compote()
		return
	# Tapping active slot again unequips back to empty hands!
	active_slot = 0 if active_slot == slot_num else slot_num
	sfx_slot.play()
	_rebuild_held_prop()
	_refresh_hud()

func _drink_compote() -> void:
	if int(state["compote"]) <= 0:
		_show_toast("Нет компота — купи в магазине!")
		return
	state["compote"] = int(state["compote"]) - 1
	boost_timer = 25.0
	sfx_buy.play()
	GameData.save_state(state)
	_show_toast("Компот! +55% скорость и шире срез (25 с)")
	_refresh_hud()

func _rebuild_held_prop() -> void:
	if held_prop and is_instance_valid(held_prop):
		held_prop.queue_free()
		held_prop = null
	if mode == Mode.PEEL:
		return
	if active_slot == 1 and int(state["raw"]) > 0:
		held_prop = WorldBuilder.build_carry_prop(int(state["carrier_lv"]), int(state["raw"]), false, int(state["variety_lv"]))
		held_prop.position = Vector3(0.0, -0.34, -0.62)
		held_anchor.add_child(held_prop)
	elif active_slot == 2:
		# Handle-first FPS tool held strictly by handle, blade pointing forward!
		held_prop = WorldBuilder.build_tool_mesh(int(state["tool_lv"]), true)
		held_prop.position = Vector3(0.32, -0.26, -0.44)
		held_prop.rotation_degrees = Vector3(14, 18, -10)
		held_anchor.add_child(held_prop)
	elif active_slot == 3 and int(state["peeled"]) > 0:
		held_prop = WorldBuilder.build_carry_prop(0, int(state["peeled"]), true, int(state["variety_lv"]))
		held_prop.position = Vector3(0.0, -0.34, -0.60)
		held_anchor.add_child(held_prop)

func _show_toast(msg: String) -> void:
	var t: Label = ui["toast_lbl"]
	t.text = msg
	t.visible = true
	toast_timer = 2.8

func _sync_heap_visuals() -> void:
	var rem := clampi(int(state.get("heap_remaining", GameData.HEAP_TOTAL)), 0, GameData.HEAP_TOTAL)
	var ratio := float(rem) / float(GameData.HEAP_TOTAL)
	var vtot := int(world.get("heap_visual_total", GameData.HEAP_TOTAL))
	var mmi: MultiMeshInstance3D = world.get("heap_mmi")
	if mmi and mmi.multimesh:
		var vis := rem if vtot == GameData.HEAP_TOTAL else (0 if rem <= 0 else maxi(1, int(ceil(ratio * float(vtot)))))
		mmi.visible = (vis > 0)
		mmi.multimesh.visible_instance_count = vis
	var core: MeshInstance3D = world.get("heap_core")
	if core:
		core.visible = (rem > 0)
		var s := pow(maxf(ratio, 0.001), 0.3333)
		core.scale = Vector3(s, s * 0.56, s * 0.88)
	var col_body: StaticBody3D = world.get("heap_col_body")
	if col_body:
		for ch in col_body.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = (rem <= 0)
	var lbl: Label3D = world.get("heap_sign")
	if lbl:
		if rem > 0:
			lbl.text = "КУЧА КАРТОШКИ\n%s / %s шт.\n[Нажми «ВЗЯТЬ»]" % [GameData.format_int(rem), GameData.format_int(GameData.HEAP_TOTAL)]
		else:
			lbl.text = "КУЧА ПУСТА!\n0 / %s шт." % GameData.format_int(GameData.HEAP_TOTAL)

func _refresh_hud() -> void:
	var money_lbl: Label = ui["money_lbl"]
	money_lbl.text = "%d ₽" % int(state["money"])
	var v_name: String = str(GameData.VARIETIES[clampi(int(state["variety_lv"]), 0, GameData.VARIETIES.size() - 1)]["name"])
	var extra := ("  •  Компот: %dс" % int(ceil(boost_timer))) if boost_timer > 0.0 else ""
	var hrem_str := GameData.format_int(int(state.get("heap_remaining", GameData.HEAP_TOTAL)))
	(ui["sub_lbl"] as Label).text = "Сорт: %s  •  Цена: %d ₽/шт.  •  Куча: %s%s" % [v_name, GameData.sell_price_each(state, event_id), hrem_str, extra]

	var walking := (mode == Mode.WALK)
	(ui["crosshair"] as Control).visible = walking
	(ui["joy_base"] as Control).visible = walking
	(ui["hotbar"] as Control).visible = (mode == Mode.WALK or mode == Mode.PEEL)
	(ui["peel_ui"] as Control).visible = (mode == Mode.PEEL)

	# Objective hint
	var raw := int(state["raw"])
	var hraw := int(state["hopper_raw"])
	var hpeel := int(state["hopper_peeled"])
	var peeled := int(state["peeled"])
	var hint := "Выйди во двор и набери картошку"
	if peeled > 0 and raw == 0 and hraw == 0:
		hint = "Сдай чищеную картошку в СТОЛОВУЮ!"
	elif raw > 0 or hraw > 0:
		hint = "Подойди к разделочному столу и нажми «ЧИСТИТЬ»"
	elif hpeel > 0:
		hint = "Забери готовую картошку со стола!"
	(ui["hint_lbl"] as Label).text = hint

	# Event banner
	var ep: Control = ui["ev_panel"]
	if event_id != "":
		ep.visible = true
		var ev_data := _find_event(event_id)
		var extra_q := ""
		if event_id == "inspection":
			extra_q = " (%d/6)" % inspection_sold
		(ui["ev_lbl"] as Label).text = "%s: %s%s  [%dс]" % [ev_data["title"], ev_data["desc"], extra_q, int(ceil(event_timer))]
	else:
		ep.visible = false

	# Hotbar 1-4 Roblox style
	var cap := GameData.max_raw(state)
	var c_short: String = str(GameData.CARRIERS[clampi(int(state["carrier_lv"]), 0, GameData.CARRIERS.size() - 1)]["short"])
	var t_short: String = str(GameData.TOOLS[clampi(int(state["tool_lv"]), 0, GameData.TOOLS.size() - 1)]["short"])
	var titles := [c_short, t_short, "Чищеная", "Компот"]
	var counts := ["%d/%d" % [raw, cap], "Слот 2", str(peeled), str(int(state["compote"]))]
	var sbtns: Array = ui["slot_btns"]
	var stitles: Array = ui["slot_title_lbls"]
	var scounts: Array = ui["slot_count_lbls"]
	for i in range(4):
		(stitles[i] as Label).text = titles[i]
		(scounts[i] as Label).text = counts[i]
		var is_act := (active_slot == i + 1)
		var bg := Color(0.28, 0.22, 0.08, 0.94) if is_act else Color(0.10, 0.11, 0.14, 0.80)
		var brd := Color(1.0, 0.84, 0.28, 1.0) if is_act else Color(0.62, 0.66, 0.72, 0.44)
		(sbtns[i] as Button).add_theme_stylebox_override("normal", UIBuilder.make_box_style(bg, brd, 10, 3 if is_act else 1, 4, 4))

	if mode == Mode.PEEL:
		var avail := int(state["raw"]) + int(state["hopper_raw"])
		(ui["peel_lbl"] as Label).text = "Очищено: %d%%  •  Сырой осталось: %d" % [int(round(peel_ctrl.pct)), avail]

func _find_event(id_str: String) -> Dictionary:
	for ev in GameData.EVENTS:
		if ev["id"] == id_str:
			return ev
	return GameData.EVENTS[0]

func _refresh_automation_visuals() -> void:
	var helper: Node3D = world["helper_npc"]
	helper.visible = int(state["helper_lv"]) >= 1
	var p_on := int(state["peeler_lv"]) >= 1
	(world["peeler_machine"] as Node3D).visible = p_on
	(world["peeler_pad"] as Node3D).visible = not p_on
	(world["peeler_locked_lbl"] as Node3D).visible = not p_on

	var raw_grp: Node3D = world["table_raw_grp"]
	for i in range(raw_grp.get_child_count()):
		(raw_grp.get_child(i) as Node3D).visible = i < mini(int(state["hopper_raw"]), 6)
	var peel_grp: Node3D = world["table_peeled_grp"]
	for i in range(peel_grp.get_child_count()):
		(peel_grp.get_child(i) as Node3D).visible = i < mini(int(state["hopper_peeled"]), 6)

# --- INPUT: Clean multi-touch separation + zero-tilt camera ---
func _input(event: InputEvent) -> void:
	# Always release ended touches even if lifted over UI button
	if event is InputEventScreenTouch and not event.pressed:
		if event.index == joy_finger:
			joy_finger = -1
			joy_vec = Vector2.ZERO
			(ui["joy_knob"] as Control).position = Vector2(40, 40)
		elif event.index == look_finger:
			look_finger = -1
		elif event.index == peel_finger:
			peel_finger = -1
		elif event.index == rot_finger:
			rot_finger = -1
	if event is InputEventMouseButton and not event.pressed:
		mouse_drag_look = false
		mouse_drag_peel = false
		mouse_drag_rot = false

func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.TITLE or mode == Mode.MODAL:
		return

	var vw := get_viewport().get_visible_rect().size.x
	var sens := float(state.get("look_sens", 1.0))

	if event is InputEventScreenTouch:
		if event.pressed:
			if mode == Mode.WALK:
				if event.position.x < vw * 0.42 and joy_finger == -1:
					joy_finger = event.index
					var jb: Control = ui["joy_base"]; joy_center = jb.global_position + jb.size * 0.5
					_update_joystick(event.position)
				elif look_finger == -1:
					look_finger = event.index
					look_last = event.position
			elif mode == Mode.PEEL:
				var hit_p := peel_ctrl.peel_at_screen(cam, event.position, boost_timer > 0.0)
				if hit_p and peel_finger == -1:
					peel_finger = event.index
				elif rot_finger == -1:
					rot_finger = event.index
					rot_last = event.position

	elif event is InputEventScreenDrag:
		if mode == Mode.WALK:
			if event.index == joy_finger:
				_update_joystick(event.position)
			elif event.index == look_finger:
				var d: Vector2 = event.position - look_last
				look_last = event.position
				cam_yaw -= d.x * 0.0052 * sens
				cam_pitch = clampf(cam_pitch - d.y * 0.0044 * sens, -1.18, 1.18)
		elif mode == Mode.PEEL:
			if event.index == peel_finger:
				peel_ctrl.peel_at_screen(cam, event.position, boost_timer > 0.0)
			elif event.index == rot_finger:
				var d: Vector2 = event.position - rot_last
				rot_last = event.position
				peel_ctrl.rotate_potato(d.x, d.y)

	# Desktop mouse/keyboard convenience fallback
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available():
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if mode == Mode.WALK:
				mouse_drag_look = true
				mouse_last = event.position
			elif mode == Mode.PEEL:
				if peel_ctrl.peel_at_screen(cam, event.position, boost_timer > 0.0):
					mouse_drag_peel = true
				else:
					mouse_drag_rot = true
					mouse_last = event.position
	elif event is InputEventMouseMotion and not DisplayServer.is_touchscreen_available():
		if mode == Mode.WALK and mouse_drag_look:
			var d: Vector2 = event.position - mouse_last
			mouse_last = event.position
			cam_yaw -= d.x * 0.005 * sens
			cam_pitch = clampf(cam_pitch - d.y * 0.004 * sens, -1.18, 1.18)
		elif mode == Mode.PEEL:
			if mouse_drag_peel:
				peel_ctrl.peel_at_screen(cam, event.position, boost_timer > 0.0)
			elif mouse_drag_rot:
				var d: Vector2 = event.position - mouse_last
				mouse_last = event.position
				peel_ctrl.rotate_potato(d.x, d.y)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1: _select_slot(1)
		elif event.keycode == KEY_2: _select_slot(2)
		elif event.keycode == KEY_3: _select_slot(3)
		elif event.keycode == KEY_4: _select_slot(4)
		elif event.keycode == KEY_E: _trigger_action()

func _update_joystick(pos: Vector2) -> void:
	var max_r := 52.0
	var off := pos - joy_center
	if off.length() > max_r:
		off = off.normalized() * max_r
	joy_vec = off / max_r
	(ui["joy_knob"] as Control).position = Vector2(40, 40) + off

# --- CONTEXTUAL STATION ACTIONS ---
func _update_action_prompt() -> void:
	var btn: Button = ui["action_btn"]
	if mode != Mode.WALK:
		btn.visible = false
		current_action = ""
		return
	var ppos := player.global_position
	var d_heap := Vector2(ppos.x - (world["heap_pos"] as Vector3).x, ppos.z - (world["heap_pos"] as Vector3).z).length()
	var d_table := Vector2(ppos.x - (world["table_pos"] as Vector3).x, ppos.z - (world["table_pos"] as Vector3).z).length()
	var d_sell := Vector2(ppos.x - (world["sell_pos"] as Vector3).x, ppos.z - (world["sell_pos"] as Vector3).z).length()
	var cap := GameData.max_raw(state)

	var hrem_chk := int(state.get("heap_remaining", GameData.HEAP_TOTAL))
	if d_heap < 6.0 and hrem_chk > 0 and int(state["raw"]) < cap:
		current_action = "pickup"
		btn.text = "ВЗЯТЬ (%d/%d)" % [int(state["raw"]), cap]
		btn.visible = true
	elif d_table < 2.8 and int(state["hopper_peeled"]) > 0:
		current_action = "take_peeled"
		btn.text = "ЗАБРАТЬ (%d)" % int(state["hopper_peeled"])
		btn.visible = true
	elif d_table < 2.8 and (int(state["raw"]) > 0 or int(state["hopper_raw"]) > 0):
		current_action = "peel"
		btn.text = "ЧИСТИТЬ (%d)" % (int(state["raw"]) + int(state["hopper_raw"]))
		btn.visible = true
	elif d_sell < 3.1 and int(state["peeled"]) > 0:
		current_action = "sell"
		btn.text = "ПРОДАТЬ (%d)" % int(state["peeled"])
		btn.visible = true
	elif active_slot == 4 and int(state["compote"]) > 0 and boost_timer <= 0.0:
		current_action = "compote"
		btn.text = "ВЫПИТЬ КОМПОТ"
		btn.visible = true
	else:
		current_action = ""
		btn.visible = false

func _trigger_action() -> void:
	match current_action:
		"pickup":
			var cap := GameData.max_raw(state)
			var hrem := int(state.get("heap_remaining", GameData.HEAP_TOTAL))
			if hrem <= 0:
				_show_toast("Вся куча (100 000 шт.) разобрана!")
				return
			if int(state["raw"]) >= cap:
				_show_toast("Нет места! Купи ведро побольше в магазине")
				return
			state["heap_remaining"] = hrem - 1
			state["raw"] = mini(cap, int(state["raw"]) + 1)
			active_slot = 1
			sfx_pickup.play()
			_rebuild_held_prop()
			_sync_heap_visuals()
			GameData.save_state(state)
			_refresh_hud()
		"take_peeled":
			var got := int(state["hopper_peeled"])
			state["hopper_peeled"] = 0
			state["peeled"] = int(state["peeled"]) + got
			active_slot = 3
			sfx_pickup.play()
			_rebuild_held_prop()
			_refresh_automation_visuals()
			GameData.save_state(state)
			_show_toast("Забрано чищеной картошки: +%d шт." % got)
			_refresh_hud()
		"peel":
			_enter_peel_mode()
		"sell":
			var cnt := int(state["peeled"])
			if cnt <= 0:
				return
			var gain := cnt * GameData.sell_price_each(state, event_id)
			state["peeled"] = 0
			state["money"] = int(state["money"]) + gain
			state["total_sold"] = int(state["total_sold"]) + cnt
			if event_id == "inspection":
				inspection_sold += cnt
				if inspection_sold >= 6:
					state["money"] = int(state["money"]) + 260
					_show_toast("Проверка пройдена! +%d ₽ (+260 ₽ бонус)" % gain)
					event_id = ""
					event_timer = 0.0
				else:
					_show_toast("Продано %d шт. → +%d ₽" % [cnt, gain])
			else:
				_show_toast("Продано %d шт. → +%d ₽" % [cnt, gain])
			sfx_sell.play()
			_rebuild_held_prop()
			GameData.save_state(state)
			_refresh_hud()
		"compote":
			_drink_compote()

func _enter_peel_mode() -> void:
	if int(state["raw"]) <= 0 and int(state["hopper_raw"]) <= 0:
		_show_toast("Нет сырой картошки!")
		return
	peel_saved_pos = player.global_position
	peel_saved_yaw = cam_yaw
	peel_saved_pitch = cam_pitch
	mode = Mode.PEEL
	_release_all_touches()
	_rebuild_held_prop()
	# Snap camera strictly zero-roll looking comfortably down at the cutting board!
	var bpos: Vector3 = world["board_world_pos"]
	cam.global_position = bpos + Vector3(0.0, 0.34, 0.72)
	cam.look_at(bpos, Vector3.UP)
	peel_ctrl.begin_potato(bpos, int(state["variety_lv"]), int(state["tool_lv"]))
	_refresh_hud()

func _exit_peel_mode() -> void:
	peel_ctrl.stop_peeling()
	mode = Mode.WALK
	player.global_position = peel_saved_pos
	cam_yaw = peel_saved_yaw
	cam_pitch = peel_saved_pitch
	# Restore strict zero-roll camera transform under head!
	cam.position = Vector3.ZERO
	cam.rotation = Vector3.ZERO
	player.rotation = Vector3(0.0, cam_yaw, 0.0)
	head.rotation = Vector3(cam_pitch, 0.0, 0.0)
	_rebuild_held_prop()
	_refresh_hud()

func _on_peel_progress(pct: float) -> void:
	(ui["peel_bar"] as ProgressBar).value = pct
	var avail := int(state["raw"]) + int(state["hopper_raw"])
	(ui["peel_lbl"] as Label).text = "Очищено: %d%%  •  Сырой осталось: %d" % [int(round(pct)), avail]

func _on_potato_completed() -> void:
	# Consume 1 raw potato (from player hands first, then table hopper)
	if int(state["raw"]) > 0:
		state["raw"] = int(state["raw"]) - 1
	elif int(state["hopper_raw"]) > 0:
		state["hopper_raw"] = int(state["hopper_raw"]) - 1
	state["peeled"] = int(state["peeled"]) + 1
	_refresh_automation_visuals()
	GameData.save_state(state)
	_show_toast("Готово! Чищеная картошка +1 (всего %d)" % int(state["peeled"]))
	if int(state["raw"]) > 0 or int(state["hopper_raw"]) > 0:
		peel_ctrl.begin_potato(world["board_world_pos"], int(state["variety_lv"]), int(state["tool_lv"]))
		_refresh_hud()
	else:
		active_slot = 3
		_exit_peel_mode()

# --- SHOP BUILDING ---
func _build_shop_items() -> void:
	var list: VBoxContainer = ui["shop_list"]
	for ch in list.get_children():
		ch.queue_free()
	var font_bold: Font = load("res://assets/fonts/NotoSans-Bold.ttf")

	var add_header := func(title: String):
		var l := Label.new()
		l.text = title
		l.add_theme_font_override("font", font_bold)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.62, 0.90, 0.72))
		list.add_child(l)

	var add_row := func(title: String, desc: String, price: int, owned: bool, cb: Callable):
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UIBuilder.make_box_style(Color(0.14, 0.16, 0.20, 0.92), Color(0.45, 0.50, 0.58, 0.35), 10, 1, 14, 10))
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row.add_child(h)
		var vc := VBoxContainer.new()
		vc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(vc)
		var tl := Label.new(); tl.text = title
		tl.add_theme_font_override("font", font_bold); tl.add_theme_font_size_override("font_size", 15)
		vc.add_child(tl)
		var dl := Label.new(); dl.text = desc
		dl.add_theme_font_size_override("font_size", 12)
		dl.add_theme_color_override("font_color", Color(0.80, 0.82, 0.86))
		vc.add_child(dl)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142, 46)
		var eff_price := GameData.discount_price(price, event_id)
		if owned:
			btn.text = "МАКС / ЕСТЬ"
			btn.disabled = true
			UIBuilder.style_button(btn, Color(0.20, 0.24, 0.22), Color(0.42, 0.52, 0.45), 13, font_bold, 10)
		else:
			btn.text = ("%d ₽ (-25%%)" % eff_price) if event_id == "discount" else ("%d ₽" % eff_price)
			var can_buy := int(state["money"]) >= eff_price
			btn.disabled = not can_buy
			UIBuilder.style_button(btn, Color(0.20, 0.54, 0.28) if can_buy else Color(0.24, 0.24, 0.28), Color(0.56, 0.96, 0.62) if can_buy else Color(0.45, 0.45, 0.50), 14, font_bold, 10)
			btn.pressed.connect(func():
				if int(state["money"]) >= eff_price:
					state["money"] = int(state["money"]) - eff_price
					cb.call()
					sfx_buy.play()
					GameData.save_state(state)
					_rebuild_held_prop()
					_refresh_automation_visuals()
					_refresh_hud()
					_build_shop_items()
			)
		h.add_child(btn)

	# 1. Tools
	add_header.call("НОЖИ И ИНСТРУМЕНТЫ (шире срез и выше цена)")
	var tlv := int(state["tool_lv"])
	if tlv < GameData.TOOLS.size() - 1:
		var nxt: Dictionary = GameData.TOOLS[tlv + 1]
		add_row.call("Ур. %d: %s" % [tlv + 2, nxt["name"]], "Сейчас: %s • Бонус цены x%.2f" % [GameData.TOOLS[tlv]["name"], float(nxt["mult"])], int(nxt["price"]), false, func(): state["tool_lv"] = tlv + 1; active_slot = 2)
	else:
		add_row.call("Золотой резак", "Максимальный инструмент!", 0, true, func(): pass)

	# 2. Carriers (Hands -> Buckets -> Tub -> Cart)
	add_header.call("ВМЕСТИМОСТЬ (от рук до ведра и тележки)")
	var clv := int(state["carrier_lv"])
	if clv < GameData.CARRIERS.size() - 1:
		var nc: Dictionary = GameData.CARRIERS[clv + 1]
		add_row.call(str(nc["name"]), "Вместимость: %d → %d сырых картошек" % [GameData.max_raw(state), int(nc["cap"])], int(nc["price"]), false, func(): state["carrier_lv"] = clv + 1)
	else:
		add_row.call("Садовая тележка", "Максимальная вместимость (45 шт.)", 0, true, func(): pass)

	# 3. Varieties
	add_header.call("СОРТА КАРТОШКИ (дороже продажа)")
	var vlv := int(state["variety_lv"])
	if vlv < GameData.VARIETIES.size() - 1:
		var nv: Dictionary = GameData.VARIETIES[vlv + 1]
		add_row.call("Сорт: %s" % nv["name"], "Базовая цена: %d ₽ → %d ₽/шт." % [int(GameData.VARIETIES[vlv]["value"]), int(nv["value"])], int(nv["price"]), false, func(): state["variety_lv"] = vlv + 1)
	else:
		add_row.call("Золотой клубень", "Лучший сорт!", 0, true, func(): pass)

	# 4. Automation
	add_header.call("АВТОМАТИЗАЦИЯ (работают в зале)")
	var hlv := int(state["helper_lv"])
	add_row.call("Дежурный NPC (Ур. %d)" % hlv, "Ходит во двор и носит сырую картошку на стол", int(GameData.HELPER_PRICES[mini(hlv, 3)]), hlv >= GameData.HELPER_PRICES.size(), func(): state["helper_lv"] = hlv + 1)
	var plv := int(state["peeler_lv"])
	add_row.call("Картофелечистка (Ур. %d)" % plv, "Автоматически чистит картошку из миски стола", int(GameData.PEELER_PRICES[mini(plv, 3)]), plv >= GameData.PEELER_PRICES.size(), func(): state["peeler_lv"] = plv + 1)
	var slv := int(state["seller_lv"])
	add_row.call("Буфетчица / Авто-продажа (Ур. %d)" % slv, "Сама сдаёт готовую картошку со стола за деньги", int(GameData.SELLER_PRICES[mini(slv, 2)]), slv >= GameData.SELLER_PRICES.size(), func(): state["seller_lv"] = slv + 1)

	# 5. Extras
	add_header.call("РАЗНОЕ")
	var blv := int(state["boots_lv"])
	add_row.call("Кроссовки (Ур. %d)" % blv, "+15% к скорости бега по залу и двору", int(GameData.BOOTS_PRICES[mini(blv, 3)]), blv >= GameData.BOOTS_PRICES.size(), func(): state["boots_lv"] = blv + 1)
	add_row.call("Компот из столовой (Слот 4)", "+55% скорость и шире срез на 25 с (есть: %d)" % int(state["compote"]), GameData.COMPOTE_PRICE, false, func(): state["compote"] = int(state["compote"]) + 1)

# --- WATCHER LOGIC (ALWAYS stares at player + speaks ~1x per minute!) ---
func _trigger_watcher_phrase(forced: bool = false) -> void:
	var phrase: String = GameData.WATCHER_PHRASES[watcher_phrase_idx % GameData.WATCHER_PHRASES.size()]
	watcher_phrase_idx += 1
	watcher_banner_timer = 4.6
	watcher_vignette_alpha = 0.34
	(ui["watcher_lbl"] as Label).text = "«%s»" % phrase
	(ui["watcher_banner"] as Control).visible = true
	var bub: Label3D = world["watcher_bubble"]
	bub.text = phrase
	bub.visible = true
	sfx_watcher.play()
	if bool(state.get("watcher_tts", true)):
		var voices := DisplayServer.tts_get_voices_for_language("ru")
		if not voices.is_empty():
			DisplayServer.tts_speak(phrase, voices[0], 78, 0.76, 0.86, 0, true)
	if not forced:
		watcher_cd = randf_range(46.0, 74.0)

# --- MAIN LOOP ---
func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			(ui["toast_lbl"] as Control).visible = false

	# Boost timer
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
		if int(ceil(boost_timer)) != int(ceil(boost_timer + delta)):
			_refresh_hud()

	# Watcher always turns smoothly to stare straight at player on Y!
	watcher_bob_t += delta
	var wp: Node3D = world["watcher_pivot"]
	var target_pos := cam.global_position if mode == Mode.TITLE else player.global_position
	var dx := target_pos.x - wp.global_position.x
	var dz := target_pos.z - wp.global_position.z
	wp.rotation.y = atan2(dx, dz)
	var wquad: Node3D = world["watcher_quad"]
	wquad.position.y = 1.32 + sin(watcher_bob_t * 1.8) * 0.035

	# Flickering gothic alcove torches
	var tlights: Array = world["torch_lights"]
	var tflames: Array = world["torch_flames"]
	for i in range(tlights.size()):
		var flk := 0.85 + sin(watcher_bob_t * 11.0 + i * 2.4) * 0.16 + sin(watcher_bob_t * 23.0 + i) * 0.09
		(tlights[i] as OmniLight3D).light_energy = (2.8 if event_id == "watcher" else 1.85) * flk
		var sc := 0.92 + sin(watcher_bob_t * 15.0 + i * 1.7) * 0.15
		(tflames[i] as Node3D).scale = Vector3(sc, sc * 1.12, sc)

	if watcher_banner_timer > 0.0:
		watcher_banner_timer -= delta
		if watcher_banner_timer <= 0.0:
			(ui["watcher_banner"] as Control).visible = false
			(world["watcher_bubble"] as Label3D).visible = false
	if watcher_vignette_alpha > 0.0:
		watcher_vignette_alpha = maxf(0.0, watcher_vignette_alpha - delta * 0.16)
		(ui["watcher_vignette"] as ColorRect).color = Color(0.68, 0.04, 0.06, watcher_vignette_alpha)

	# Title screen scenic gentle orbit over sunlit school hall (zero roll!)
	if mode == Mode.TITLE:
		var ang := sin(watcher_bob_t * 0.22) * 0.32
		player.position = Vector3(sin(ang) * 1.2, 0.0, 2.8)
		player.rotation = Vector3(0.0, ang * 0.6, 0.0)
		head.rotation = Vector3(-0.08, 0.0, 0.0)
		cam.position = Vector3.ZERO
		cam.rotation = Vector3.ZERO
		return

	# Watcher periodic trigger (~every 1 min)
	watcher_cd -= delta
	if watcher_cd <= 0.0 and mode == Mode.WALK:
		_trigger_watcher_phrase(false)

	# Random Events cycle
	if event_id != "":
		event_timer -= delta
		if event_id == "rain":
			var rg: Node3D = world["rain_grp"]
			rg.visible = true
			for ch in rg.get_children():
				var dnode := ch as Node3D
				dnode.position.y -= 13.5 * delta
				if dnode.position.y < 0.0:
					dnode.position.y = randf_range(7.0, 9.5)
		if event_timer <= 0.0:
			event_id = ""
			(world["rain_grp"] as Node3D).visible = false
			(world["sun"] as DirectionalLight3D).light_color = Color(1.0, 0.95, 0.85)
			(world["sun"] as DirectionalLight3D).light_energy = 1.55
			(world["sky_mat"] as ProceduralSkyMaterial).sky_top_color = Color(0.24, 0.52, 0.88)
			next_event_cd = randf_range(68.0, 102.0)
			_show_toast("Ивент завершился")
		_refresh_hud()
	else:
		next_event_cd -= delta
		if next_event_cd <= 0.0 and mode == Mode.WALK:
			_start_random_event()

	# Automation systems
	_step_automation(delta)

	if mode == Mode.WALK:
		_update_action_prompt()

func _start_random_event() -> void:
	var ev: Dictionary = GameData.EVENTS[randi() % GameData.EVENTS.size()]
	event_id = str(ev["id"])
	event_timer = float(ev["duration"])
	inspection_sold = 0
	sfx_event.play()
	_show_toast("ИВЕНТ: %s — %s" % [ev["title"], ev["desc"]])
	var sun: DirectionalLight3D = world["sun"]
	var sky: ProceduralSkyMaterial = world["sky_mat"]
	if event_id == "golden":
		sun.light_color = Color(1.0, 0.82, 0.42)
		sun.light_energy = 1.95
	elif event_id == "rain":
		sun.light_color = Color(0.72, 0.80, 0.94)
		sun.light_energy = 0.85
		sky.sky_top_color = Color(0.24, 0.28, 0.36)
		(world["rain_grp"] as Node3D).visible = true
	elif event_id == "watcher":
		sun.light_color = Color(0.95, 0.62, 0.56)
		_trigger_watcher_phrase(true)
	_refresh_hud()

func _step_automation(delta: float) -> void:
	# 1. Helper NPC («Дежурный») physically walks between heap & table hopper!
	var hlv := int(state["helper_lv"])
	if hlv >= 1:
		var hnpc: Node3D = world["helper_npc"]
		var hcap := GameData.hopper_cap(state)
		var speed := 1.6 + float(hlv) * 0.45
		var batch := hlv
		var p_heap := Vector3(-0.6, 0.0, -11.9)
		var p_table := Vector3(1.8, 0.0, -3.5)
		var heap_left_npc := int(state.get("heap_remaining", GameData.HEAP_TOTAL))
		if helper_phase == 0 and heap_left_npc <= 0:
			helper_timer = 0.0
		elif helper_phase == 0 or helper_phase == 2:
			var going_out := (helper_phase == 0)
			var target := p_heap if going_out else p_table
			var p_door_out := Vector3(0.0, 0.0, -7.85)
			var p_door_in := Vector3(0.0, 0.0, -6.15)
			# Route strictly through doorway waypoints so NPC never stalls or clips walls
			if going_out and hnpc.position.z > -7.55:
				target = p_door_out
			elif (not going_out) and hnpc.position.z < -6.45:
				target = p_door_in
			var diff := target - hnpc.position
			diff.y = 0.0
			if diff.length() < 0.30:
				if target == p_heap or target == p_table:
					helper_phase = 1 if going_out else 3
					helper_timer = 1.6
			else:
				var step := diff.normalized() * speed * delta
				hnpc.position += step
				hnpc.rotation.y = atan2(diff.x, diff.z)
				hnpc.position.y = absf(sin(watcher_bob_t * 8.0)) * 0.05
		else:
			helper_timer -= delta
			if helper_timer <= 0.0:
				if helper_phase == 3 and int(state["hopper_raw"]) < hcap:
					var hrem_h := int(state.get("heap_remaining", GameData.HEAP_TOTAL))
					var take := mini(batch, mini(hrem_h, hcap - int(state["hopper_raw"])))
					if take > 0:
						state["heap_remaining"] = hrem_h - take
						state["hopper_raw"] = int(state["hopper_raw"]) + take
						_sync_heap_visuals()
						_refresh_automation_visuals()
						GameData.save_state(state)
						_refresh_hud()
				helper_phase = 2 if helper_phase == 1 else 0

	# 2. Auto-Peeler Drum («Картофелечистка»)
	var plv := int(state["peeler_lv"])
	if plv >= 1:
		var rotor: Node3D = world["peeler_rotor"]
		if int(state["hopper_raw"]) > 0:
			rotor.rotation.y += (3.5 + plv * 1.4) * delta
			peeler_accum += delta
			var interval := maxf(2.2, 6.5 - plv * 1.2)
			if peeler_accum >= interval:
				peeler_accum = 0.0
				state["hopper_raw"] = int(state["hopper_raw"]) - 1
				state["hopper_peeled"] = int(state["hopper_peeled"]) + 1
				_refresh_automation_visuals()
				_refresh_hud()

	# 3. Auto-Seller («Буфетчица»)
	var slv := int(state["seller_lv"])
	if slv >= 1 and (int(state["hopper_peeled"]) > 0 or int(state["peeled"]) > 0):
		seller_accum += delta
		var s_int := maxf(3.0, 9.0 - slv * 2.0)
		if seller_accum >= s_int:
			seller_accum = 0.0
			var sold := 0
			if int(state["hopper_peeled"]) > 0:
				state["hopper_peeled"] = int(state["hopper_peeled"]) - 1
				sold = 1
			elif int(state["peeled"]) > 0 and active_slot != 3:
				state["peeled"] = int(state["peeled"]) - 1
				sold = 1
			if sold > 0:
				var gain := GameData.sell_price_each(state, event_id)
				state["money"] = int(state["money"]) + gain
				state["total_sold"] = int(state["total_sold"]) + 1
				GameData.save_state(state)
				_refresh_automation_visuals()
				_refresh_hud()

func _physics_process(delta: float) -> void:
	if mode != Mode.WALK:
		return

	# Strict zero-roll orientation: Y on player, X on head, Z ALWAYS 0!
	player.rotation = Vector3(0.0, cam_yaw, 0.0)
	head.rotation = Vector3(cam_pitch, 0.0, 0.0)
	cam.rotation = Vector3.ZERO

	# Keyboard WASD combined with virtual joystick
	var inp := joy_vec
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): inp.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): inp.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): inp.x += 1.0
	if inp.length() > 1.0:
		inp = inp.normalized()

	var fwd := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	var move_dir := (right * inp.x - fwd * inp.y)
	var spd := GameData.move_speed(state, boost_timer > 0.0)
	velocity_step(move_dir * spd, delta)

	# Gentle zero-roll walk bob
	if move_dir.length() > 0.1:
		bob_time += delta * 9.5
		head.position.y = 1.62 + sin(bob_time) * 0.036
		held_anchor.position.y = sin(bob_time) * 0.012
	else:
		head.position.y = lerpf(head.position.y, 1.62, minf(1.0, delta * 8.0))
		held_anchor.position.y = lerpf(held_anchor.position.y, 0.0, minf(1.0, delta * 8.0))

func velocity_step(horiz: Vector3, delta: float) -> void:
	player.velocity.x = horiz.x
	player.velocity.z = horiz.z
	if not player.is_on_floor():
		player.velocity.y -= 18.0 * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	# Keep player safely inside yard boundaries
	player.global_position.x = clampf(player.global_position.x, -15.2, 15.2)
	player.global_position.z = clampf(player.global_position.z, -23.6, 6.2)
