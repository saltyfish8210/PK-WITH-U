extends Control

@export var game_list: VBoxContainer
@export var facility_list: VBoxContainer

# 预加载字体资源
var _font: Font = load("res://assets/fonts/LxgwWenkai/LXGWWenKai-Light.ttf")

# ---------- 设施描述 ----------
const FACILITY_DESCRIPTIONS = {
	"library": "自学，较多共同学习，冥想和较多拥挤 （抽6）",
	"canteen": "各色饭菜，大量拥挤 （抽4）",
	"dormitory": "早睡，熬夜，点外卖，自学，冥想和大量闲谈 （抽4）",
	"teaching_building": "自学，较多共同学习，冥想和较少拥挤 （抽6）",
	"playground": "是接力跑的时候了，另有跑步和散步 （抽4）",
	"baijiang": "真能抢到票吗 （抽4）",
	"weiming": "湖底潜藏着秘密......你别真潜下去啊 （抽4）"
}

# ---------- 游戏描述 ----------
const GAME_DESCRIPTIONS = {
	"tes5":            "Hey,you,you're finally awake. 龙裔归来，吼声传奇",
	"portal2":         "蛋糕是个谎言，但GLaDOS有可能会带你取胜",
	"portal2_together":"兄弟，我脚下这个传送门是什么意思啊",
	"sf6":             "打街霸6不红温你做什么都会成功的",
	"bd3":             "GROOOOOOOOOOOOOOOOOOOOAR!",
	"cv6":             "你征服了世界，天还是亮的"
}

func _ready() -> void:
	hide()

func refresh() -> void:
	_clear_container(facility_list)
	_clear_container(game_list)

	# 填充设施
	for fac_id in FacilityManager.FACILITY_IDS:
		var name = FacilityManager.FACILITY_NAMES.get(fac_id, fac_id)
		var desc = FACILITY_DESCRIPTIONS.get(fac_id, "")
		var label = _create_label("%s：%s" % [name, desc])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		facility_list.add_child(label)

	# 填充游戏
	for game_id in GameManager.GAME_IDS:
		var name = GameManager.GAME_NAMES.get(game_id, game_id)
		var desc = GAME_DESCRIPTIONS.get(game_id, "")
		var label = _create_label("%s：%s" % [name, desc])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		game_list.add_child(label)

# ---------- 工具 ----------
func _create_label(text: String = "") -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	return label

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()
