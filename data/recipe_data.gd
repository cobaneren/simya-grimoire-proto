extends Resource
class_name RecipeData

## Data-driven synthesis recipe mapping two unordered spell IDs to a result spell ID.

@export var ingredient_a: String = ""
@export var ingredient_b: String = ""
@export var result_id: String = ""
@export var result_name: String = ""
@export var result_level: int = 2
@export var hint: String = ""


func matches(id_1: String, id_2: String) -> bool:
	return (ingredient_a == id_1 and ingredient_b == id_2) or (ingredient_a == id_2 and ingredient_b == id_1)
