class_name GameTuning
extends Resource
## 플레이 테스트용 튜닝값 모음. 기획서 v0.2의 2.1~2.4 시작값을 따른다.
## 이후 디버그 튜닝 패널에서 실행 중에 바꿀 수 있게 한 곳에 모아 둔다.

@export_group("Field")
@export var field_width := 10.0
@export var spawn_z := -30.0
@export var defense_z := 1.0
@export var player_z := 0.0

@export_group("Player")
## 필드 끝에서 끝까지 약 1.2초 (10m / 1.2s)
@export var move_speed := 8.3
@export var base_hp := 20
@export var contact_damage := 2
@export var contact_stun := 0.8
@export var contact_radius := 0.45
## 추적형 적의 좌우 이동 속도 = move_speed * 이 비율
@export var tracking_lateral_ratio := 0.4

@export_group("Weapon (pistol)")
@export var fire_rate := 6.0
@export var bullet_speed := 30.0
## 판정 폭 약 0.6m
@export var bullet_radius := 0.3
@export var bullet_damage := 1.0
@export var bullet_pierce := 0
@export var muzzle_offset_z := -0.6

@export_group("Waves")
@export var wave_sizes := PackedInt32Array([60, 100, 150])
@export var spawn_interval := 0.45
@export var cluster_min := 2
@export var cluster_max := 6
@export var tracking_ratio := 0.08
@export var shield_ratio := 0.05
@export var wave_break := 3.0

@export_group("Supply crate (2.4)")
## 스테이지 전체 동안 나오는 상자 수. 스폰된 적 수 기준으로 고르게 배치한다.
@export var crates_per_stage := 4
## 권총(초당 6발) 기준 약 2초 집중 사격
@export var crate_hits := 12
@export var crate_speed := 1.2
@export var crate_heal := 5

@export_group("Temporary upgrades")
@export var upgrade_fire_rate_mult := 1.25
@export var multishot_spacing := 0.5
