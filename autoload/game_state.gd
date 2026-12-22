extends Node

## Tracks run state: active slots (4), reserve slots (3), level, points, and discovered recipes.

signal slots_changed
signal stats_changed
signal recipes_changed
signal screen_shake_requested(strength: float)


func request_screen_shake(strength: float) -> void:
	screen_shake_requested.emit(strength)

const MAX_ACTIVE_SLOTS: int = 4
const MAX_RESERVE_SLOTS: int = 3
const MAX_SPELL_LEVEL: int = 3

var active_slots: Array[String] = ["", "", "", ""]
var reserve_slots: Array[String] = ["", "", ""]

var level: int = 1
var points: int = 0
var xp: int = 0
var xp_to_next: int = 30
var kills: int = 0
var wave: int = 1
var discovered_recipes: Dictionary = {} # result_id -> true


func _ready() -> void:
	reset_run()


func reset_run() -> void:
	active_slots = ["", "", "", ""]
	reserve_slots = ["", "", ""]
	level = 1
	points = 0
	xp = 0
	xp_to_next = 30
	kills = 0
	wave = 1
	slots_changed.emit()
	stats_changed.emit()


func grant_level_up() -> void:
	level += 1
	points += 1
	xp_to_next = 30 + (level - 1) * 18
	stats_changed.emit()


func grant_bonus_points(amount: int) -> void:
	points += maxi(0, amount)
	stats_changed.emit()


func add_xp(amount: int) -> bool:
	xp += maxi(0, amount)
	var leveled_up: bool = false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		points += 1
		xp_to_next = 30 + (level - 1) * 18
		leveled_up = true
	stats_changed.emit()
	return leveled_up


func record_kill() -> bool:
	kills += 1
	var new_wave: int = 1 + int(kills / 10)
	var wave_up: bool = new_wave > wave
	wave = new_wave
	stats_changed.emit()
	return wave_up


func get_slot_spell(kind: String, index: int) -> String:
	if kind == "active" and index >= 0 and index < MAX_ACTIVE_SLOTS:
		return active_slots[index]
	if kind == "reserve" and index >= 0 and index < MAX_RESERVE_SLOTS:
		return reserve_slots[index]
	return ""


func set_slot_spell(kind: String, index: int, spell_id: String) -> void:
	if kind == "active" and index >= 0 and index < MAX_ACTIVE_SLOTS:
		active_slots[index] = spell_id
	elif kind == "reserve" and index >= 0 and index < MAX_RESERVE_SLOTS:
		reserve_slots[index] = spell_id


func add_starting_spell(spell_id: String) -> bool:
	var idx: int = find_first_empty_active_slot()
	if idx == -1:
		return false
	active_slots[idx] = spell_id
	slots_changed.emit()
	return true


func find_first_empty_active_slot() -> int:
	for i in range(MAX_ACTIVE_SLOTS):
		if active_slots[i] == "":
			return i
	return -1


func find_first_empty_reserve_slot() -> int:
	for i in range(MAX_RESERVE_SLOTS):
		if reserve_slots[i] == "":
			return i
	return -1


func find_first_empty_slot() -> Dictionary:
	var a: int = find_first_empty_active_slot()
	if a != -1:
		return {"kind": "active", "index": a}
	var r: int = find_first_empty_reserve_slot()
	if r != -1:
		return {"kind": "reserve", "index": r}
	return {}


func is_all_full() -> bool:
	return find_first_empty_slot().is_empty()


func has_active_spell(spell_id: String) -> bool:
	return active_slots.has(spell_id)


func get_active_count() -> int:
	var count := 0
	for s in active_slots:
		if s != "":
			count += 1
	return count


func get_reserve_count() -> int:
	var count := 0
	for s in reserve_slots:
		if s != "":
			count += 1
	return count


func has_empty_active_and_nonempty_reserve() -> bool:
	return find_first_empty_active_slot() != -1 and get_reserve_count() > 0


func buy_base_element(spell_id: String) -> String:
	if points < 1:
		return "no_points"
	var slot: Dictionary = find_first_empty_slot()
	if slot.is_empty():
		return "full"
	points -= 1
	set_slot_spell(str(slot["kind"]), int(slot["index"]), spell_id)
	stats_changed.emit()
	slots_changed.emit()
	return "ok"


func replace_slot_and_spend(kind: String, index: int, spell_id: String, cost: int) -> bool:
	if points < cost:
		return false
	points -= cost
	set_slot_spell(kind, index, spell_id)
	stats_changed.emit()
	slots_changed.emit()
	return true


