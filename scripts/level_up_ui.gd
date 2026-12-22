extends PanelContainer
class_name LevelUpUI

## Warm-dark retro-fantasy Grimoire & Synthesis interface:
## - Exact elemental & merged slot frame colors:
##   Fire (terracotta/orange), Water (cyan/deep blue), Earth (amber/ochre),
##   Wind (teal/mint), Merged Lv2/Lv3 (dual-tone violet & gold!).
## - 1:1 physical pixel-density icons (UI_PIXEL_SCALE = 3 -> 48x48 crisp icons).
## - Restrained golden pulse on MERGE when two compatible spells are selected.
## - Animated resulting spell icon celebration (bounce + golden-violet shimmer)
##   whenever synthesis succeeds.

signal closed

@onready var header_label: Label = $Margin/RootVBox/Header/TitleLabel
@onready var points_label: Label = $Margin/RootVBox/Header/PointsLabel
@onready var resume_btn: Button = $Margin/RootVBox/Header/ResumeButton
@onready var status_label: Label = $Margin/RootVBox/StatusLabel

@onready var buy_title: Label = $Margin/RootVBox/BodyHBox/LeftCol/BuyTitle
@onready var active_title: Label = $Margin/RootVBox/BodyHBox/LeftCol/ActiveTitle
@onready var reserve_title: Label = $Margin/RootVBox/BodyHBox/LeftCol/ReserveTitle
@onready var grimoire_title: Label = $Margin/RootVBox/BodyHBox/RightCol/GrimoireTitle
@onready var grimoire_scroll: ScrollContainer = $Margin/RootVBox/BodyHBox/RightCol/Scroll

@onready var buy_fire_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/BuyRow/BuyFireBtn
@onready var buy_water_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/BuyRow/BuyWaterBtn
@onready var buy_earth_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/BuyRow/BuyEarthBtn
@onready var buy_wind_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/BuyRow/BuyWindBtn

@onready var active_row: HBoxContainer = $Margin/RootVBox/BodyHBox/LeftCol/ActiveRow
@onready var reserve_row: HBoxContainer = $Margin/RootVBox/BodyHBox/LeftCol/ReserveRow

@onready var merge_info_label: Label = $Margin/RootVBox/BodyHBox/LeftCol/MergeBar/MergeInfoLabel
@onready var merge_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/MergeBar/MergeButton
@onready var discard_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/MergeBar/DiscardButton
@onready var clear_btn: Button = $Margin/RootVBox/BodyHBox/LeftCol/MergeBar/ClearButton

@onready var grimoire_list: VBoxContainer = $Margin/RootVBox/BodyHBox/RightCol/Scroll/GrimoireList

var _active_btns: Array[Button] = []
var _reserve_btns: Array[Button] = []

var _selected_a: Dictionary = {}
var _selected_b: Dictionary = {}
var _pending_buy_spell_id: String = ""
var _pending_fill_active_index: int = -1

var _merge_ready: bool = false
var _pulse_time: float = 0.0
var _merge_pulse_boxes: Array[StyleBoxTexture] = []
var _merge_last_step: int = -1

# Resulting spell synthesis celebration state
var _forged_slot: Dictionary = {} # {"kind": "active"|"reserve", "index": int}
var _forged_anim_timer: float = 0.0
const FORGED_ANIM_DURATION: float = 0.55


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var b := _create_slot_button(Vector2(140, 108), "active", i)
		active_row.add_child(b)
		_active_btns.append(b)

	for i in range(GameState.MAX_RESERVE_SLOTS):
		var b := _create_slot_button(Vector2(140, 102), "reserve", i)
		reserve_row.add_child(b)
		_reserve_btns.append(b)

	buy_fire_btn.pressed.connect(_on_buy_pressed.bind("fire"))
	buy_water_btn.pressed.connect(_on_buy_pressed.bind("water"))
	buy_earth_btn.pressed.connect(_on_buy_pressed.bind("earth"))
	buy_wind_btn.pressed.connect(_on_buy_pressed.bind("wind"))

	merge_btn.pressed.connect(_on_merge_pressed)
	discard_btn.pressed.connect(_on_discard_selected_pressed)
	clear_btn.pressed.connect(_clear_selection)
	resume_btn.pressed.connect(_on_resume_pressed)

	GameState.slots_changed.connect(_refresh)
	GameState.stats_changed.connect(_refresh)
	GameState.recipes_changed.connect(_rebuild_grimoire)

	_build_merge_pulse_boxes()
	_apply_retro_theme()
	_rebuild_grimoire()
	_refresh()


