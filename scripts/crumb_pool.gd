class_name CrumbPool
extends Node3D
## 피자의 HP가 절반 아래로 떨어질 때 한 번 흩어지는 부스러기 (기획서 5장). 노드를 만들지 않고 배열과 MultiMesh 하나로 처리한다.
## 비스듬히 떨어지고, 플레이어에게 닿으면 칼로리가 조금 오른다. 피하면 그냥 사라진다.
## 피해 계산은 main.gd가 한다.

const CAPACITY := 256
## 3D 변환 12 + 색상 4
const STRIDE := 16
const SIZE := 0.26
const RADIUS := 0.14

var count := 0
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var vxs := PackedFloat32Array()
var vzs := PackedFloat32Array()

var _mm: MultiMesh
var _buffer := PackedFloat32Array()


func _ready() -> void:
	for arr: PackedFloat32Array in [xs, zs, vxs, vzs]:
		arr.resize(CAPACITY)
	_buffer.resize(CAPACITY * STRIDE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.1)
	mat.emission_energy_multiplier = 0.6
	var box := BoxMesh.new()
	box.size = Vector3.ONE * SIZE
	box.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = box
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func clear() -> void:
	count = 0


func spawn(x: float, z: float, vx: float, vz: float) -> void:
	if count >= CAPACITY:
		return
	xs[count] = x
	zs[count] = z
	vxs[count] = vx
	vzs[count] = vz
	count += 1


func remove_at(i: int) -> void:
	count -= 1
	xs[i] = xs[count]
	zs[i] = zs[count]
	vxs[i] = vxs[count]
	vzs[i] = vzs[count]


## 떨어뜨리고, 플레이어 몸(px, pz, 반지름 reach)에 닿아 먹은 부스러기 수를 돌려준다.
## 필드 옆이나 방어선 아래로 나간 부스러기는 피해 없이 사라진다.
func advance(delta: float, px: float, pz: float, reach: float, half_width: float, max_z: float) -> int:
	var eaten := 0
	var r2 := (reach + RADIUS) * (reach + RADIUS)
	for i in range(count - 1, -1, -1):
		xs[i] += vxs[i] * delta
		zs[i] += vzs[i] * delta
		var dx := xs[i] - px
		var dz := zs[i] - pz
		if dx * dx + dz * dz < r2:
			eaten += 1
			remove_at(i)
		elif zs[i] > max_z or absf(xs[i]) > half_width:
			remove_at(i)
	return eaten


func render(time: float) -> void:
	for i in count:
		var o := i * STRIDE
		var a := time * 9.0 + float(i)
		var c := cos(a)
		var s := sin(a)
		_buffer[o] = c
		_buffer[o + 1] = 0.0
		_buffer[o + 2] = s
		_buffer[o + 3] = xs[i]
		_buffer[o + 4] = 0.0
		_buffer[o + 5] = 1.0
		_buffer[o + 6] = 0.0
		_buffer[o + 7] = 0.35
		_buffer[o + 8] = -s
		_buffer[o + 9] = 0.0
		_buffer[o + 10] = c
		_buffer[o + 11] = zs[i]
		_buffer[o + 12] = 1.0
		_buffer[o + 13] = 0.72
		_buffer[o + 14] = 0.25
		_buffer[o + 15] = 1.0
	_mm.buffer = _buffer
	_mm.visible_instance_count = count
