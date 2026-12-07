extends Control
## Dialogue box (Module D). show_dialogue(data) takes:
##   {"speaker": "Name", "text": "...", "choices": ["...", "..."]}
## choices may also be [{"text": "..."}, ...]. ALL choices are shown
## (U3: the travel picker lists six destinations, so no 3-choice cap).
## With no choices, a single Continue button (index 0) is shown.
## Emits choice_selected(index) and hides itself on a choice, or
## dialogue_cancelled when Esc closes it without choosing.
## Choice buttons are visibly styled as buttons (U17), the first one
## takes keyboard focus, number keys 1-9 pick a choice, and Esc
## cancels (U21).

signal choice_selected(index: int)
signal dialogue_cancelled

@onready var _speaker_label: Label = $DialoguePanel/DialogueVBox/SpeakerLabel
@onready var _text_label: Label = $DialoguePanel/DialogueVBox/DialogueLabel
@onready var _choices_box: VBoxContainer = $DialoguePanel/DialogueVBox/ChoicesBox

var _choice_buttons: Array = []


func _ready() -> void:
	_apply_panel_style()


func _apply_panel_style() -> void:
	var panel: PanelContainer = $DialoguePanel
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.12, 0.96)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)


func _choice_stylebox(bg: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = Color(0.75, 0.80, 0.85, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func show_dialogue(data: Dictionary) -> void:
	_speaker_label.text = str(data.get("speaker", ""))
	_text_label.text = str(data.get("text", ""))
	for child in _choices_box.get_children():
		child.queue_free()
	_choice_buttons.clear()
	var choices: Array = []
	if data.get("choices") is Array:
		choices = data["choices"]
	if choices.is_empty():
		choices = ["Continue"]
	# U3: show every choice. No cap.
	for i in choices.size():
		var choice: Variant = choices[i]
		var label: String = str(choice)
		if choice is Dictionary:
			label = str((choice as Dictionary).get("text", "Continue"))
		var button: Button = Button.new()
		button.text = label
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 34)
		button.add_theme_stylebox_override("normal", _choice_stylebox(Color(0.16, 0.20, 0.25, 1.0)))
		button.add_theme_stylebox_override("hover", _choice_stylebox(Color(0.28, 0.36, 0.44, 1.0)))
		button.add_theme_stylebox_override("pressed", _choice_stylebox(Color(0.38, 0.48, 0.58, 1.0)))
		button.add_theme_stylebox_override("focus", _choice_stylebox(Color(0.16, 0.20, 0.25, 1.0)))
		button.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1))
		button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
		var index: int = i
		button.pressed.connect(_on_choice.bind(index))
		_choices_box.add_child(button)
		_choice_buttons.append(button)
	visible = true
	_fit_panel_height(choices.size())
	# U21: the first choice takes keyboard focus, so arrow keys +
	# Enter work from the keyboard with no mouse.
	if not _choice_buttons.is_empty():
		(_choice_buttons[0] as Button).grab_focus()


func _fit_panel_height(choice_count: int) -> void:
	# U3: the scene panel is 206 px tall, which fits ~2 choices;
	# the 6-destination travel picker overflowed past the bottom
	# of the viewport. Grow the panel upward to fit every choice,
	# capped so its top stays on screen.
	var viewport_h: float = 720.0
	var vp: Viewport = get_viewport()
	if vp != null:
		viewport_h = vp.get_visible_rect().size.y
	var panel_width: float = size.x if size.x > 0.0 else 1120.0
	var text_width: float = 0.0
	var font: Font = ThemeDB.fallback_font
	if font != null:
		text_width = font.get_string_size(_text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	var avail: float = maxf(200.0, panel_width - 36.0)
	var text_lines: int = maxi(1, int(ceil(text_width / avail)))
	var needed: float = 24.0 + 22.0 + 8.0 + float(text_lines) * 20.0 + 8.0 + float(choice_count) * 34.0 + float(maxi(0, choice_count - 1)) * 6.0 + 12.0
	var height: float = clampf(needed, 206.0, maxf(206.0, viewport_h - 48.0))
	offset_top = offset_bottom - height


func hide_dialogue() -> void:
	visible = false


func get_choice_count() -> int:
	return _choice_buttons.size()


func get_choice_text(index: int) -> String:
	if index < 0 or index >= _choice_buttons.size():
		return ""
	return String((_choice_buttons[index] as Button).text)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: Key = (event as InputEventKey).physical_keycode
		if keycode == KEY_NONE:
			keycode = (event as InputEventKey).keycode
		if keycode == KEY_ESCAPE:
			hide_dialogue()
			dialogue_cancelled.emit()
			get_viewport().set_input_as_handled()
			return
		if keycode >= KEY_1 and keycode <= KEY_9:
			var index: int = int(keycode - KEY_1)
			if index < _choice_buttons.size():
				_on_choice(index)
				get_viewport().set_input_as_handled()


func _on_choice(index: int) -> void:
	hide_dialogue()
	choice_selected.emit(index)