func _create_slot_button(min_sz: Vector2, kind: String, idx: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_sz
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_override("font", UiTheme.heading_font())
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", UiTheme.TEXT_CREAM)
	b.add_theme_color_override("font_hover_color", Color("#fff8e6"))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.54, 0.52, 0.72))
	b.add_theme_color_override("font_shadow_color", UiTheme.TEXT_SHADOW)
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 1)
	b.pressed.connect(_on_slot_pressed.bind(kind, idx))
	return b


func _build_merge_pulse_boxes() -> void:
	_merge_pulse_boxes.clear()
	const STEPS := 8
	for i in range(STEPS):
		var t: float = float(i) / float(STEPS - 1)
		var bg: Color = Color("#241e14").lerp(Color("#3a2e18"), t)
		var border: Color = Color("#c99d42").lerp(Color("#ffe680"), t)
		var inner_sh: Color = Color("#16120c").lerp(Color("#292010"), t)
		_merge_pulse_boxes.append(UiTheme.pixel_box(bg, border, 10, 6, true, true, inner_sh, Color("#ffd25e")))


func _apply_retro_theme() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_box())

	UiTheme.style_heading(header_label, 21, UiTheme.TEXT_CREAM)
	UiTheme.style_heading(points_label, 18, UiTheme.TEXT_GOLD)
	points_label.add_theme_stylebox_override("normal", UiTheme.subpanel_box(UiTheme.PANEL_DARK, UiTheme.BORDER_BRONZE))

	UiTheme.style_label(status_label, 13, Color("#dfd8c8"))
	status_label.add_theme_stylebox_override("normal", UiTheme.subpanel_box(UiTheme.PANEL_DARK, Color("#665336")))

	UiTheme.style_heading(buy_title, 13, Color("#d4b47a"))
	UiTheme.style_heading(active_title, 13, Color("#d4b47a"))
	UiTheme.style_heading(reserve_title, 13, Color("#d4b47a"))
	UiTheme.style_heading(grimoire_title, 14, UiTheme.TEXT_GOLD)
	UiTheme.style_label(merge_info_label, 13, UiTheme.TEXT_CREAM)

	UiTheme.apply_scroll_theme(grimoire_scroll)

	UiTheme.apply_button(resume_btn, UiTheme.BORDER_BRONZE, 12, 6, 13, true)
	_style_buy_button(buy_fire_btn, "fire")
	_style_buy_button(buy_water_btn, "water")
	_style_buy_button(buy_earth_btn, "earth")
	_style_buy_button(buy_wind_btn, "wind")

	UiTheme.apply_button(merge_btn, Color("#d9a94a"), 12, 6, 14, true)
	merge_btn.icon = SpellIcons.get_icon("merge", 2)
	UiTheme.apply_button(discard_btn, Color("#b8443d"), 10, 6, 12, true)
	UiTheme.apply_button(clear_btn, Color("#7d705c"), 10, 6, 12, true)


func _style_buy_button(btn: Button, spell_id: String) -> void:
	var frame_col: Color = SpellIcons.get_frame_color(spell_id)
	UiTheme.apply_button(btn, frame_col, 8, 6, 13, true)
	btn.icon = SpellIcons.get_icon(spell_id, PixelPipeline.UI_PIXEL_SCALE)


