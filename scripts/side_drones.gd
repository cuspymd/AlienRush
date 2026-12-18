class_name SideDrones
extends Node3D
## 보조 무기 HOMING의 보조 기체. 플레이어 양옆에 하나씩 붙어 따라다니며 당근 미사일을 쏜다 (기획서 4장).
## 표시와 위치만 맡고, 발사는 main.gd가 각 기체의 위치에서 한다.

## 플레이어 기준 자리 (x, z). 오른쪽, 왼쪽, 바깥 오른쪽, 바깥 왼쪽 순으로 채운다
const SLOTS := [Vector2(0.95, 0.0), Vector2(-0.95, 0.0), Vector2(1.65, 0.35), Vector2(-1.65, 0.35)]
## 따라오는 빠르기. 바깥 기체일수록 조금 늦게 따라온다
const FOLLOW := [16.0, 16.0, 11.0, 11.0]

var count := 0

var _drones: Array[Node3D] = []
var _time := 0.0


func _ready() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(1.0, 0.55, 0.15)
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.35, 0.15, 0.0)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Weapons.HOMING_COLOR
	leaf_mat.emission_enabled = true
	leaf_mat.emission = Weapons.HOMING_COLOR * 0.4
	# 당근: 앞(위쪽 화면)이 뾰족한 몸통과 뒤의 초록 잎
	var body := CylinderMesh.new()
	body.top_radius = 0.03
	body.bottom_radius = 0.2
	body.height = 0.7
	body.radial_segments = 10
	body.material = body_mat
	var leaf := SphereMesh.new()
	leaf.radius = 0.17
	leaf.height = 0.34
	leaf.radial_segments = 8
	leaf.rings = 4
	leaf.material = leaf_mat
	for i in SLOTS.size():
		var drone := Node3D.new()
		var b := MeshInstance3D.new()
		b.mesh = body
		b.rotation.x = -PI * 0.5
		drone.add_child(b)
		var l := MeshInstance3D.new()
		l.mesh = leaf
		l.position.z = 0.4
		drone.add_child(l)
		drone.visible = false
		add_child(drone)
		_drones.append(drone)


## 기체 수를 맞춘다. 새로 생긴 기체는 제자리에서 바로 나타난다. half는 좌우로 넘지 않는 한계
func set_count(n: int, px: float, pz: float, half: float) -> void:
	for i in range(count, n):
		_drones[i].position = _goal(i, px, pz, half)
	count = n
	for i in _drones.size():
		_drones[i].visible = i < n


func follow(delta: float, px: float, pz: float, half: float) -> void:
	_time += delta
	for i in count:
		var goal := _goal(i, px, pz, half)
		_drones[i].position = _drones[i].position.lerp(goal, 1.0 - exp(-FOLLOW[i] * delta))
		_drones[i].position.y = goal.y


func drone_position(i: int) -> Vector3:
	return _drones[i].position


func _goal(i: int, px: float, pz: float, half: float) -> Vector3:
	var slot: Vector2 = SLOTS[i]
	return Vector3(clampf(px + slot.x, -half, half), 0.5 + sin(_time * 5.0 + float(i) * 1.6) * 0.08, pz + slot.y)
