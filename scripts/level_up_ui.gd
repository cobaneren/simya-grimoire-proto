extends PanelContainer
class_name LevelUpUI

## Pause-on-level-up synthesis UI:
## - Spend 1 pt on any of the 4 base elements (duplicates are separate copies)
## - Tap two spells in order to merge (cost = result level - 1, order-independent)
## - Save points and resume
## - Pick which reserve spell fills a freed active slot
## - Discard a spell when all 7 slots are full
## - Grimoire list showing undiscovered recipes as silhouettes with hints

signal closed

@onready var header_label: Label = $Margin/RootVBox/Header/TitleLabel
@onready var points_label: Label = $Margin/RootVBox/Header/PointsLabel
@onready var resume_btn: Button = $Margin/RootVBox/Header/ResumeButton
@onready var status_label: Label = $Margin/RootVBox/StatusLabel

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

var _selected_a: Dictionary = {} # {"kind": "active"|"reserve", "index": int}
var _selected_b: Dictionary = {}
var _pending_buy_spell_id: String = "" # Non-empty when all 7 slots are full and player must discard one
var _pending_fill_active_index: int = -1 # >= 0 when an active slot freed up and reserve spells exist


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var b := Button.new()
		b.custom_minimum_size = Vector2(128, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_slot_pressed.bind("active", i))
		active_row.add_child(b)
		_active_btns.append(b)

	for i in range(GameState.MAX_RESERVE_SLOTS):
		var b := Button.new()
		b.custom_minimum_size = Vector2(128, 66)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_slot_pressed.bind("reserve", i))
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

	UiTheme.apply_button(resume_btn)
	UiTheme.apply_button(buy_fire_btn, Color(0.86, 0.34, 0.18, 0.9))
	UiTheme.apply_button(buy_water_btn, Color(0.26, 0.64, 0.88, 0.9))
	UiTheme.apply_button(buy_earth_btn, Color(0.44, 0.68, 0.34, 0.9))
	UiTheme.apply_button(buy_wind_btn, Color(0.84, 0.76, 0.34, 0.9))
	UiTheme.apply_button(merge_btn, Color(0.86, 0.74, 0.38, 0.95))
	UiTheme.apply_button(discard_btn, Color(0.72, 0.28, 0.26, 0.9))
	UiTheme.apply_button(clear_btn)

	_rebuild_grimoire()
	_refresh()


func open_panel() -> void:
	_selected_a = {}
	_selected_b = {}
	_pending_buy_spell_id = ""
	_pending_fill_active_index = GameState.find_first_empty_active_slot() if GameState.has_empty_active_and_nonempty_reserve() else -1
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

	# 1. Replacing a full slot with a newly bought element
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

	# 2. Filling a freed active slot from reserve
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

	# 3. Normal selection (tap two spells in order to merge)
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
	header_label.text = "Level %d  —  Synthesis" % GameState.level
	points_label.text = "Points: %d" % GameState.points

	var can_buy: bool = GameState.points >= 1 and _pending_fill_active_index == -1
	buy_fire_btn.disabled = not can_buy
	buy_water_btn.disabled = not can_buy
	buy_earth_btn.disabled = not can_buy
	buy_wind_btn.disabled = not can_buy

	# Update slot buttons
	for i in range(GameState.MAX_ACTIVE_SLOTS):
		_style_slot_btn(_active_btns[i], "active", i)
	for i in range(GameState.MAX_RESERVE_SLOTS):
		_style_slot_btn(_reserve_btns[i], "reserve", i)

	# Merge / Discard bar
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

	resume_btn.disabled = (_pending_fill_active_index != -1)


func _style_slot_btn(btn: Button, kind: String, index: int) -> void:
	var spell_id: String = GameState.get_slot_spell(kind, index)
	var is_a: bool = _same_slot(_selected_a, {"kind": kind, "index": index})
	var is_b: bool = _same_slot(_selected_b, {"kind": kind, "index": index})

	if spell_id == "":
		if kind == "active" and index == _pending_fill_active_index:
			btn.text = "EMPTY\n[FILL HERE]"
			btn.modulate = Color(1.0, 0.9, 0.45)
		else:
			btn.text = "(Empty)"
			btn.modulate = Color(0.65, 0.7, 0.78)
		btn.disabled = (_pending_buy_spell_id == "")
		return

	var sname: String = GameState.get_spell_display_name(spell_id)
	var slvl: int = GameState.get_spell_level(spell_id)
	var prefix: String = ""
	if is_a:
		prefix = "[1] "
	elif is_b:
		prefix = "[2] "
	btn.text = "%s%s\nLv %d" % [prefix, sname, slvl]

	var base_color: Color = SpellRegistry.get_spell_color(spell_id)
	if is_a:
		btn.modulate = Color(1.0, 0.95, 0.55)
	elif is_b:
		btn.modulate = Color(0.62, 0.95, 1.0)
	elif _pending_buy_spell_id != "":
		btn.modulate = Color(1.0, 0.65, 0.65)
	elif _pending_fill_active_index != -1 and kind == "reserve":
		btn.modulate = Color(0.65, 1.0, 0.75)
	else:
		btn.modulate = base_color.lerp(Color.WHITE, 0.35)

	btn.disabled = false


func _rebuild_grimoire() -> void:
	for child in grimoire_list.get_children():
		child.queue_free()

	for recipe in SpellRegistry.get_all_recipes():
		var discovered: bool = GameState.discovered_recipes.has(recipe.result_id)
		var card := PanelContainer.new()
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)

		var title := Label.new()
		title.add_theme_font_size_override("font_size", 14)

		var sub := Label.new()
		sub.add_theme_font_size_override("font_size", 12)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		if discovered:
			var a_name: String = GameState.get_spell_display_name(recipe.ingredient_a)
			var b_name: String = GameState.get_spell_display_name(recipe.ingredient_b)
			title.text = "● %s  (Lv %d)" % [recipe.result_name, recipe.result_level]
			title.add_theme_color_override("font_color", SpellRegistry.get_spell_color(recipe.result_id).lerp(Color.WHITE, 0.25))
			sub.text = "%s + %s — %s" % [a_name, b_name, recipe.hint]
			sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.95))
		else:
			# Silhouette with hint
			title.text = "◐ ???  (Lv %d)" % recipe.result_level
			title.add_theme_color_override("font_color", Color(0.55, 0.58, 0.66))
			sub.text = "Hint: " + recipe.hint
			sub.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74))
			card.modulate = Color(0.78, 0.8, 0.86)

		vb.add_child(title)
		vb.add_child(sub)
		card.add_child(vb)
		grimoire_list.add_child(card)