func _process(delta: float) -> void:
	if not visible:
		return

	# 1. Restrained warm golden pulse on MERGE when two compatible spells are selected
	if _merge_ready and not merge_btn.disabled and _merge_pulse_boxes.size() > 0:
		_pulse_time += delta
		var wave: float = 0.5 + 0.5 * sin(_pulse_time * 4.6)
		var step: int = clampi(int(round(wave * float(_merge_pulse_boxes.size() - 1))), 0, _merge_pulse_boxes.size() - 1)
		if step != _merge_last_step:
			_merge_last_step = step
			merge_btn.add_theme_stylebox_override("normal", _merge_pulse_boxes[step])
			merge_btn.add_theme_color_override("font_color", Color("#f5d276").lerp(Color("#fff9d6"), wave))
	elif _merge_last_step != -1:
		_merge_last_step = -1
		UiTheme.apply_button(merge_btn, Color("#d9a94a"), 12, 6, 14, true)

	# 2. Resulting spell icon celebration animation on merge success
	if _forged_anim_timer > 0.0:
		_forged_anim_timer = maxf(0.0, _forged_anim_timer - delta)
		var btn: Button = _get_slot_button(_forged_slot)
		if btn != null:
			var t: float = 1.0 - (_forged_anim_timer / FORGED_ANIM_DURATION)
			btn.pivot_offset = btn.size * 0.5
			var bounce: float = 1.0 + sin(t * PI) * 0.14 * (1.0 - t * 0.4)
			btn.scale = Vector2(bounce, bounce)
			var flash: float = maxf(0.0, 1.0 - t * 1.6)
			btn.modulate = Color.WHITE.lerp(Color(1.45, 1.32, 1.55, 1.0), flash)
			if _forged_anim_timer <= 0.0:
				btn.scale = Vector2.ONE
				btn.modulate = Color.WHITE
				_forged_slot = {}
				_refresh()


func _get_slot_button(slot_info: Dictionary) -> Button:
	if slot_info.is_empty():
		return null
	var k: String = str(slot_info.get("kind", ""))
	var idx: int = int(slot_info.get("index", -1))
	if k == "active" and idx >= 0 and idx < _active_btns.size():
		return _active_btns[idx]
	if k == "reserve" and idx >= 0 and idx < _reserve_btns.size():
		return _reserve_btns[idx]
	return null


func open_panel() -> void:
	_selected_a = {}
	_selected_b = {}
	_pending_buy_spell_id = ""
	_forged_slot = {}
	_forged_anim_timer = 0.0
	_pending_fill_active_index = GameState.find_first_empty_active_slot() if GameState.has_empty_active_and_nonempty_reserve() else -1
	_pulse_time = 0.0
	_merge_last_step = -1
	visible = true
	get_tree().paused = true
	_set_status("Spend 1 pt on an element, tap 2 spells to merge, or save points.")
	_refresh()


func _set_status(msg: String) -> void:
	status_label.text = msg


func _clear_selection() -> void:
	_selected_a = {}
	_selected_b = {}
	_pending_buy_spell_id = ""
	_refresh()


func _on_buy_pressed(spell_id: String) -> void:
	if _pending_fill_active_index != -1:
		_set_status("First pick a reserve spell to fill the empty active slot.")
		return
	var res: String = GameState.buy_base_element(spell_id)
	var spell_name: String = GameState.get_spell_display_name(spell_id)
	if res == "ok":
		_selected_a = {}
		_selected_b = {}
		_pending_buy_spell_id = ""
		_set_status("Added %s (1 pt spent)." % spell_name)
	elif res == "full":
		_pending_buy_spell_id = spell_id
		_selected_a = {}
		_selected_b = {}
		_set_status("All 7 slots full! Tap a spell slot to discard & replace it with %s (1 pt)." % spell_name)
	else:
		_set_status("Need 1 point to buy %s." % spell_name)
	_refresh()


func _on_slot_pressed(kind: String, index: int) -> void:
	var spell_id: String = GameState.get_slot_spell(kind, index)

	if _pending_buy_spell_id != "":
		var new_id: String = _pending_buy_spell_id
		var old_name: String = GameState.get_spell_display_name(spell_id)
		if GameState.replace_slot_and_spend(kind, index, new_id, 1):
			_pending_buy_spell_id = ""
			_set_status("Discarded %s and took %s (1 pt)." % [old_name, GameState.get_spell_display_name(new_id)])
		else:
			_pending_buy_spell_id = ""
			_set_status("Not enough points.")
		_refresh()
		return

	if _pending_fill_active_index != -1:
		if kind == "reserve" and spell_id != "":
			var moved_name: String = GameState.get_spell_display_name(spell_id)
			if GameState.move_reserve_to_active(index, _pending_fill_active_index):
				_set_status("Moved %s to Active Slot %d." % [moved_name, _pending_fill_active_index + 1])
				if GameState.has_empty_active_and_nonempty_reserve():
					_pending_fill_active_index = GameState.find_first_empty_active_slot()
				else:
					_pending_fill_active_index = -1
			_refresh()
		else:
			_set_status("Tap a RESERVE spell to fill Active Slot %d." % (_pending_fill_active_index + 1))
		return

	if spell_id == "":
		return

	var clicked := {"kind": kind, "index": index}
	if _same_slot(_selected_a, clicked):
		_selected_a = _selected_b
		_selected_b = {}
	elif _same_slot(_selected_b, clicked):
		_selected_b = {}
	elif _selected_a.is_empty():
		_selected_a = clicked
	elif _selected_b.is_empty():
		_selected_b = clicked
	else:
		_selected_a = _selected_b
		_selected_b = clicked

	_refresh()


