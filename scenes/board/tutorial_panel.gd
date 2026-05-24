class_name TutorialPanel
extends Control

signal tutorial_finished

@export var text_label: RichTextLabel
@export var confirm_button: Button

func _ready() -> void:
	hide()
	confirm_button.pressed.connect(_on_confirm)

func show_tutorial(text: String) -> void:
	text_label.text = text
	show()

func _on_confirm() -> void:
	hide()
	tutorial_finished.emit()
