class_name BlastEffect
extends Node3D
## 피자가 터질 때의 연출. 폭발 반경까지 빠르게 부풀며 옅어지고 스스로 사라진다.
## 피해는 main.gd가 준다 (적만 맞고 플레이어는 맞지 않는다).

const LIFE := 0.28

var radius := 2.2

var _time := 0.0
var _mat: StandardMaterial3D
var _mesh: MeshInstance3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(1.0, 0.65, 0.2, 0.7)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	# 바닥에 납작하게 퍼진다
	ball.height = 0.8
	ball.radial_segments = 20
	ball.rings = 6
	ball.material = _mat
	_mesh = MeshInstance3D.new()
	_mesh.mesh = ball
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.scale = Vector3.ONE * radius * 0.3
	add_child(_mesh)


func _process(delta: float) -> void:
	_time += delta
	var k := minf(_time / LIFE, 1.0)
	_mesh.scale = Vector3.ONE * radius * lerpf(0.3, 1.0, sqrt(k))
	_mat.albedo_color.a = 0.7 * (1.0 - k)
	if k >= 1.0:
		queue_free()