func _on_merge_pressed() -> void:
	if _selected_a.is_empty() or _selected_b.is_empty():
		return
	var res: Dictionary = GameState.merge_slots(_selected_a, _selected_b)
	if not bool(res.get("ok", false)):
		_set_status(str(res.get("reason", "Cannot merge.")))
		_refresh()
		return

	_selected_a = {}
	_selected_b = {}
	var rname: String = str(res["result_name"])
	var rlvl: int = int(res["result_level"])
	var cost: int = int(res["cost"])
	var msg: String = "Synthesized %s (Lv %d) for %d pt!" % [rname, rlvl, cost]
	if bool(res.get("newly_discovered", false)):
		msg = "NEW RECIPE! " + msg

	if bool(res.get("needs_reserve_fill", false)):
		_pending_fill_active_index = GameState.find_first_empty_active_slot()
		msg += " Pick a reserve spell for Active Slot %d." % (_pending_fill_active_index + 1)

	# Trigger resulting spell icon celebration animation!
	_forged_slot = {
		"kind": str(res.get("placed_kind", "active")),
		"index": int(res.get("placed_index", 0)),
	}
	_forged_anim_timer = FORGED_ANIM_DURATION

	_set_status(msg)
	_refresh()


func _on_discard_selected_pressed() -> void:
	if _selected_a.is_empty() or not _selected_b.is_empty():
		return
	var kind: String = str(_selected_a["kind"])
	var idx: int = int(_selected_a["index"])
	var old_id: String = GameState.get_slot_spell(kind, idx)
	if old_id == "":
		return
	var old_name: String = GameState.get_spell_display_name(old_id)
	GameState.discard_slot(kind, idx)
	_selected_a = {}
	if GameState.has_empty_active_and_nonempty_reserve():
		_pending_fill_active_index = GameState.find_first_empty_active_slot()
		_set_status("Discarded %s. Pick a reserve spell for Active Slot %d." % [old_name, _pending_fill_active_index + 1])
	else:
		_set_status("Discarded %s." % old_name)
	_refresh()


func _on_resume_pressed() -> void:
	if _pending_fill_active_index != -1:
		_set_status("Pick a reserve spell to fill Active Slot %d before resuming." % (_pending_fill_active_index + 1))
		return
	visible = false
	get_tree().paused = false
	closed.emit()


