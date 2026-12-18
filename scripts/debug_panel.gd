class_name DebugPanel
extends PanelContainer
## 디버그 튜닝 패널 (F1 또는 ` 키로 열고 닫기).
## GameTuning에서 @export_range가 붙은 값은 슬라이더+입력칸으로, PackedInt32Array는
## 쉼표 구분 입력칸으로, 나머지는 읽기 전용으로 자동 생성한다. 튜닝값을 추가하면
## 이 파일을 고치지 않아도 패널에 나타난다.
## 기본값에서 바뀐 항목은 이름이 노란색으로 표시된다.
## 그룹(@export_group)마다 머리글을 눌러 접고 펼친다. 처음에는 모두 접혀 있고,
## 접힌 그룹에 바뀐 값이 있으면 머리글에 개수가 표시된다.

const SAVE_PATH := "user://tuning.tres"
const PANEL_WIDTH := 420.0
const LABEL_WIDTH := 175.0
const CHANGED_COLOR := Color(1.0, 0.82, 0.3)
const NORMAL_COLOR := Color(0.82, 0.85, 0.92)
const HEADER_COLOR := Color(0.55, 0.8, 1.0)

var tuning: GameTuning
## 테스트에서 실제 저장 파일을 덮어쓰지 않도록 바꿀 수 있다
var save_path := SAVE_PATH

var _defaults: GameTuning
## 속성 이름 -> { "label", "slider", "spin" } 또는 { "label", "edit" }
var _rows := {}
## 그룹 이름 -> { "button": Button, "box": VBoxContainer, "props": Array[String] }
var _groups := {}
## 속성 이름 -> 그룹 이름
var _group_of := {}
## 지금 만드는 항목을 넣을 컨테이너 (그룹 상자 또는 목록 자체)
var _target: VBoxContainer
var _current_group := ""
var _syncing := false
var _actions: HFlowContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _status: Label


func setup(game_tuning: GameTuning) -> void:
	tuning = game_tuning
	_defaults = GameTuning.new()
	_build()
	_add_builtin_actions()


## 버튼 하나를 패널 상단 동작 영역에 추가한다.
func add_button(text: String, callback: Callable) -> Button:
	var btn := _make_button(text)
	btn.pressed.connect(callback)
	return btn


## 켜고 끄는 버튼을 추가한다. callback은 bool 하나를 받는다.
func add_toggle(text: String, callback: Callable, initial := false) -> Button:
	var btn := _make_button(text)
	btn.toggle_mode = true
	btn.button_pressed = initial
	btn.toggled.connect(callback)
	return btn


func set_status(text: String) -> void:
	_status.text = text
	_queue_fit()


func is_group_open(group: String) -> bool:
	return _groups.has(group) and (_groups[group].box as VBoxContainer).visible


func set_group_open(group: String, open: bool) -> void:
	if not _groups.has(group):
		return
	(_groups[group].box as VBoxContainer).visible = open
	_update_group_header(group)
	_queue_fit()


# --- UI 구성 -----------------------------------------------------------------

func _build() -> void:
	name = "DebugPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.1, 0.9)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	add_theme_stylebox_override("panel", style)
	var panel_theme := Theme.new()
	panel_theme.default_font_size = 18
	theme = panel_theme

	# 화면 오른쪽 위에 붙이고, 높이는 펼친 내용에 맞춘다 (_fit_height)
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -PANEL_WIDTH
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var title := Label.new()
	title.text = "TUNING   (F1 / ` to close)"
	title.add_theme_font_size_override("font_size", 22)
	root.add_child(title)

	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override("h_separation", 6)
	_actions.add_theme_constant_override("v_separation", 6)
	root.add_child(_actions)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 15)
	_status.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	_status.text = "HP, crate_count_add: next stage. start_stage: new game"
	root.add_child(_status)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_target = _list

	_build_rows()
	_refresh_all()
	visibility_changed.connect(_queue_fit)
	# 버튼 줄(HFlow)과 상태 문구는 폭이 정해진 뒤에야 높이가 확정되므로,
	# 최소 크기가 바뀔 때마다 다시 맞춘다
	for c: Control in [_actions, _status, _list]:
		c.minimum_size_changed.connect(_queue_fit)
	_queue_fit()


func _queue_fit() -> void:
	_fit_height.call_deferred()


