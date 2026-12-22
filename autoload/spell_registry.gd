extends Node

## Central registry for all SpellData and RecipeData resources.
## Uses explicit resource paths so Android PCK exports always load reliably.

const SPELL_PATHS: Array[String] = [
	# Level 1 base elements
	"res://data/spells/fire.tres",
	"res://data/spells/water.tres",
	"res://data/spells/earth.tres",
	"res://data/spells/wind.tres",
]

const RECIPE_PATHS: Array[String] = []

const BASE_ELEMENT_IDS: Array[String] = ["fire", "water", "earth", "wind"]

var spells: Dictionary = {} # String -> SpellData
var recipes: Array[RecipeData] = []


func _ready() -> void:
	_load_all()


func _load_all() -> void:
	spells.clear()
	recipes.clear()

	for path in SPELL_PATHS:
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is SpellData and res.id != "":
				spells[res.id] = res

	for path in RECIPE_PATHS:
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is RecipeData and res.result_id != "":
				recipes.append(res)


func get_spell(spell_id: String) -> SpellData:
	if spell_id == "":
		return null
	return spells.get(spell_id, null) as SpellData


func get_base_spells() -> Array[SpellData]:
	var out: Array[SpellData] = []
	for id in BASE_ELEMENT_IDS:
		var s := get_spell(id)
		if s != null:
			out.append(s)
	return out


func find_recipe(id_a: String, id_b: String) -> RecipeData:
	for recipe in recipes:
		if recipe.matches(id_a, id_b):
			return recipe
	return null


func get_merge_cost(result_spell: SpellData) -> int:
	if result_spell == null:
		return 999
	return maxi(1, result_spell.level - 1)
