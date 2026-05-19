class_name PKUCardResource extends CardResource

@export var card_id: String = ""
@export var card_name: String;
@export var card_type: CardType;
@export var card_type_str: String; #action/ability/status
@export var card_effect: String;
@export var card_desc: String;
@export var card_texture: Texture2D;
@export_range(0,5) var card_cost: int = 0;
@export var money_cost: int = 0

@export var effects: Array[Dictionary] = []
@export var tags: Array[String] = []

var card_giver: int;

enum CardType {
	ACTION_TYPE,
	ABILITY_TYPE,
	STATUS_TYPE,
}

func _init() -> void:
	front_layout_name = LayoutID.PKUCARD
	back_layout_name = LayoutID.PKUCARD_BACK
	card_giver = -1
