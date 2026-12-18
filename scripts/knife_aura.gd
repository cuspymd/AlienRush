class_name KnifeAura
extends Node3D
## 칼질 오라 표시 (보조 무기, weapons.gd). 플레이어 노드의 자식으로 붙는다.
## 음식은 앞에서만 오므로 플레이어 앞쪽 반원(180도)만 쓴다:
## 범위를 보여 주는 옅은 바닥 반원, 레벨 수만큼 반원 위를 좌우로 오가는 칼, 벨 때 퍼지는 섬광 반원.
## 피해 판정은 main.gd가 한다.

const PULSE_TIME := 0.22

var radius := 1.6
var level := 0

var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _flash: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _knives: Array[MeshInstance3D] = []
var _spin := 0.0
var _pulse := 0.0


func _ready() -> void:
	_ring_mat = _make_mat(Color(0.85, 0.9, 1.0, 0.18))
	_ring = _make_ring(_ring_mat)
	_flash_mat = _make_mat(Color(1.0, 1.0, 1.0, 0.0))
	_flash = _make_ring(_flash_mat)
	var knife_mat := StandardMaterial3D.new()
	knife_mat.albedo_color = Weapons.KNIFE_COLOR
	knife_mat.emission_enabled = true
	knife_mat.emission = Weapons.KNIFE_COLOR
	knife_mat.emission_energy_multiplier = 0.6
	knife_mat.metallic = 0.6
	var blade := BoxMesh.new()
	blade.size = Vector3(0.08, 0.06, 0.55)
	blade.material = knife_mat
	for i in Weapons.KNIFE_MAX:
		var k := MeshInstance3D.new()
		k.mesh = blade
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(k)
		_knives.append(k)
	set_level(0, radius)


func _make_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.no_depth_test = true
	return m


## 반지름 1m 얇은 바닥 반원 (앞쪽 -z). 양 끝은 반지름 방향 선으로 닫는다. scale로 크기를 맞춘다
func _make_ring(mat: StandardMaterial3D) -> MeshInstance3D:
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var verts := PackedVector3Array()
	var inner := 0.93
	var segments := 32
	for i in segments:
		var a0 := PI + PI * float(i) / segments
		var a1 := PI + PI * float(i + 1) / segments
		_quad(verts, Vector3(cos(a0) * inner, 0, sin(a0) * inner), Vector3(cos(a0), 0, sin(a0)),
				Vector3(cos(a1), 0, sin(a1)), Vector3(cos(a1) * inner, 0, sin(a1) * inner))
	# 양 끝 반지름 선 (플레이어 몸 쪽은 비운다)
	var w := 0.035
	for side in [-1.0, 1.0]:
		_quad(verts, Vector3(side * 0.35, 0, -w), Vector3(side * 1.0, 0, -w),
				Vector3(side * 1.0, 0, w), Vector3(side * 0.35, 0, w))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var arc := ArrayMesh.new()
	arc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arc.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = arc
	mi.position.y = 0.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _quad(verts: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	verts.append_array([a, b, c, a, c, d])


func set_level(new_level: int, new_radius: float) -> void:
	level = new_level
	radius = new_radius
	visible = level > 0
	_ring.scale = Vector3(radius, 1.0, radius)
	for i in _knives.size():
		_knives[i].visible = i < level


## 벨 때 호출: 고리가 번쩍이며 바깥으로 퍼진다
func pulse() -> void:
	_pulse = PULSE_TIME


func _process(delta: float) -> void:
	if level <= 0:
		return
	_spin += delta * 3.5
	# 칼은 앞쪽 반원에 고르게 놓이고, 다 같이 좌우로 흔들며 벤다 (반원 밖으로는 나가지 않는다)
	var slot := PI / float(level)
	var sway := sin(_spin) * slot * 0.45
	for i in level:
		var a := PI + slot * (float(i) + 0.5) + sway
		var k := _knives[i]
		k.position = Vector3(cos(a) * radius * 0.85, 0.45, sin(a) * radius * 0.85)
		k.rotation.y = -a
	_pulse = maxf(_pulse - delta, 0.0)
	var t := 1.0 - _pulse / PULSE_TIME
	var s := radius * (0.6 + 0.45 * t)
	_flash.scale = Vector3(s, 1.0, s)
	_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.9 * (_pulse / PULSE_TIME))
