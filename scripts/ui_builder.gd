extends RefCounted
class_name UIBuilder

static func place_anchored(c: Control, ax: float, ay: float, ox: float, oy: float, w: float, h: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_top = oy
	c.offset_right = ox + w
	c.offset_bottom = oy + h

static func make_box_style(bg: Color, border: Color = Color(1, 1, 1, 0.16), radius: int = 12, border_w: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func style_button(btn: Button, bg: Color, border: Color, font_size: int = 16, bold_font: Font = null, radius: int = 12) -> void:
	btn.add_theme_stylebox_override("normal", make_box_style(bg, border, radius, 2, 12, 8))
	btn.add_theme_stylebox_override("hover", make_box_style(bg.lightened(0.10), border.lightened(0.15), radius, 2, 12, 8))
	btn.add_theme_stylebox_override("pressed", make_box_style(bg.darkened(0.12), border, radius, 2, 12, 8))
	btn.add_theme_stylebox_override("disabled", make_box_style(Color(0.16, 0.16, 0.18, 0.65), Color(0.4, 0.4, 0.42, 0.35), radius, 1, 12, 8))
	btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.62, 0.64))
	btn.add_theme_font_size_override("font_size", font_size)
	if bold_font:
		btn.add_theme_font_override("font", bold_font)
	btn.focus_mode = Control.FOCUS_NONE

