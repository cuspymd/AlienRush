class_name BombWave
extends Node3D
## 폭탄(소다 폭탄)의 충격파. 플레이어 앞에서 필드 위쪽으로 빠르게 훑고 지나간다 (기획서 2.4).
## 표시와 앞머리 위치만 맡고, 피해는 main.gd가 준다.

var active := false
## 충격파 앞머리의 Z좌표. 이보다 아래(플레이어 쪽)는 이미 휩쓸린 곳이다
var front_z := 0.0

var _mesh: MeshInstance3D


func setup(field_width: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.95, 1.0, 0.6)
	var box := BoxMesh.new()
	box.size = Vector3(field_width, 1.4, 1.6)
	box.material = mat
	_mesh = MeshInstance3D.new()
	_mesh.mesh = box
	_mesh.position.y = 0.7
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	stop()


func start(z: float) -> void:
	active = true
	front_z = z
	position.z = z
	visible = true


func stop() -> void:
	active = false
	visible = false


func advance(distance: float) -> void:
	front_z -= distance
	position.z = front_z