## 패널 높이를 내용에 맞춘다. 펼친 항목이 화면보다 길면 목록 부분만 스크롤된다.
func _fit_height() -> void:
	if not is_inside_tree():
		return
	var screen_h := get_viewport_rect().size.y
	_scroll.custom_minimum_size.y = 0.0
	var base_h := get_combined_minimum_size().y
	var list_h := _list.get_combined_minimum_size().y
	var scroll_h := clampf(list_h, 0.0, maxf(screen_h - base_h, 0.0))
	_scroll.custom_minimum_size.y = scroll_h
	offset_bottom = offset_top + base_h + scroll_h


func _build_rows() -> void:
	var pending_header := ""
	for p in tuning.get_property_list():
		var usage: int = p.usage
		if usage & PROPERTY_USAGE_GROUP:
			pending_header = p.name
			continue
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (usage & PROPERTY_USAGE_EDITOR):
			continue
		# 그룹 머리글은 그 그룹에 실제 항목이 있을 때만 붙인다
		if pending_header != "":
			_add_header(pending_header)
			pending_header = ""
		var prop: String = p.name
		var type: int = p.type
		if p.hint == PROPERTY_HINT_RANGE and (type == TYPE_FLOAT or type == TYPE_INT):
			_add_range_row(prop, p.hint_string, type == TYPE_INT)
		elif type == TYPE_PACKED_INT32_ARRAY:
			_add_array_row(prop)
		else:
			_add_readonly_row(prop)


## 접을 수 있는 그룹을 만들고, 이후 항목이 이 그룹 상자에 들어가게 한다.
func _add_header(group: String) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 20)
	for state_color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state_color, HEADER_COLOR)
	_list.add_child(btn)

	var box := VBoxContainer.new()
	box.visible = false
	_list.add_child(box)

	_groups[group] = {"button": btn, "box": box, "props": []}
	btn.pressed.connect(func() -> void: set_group_open(group, not box.visible))
	_target = box
	_current_group = group
	_update_group_header(group)


## 머리글: 접힘 표시(+/-), 그룹 이름, 기본값과 다른 항목 수
func _update_group_header(group: String) -> void:
	var g: Dictionary = _groups[group]
	var changed := 0
	for prop: String in g.props:
		if _is_changed(prop):
			changed += 1
	var mark := "-" if (g.box as VBoxContainer).visible else "+"
	var text := "%s  %s" % [mark, group]
	if changed > 0:
		text += "   (%d changed)" % changed
	(g.button as Button).text = text


## 지금 만드는 항목을 현재 그룹에 등록하고 그 그룹 상자에 넣는다.
func _add_row(prop: String, row: Control) -> void:
	_target.add_child(row)
	if _current_group != "":
		(_groups[_current_group].props as Array).append(prop)
		_group_of[prop] = _current_group


func _add_range_row(prop: String, hint: String, is_int: bool) -> void:
	var parts := hint.split(",")
	var lo := parts[0].to_float()
	var hi := parts[1].to_float()
	var step := parts[2].to_float() if parts.size() > 2 else 0.01

	var row := HBoxContainer.new()
	var label := _make_name_label(prop)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)

	var spin := SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = step
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.select_all_on_focus = true
	spin.custom_minimum_size.x = 100.0
	row.add_child(spin)

	slider.value_changed.connect(func(v: float) -> void:
		if _syncing:
			return
		_syncing = true
		spin.value = v
		_syncing = false
		_set_value(prop, v, is_int))
	spin.value_changed.connect(func(v: float) -> void:
		if _syncing:
			return
		_syncing = true
		slider.value = v
		_syncing = false
		_set_value(prop, v, is_int))

	_add_row(prop, row)
	_rows[prop] = {"label": label, "slider": slider, "spin": spin}


func _add_array_row(prop: String) -> void:
	var row := HBoxContainer.new()
	var label := _make_name_label(prop)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.placeholder_text = "60, 100, 150"
	row.add_child(edit)
	edit.text_submitted.connect(func(text: String) -> void:
		_set_array(prop, text)
		edit.release_focus())
	edit.focus_exited.connect(func() -> void: _set_array(prop, edit.text))
	_add_row(prop, row)
	_rows[prop] = {"label": label, "edit": edit}


func _add_readonly_row(prop: String) -> void:
	var row := HBoxContainer.new()
	var label := _make_name_label(prop)
	label.add_theme_color_override("font_color", Color(0.5, 0.52, 0.58))
	row.add_child(label)
	var value := Label.new()
	value.text = str(tuning.get(prop))
	value.add_theme_color_override("font_color", Color(0.5, 0.52, 0.58))
	row.add_child(value)
	_add_row(prop, row)


