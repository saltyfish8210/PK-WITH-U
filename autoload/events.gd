extends Node

@warning_ignore("unused_signal")
signal update_hud_hint_text(text: String)
signal hint_show_timed(hint_text: String, duration: float)

signal floating_icons_requested(icon_type: String, count: int)