func discard_slot(kind: String, index: int) -> void:
	set_slot_spell(kind, index, "")
	slots_changed.emit()


func move_reserve_to_active(reserve_index: int, active_index: int) -> bool:
	if reserve_index < 0 or reserve_index >= MAX_RESERVE_SLOTS:
		return false
	if active_index < 0 or active_index >= MAX_ACTIVE_SLOTS:
		return false
	var rid: String = reserve_slots[reserve_index]
	if rid == "" or active_slots[active_index] != "":
		return false
	active_slots[active_index] = rid
	reserve_slots[reserve_index] = ""
	slots_changed.emit()
	return true


func can_merge_slots(slot_a: Dictionary, slot_b: Dictionary) -> Dictionary:
	var kind_a: String = str(slot_a.get("kind", ""))
	var idx_a: int = int(slot_a.get("index", -1))
	var kind_b: String = str(slot_b.get("kind", ""))
	var idx_b: int = int(slot_b.get("index", -1))

	if kind_a == kind_b and idx_a == idx_b:
		return {"ok": false, "reason": "Select two different slots."}

	var id_a: String = get_slot_spell(kind_a, idx_a)
	var id_b: String = get_slot_spell(kind_b, idx_b)
	if id_a == "" or id_b == "":
		return {"ok": false, "reason": "Both slots must hold a spell."}

	var recipe: RecipeData = SpellRegistry.find_recipe(id_a, id_b)
	if recipe == null:
		return {"ok": false, "reason": "No known recipe for this pair."}

	if recipe.result_level > MAX_SPELL_LEVEL:
		return {"ok": false, "reason": "Max level is %d." % MAX_SPELL_LEVEL}

	var cost: int = maxi(1, recipe.result_level - 1)
	if points < cost:
		return {
			"ok": false,
			"reason": "Need %d pt (you have %d)." % [cost, points],
			"recipe": recipe,
			"result_id": recipe.result_id,
			"result_name": recipe.result_name,
			"result_level": recipe.result_level,
			"cost": cost,
		}

	return {
		"ok": true,
		"reason": "",
		"recipe": recipe,
		"result_id": recipe.result_id,
		"result_name": recipe.result_name,
		"result_level": recipe.result_level,
		"cost": cost,
	}


func merge_slots(slot_a: Dictionary, slot_b: Dictionary) -> Dictionary:
	var check: Dictionary = can_merge_slots(slot_a, slot_b)
	if not bool(check.get("ok", false)):
		return check

	var kind_a: String = str(slot_a["kind"])
	var idx_a: int = int(slot_a["index"])
	var kind_b: String = str(slot_b["kind"])
	var idx_b: int = int(slot_b["index"])
	var result_id: String = str(check["result_id"])
	var cost: int = int(check["cost"])

	# Consume both ingredients and spend points
	set_slot_spell(kind_a, idx_a, "")
	set_slot_spell(kind_b, idx_b, "")
	points -= cost

	# Place result in an active slot if either ingredient was active (or an active slot is open)
	var placed_kind: String = "reserve"
	var placed_index: int = idx_a
	if kind_a == "active":
		placed_kind = "active"
		placed_index = idx_a
	elif kind_b == "active":
		placed_kind = "active"
		placed_index = idx_b
	else:
		var open_active: int = find_first_empty_active_slot()
		if open_active != -1:
			placed_kind = "active"
			placed_index = open_active

	set_slot_spell(placed_kind, placed_index, result_id)

	var newly_discovered: bool = not discovered_recipes.has(result_id)
	discovered_recipes[result_id] = true

	stats_changed.emit()
	slots_changed.emit()
	if newly_discovered:
		recipes_changed.emit()

	return {
		"ok": true,
		"result_id": result_id,
		"result_name": str(check["result_name"]),
		"result_level": int(check["result_level"]),
		"cost": cost,
		"placed_kind": placed_kind,
		"placed_index": placed_index,
		"newly_discovered": newly_discovered,
		"needs_reserve_fill": has_empty_active_and_nonempty_reserve(),
	}


func get_spell_display_name(spell_id: String) -> String:
	var s: SpellData = SpellRegistry.get_spell(spell_id)
	if s != null:
		return s.display_name
	return SpellRegistry.get_recipe_result_name(spell_id)


func get_spell_level(spell_id: String) -> int:
	var s: SpellData = SpellRegistry.get_spell(spell_id)
	if s != null:
		return s.level
	return SpellRegistry.get_recipe_result_level(spell_id)