func _make_name_label(prop: String) -> Label:
	var label := Label.new()
	label.text = prop
	label.custom_minimum_size.x = LABEL_WIDTH
	label.clip_text = true
	label.tooltip_text = prop
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 38.0)
	_actions.add_child(btn)
	return btn


# --- 값 반영 -----------------------------------------------------------------

func _set_value(prop: String, v: float, is_int: bool) -> void:
	if is_int:
		tuning.set(prop, roundi(v))
	else:
		tuning.set(prop, v)
	_update_label_color(prop)


func _set_array(prop: String, text: String) -> void:
	var values := PackedInt32Array()
	for part in text.split(",", false):
		var n := part.strip_edges().to_int()
		if n > 0:
			values.append(n)
	if values.is_empty():
		set_status("%s: enter positive numbers separated by commas" % prop)
	else:
		tuning.set(prop, values)
	_refresh_row(prop)


func _refresh_all() -> void:
	for prop: String in _rows:
		_refresh_row(prop)


func _refresh_row(prop: String) -> void:
	var row: Dictionary = _rows[prop]
	var value: Variant = tuning.get(prop)
	_syncing = true
	if row.has("slider"):
		(row.slider as HSlider).value = value
		(row.spin as SpinBox).value = value
	elif row.has("edit"):
		(row.edit as LineEdit).text = ", ".join(Array(value).map(func(n: int) -> String: return str(n)))
	_syncing = false
	_update_label_color(prop)


func _is_changed(prop: String) -> bool:
	var a: Variant = tuning.get(prop)
	var b: Variant = _defaults.get(prop)
	if typeof(a) == TYPE_FLOAT:
		return not is_equal_approx(a, b)
	return a != b


func _update_label_color(prop: String) -> void:
	var label: Label = _rows[prop].label
	label.add_theme_color_override("font_color", CHANGED_COLOR if _is_changed(prop) else NORMAL_COLOR)
	if _group_of.has(prop):
		_update_group_header(_group_of[prop])


# --- 저장, 불러오기, 초기화, 복사 ---------------------------------------------

func _add_builtin_actions() -> void:
	add_button("Save", _save)
	add_button("Load", _load)
	add_button("Defaults", _reset_defaults)
	add_button("Copy changes", _copy_changes)


func _script_props(res: Resource) -> Array[String]:
	var names: Array[String] = []
	for p in res.get_property_list():
		var usage: int = p.usage
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			names.append(p.name)
	return names


func _copy_from(src: GameTuning) -> void:
	for prop in _script_props(src):
		var v: Variant = src.get(prop)
		if v is PackedInt32Array:
			v = (v as PackedInt32Array).duplicate()
		tuning.set(prop, v)
	_refresh_all()


func _save() -> void:
	var err := ResourceSaver.save(tuning, save_path)
	if err == OK:
		set_status("Saved: %s" % ProjectSettings.globalize_path(save_path))
	else:
		set_status("Save failed (error %d)" % err)


func _load() -> void:
	if not FileAccess.file_exists(save_path):
		set_status("No saved tuning yet. Press Save first.")
		return
	var res := ResourceLoader.load(save_path, "", ResourceLoader.CACHE_MODE_IGNORE) as GameTuning
	if res == null:
		set_status("Load failed: %s" % save_path)
		return
	_copy_from(res)
	set_status("Loaded: %s" % ProjectSettings.globalize_path(save_path))


func _reset_defaults() -> void:
	_copy_from(_defaults)
	set_status("Reset to defaults (game_tuning.gd)")


## 기본값과 다른 항목만 "이름 = 값" 형식으로 클립보드에 복사한다.
## 마음에 드는 값을 찾으면 붙여 넣어 game_tuning.gd의 기본값으로 옮기면 된다.
func _copy_changes() -> void:
	var lines: PackedStringArray = []
	for prop in _script_props(tuning):
		if _is_changed(prop):
			lines.append("%s = %s" % [prop, str(tuning.get(prop))])
	if lines.is_empty():
		set_status("No changes from defaults.")
		return
	var text := "\n".join(lines)
	DisplayServer.clipboard_set(text)
	print("[tuning] changed values:\n", text)
	set_status("Copied %d changed values to clipboard." % lines.size())
