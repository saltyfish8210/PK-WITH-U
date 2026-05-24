extends CardLayout

@onready var name_label: Label = %NameLabel
@onready var cost_label: Label = %CostLabel
@onready var effect_label: Label = %EffectLabel

var res: PKUCardResource

func _update_display() -> void:
	res = card_resource as PKUCardResource
	set_card_name()
	set_cost()
	set_texture()
	set_effect()
	set_desc()

func set_card_name() -> void:
	name_label.text = res.card_name

func set_cost() -> void:
	cost_label.text = str(res.card_cost)

func set_texture() -> void:
	pass

func set_effect() -> void:
	effect_label.text = res.card_effect

func set_desc() -> void:
	pass

func set_actual_cost(cost: int) -> void:
	cost_label.text = str(cost)
