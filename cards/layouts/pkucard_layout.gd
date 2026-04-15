extends CardLayout

@onready var name_label: Label = %NameLabel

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
	pass

func set_texture() -> void:
	pass

func set_effect() -> void:
	pass

func set_desc() -> void:
	pass
