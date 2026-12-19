extends Control
class_name MuseumNarratorPanel
## 展馆内的讲解员侧栏。
##
## 设计意图（与产品约定一致）：
##   * 只回答与这场展览相关的问题，展签外只给“世界常识”这一层；
##   * 不主动搭话，由 F 键或展签里的“问讲解员”唤起；
##   * 侧栏与展签并存：打开时展签让出右侧宽度，而不是互相顶掉；
##   * 首句开场白整场只出现一次，之后不再重复；
##   * 不做离线兜底：请求失败就说“没接上”，绝不假装还在思考或编造回答。

signal opened
signal closed

const MAX_HISTORY := 16
const DEFAULT_API_BASE := "http://127.0.0.1:8000"
const OPENING_LINE := "我是这场展览的讲解员，随便问。"

@onready var _close_button: Button = %CloseButton
@onready var _input: LineEdit = %Input
@onready var _send_button: Button = %SendButton
@onready var _scroll: ScrollContainer = %Scroll
@onready var _transcript: VBoxContainer = %Transcript
@onready var _context_eyebrow: Label = %ContextEyebrow
@onready var _context_title: Label = %ContextTitle
@onready var _context_meta: Label = %ContextMeta
@onready var _mode_badge: Label = %ModeBadge
@onready var _hint: Label = %Hint

var _api_base := DEFAULT_API_BASE
var _exhibition_id := ""
var _exhibition_title := ""
var _exhibition_total := 0
var _exhibit_id := ""
var _exhibit_title := ""
var _exhibit_meta := ""
var _history: Array = []
var _spoken_opening := false
var _pending := false
var _http: HTTPRequest
var _thinking_row: Control = null
var _retry_block: Control = null
var _reveal_label: Label = null
var _reveal_total := 0
var _reveal_progress := 0.0
var _last_reply := ""


func _ready() -> void:
	visible = false
	set_process(false)
	_close_button.pressed.connect(close_panel)
	_send_button.pressed.connect(_on_send_pressed)
	_input.text_submitted.connect(_on_text_submitted)
	_http = HTTPRequest.new()
	_http.timeout = 60.0
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


func configure(api_base: String, exhibition_id: String, exhibition_title: String, exhibit_total: int) -> void:
	_api_base = api_base.strip_edges().trim_suffix("/") if not api_base.strip_edges().is_empty() else DEFAULT_API_BASE
	_exhibition_id = exhibition_id.strip_edges()
	_exhibition_title = exhibition_title.strip_edges()
	_exhibition_total = maxi(exhibit_total, 0)
	if visible:
		_sync_context()


func set_exhibit(exhibit: Dictionary, index: int = -1, total: int = 0) -> void:
	if exhibit.is_empty():
		_exhibit_id = ""
		_exhibit_title = ""
		_exhibit_meta = ""
	else:
		_exhibit_id = String(exhibit.get("id", ""))
		_exhibit_title = String(exhibit.get("title", "未命名展品"))
		var parts: Array[String] = []
		var category := String(exhibit.get("category", "")).strip_edges()
		if not category.is_empty():
			parts.append(category)
		if index >= 0 and total > 0:
			parts.append("第 %d / %d 件" % [index + 1, total])
		_exhibit_meta = "  ·  ".join(parts)
	if visible:
		_sync_context()


func open_panel() -> void:
	if visible:
		_input.grab_focus()
		return
	visible = true
	_sync_context()
	if not _spoken_opening:
		_spoken_opening = true
		_push_narrator(OPENING_LINE, true)
	opened.emit()
	_input.grab_focus()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	_input.release_focus()
	closed.emit()


func reset() -> void:
	## 换展览包时清空对话，避免把上一场的记忆带进来。
	_history.clear()
	_last_reply = ""
	_spoken_opening = false
	_reveal_label = null
	set_process(false)
	_clear_thinking()
	_clear_retry()
	for child in _transcript.get_children():
		child.queue_free()
	_mode_badge.text = ""
	_mode_badge.tooltip_text = ""
	_set_busy(false)


