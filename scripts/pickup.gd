class_name Pickup
extends Node3D
## 떨어지는 아이템. 플레이어가 닿으면 먹는다. 동시에 몇 개만 있으므로 노드로 만든다.
## 이동과 획득 판정은 main.gd가 담당한다.
##   WEAPON  무기 아이템. 색(계열)이 고정되어 있다. 상자에서 빨강과 파랑이 함께 떨어지고
##           하나를 먹으면 나머지는 사라진다(group). 좌우 이동만으로 계열을 고를 수 있게 하기 위해서다.
##   POWER   P 아이템. P 칸을 하나 채운다. 다 차면 무기 레벨 +1, 최고 레벨이면 RUSH.
##   WATER   물병. 칼로리 게이지를 낮춘다.
##   KNIFE   칼. 보조 무기 칼질 오라 레벨 +1. 보조 무기는 교체가 아니라 더해지므로 칼과 당근을 둘 다 먹을 수 있다.
##   HOMING  당근. 보조 무기 유도탄 레벨 +1.
##   BOMB    폭탄 하나. 원할 때 터뜨려 필드의 적을 쓸어버린다.

enum { WEAPON, POWER, WATER, KNIFE, HOMING, BOMB }

const POWER_COLOR := Color(1.0, 0.85, 0.2)
const BOMB_COLOR := Color(1.0, 0.5, 0.1)
const WATER_COLOR := Color(0.85, 0.97, 1.0)

var kind := WEAPON
## 무기 아이템이 지금 보여 주는 계열 (Weapons.SPREAD 등)
var weapon := 0
var vx := 0.0
var half_size := 0.45
## 같이 떨어진 선택지 묶음 ID (0이면 단독). 하나를 먹으면 같은 묶음은 사라진다
var group := 0

var _spin := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _label: Label3D


func setup(item_kind: int, weapon_kind := 0) -> void:
	kind = item_kind
	weapon = weapon_kind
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
		BOMB:
			var ball := SphereMesh.new()
			ball.radius = 0.42
			ball.height = 0.84
			_mesh.mesh = ball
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
	_label.font_size = 40 if kind == WEAPON else 52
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
		KNIFE:
			return Weapons.KNIFE_COLOR
		HOMING:
			return Weapons.HOMING_COLOR
		BOMB:
			return BOMB_COLOR
	return Weapons.COLOR[weapon]


func update(delta: float) -> void:
	_spin += delta * 3.0
	_mesh.rotation = Vector3(0.4, _spin, 0.0) if kind != WATER else Vector3(0.0, _spin, 0.0)
	_mesh.position.y = 0.6 + sin(_spin * 2.0) * 0.12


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
		KNIFE:
			_label.text = "+KNIFE"
		HOMING:
			_label.text = "+HOMING"
		BOMB:
			_label.text = "BOMB"
			# 검은 공에 주황 글씨
			_mat.albedo_color = Color(0.08, 0.08, 0.1)
			_mat.emission_enabled = false
		_:
			_label.text = Weapons.NAMES[weapon]
