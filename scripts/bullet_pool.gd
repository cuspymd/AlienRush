class_name BulletPool
extends Node3D
## 데이터 지향 탄환 풀. 배열로 관리하고 MultiMesh로 그린다.
## 탄환 뒤에는 끝이 가늘어지는 궤적을 두 번째 MultiMesh로 그린다. 탄환이 노드가 아니라서
## Trail3D 같은 노드 기반 궤적 대신, 날아간 거리만큼 늘어나는 원뿔 하나로 표현한다.

const CAPACITY := 2000
## 3D 변환 12
const STRIDE := 12
## 궤적 최대 길이 (m)
const TRAIL_LENGTH := 2.2
## 궤적 시작 굵기 (반지름, m)
const TRAIL_RADIUS := 0.13

var count := 0
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
## 이번 프레임 이동 전 위치. 빠른 탄의 터널링을 막기 위해 선분으로 판정한다.
var prev_zs := PackedFloat32Array()
var pierce := PackedInt32Array()
var last_hit := PackedInt32Array()
## 발사 위치. 궤적이 총구 뒤로 뻗지 않게 길이를 제한한다.
var start_zs := PackedFloat32Array()

var _mm: MultiMesh
var _buffer := PackedFloat32Array()
var _trail_mm: MultiMesh
var _trail_buffer := PackedFloat32Array()


func _ready() -> void:
	xs.resize(CAPACITY)
	zs.resize(CAPACITY)
	prev_zs.resize(CAPACITY)
	pierce.resize(CAPACITY)
	last_hit.resize(CAPACITY)
	start_zs.resize(CAPACITY)
	_buffer.resize(CAPACITY * STRIDE)
	_trail_buffer.resize(CAPACITY * STRIDE)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.3)
	mat.emission_energy_multiplier = 2.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.14, 0.14, 0.6)
	mesh.material = mat

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = mesh
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Render_bullets"
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

	# 궤적: 높이 1m 원뿔(앞쪽이 굵고 뒤쪽이 뾰족). 가산 합성으로 빛나 보이게 한다.
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail_mat.albedo_color = Color(1.0, 0.72, 0.28, 0.75)
	trail_mat.no_depth_test = false
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = TRAIL_RADIUS
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	cone.material = trail_mat
	_trail_mm = MultiMesh.new()
	_trail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_trail_mm.mesh = cone
	_trail_mm.instance_count = CAPACITY
	_trail_mm.visible_instance_count = 0
	var tmi := MultiMeshInstance3D.new()
	tmi.name = "Render_trails"
	tmi.multimesh = _trail_mm
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tmi)


func clear() -> void:
	count = 0


func spawn(x: float, z: float, pierce_count: int) -> void:
	if count >= CAPACITY:
		return
	xs[count] = x
	zs[count] = z
	prev_zs[count] = z
	start_zs[count] = z
	pierce[count] = pierce_count
	last_hit[count] = 0
	count += 1


func consume_pierce(b: int, enemy_id: int) -> void:
	pierce[b] -= 1
	last_hit[b] = enemy_id


func remove_at(b: int) -> void:
	var last := count - 1
	if b != last:
		xs[b] = xs[last]
		zs[b] = zs[last]
		prev_zs[b] = prev_zs[last]
		start_zs[b] = start_zs[last]
		pierce[b] = pierce[last]
		last_hit[b] = last_hit[last]
	count -= 1


func advance(delta: float, speed: float, despawn_z: float) -> void:
	var b := count - 1
	while b >= 0:
		prev_zs[b] = zs[b]
		zs[b] -= speed * delta
		if zs[b] < despawn_z:
			remove_at(b)
		b -= 1


func render() -> void:
	for b in count:
		var o := b * STRIDE
		_buffer[o] = 1.0
		_buffer[o + 1] = 0.0
		_buffer[o + 2] = 0.0
		_buffer[o + 3] = xs[b]
		_buffer[o + 4] = 0.0
		_buffer[o + 5] = 1.0
		_buffer[o + 6] = 0.0
		_buffer[o + 7] = 0.5
		_buffer[o + 8] = 0.0
		_buffer[o + 9] = 0.0
		_buffer[o + 10] = 1.0
		_buffer[o + 11] = zs[b]
	_mm.buffer = _buffer
	_mm.visible_instance_count = count

	# 원뿔의 Y축(높이)을 +Z(뒤쪽)로 눕혀 길이만큼 늘린다. 굵은 바닥면이 탄환 쪽(-Z)에 온다.
	# 행 우선 3x4: 기저 열 X=(1,0,0), Y=(0,0,len), Z=(0,-1,0)
	for b in count:
		var length := minf(start_zs[b] - zs[b], TRAIL_LENGTH)
		var o := b * STRIDE
		_trail_buffer[o] = 1.0
		_trail_buffer[o + 1] = 0.0
		_trail_buffer[o + 2] = 0.0
		_trail_buffer[o + 3] = xs[b]
		_trail_buffer[o + 4] = 0.0
		_trail_buffer[o + 5] = 0.0
		_trail_buffer[o + 6] = -1.0
		_trail_buffer[o + 7] = 0.5
		_trail_buffer[o + 8] = 0.0
		_trail_buffer[o + 9] = maxf(length, 0.01)
		_trail_buffer[o + 10] = 0.0
		_trail_buffer[o + 11] = zs[b] + length * 0.5
	_trail_mm.buffer = _trail_buffer
	_trail_mm.visible_instance_count = count
