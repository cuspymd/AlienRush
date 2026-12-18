class_name KcalGauge
extends Control
## 칼로리 게이지 (기획서 2.2). 먹은 양(base_hp - hp)이 왼쪽부터 차오르는 막대.
## 비율에 따라 초록 → 노랑 → 빨강으로 바뀌고, 피해를 받으면 번쩍이며 튄다.
## 방금 먹은 몫은 흰 잔상으로 잠깐 남았다가 채움 색으로 덮인다.

const GREEN := Color(0.35, 0.82, 0.4)
const YELLOW := Color(1.0, 0.8, 0.2)
const RED := Color(1.0, 0.27, 0.25)
const BG := Color(0.05, 0.06, 0.1, 0.85)
const BORDER := Color(1.0, 1.0, 1.0, 0.85)
const BUMP_TIME := 0.3
## 이 비율 이상이면 위험 상태로 깜빡인다
const DANGER_RATIO := 0.75

var eaten := 0
var max_value := 20

## 채움은 빠르게, 흰 잔상은 늦게 목표 비율을 따라간다
var _fill := 0.0
var _ghost := 0.0
var _bump := 0.0
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(value: int, maximum: int, instant := false) -> void:
	eaten = value
	max_value = maxi(maximum, 1)
	if instant:
		_fill = ratio()
		_ghost = _fill


func ratio() -> float:
	return clampf(float(eaten) / float(max_value), 0.0, 1.0)


## 피해를 받았을 때 호출
func bump() -> void:
	_bump = BUMP_TIME


func _process(delta: float) -> void:
	_time += delta
	var target := ratio()
	# 회복(운동)하면 잔상 없이 바로 줄어든다
	_fill = move_toward(_fill, target, delta * 2.5)
	_ghost = target if target < _ghost else move_toward(_ghost, target, delta * 0.6)
	if _ghost < _fill:
		_ghost = _fill
	_bump = maxf(_bump - delta, 0.0)
	queue_redraw()


func fill_color(r: float) -> Color:
	if r < 0.5:
		return GREEN.lerp(YELLOW, r / 0.5)
	return YELLOW.lerp(RED, (r - 0.5) / 0.5)


func _draw() -> void:
	var k := _bump / BUMP_TIME
	# 튀는 연출: 세로로 살짝 커졌다가 돌아온다
	var grow := k * 6.0
	var rect := Rect2(Vector2(0.0, -grow), Vector2(size.x, size.y + grow * 2.0))
	draw_rect(rect, BG)
	var inner := rect.grow(-4.0)
	var target := ratio()
	if _ghost > _fill:
		var ghost_rect := Rect2(inner.position + Vector2(inner.size.x * _fill, 0.0),
				Vector2(inner.size.x * (_ghost - _fill), inner.size.y))
		draw_rect(ghost_rect, Color(1.0, 1.0, 1.0, 0.8))
	var col := fill_color(target)
	if target >= DANGER_RATIO:
		col = col.lerp(Color.WHITE, (sin(_time * 12.0) * 0.5 + 0.5) * 0.35)
	col = col.lerp(Color.WHITE, k * 0.7)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * _fill, inner.size.y)), col)
	# 4칸마다 눈금
	var step := 4
	for i in range(step, max_value, step):
		var x := inner.position.x + inner.size.x * float(i) / float(max_value)
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0.0, 0.0, 0.0, 0.35), 2.0)
	draw_rect(rect, BORDER.lerp(RED, k), false, 3.0)

	var font := get_theme_default_font()
	var fsize := 24
	var text := "KCAL  %d / %d" % [eaten, max_value]
	if target >= 1.0:
		text = "TOO FULL!"
	elif target >= DANGER_RATIO:
		text = "KCAL  %d / %d   DANGER!" % [eaten, max_value]
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	if text_size.x > size.x - 16.0:
		# 좁을 때(튜닝 패널이 열려 있을 때)는 숫자만 보인다
		text = "%d / %d" % [eaten, max_value]
		text_size = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var pos := Vector2((size.x - text_size.x) * 0.5, (size.y + font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 6, Color.BLACK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
