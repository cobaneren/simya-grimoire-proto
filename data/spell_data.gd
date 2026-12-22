extends Resource
class_name SpellData

## Data-driven definition for any spell (Level 1, 2, or 3).
## Keep all tuning values here so new spells are easy to add as .tres resources.

@export var id: String = ""
@export var display_name: String = ""
@export var level: int = 1
@export var color: Color = Color.WHITE
@export var secondary_color: Color = Color.WHITE
@export var shape: String = "circle" # circle, drop, square, chevron, etc.
@export var description: String = ""
@export var hint: String = ""

@export_group("Combat")
@export var behavior_type: String = "projectile"
@export var damage: float = 10.0
@export var cooldown: float = 1.0
@export var projectile_speed: float = 360.0
@export var projectile_radius: float = 10.0
@export var projectile_lifetime: float = 2.4
@export var range_limit: float = 650.0

@export_group("Behavior Modifiers")
@export var bounces: int = 0
@export var pierce: int = 0
@export var knockback: float = 0.0
@export var burn_dps: float = 0.0
@export var burn_duration: float = 0.0
@export var slow_factor: float = 1.0 # 0.5 = 50% speed
@export var slow_duration: float = 0.0
@export var freeze_duration: float = 0.0
@export var confuse_duration: float = 0.0
@export var area_radius: float = 0.0
@export var area_duration: float = 0.0