static func build_hud(parent: Node) -> Dictionary:
	var refs := {}
	var font_reg: Font = load("res://assets/fonts/NotoSans-Regular.ttf")
	var font_bold: Font = load("res://assets/fonts/NotoSans-Bold.ttf")

	var layer := CanvasLayer.new()
	parent.add_child(layer)
	refs["layer"] = layer

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	refs["root"] = root

	# Subtle crimson vignette for watcher moments
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.color = Color(0.68, 0.04, 0.06, 0.0)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vig)
	refs["watcher_vignette"] = vig

	# Crosshair dot (hidden during peeling / title)
	var cross := ColorRect.new()
	cross.size = Vector2(6, 6)
	cross.color = Color(1, 1, 1, 0.72)
	place_anchored(cross, 0.5, 0.5, -3, -3, 6, 6)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)
	refs["crosshair"] = cross

	# --- TOP BAR ---
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# Top-left stats pill
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", make_box_style(Color(0.08, 0.09, 0.11, 0.80), Color(0.96, 0.76, 0.28, 0.70), 14, 2, 14, 6))
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(stats_panel)
	var stats_col := VBoxContainer.new()
	stats_col.add_theme_constant_override("separation", 1)
	stats_panel.add_child(stats_col)
	var money_lbl := Label.new()
	money_lbl.text = "0 ₽"
	money_lbl.add_theme_font_override("font", font_bold)
	money_lbl.add_theme_font_size_override("font_size", 22)
	money_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	stats_col.add_child(money_lbl)
	var sub_lbl := Label.new()
	sub_lbl.text = "Сорт: Кормовая"
	sub_lbl.add_theme_font_override("font", font_reg)
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.90))
	stats_col.add_child(sub_lbl)
	refs["money_lbl"] = money_lbl
	refs["sub_lbl"] = sub_lbl

	# Spacer + center objective / event column
	var mid_box := VBoxContainer.new()
	mid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_box.add_theme_constant_override("separation", 4)
	mid_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(mid_box)

	var hint_panel := PanelContainer.new()
	hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_panel.add_theme_stylebox_override("panel", make_box_style(Color(0.08, 0.12, 0.10, 0.72), Color(0.75, 0.86, 0.76, 0.35), 12, 1, 14, 5))
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_box.add_child(hint_panel)
	var hint_lbl := Label.new()
	hint_lbl.text = "Выйди во двор и набери картошку"
	hint_lbl.add_theme_font_override("font", font_bold)
	hint_lbl.add_theme_font_size_override("font_size", 14)
	hint_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 0.92))
	hint_panel.add_child(hint_lbl)
	refs["hint_lbl"] = hint_lbl

	var ev_panel := PanelContainer.new()
	ev_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ev_panel.visible = false
	ev_panel.add_theme_stylebox_override("panel", make_box_style(Color(0.24, 0.14, 0.06, 0.88), Color(0.98, 0.76, 0.24, 0.90), 12, 2, 14, 5))
	ev_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_box.add_child(ev_panel)
	var ev_lbl := Label.new()
	ev_lbl.text = ""
	ev_lbl.add_theme_font_override("font", font_bold)
	ev_lbl.add_theme_font_size_override("font_size", 13)
	ev_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	ev_panel.add_child(ev_lbl)
	refs["ev_panel"] = ev_panel
	refs["ev_lbl"] = ev_lbl

	# Top-right Shop + Settings buttons
	var shop_btn := Button.new()
	shop_btn.text = "МАГАЗИН"
	shop_btn.custom_minimum_size = Vector2(124, 48)
	style_button(shop_btn, Color(0.16, 0.44, 0.26, 0.92), Color(0.46, 0.92, 0.56, 0.88), 15, font_bold, 12)
	top_row.add_child(shop_btn)
	refs["shop_btn"] = shop_btn

	var set_btn := Button.new()
	set_btn.text = "⚙"
	set_btn.custom_minimum_size = Vector2(48, 48)
	style_button(set_btn, Color(0.14, 0.16, 0.20, 0.88), Color(0.68, 0.72, 0.78, 0.60), 20, font_bold, 12)
	top_row.add_child(set_btn)
	refs["set_btn"] = set_btn

	# --- TOAST NOTIFICATION ---
	var toast_lbl := Label.new()
	toast_lbl.text = ""
	toast_lbl.visible = false
	place_anchored(toast_lbl, 0.5, 0.0, -240, 106, 480, 34)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_override("font", font_bold)
	toast_lbl.add_theme_font_size_override("font_size", 17)
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	toast_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.06, 0.92))
	toast_lbl.add_theme_constant_override("outline_size", 6)
	toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_lbl)
	refs["toast_lbl"] = toast_lbl

	# --- WATCHER SUBTITLE BANNER ---
	var w_banner := PanelContainer.new()
	w_banner.visible = false
	place_anchored(w_banner, 0.5, 0.0, -210, 146, 420, 56)
	w_banner.add_theme_stylebox_override("panel", make_box_style(Color(0.12, 0.02, 0.04, 0.92), Color(0.86, 0.22, 0.24, 0.95), 10, 2, 20, 10))
	w_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(w_banner)
	var w_lbl := Label.new()
	w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_lbl.add_theme_font_override("font", font_bold)
	w_lbl.add_theme_font_size_override("font_size", 22)
	w_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.56))
	w_banner.add_child(w_lbl)
	refs["watcher_banner"] = w_banner
	refs["watcher_lbl"] = w_lbl

	# --- VIRTUAL JOYSTICK (Bottom-Left) ---
	var joy_base := Panel.new()
	joy_base.custom_minimum_size = Vector2(138, 138)
	joy_base.size = Vector2(138, 138)
	joy_base.add_theme_stylebox_override("panel", make_box_style(Color(0.08, 0.10, 0.12, 0.34), Color(1, 1, 1, 0.38), 69, 2, 0, 0))
	place_anchored(joy_base, 0.0, 1.0, 32, -170, 138, 138)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)
	var joy_knob := Panel.new()
	joy_knob.size = Vector2(58, 58)
	joy_knob.position = Vector2(40, 40)
	joy_knob.add_theme_stylebox_override("panel", make_box_style(Color(0.96, 0.90, 0.72, 0.65), Color(1, 1, 1, 0.85), 29, 2, 0, 0))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)
	refs["joy_base"] = joy_base
	refs["joy_knob"] = joy_knob

	# --- ROBLOX-STYLE 4-SLOT HOTBAR (Bottom-Center) ---
	var hb_wrap := HBoxContainer.new()
	place_anchored(hb_wrap, 0.5, 1.0, -172, -92, 344, 80)
	hb_wrap.add_theme_constant_override("separation", 8)
	hb_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hb_wrap)
	var slot_btns: Array = []
	var slot_title_lbls: Array = []
	var slot_count_lbls: Array = []
	for si in range(4):
		var sb := Button.new()
		sb.custom_minimum_size = Vector2(80, 78)
		style_button(sb, Color(0.10, 0.11, 0.14, 0.82), Color(0.62, 0.66, 0.72, 0.45), 11, font_bold, 10)
		sb.text = ""
		hb_wrap.add_child(sb)
		var num_lbl := Label.new()
		num_lbl.text = str(si + 1)
		num_lbl.position = Vector2(7, 4)
		num_lbl.add_theme_font_override("font", font_bold)
		num_lbl.add_theme_font_size_override("font_size", 11)
		num_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88, 0.78))
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(num_lbl)
		var t_lbl := Label.new()
		t_lbl.position = Vector2(4, 24)
		t_lbl.size = Vector2(72, 26)
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t_lbl.add_theme_font_override("font", font_bold)
		t_lbl.add_theme_font_size_override("font_size", 12)
		t_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(t_lbl)
		var c_lbl := Label.new()
		c_lbl.position = Vector2(4, 50)
		c_lbl.size = Vector2(72, 22)
		c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_lbl.add_theme_font_override("font", font_reg)
		c_lbl.add_theme_font_size_override("font_size", 12)
		c_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.add_child(c_lbl)
		slot_btns.append(sb)
		slot_title_lbls.append(t_lbl)
		slot_count_lbls.append(c_lbl)
	refs["hotbar"] = hb_wrap
	refs["slot_btns"] = slot_btns
	refs["slot_title_lbls"] = slot_title_lbls
	refs["slot_count_lbls"] = slot_count_lbls

	# --- CONTEXTUAL ACTION BUTTON (Bottom-Right) ---
	var act_btn := Button.new()
	act_btn.text = "ДЕЙСТВИЕ"
	place_anchored(act_btn, 1.0, 1.0, -206, -124, 178, 74)
	act_btn.visible = false
	style_button(act_btn, Color(0.86, 0.56, 0.12, 0.95), Color(1.0, 0.90, 0.52, 0.95), 17, font_bold, 18)
	root.add_child(act_btn)
	refs["action_btn"] = act_btn

	# --- PEELING HUD OVERLAY ---
	var peel_ui := Control.new()
	peel_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	peel_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	peel_ui.visible = false
	root.add_child(peel_ui)
	refs["peel_ui"] = peel_ui

	var p_card := PanelContainer.new()
	place_anchored(p_card, 0.5, 0.0, -185, 68, 370, 82)
	p_card.add_theme_stylebox_override("panel", make_box_style(Color(0.08, 0.09, 0.11, 0.85), Color(0.96, 0.78, 0.30, 0.80), 12, 2, 16, 8))
	p_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	peel_ui.add_child(p_card)
	var p_col := VBoxContainer.new()
	p_col.add_theme_constant_override("separation", 5)
	p_card.add_child(p_col)
	var p_lbl := Label.new()
	p_lbl.text = "Очищено: 0%  •  В запасе: 0"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_override("font", font_bold)
	p_lbl.add_theme_font_size_override("font_size", 15)
	p_col.add_child(p_lbl)
	var p_bar := ProgressBar.new()
	p_bar.min_value = 0.0
	p_bar.max_value = 100.0
	p_bar.custom_minimum_size = Vector2(300, 14)
	p_bar.show_percentage = false
	p_col.add_child(p_bar)
	var p_tip := Label.new()
	p_tip.text = "Веди по картошке чтобы чистить • По краям экрана — вращать"
	p_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_tip.add_theme_font_override("font", font_reg)
	p_tip.add_theme_font_size_override("font_size", 11)
	p_tip.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))
	p_col.add_child(p_tip)
	refs["peel_lbl"] = p_lbl
	refs["peel_bar"] = p_bar

	var turn_btn := Button.new()
	turn_btn.text = "↻ ПОВЕРНУТЬ"
	place_anchored(turn_btn, 0.0, 1.0, 28, -94, 168, 62)
	style_button(turn_btn, Color(0.18, 0.36, 0.62, 0.92), Color(0.56, 0.80, 1.0, 0.88), 15, font_bold, 14)
	peel_ui.add_child(turn_btn)
	refs["turn_btn"] = turn_btn

	var exit_peel_btn := Button.new()
	exit_peel_btn.text = "← ВСТАТЬ"
	place_anchored(exit_peel_btn, 1.0, 1.0, -178, -94, 150, 62)
	style_button(exit_peel_btn, Color(0.58, 0.20, 0.18, 0.92), Color(0.95, 0.56, 0.52, 0.88), 16, font_bold, 14)
	peel_ui.add_child(exit_peel_btn)
	refs["exit_peel_btn"] = exit_peel_btn

	# --- SHOP MODAL ---
	var shop_bg := ColorRect.new()
	shop_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_bg.color = Color(0.02, 0.03, 0.04, 0.62)
	shop_bg.visible = false
	root.add_child(shop_bg)
	refs["shop_modal"] = shop_bg

	var shop_card := PanelContainer.new()
	place_anchored(shop_card, 0.5, 0.5, -390, -250, 780, 500)
	shop_card.add_theme_stylebox_override("panel", make_box_style(Color(0.10, 0.11, 0.14, 0.96), Color(0.95, 0.76, 0.28, 0.85), 16, 2, 18, 14))
	shop_bg.add_child(shop_card)

	var shop_vbox := VBoxContainer.new()
	shop_vbox.add_theme_constant_override("separation", 10)
	shop_card.add_child(shop_vbox)
	var shop_hdr := HBoxContainer.new()
	shop_vbox.add_child(shop_hdr)
	var shop_title := Label.new()
	shop_title.text = "МАГАЗИН ШКОЛЬНОЙ СТОЛОВОЙ"
	shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_title.add_theme_font_override("font", font_bold)
	shop_title.add_theme_font_size_override("font_size", 20)
	shop_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	shop_hdr.add_child(shop_title)
	var shop_close := Button.new()
	shop_close.text = "✕"
	shop_close.custom_minimum_size = Vector2(44, 40)
	style_button(shop_close, Color(0.55, 0.18, 0.18), Color(0.92, 0.45, 0.45), 18, font_bold, 10)
	shop_hdr.add_child(shop_close)
	refs["shop_close"] = shop_close

	var shop_scroll := ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.custom_minimum_size = Vector2(740, 400)
	shop_vbox.add_child(shop_scroll)
	var shop_list := VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 8)
	shop_scroll.add_child(shop_list)
	refs["shop_list"] = shop_list

	# --- SETTINGS MODAL ---
	var set_bg := ColorRect.new()
	set_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	set_bg.color = Color(0.02, 0.03, 0.04, 0.62)
	set_bg.visible = false
	root.add_child(set_bg)
	refs["set_modal"] = set_bg

	var set_card := PanelContainer.new()
	place_anchored(set_card, 0.5, 0.5, -240, -195, 480, 390)
	set_card.add_theme_stylebox_override("panel", make_box_style(Color(0.10, 0.11, 0.14, 0.96), Color(0.68, 0.74, 0.84, 0.80), 16, 2, 20, 16))
	set_bg.add_child(set_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	set_card.add_child(sv)
	var sh := HBoxContainer.new()
	sv.add_child(sh)
	var st := Label.new()
	st.text = "НАСТРОЙКИ"
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.add_theme_font_override("font", font_bold)
	st.add_theme_font_size_override("font_size", 20)
	sh.add_child(st)
	var s_close := Button.new()
	s_close.text = "✕"
	s_close.custom_minimum_size = Vector2(42, 38)
	style_button(s_close, Color(0.55, 0.18, 0.18), Color(0.92, 0.45, 0.45), 16, font_bold, 10)
	sh.add_child(s_close)
	refs["set_close"] = s_close

	var tts_btn := Button.new()
	tts_btn.custom_minimum_size = Vector2(0, 46)
	style_button(tts_btn, Color(0.20, 0.34, 0.48), Color(0.52, 0.78, 0.96), 15, font_bold, 10)
	sv.add_child(tts_btn)
	refs["tts_btn"] = tts_btn

	var test_w_btn := Button.new()
	test_w_btn.text = "Тест фразы наблюдателя"
	test_w_btn.custom_minimum_size = Vector2(0, 46)
	style_button(test_w_btn, Color(0.46, 0.14, 0.18), Color(0.92, 0.34, 0.38), 15, font_bold, 10)
	sv.add_child(test_w_btn)
	refs["test_watcher_btn"] = test_w_btn

	var shad_btn := Button.new()
	shad_btn.custom_minimum_size = Vector2(0, 46)
	style_button(shad_btn, Color(0.22, 0.36, 0.24), Color(0.54, 0.88, 0.58), 15, font_bold, 10)
	sv.add_child(shad_btn)
	refs["shad_btn"] = shad_btn

	var sens_lbl := Label.new()
	sens_lbl.text = "Чувствительность камеры: 1.0x"
	sens_lbl.add_theme_font_override("font", font_reg)
	sens_lbl.add_theme_font_size_override("font_size", 14)
	sv.add_child(sens_lbl)
	refs["sens_lbl"] = sens_lbl
	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.4
	sens_slider.max_value = 2.0
	sens_slider.step = 0.1
	sens_slider.value = 1.0
	sv.add_child(sens_slider)
	refs["sens_slider"] = sens_slider

	var reset_btn := Button.new()
	reset_btn.text = "Сбросить сохранение"
	reset_btn.custom_minimum_size = Vector2(0, 44)
	style_button(reset_btn, Color(0.36, 0.16, 0.16), Color(0.84, 0.38, 0.38), 14, font_bold, 10)
	sv.add_child(reset_btn)
	refs["reset_btn"] = reset_btn

	# --- START TITLE OVERLAY ---
	var title_bg := ColorRect.new()
	title_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_bg.color = Color(0.06, 0.05, 0.04, 0.44)
	root.add_child(title_bg)
	refs["title_overlay"] = title_bg

	var t_card := PanelContainer.new()
	place_anchored(t_card, 0.5, 0.5, -260, -135, 520, 270)
	t_card.add_theme_stylebox_override("panel", make_box_style(Color(0.09, 0.08, 0.07, 0.88), Color(0.96, 0.78, 0.28, 0.90), 20, 3, 28, 22))
	title_bg.add_child(t_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 14)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	t_card.add_child(tv)
	var tl1 := Label.new()
	tl1.text = "КАРТОШКА"
	tl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl1.add_theme_font_override("font", font_bold)
	tl1.add_theme_font_size_override("font_size", 42)
	tl1.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	tv.add_child(tl1)
	var tl2 := Label.new()
	tl2.text = "Школьный зал 3D • Godot 4"
	tl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl2.add_theme_font_override("font", font_reg)
	tl2.add_theme_font_size_override("font_size", 18)
	tl2.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	tv.add_child(tl2)
	var play_btn := Button.new()
	play_btn.text = "ИГРАТЬ"
	play_btn.custom_minimum_size = Vector2(240, 62)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	style_button(play_btn, Color(0.18, 0.56, 0.28), Color(0.62, 0.98, 0.66), 24, font_bold, 16)
	tv.add_child(play_btn)
	refs["play_btn"] = play_btn

	return refs
