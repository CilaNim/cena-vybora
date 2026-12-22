class_name UpdateDialog
extends Control

## In-app update dialog launched by UpdateChecker when a newer SemVer release exists on GitHub.

const ICON_UPDATE: Texture2D = preload("res://assets/sprites/icon_update.png")

var _title_label: Label = null
var _notes_label: Label = null
var _download_url: String = ""


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0941176, 0.0784314, 0.145098, 0.85)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 220)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#262b44")
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color("#2ce8f5")
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	var icon_rect := TextureRect.new()
	icon_rect.texture = ICON_UPDATE
	icon_rect.custom_minimum_size = Vector2(16, 16)
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(icon_rect)

	_title_label = Label.new()
	_title_label.text = "Доступно обновление"
	_title_label.add_theme_color_override("font_color", Color("#2ce8f5"))
	head.add_child(_title_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_notes_label = Label.new()
	_notes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes_label.add_theme_color_override("font_color", Color("#e4e8f0"))
	scroll.add_child(_notes_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var later_btn := Button.new()
	later_btn.text = "Позже"
	later_btn.custom_minimum_size = Vector2(110, 32)
	later_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		visible = false
	)
	btn_row.add_child(later_btn)

	var update_btn := Button.new()
	update_btn.text = "Обновить"
	update_btn.custom_minimum_size = Vector2(130, 32)
	update_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		if not _download_url.is_empty():
			OS.shell_open(_download_url)
		visible = false
	)
	btn_row.add_child(update_btn)


func show_update(version: String, changelog: String, download_url: String) -> void:
	_download_url = download_url
	_title_label.text = "Доступно обновление v%s" % version
	_notes_label.text = changelog
	visible = true
