class_name Pickup
extends Node3D
## 떨어지는 아이템. 플레이어가 닿으면 먹는다. 동시에 몇 개만 있으므로 노드로 만든다.
## 이동과 획득 판정은 main.gd가 담당한다.
##   WEAPON  무기 아이템. 일정 시간마다 빨강 → 파랑 → 초록으로 색이 바뀌고, 먹는 순간의 계열이 된다.
##   POWER   P 아이템. 무기 레벨 +1.
##   WATER   물병. 칼로리 게이지를 낮춘다.

enum { WEAPON, POWER, WATER }

const POWER_COLOR := Color(1.0, 0.85, 0.2)
const WATER_COLOR := Color(0.85, 0.97, 1.0)

var kind := WEAPON
## 무기 아이템이 지금 보여 주는 계열 (Weapons.SPREAD 등)
var weapon := 0
var vx := 0.0
var half_size := 0.45

var _cycle_time := 1.0
var _cycle_t := 0.0
var _spin := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _label: Label3D


func setup(item_kind: int, cycle_time: float, start_weapon := 0) -> void:
	kind = item_kind
	_cycle_time = maxf(cycle_time, 0.05)
	weapon = start_weapon
	_mat = StandardMaterial3D.new()
	_mat.emission_enabled = true
	_mat.emission_energy_multiplier = 0.8
	_mat.roughness = 0.4
	_mesh = MeshInstance3D.new()
	match kind:
		WATER:
			var bottle := CylinderMesh.new()
			bottle.top_radius = 0.22
			bottle.bottom_radius = 0.26
			bottle.height = 0.75
			_mesh.mesh = bottle
		_:
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 0.7, 0.7)
			_mesh.mesh = box
	_mesh.material_override = _mat
	_mesh.position.y = 0.6
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 52
	_label.outline_size = 14
	_label.pixel_size = 0.01
	_label.render_priority = 5
	_label.position.y = 1.35
	add_child(_label)
	_refresh()


func color() -> Color:
	match kind:
		POWER:
			return POWER_COLOR
		WATER:
			return WATER_COLOR
	return Weapons.COLOR[weapon]


func update(delta: float) -> void:
	_spin += delta * 3.0
	_mesh.rotation = Vector3(0.4, _spin, 0.0) if kind != WATER else Vector3(0.0, _spin, 0.0)
	_mesh.position.y = 0.6 + sin(_spin * 2.0) * 0.12
	if kind == WEAPON:
		_cycle_t += delta
		if _cycle_t >= _cycle_time:
			_cycle_t -= _cycle_time
			weapon = (weapon + 1) % Weapons.COUNT
			_refresh()


func _refresh() -> void:
	var c := color()
	_mat.albedo_color = c
	_mat.emission = c
	_label.modulate = c.lerp(Color.WHITE, 0.3)
	match kind:
		POWER:
			_label.text = "P"
		WATER:
			_label.text = "WATER"
		_:
			_label.text = Weapons.NAMES[weapon]
