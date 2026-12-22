extends Node

## Central registry for all SpellData and RecipeData resources.
## Uses explicit resource paths so Android PCK exports always load reliably.

const SPELL_PATHS: Array[String] = [
	# Level 1 base elements
	"res://data/spells/fire.tres",
	"res://data/spells/water.tres",
	"res://data/spells/earth.tres",
	"res://data/spells/wind.tres",
	# Level 2 synthesized spells (10)
	"res://data/spells/fireball.tres",
	"res://data/spells/ice.tres",
	"res://data/spells/rock.tres",
	"res://data/spells/cyclone.tres",
	"res://data/spells/steam.tres",
	"res://data/spells/lava.tres",
	"res://data/spells/flame_wave.tres",
	"res://data/spells/mud.tres",
	"res://data/spells/lightning.tres",
	"res://data/spells/sandstorm.tres",
	# Level 3 synthesized spells (8)
	"res://data/spells/cold_breeze.tres",
	"res://data/spells/ice_spikes.tres",
	"res://data/spells/meteor.tres",
	"res://data/spells/volcano.tres",
	"res://data/spells/storm_cloud.tres",
	"res://data/spells/fire_tornado.tres",
	"res://data/spells/sun.tres",
	"res://data/spells/swamp.tres",
]

const RECIPE_PATHS: Array[String] = [
	# Level 2 (10)
	"res://data/recipes/fireball.tres",
	"res://data/recipes/ice.tres",
	"res://data/recipes/rock.tres",
	"res://data/recipes/cyclone.tres",
	"res://data/recipes/steam.tres",
	"res://data/recipes/lava.tres",
	"res://data/recipes/flame_wave.tres",
	"res://data/recipes/mud.tres",
	"res://data/recipes/lightning.tres",
	"res://data/recipes/sandstorm.tres",
	# Level 3 (8)
	"res://data/recipes/cold_breeze.tres",
	"res://data/recipes/ice_spikes.tres",
	"res://data/recipes/meteor.tres",
	"res://data/recipes/volcano.tres",
	"res://data/recipes/storm_cloud.tres",
	"res://data/recipes/fire_tornado.tres",
	"res://data/recipes/sun.tres",
	"res://data/recipes/swamp.tres",
]

const BASE_ELEMENT_IDS: Array[String] = ["fire", "water", "earth", "wind"]

var spells: Dictionary = {} # String -> SpellData
var recipes: Array[RecipeData] = []
var _recipes_by_result: Dictionary = {} # String -> RecipeData


func _ready() -> void:
	_load_all()


func _load_all() -> void:
	spells.clear()
	recipes.clear()
	_recipes_by_result.clear()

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
				_recipes_by_result[res.result_id] = res


func get_spell(spell_id: String) -> SpellData:
	if spell_id == "":
		return null
	return spells.get(spell_id, null) as SpellData


func get_base_spells() -> Array[SpellData]:
	var out: Array[SpellData] = []
	for id in BASE_ELEMENT_IDS:
		var s: SpellData = get_spell(id)
		if s != null:
			out.append(s)
	return out


func find_recipe(id_a: String, id_b: String) -> RecipeData:
	for recipe in recipes:
		if recipe.matches(id_a, id_b):
			return recipe
	return null


func get_recipe_by_result(result_id: String) -> RecipeData:
	return _recipes_by_result.get(result_id, null) as RecipeData


func get_recipe_result_name(spell_id: String) -> String:
	var r: RecipeData = get_recipe_by_result(spell_id)
	if r != null and r.result_name != "":
		return r.result_name
	return spell_id.capitalize()


func get_recipe_result_level(spell_id: String) -> int:
	var r: RecipeData = get_recipe_by_result(spell_id)
	if r != null:
		return r.result_level
	return 1


func get_merge_cost(result_spell: SpellData) -> int:
	if result_spell == null:
		return 999
	return maxi(1, result_spell.level - 1)


func get_all_recipes() -> Array[RecipeData]:
	return recipes


func get_spell_color(spell_id: String) -> Color:
	var s: SpellData = get_spell(spell_id)
	if s != null:
		return s.color
	# Clean fallback colors for Step 3 silhouette previews before Steps 4/5 SpellData exist
	match spell_id:
		"fireball": return Color(1.0, 0.36, 0.12)
		"ice": return Color(0.55, 0.9, 1.0)
		"rock": return Color(0.68, 0.56, 0.38)
		"cyclone": return Color(0.45, 0.95, 0.78)
		"steam": return Color(0.82, 0.85, 0.9)
		"lava": return Color(1.0, 0.3, 0.08)
		"flame_wave": return Color(1.0, 0.58, 0.18)
		"mud": return Color(0.48, 0.36, 0.24)
		"lightning": return Color(0.95, 0.92, 0.32)
		"sandstorm": return Color(0.88, 0.76, 0.44)
		"cold_breeze": return Color(0.65, 0.95, 1.0)
		"ice_spikes": return Color(0.42, 0.82, 1.0)
		"meteor": return Color(1.0, 0.28, 0.1)
		"volcano": return Color(0.92, 0.25, 0.12)
		"storm_cloud": return Color(0.5, 0.65, 0.95)
		"fire_tornado": return Color(1.0, 0.46, 0.12)
		"sun": return Color(1.0, 0.84, 0.22)
		"swamp": return Color(0.32, 0.52, 0.3)
	return Color(0.65, 0.68, 0.75)
