extends Node

## Tracks run state: active slots (4), reserve slots (3), level, points, and discovered recipes.

signal slots_changed
signal stats_changed

const MAX_ACTIVE_SLOTS: int = 4
const MAX_RESERVE_SLOTS: int = 3

var active_slots: Array[String] = ["", "", "", ""]
var reserve_slots: Array[String] = ["", "", ""]

var level: int = 1
var points: int = 0
var discovered_recipes: Dictionary = {} # result_id -> true


func _ready() -> void:
	reset_run()


func reset_run() -> void:
	active_slots = ["", "", "", ""]
	reserve_slots = ["", "", ""]
	level = 1
	points = 0
	slots_changed.emit()
	stats_changed.emit()


func grant_level_up() -> void:
	level += 1
	points += 1
	stats_changed.emit()


func equip_or_toggle_debug_spell(spell_id: String) -> String:
	# Temporary Step 2 helper: equips spell into first empty active slot,
	# or removes one copy if already in active slots so the player can test freely.
	for i in range(MAX_ACTIVE_SLOTS):
		if active_slots[i] == spell_id:
			active_slots[i] = ""
			slots_changed.emit()
			return "removed"
	for i in range(MAX_ACTIVE_SLOTS):
		if active_slots[i] == "":
			active_slots[i] = spell_id
			slots_changed.emit()
			return "equipped"
	return "full"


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
