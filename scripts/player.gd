class_name Player
extends Node3D
## 화면 하단에서 좌우로만 움직인다. 키보드(A/D, 방향키) 또는 마우스/터치 드래그.

var tuning: GameTuning
var camera: Camera3D
## 테스트용 자동 이동 (명령줄 --autopilot)
var autopilot := false
## autopilot일 때 우선 따라갈 X좌표 (보급 상자 등). null이면 좌우 왕복.
var autopilot_target: Variant = null
## 포인터가 UI(디버그 패널 등) 위에 있으면 마우스 이동을 무시한다
var pointer_blocked := false
## 텍스트 입력칸에 포커스가 있으면 키보드 이동을 무시한다
var keyboard_blocked := false

var _time := 0.0


func setup(game_tuning: GameTuning, cam: Camera3D) -> void:
	tuning = game_tuning
	camera = cam
	position = Vector3(0.0, 0.0, tuning.player_z)


func update_move(delta: float) -> void:
	_time += delta
	var half := tuning.field_width * 0.5 - 0.4
	var step := tuning.move_speed * delta
	if autopilot:
		var goal: float = autopilot_target if autopilot_target != null else sin(_time * 0.8) * half
		position.x = move_toward(position.x, goal, step)
	else:
		var dir := 0.0 if keyboard_blocked else Input.get_axis("move_left", "move_right")
		if dir != 0.0:
			position.x += dir * step
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not pointer_blocked:
			var target: Variant = _pointer_ground_x()
			if target != null:
				position.x = move_toward(position.x, target, step)
	position.x = clampf(position.x, -half, half)


## 마우스(터치) 위치를 지면(y=0)에 투영한 X좌표
func _pointer_ground_x() -> Variant:
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return null
	return (hit as Vector3).x