func is_open() -> bool:
	return visible


func ask(question: String) -> void:
	## 自动化验收用：等价于填入输入框并回车。
	_input.text = question
	_send_current()


func get_context_title() -> String:
	return _context_title.text


func get_context_meta() -> String:
	return _context_meta.text


func get_message_count() -> int:
	return _transcript.get_child_count()


func get_last_reply() -> String:
	return _last_reply


func is_busy() -> bool:
	return _pending


func _sync_context() -> void:
	if _exhibit_id.is_empty():
		_context_eyebrow.text = "整场"
		_context_title.text = _exhibition_title if not _exhibition_title.is_empty() else "这场展览"
		_context_meta.text = "共 %d 件展品" % _exhibition_total if _exhibition_total > 0 else ""
	else:
		_context_eyebrow.text = "正在讲"
		_context_title.text = _exhibit_title
		_context_meta.text = _exhibit_meta


func _on_text_submitted(_text: String) -> void:
	_send_current()


func _on_send_pressed() -> void:
	_send_current()


func _send_current() -> void:
	if _pending:
		return
	var question := _input.text.strip_edges()
	if question.is_empty():
		return
	_input.text = ""
	_clear_retry()
	_push_user(question)
	_history.append({"role": "user", "content": question})
	if _history.size() > MAX_HISTORY:
		_history = _history.slice(_history.size() - MAX_HISTORY)
	_dispatch()


func _dispatch() -> void:
	if _pending:
		return
	if _exhibition_id.is_empty():
		_fail("这场展览还没接上讲解员。")
		return
	if _http == null:
		_fail("没接上，再说一次？")
		return
	_pending = true
	_set_busy(true)
	_thinking_row = _push_narrator_row("……", false)
	var payload := {"messages": _history}
	if _exhibit_id.is_empty():
		payload["exhibit_id"] = null
	else:
		payload["exhibit_id"] = _exhibit_id
	var body := JSON.stringify(payload)
	var error := _http.request(
		_endpoint(),
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		body
	)
	if error != OK:
		_fail("没接上，再说一次？")


func _endpoint() -> String:
	return "%s/api/exhibitions/%s/narrator/chat" % [_api_base, _exhibition_id.uri_encode()]


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _pending:
		return
	_pending = false
	_set_busy(false)
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("没接上，再说一次？")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if response_code != 200:
		var detail := ""
		if parsed is Dictionary:
			detail = String(parsed.get("detail", ""))
		_fail(_friendly_error(response_code, detail))
		return
	if not parsed is Dictionary:
		_fail("没接上，再说一次？")
		return
	var reply := String(parsed.get("reply", "")).strip_edges()
	if reply.is_empty():
		_fail("没接上，再说一次？")
		return
	_apply_mode(String(parsed.get("mode", "")), String(parsed.get("note", "")))
	_clear_thinking()
	_last_reply = reply
	_push_narrator(reply, true)
	_history.append({"role": "assistant", "content": reply})


func _friendly_error(code: int, detail: String) -> String:
	if code == 503:
		return "讲解员这会儿不在，过会儿再问？"
	if code == 404:
		# 后端没有这条路由时框架也返回 404，detail 是英文 “Not Found”。
		# 这种情况重试没用，得提示重启后台，别让人以为展签丢了。
		if not _has_chinese(detail):
			return "讲解员还没上线，把后台服务重启一下。"
		return "这场展览对不上号，讲解员找不到展签。"
	if code == 400:
		return "这句话没送出去，再说一次？"
	if not detail.is_empty() and code >= 500:
		return "讲解员那边出了点问题，再说一次？"
	return "没接上，再说一次？"


func _has_chinese(text: String) -> bool:
	for index in text.length():
		if text.unicode_at(index) >= 0x4E00:
			return true
	return false


func _apply_mode(mode: String, note: String) -> void:
	if mode == "mock":
		_mode_badge.text = "模拟讲解"
		_mode_badge.tooltip_text = note
	else:
		_mode_badge.text = ""
		_mode_badge.tooltip_text = ""