func _same_slot(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return str(a["kind"]) == str(b["kind"]) and int(a["index"]) == int(b["index"])


func _refresh() -> void:
	header_label.text = "LEVEL %d  —  GRIMOIRE SYNTHESIS" % GameState.level
	points_label.text = "PTS: %d" % GameState.points

	var can_buy: bool = GameState.points >= 1 and _pending_fill_active_index == -1
	buy_fire_btn.disabled = not can_buy
	buy_water_btn.disabled = not can_buy
	buy_earth_btn.disabled = not can_buy
	buy_wind_btn.disabled = not can_buy

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		_style_slot_btn(_active_btns[i], "active", i)
	for i in range(GameState.MAX_RESERVE_SLOTS):
		_style_slot_btn(_reserve_btns[i], "reserve", i)

	var has_a: bool = not _selected_a.is_empty()
	var has_b: bool = not _selected_b.is_empty()
	clear_btn.disabled = (not has_a and not has_b and _pending_buy_spell_id == "")
	discard_btn.disabled = not (has_a and not has_b and _pending_buy_spell_id == "" and _pending_fill_active_index == -1)

	if _pending_buy_spell_id != "":
		merge_info_label.text = "Tap any slot to discard and take %s (1 pt)." % GameState.get_spell_display_name(_pending_buy_spell_id)
		merge_btn.disabled = true
	elif _pending_fill_active_index != -1:
		merge_info_label.text = "Tap a reserve spell to move into Active Slot %d." % (_pending_fill_active_index + 1)
		merge_btn.disabled = true
	elif has_a and has_b:
		var check: Dictionary = GameState.can_merge_slots(_selected_a, _selected_b)
		var id_a: String = GameState.get_slot_spell(str(_selected_a["kind"]), int(_selected_a["index"]))
		var id_b: String = GameState.get_slot_spell(str(_selected_b["kind"]), int(_selected_b["index"]))
		var name_a: String = GameState.get_spell_display_name(id_a)
		var name_b: String = GameState.get_spell_display_name(id_b)
		if bool(check.get("ok", false)):
			merge_info_label.text = "%s + %s  →  %s (Lv %d)  |  Cost: %d pt" % [
				name_a, name_b, str(check["result_name"]), int(check["result_level"]), int(check["cost"])
			]
			merge_btn.disabled = false
		else:
			var rname_hint: String = str(check.get("result_name", ""))
			if rname_hint != "":
				merge_info_label.text = "%s + %s → %s | %s" % [name_a, name_b, rname_hint, str(check["reason"])]
			else:
				merge_info_label.text = "%s + %s | %s" % [name_a, name_b, str(check["reason"])]
			merge_btn.disabled = true
	elif has_a:
		var id_a: String = GameState.get_slot_spell(str(_selected_a["kind"]), int(_selected_a["index"]))
		merge_info_label.text = "1st: %s  —  tap a 2nd spell to merge, or Discard." % GameState.get_spell_display_name(id_a)
		merge_btn.disabled = true
	else:
		merge_info_label.text = "Tap two spells to merge (cost = result level - 1)."
		merge_btn.disabled = true

	var was_ready: bool = _merge_ready
	_merge_ready = not merge_btn.disabled
	if _merge_ready and not was_ready:
		_pulse_time = 0.0
		_merge_last_step = -1
	elif not _merge_ready and _merge_last_step != -1:
		_merge_last_step = -1
		UiTheme.apply_button(merge_btn, Color("#d9a94a"), 12, 6, 14, true)

	resume_btn.disabled = (_pending_fill_active_index != -1)


func _style_slot_btn(btn: Button, kind: String, index: int) -> void:
	var slot_ref := {"kind": kind, "index": index}
	var spell_id: String = GameState.get_slot_spell(kind, index)
	var is_a: bool = _same_slot(_selected_a, slot_ref)
	var is_b: bool = _same_slot(_selected_b, slot_ref)
	var is_forged: bool = (_forged_anim_timer > 0.0 and _same_slot(_forged_slot, slot_ref))

	if not is_forged:
		btn.scale = Vector2.ONE
		btn.modulate = Color.WHITE

	if spell_id == "":
		btn.icon = SpellIcons.get_icon("empty", PixelPipeline.UI_PIXEL_SCALE)
		if kind == "active" and index == _pending_fill_active_index:
			btn.text = "FILL SLOT"
			UiTheme.apply_slot_frame(btn, UiTheme.TEXT_GOLD, Color("#262217"), true)
			btn.add_theme_color_override("font_color", UiTheme.TEXT_GOLD)
		else:
			btn.text = "EMPTY"
			UiTheme.apply_slot_frame(btn, Color("#4a4338"), UiTheme.PANEL_DARK, false)
			btn.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		btn.disabled = (_pending_buy_spell_id == "")
		return

	var sname: String = GameState.get_spell_display_name(spell_id)
	var slvl: int = GameState.get_spell_level(spell_id)
	var is_merged: bool = SpellIcons.is_merged_spell(spell_id)

	var prefix: String = ""
	if is_a:
		prefix = "[1] "
	elif is_b:
		prefix = "[2] "

	btn.icon = SpellIcons.get_icon(spell_id, PixelPipeline.UI_PIXEL_SCALE)
	# Upgrade state indicator: show ★ for max-tier Lv3 or ▲ when synthesizable
	var tier_tag: String = "LV %d ★" % slvl if slvl >= 3 else "LV %d" % slvl
	btn.text = "%s%s\n%s" % [prefix, sname, tier_tag]

	var frame_col: Color = SpellIcons.get_frame_color(spell_id)
	var stud_col: Color = SpellIcons.get_frame_stud_color(spell_id) if is_merged else Color(0, 0, 0, 0)
	var bg_col: Color = Color("#211b2b") if is_merged else UiTheme.PANEL_BG
	var highlight: bool = is_merged

	if is_forged:
		frame_col = Color("#ffe070")
		stud_col = Color("#c48aff")
		bg_col = Color("#30253b")
		highlight = true
		btn.add_theme_color_override("font_color", Color("#fff9d6"))
	elif is_a:
		frame_col = Color("#ffd859")
		stud_col = Color("#fff5c0")
		bg_col = Color("#2e2617")
		highlight = true
		btn.add_theme_color_override("font_color", Color("#fff6cc"))
	elif is_b:
		frame_col = Color("#ffe484") if _merge_ready else Color("#70e6ff")
		stud_col = Color("#c48aff") if _merge_ready else Color(0, 0, 0, 0)
		bg_col = Color("#2c2519") if _merge_ready else Color("#18252e")
		highlight = true
		btn.add_theme_color_override("font_color", Color("#fff9d6") if _merge_ready else Color("#e3faff"))
	elif _pending_buy_spell_id != "":
		frame_col = Color("#e05248")
		bg_col = Color("#2a191a")
		highlight = true
		btn.add_theme_color_override("font_color", Color("#ffd4d0"))
	elif _pending_fill_active_index != -1 and kind == "reserve":
		frame_col = Color("#63d988")
		bg_col = Color("#18291e")
		highlight = true
		btn.add_theme_color_override("font_color", Color("#dbffe6"))
	else:
		btn.add_theme_color_override("font_color", UiTheme.TEXT_GOLD if slvl >= 2 else UiTheme.TEXT_CREAM)

	UiTheme.apply_slot_frame(btn, frame_col, bg_col, highlight, stud_col)
	btn.disabled = false


func _rebuild_grimoire() -> void:
	for child in grimoire_list.get_children():
		child.queue_free()

	var total_recipes: int = SpellRegistry.get_all_recipes().size()
	var found_count: int = GameState.discovered_recipes.size()
	grimoire_title.text = "GRIMOIRE  (%d / %d)" % [found_count, total_recipes]

	for recipe in SpellRegistry.get_all_recipes():
		var discovered: bool = GameState.discovered_recipes.has(recipe.result_id)
		var card := PanelContainer.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var card_border: Color = Color("#7c4ec4") if discovered else Color("#4a4338")
		card.add_theme_stylebox_override(
			"panel",
			UiTheme.pixel_box(
				Color("#191622") if discovered else UiTheme.PANEL_DARK,
				card_border, 8, 6, discovered, discovered,
				Color("#0b0c10"),
				Color("#ffd25e") if discovered else Color(0, 0, 0, 0)
			)
		)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var icon_frame := PanelContainer.new()
		icon_frame.custom_minimum_size = Vector2(54, 54)
		icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_frame.add_theme_stylebox_override(
			"panel",
			UiTheme.pixel_box(
				Color("#221c2e") if discovered else Color("#101218"),
				SpellIcons.get_frame_color(recipe.result_id) if discovered else Color("#3c3a44"),
				4, 4, discovered, discovered,
				UiTheme.INNER_SHADOW,
				SpellIcons.get_frame_stud_color(recipe.result_id) if discovered else Color(0, 0, 0, 0)
			)
		)
		var icon_rect := TextureRect.new()
		icon_rect.texture = SpellIcons.get_icon(recipe.result_id if discovered else "unknown", PixelPipeline.UI_PIXEL_SCALE)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_frame.add_child(icon_rect)
		row.add_child(icon_frame)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)

		var title := Label.new()
		var sub := Label.new()
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		if discovered:
			var a_name: String = GameState.get_spell_display_name(recipe.ingredient_a)
			var b_name: String = GameState.get_spell_display_name(recipe.ingredient_b)
			title.text = "%s  (LV %d)" % [recipe.result_name.to_upper(), recipe.result_level]
			UiTheme.style_heading(title, 13, Color("#ffd978"))
			sub.text = "%s + %s — %s" % [a_name, b_name, recipe.hint]
			UiTheme.style_label(sub, 12, Color("#ddd6e8"))
		else:
			title.text = "???  (LV %d)" % recipe.result_level
			UiTheme.style_heading(title, 13, Color("#73788c"))
			sub.text = "Hint: " + recipe.hint
			UiTheme.style_label(sub, 12, Color("#858999"))

		vb.add_child(title)
		vb.add_child(sub)
		row.add_child(vb)
		grimoire_list.add_child(card)
