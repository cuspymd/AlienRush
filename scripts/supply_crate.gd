class_name SupplyCrate
extends Node3D
## 보급 상자 = 샐러드 박스 (기획서 2.4). 정해진 횟수만큼 맞히면 열린다.
## 동시에 몇 개만 존재하므로 적과 달리 노드로 만든다. 이동은 main.gd가 담당한다.

const FLASH_TIME := 0.06
const BASE_COLOR := Color(0.3, 0.75, 0.3)

var id := 0
var hits_left := 12
var half_width := 0.6
var half_depth := 0.45

var _flash := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _label: Label3D


func setup(hits: int, crate_id: int) -> void:
	hits_left = hits
	id = crate_id


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = BASE_COLOR
	_mat.emission_enabled = true
	_mat.emission = Color(0.05, 0.25, 0.05)
	var box := BoxMesh.new()
	box.size = Vector3(half_width * 2.0, 0.9, half_depth * 2.0)
	box.material = _mat
	_mesh = MeshInstance3D.new()
	_mesh.mesh = box
	_mesh.position.y = 0.45
	add_child(_mesh)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 1.5
	_label.font_size = 72
	_label.outline_size = 16
	_label.pixel_size = 0.012
	add_child(_label)
	_update_label()


## 한 발 맞힌다. 열렸으면 true
func hit() -> bool:
	hits_left -= 1
	_flash = FLASH_TIME
	_update_label()
	return hits_left <= 0


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	var flashing := _flash > 0.0
	_mat.albedo_color = Color.WHITE if flashing else BASE_COLOR
	_mesh.scale = Vector3.ONE * (1.12 if flashing else 1.0)


func _update_label() -> void:
	_label.text = "SALAD %d" % maxi(hits_left, 0)
