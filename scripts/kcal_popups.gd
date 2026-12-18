class_name KcalPopups
extends Node3D
## 떠오르며 사라지는 숫자 (기획서 3장 "터지며 칼로리 숫자가 흩어지는 처치 연출").
## Label3D를 미리 만들어 돌려쓴다. 풀이 가득 차면 가장 오래된 것을 덮어쓴다.

const CAPACITY := 64
const LIFE := 0.75

var active := 0

var _labels: Array[Label3D] = []
var _t := PackedFloat32Array()
var _vx := PackedFloat32Array()
var _base_scale := PackedFloat32Array()
var _next := 0


func _ready() -> void:
	_t.resize(CAPACITY)
	_vx.resize(CAPACITY)
	_base_scale.resize(CAPACITY)
	for i in CAPACITY:
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.shaded = false
		label.double_sided = true
		label.render_priority = 10
		label.outline_render_priority = 9
		label.font_size = 64
		label.outline_size = 14
		label.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
		label.pixel_size = 0.01
		label.visible = false
		add_child(label)
		_labels.append(label)
		_t[i] = 0.0


func clear() -> void:
	for i in CAPACITY:
		_t[i] = 0.0
		_labels[i].visible = false
	active = 0


## size는 글자 크기 배율 (1.0 = 보통)
func spawn(x: float, z: float, text: String, color: Color, size := 1.0) -> void:
	var i := _next
	_next = (_next + 1) % CAPACITY
	var label := _labels[i]
	label.text = text
	label.modulate = color
	label.position = Vector3(x, 0.9, z)
	label.visible = true
	_t[i] = LIFE
	_vx[i] = randf_range(-0.8, 0.8)
	_base_scale[i] = size


func update(delta: float) -> void:
	active = 0
	for i in CAPACITY:
		if _t[i] <= 0.0:
			continue
		_t[i] -= delta
		var label := _labels[i]
		if _t[i] <= 0.0:
			label.visible = false
			continue
		active += 1
		var k := 1.0 - _t[i] / LIFE
		# 처음에 톡 튀어 커졌다가 줄며 위로 떠오른다
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - k * 6.0)
		var s := _base_scale[i] * pop * (1.0 - k * 0.3)
		label.scale = Vector3(s, s, s)
		label.position.y += (2.4 - k * 1.8) * delta
		label.position.x += _vx[i] * delta
		var c := label.modulate
		c.a = clampf(1.6 - k * 1.6, 0.0, 1.0)
		label.modulate = c
		var oc := label.outline_modulate
		oc.a = c.a * 0.9
		label.outline_modulate = oc