func _set_busy(busy: bool) -> void:
	_send_button.disabled = busy
	_input.editable = not busy
	if not busy and visible:
		# 等待回复期间输入框被禁用会丢焦点，恢复后补回，避免后续打字落到全局快捷键。
		_input.grab_focus()
	_hint.text = "讲解员正在想……" if busy else "Enter 发送  ·  ESC 关闭"


func _push_user(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.75, 0.67, 0.52))
	label.add_theme_constant_override("line_spacing", 4)
	_transcript.add_child(label)
	_scroll_to_bottom()


func _push_narrator(text: String, animate: bool) -> void:
	var row := _push_narrator_row(text, animate)
	if animate:
		var label := row.get_node_or_null("Body/Text") as Label
		if label != null:
			_start_reveal(label)


func _push_narrator_row(text: String, animate: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var accent := ColorRect.new()
	accent.color = Color(0.72, 0.55, 0.33, 0.55)
	accent.custom_minimum_size = Vector2(2, 0)
	accent.size_flags_vertical = Control.SIZE_FILL
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(body)

	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	label.add_theme_constant_override("line_spacing", 5)
	body.add_child(label)

	_transcript.add_child(row)
	if not animate:
		_scroll_to_bottom()
	return row


func _start_reveal(label: Label) -> void:
	if _reveal_label != null and is_instance_valid(_reveal_label):
		# 上一条还没打完就直接补全，避免留下半句话。
		_reveal_label.visible_characters = -1
	_reveal_label = label
	_reveal_total = maxi(label.get_total_character_count(), 0)
	_reveal_progress = 0.0
	label.visible_characters = 0
	if _reveal_total > 0:
		set_process(true)


func _process(delta: float) -> void:
	if _reveal_label == null:
		set_process(false)
		return
	var speed := maxf(36.0, float(_reveal_total) / 1.1)
	_reveal_progress += delta * speed
	var shown := int(_reveal_progress)
	if shown >= _reveal_total:
		_reveal_label.visible_characters = -1
		_reveal_label = null
		set_process(false)
		_scroll_to_bottom()
	else:
		_reveal_label.visible_characters = shown


func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	if not is_instance_valid(_scroll):
		return
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _clear_thinking() -> void:
	if _thinking_row != null and is_instance_valid(_thinking_row):
		_thinking_row.queue_free()
	_thinking_row = null


func _fail(message: String) -> void:
	_pending = false
	_set_busy(false)
	_clear_thinking()
	_clear_retry()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript.add_child(box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var accent := ColorRect.new()
	accent.color = Color(0.55, 0.45, 0.33, 0.45)
	accent.custom_minimum_size = Vector2(2, 0)
	accent.size_flags_vertical = Control.SIZE_FILL
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent)
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.66, 0.6, 0.52))
	row.add_child(label)
	box.add_child(row)

	var retry := Button.new()
	retry.text = "再说一次"
	retry.focus_mode = Control.FOCUS_NONE
	retry.custom_minimum_size = Vector2(96, 30)
	retry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	retry.add_theme_font_size_override("font_size", 11)
	retry.add_theme_stylebox_override("normal", _small_button_style(Color(0.62, 0.49, 0.32, 0.14)))
	retry.add_theme_stylebox_override("hover", _small_button_style(Color(0.62, 0.49, 0.32, 0.28)))
	retry.add_theme_stylebox_override("pressed", _small_button_style(Color(0.62, 0.49, 0.32, 0.36)))
	retry.add_theme_stylebox_override("focus", _small_button_style(Color(0, 0, 0, 0)))
	retry.pressed.connect(_retry_last)
	box.add_child(retry)
	_retry_block = box
	_scroll_to_bottom()


func _retry_last() -> void:
	if _pending:
		return
	if _history.is_empty() or String(_history[-1].get("role", "")) != "user":
		return
	_clear_retry()
	_dispatch()


func _clear_retry() -> void:
	if _retry_block != null and is_instance_valid(_retry_block):
		_retry_block.queue_free()
	_retry_block = null


func _small_button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.62, 0.49, 0.32, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
