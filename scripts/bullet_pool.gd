class_name BulletPool
extends Node3D
## 데이터 지향 탄환 풀. 배열로 관리하고 MultiMesh 하나로 그린다.

const CAPACITY := 2000
## 3D 변환 12
const STRIDE := 12

var count := 0
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
## 이번 프레임 이동 전 위치. 빠른 탄의 터널링을 막기 위해 선분으로 판정한다.
var prev_zs := PackedFloat32Array()
var pierce := PackedInt32Array()
var last_hit := PackedInt32Array()

var _mm: MultiMesh
var _buffer := PackedFloat32Array()


func _ready() -> void:
	xs.resize(CAPACITY)
	zs.resize(CAPACITY)
	prev_zs.resize(CAPACITY)
	pierce.resize(CAPACITY)
	last_hit.resize(CAPACITY)
	_buffer.resize(CAPACITY * STRIDE)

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


func clear() -> void:
	count = 0


func spawn(x: float, z: float, pierce_count: int) -> void:
	if count >= CAPACITY:
		return
	xs[count] = x
	zs[count] = z
	prev_zs[count] = z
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
