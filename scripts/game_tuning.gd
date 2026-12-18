class_name GameTuning
extends Resource
## 플레이 테스트용 튜닝값 모음. 기획서 v0.3의 2.1~2.5 시작값을 따른다.
## @export_range가 붙은 값은 디버그 튜닝 패널(F1)에 슬라이더로 자동 등록된다.
## 범위 지정이 없는 값(필드 규격 등)은 패널에서 읽기 전용으로 표시된다.

@export_group("Field")
@export var field_width := 10.0
@export var spawn_z := -30.0
@export var defense_z := 1.0
@export var player_z := 0.0

@export_group("Player")
## 효과음 크기 (0이면 끔). 게임 중에는 M 키로 켜고 끈다
@export_range(0.0, 1.0, 0.05) var sfx_volume := 0.8
## 필드 끝에서 끝까지 약 1.2초 (10m / 1.2s)
@export_range(2.0, 20.0, 0.1) var move_speed := 8.3
## 재시작 시 적용
@export_range(1, 100, 1) var base_hp := 20
@export_range(0, 10, 1) var contact_damage := 2
@export_range(0.0, 3.0, 0.05) var contact_stun := 0.8
@export_range(0.1, 2.0, 0.05) var contact_radius := 0.45
## 도넛이 좌우로 움직이는 속도 (m/s). 도넛마다 ±30% 다르고 벽에 닿으면 튕긴다
@export_range(0.0, 10.0, 0.25) var donut_bounce_speed := 4.0

@export_group("Weapon (fork)")
## 빨강 SPREAD 계열. 레벨별 탄 수 1/2/3/3/4 (weapons.gd)
@export_range(1.0, 30.0, 0.5) var fire_rate := 5.0
@export_range(5.0, 80.0, 1.0) var bullet_speed := 30.0
## 판정 폭 약 0.6m
@export_range(0.05, 1.5, 0.05) var bullet_radius := 0.3
@export_range(0.5, 10.0, 0.5) var bullet_damage := 1.0
@export_range(0, 10, 1) var bullet_pierce := 0
## 부채꼴 탄 사이 각도
@export_range(1.0, 30.0, 0.5) var spread_deg := 5.0
@export var muzzle_offset_z := -0.6

@export_group("Weapon (laser)")
## 파랑 LASER 계열. 줄 수 1/1/1/2/2, 관통 1/1/2/2/3 (weapons.gd), 피해는 레벨마다 +15%
@export_range(1.0, 30.0, 0.5) var laser_fire_rate := 7.0
@export_range(10.0, 120.0, 1.0) var laser_speed := 45.0
@export_range(0.05, 1.5, 0.05) var laser_radius := 0.18
@export_range(0.25, 10.0, 0.25) var laser_damage := 1.0
@export_range(0.1, 1.5, 0.05) var laser_spacing := 0.4

@export_group("Weapon (carrot)")
## 보조 무기 당근 미사일. 레벨별 발사 수와 간격은 weapons.gd, 여기 값은 간격 배율
@export_range(0.25, 3.0, 0.05) var homing_interval_mult := 1.0
@export_range(4.0, 60.0, 1.0) var homing_speed := 16.0
@export_range(0.05, 1.5, 0.05) var homing_radius := 0.3
@export_range(0.5, 10.0, 0.5) var homing_damage := 2.0
## 초당 회전 각도(라디안)
@export_range(0.5, 20.0, 0.5) var homing_turn := 5.0
## 유도탄이 노릴 수 있는 좌우 폭 (플레이어 위치 기준 ±m). 이 밖의 적은 쫓지 않는다
@export_range(0.5, 10.0, 0.25) var homing_lock_width := 3.5

@export_group("Knife aura")
## 보조 무기 칼질 오라. 레벨별 반경, 피해, 간격은 weapons.gd. 여기 값은 전체 배율
@export_range(0.25, 3.0, 0.05) var knife_radius_mult := 1.0
@export_range(0.25, 5.0, 0.25) var knife_damage_mult := 1.0
@export_range(0.25, 3.0, 0.05) var knife_interval_mult := 1.0
## 칼에 맞고 살아남은 적을 위쪽으로 밀어내는 거리 (m)
@export_range(0.0, 6.0, 0.25) var knife_knockback := 1.5

@export_group("Enemies")
## 모든 음식 몬스터의 전진 속도 배율. 종류별 기본 속도(enemy_types.gd)와 스테이지 배율에 곱해진다
## 기본 2.0: 젤리가 30m를 약 7.5초에 주파한다
@export_range(0.25, 5.0, 0.05) var enemy_speed_mult := 2.0
## 이 웨이브부터 웨이브마다 속도 배율을 단계적으로 올린다 (1부터 셈)
@export_range(1, 6, 1) var speed_ramp_wave := 3
## 마지막 웨이브의 속도 배율. ramp 웨이브부터 enemy_speed_mult에서 이 값까지 고르게 오른다
@export_range(0.25, 6.0, 0.05) var final_speed_mult := 3.0
## 새로 스폰되는 음식 몬스터의 HP 배율
@export_range(0.25, 5.0, 0.25) var enemy_hp_mult := 1.0

## 피자의 HP가 이 비율 이하로 떨어지는 순간 부스러기를 한 번만 2~3개 뿌린다
@export_range(0.0, 1.0, 0.05) var crumb_hp_ratio := 0.5
## 부스러기를 플레이어가 맞으면 오르는 칼로리. 1이 쌓일 때마다 게이지가 한 칸 찬다
@export_range(0.0, 3.0, 0.05) var crumb_damage := 1.0
## 떨어지는 속도와 좌우로 퍼지는 최대 속도 (m/s)
@export_range(1.0, 15.0, 0.5) var crumb_speed := 5.0
@export_range(0.0, 5.0, 0.1) var crumb_spread := 2.5
## 한 번 맞은 뒤 다른 부스러기에 또 맞지 않는 시간(초). 한 무더기에 한꺼번에 당하지 않게 한다
@export_range(0.0, 3.0, 0.1) var crumb_grace := 0.8
## 피자가 죽을 때의 폭발 반경(m)과 주위 적에게 주는 피해. 플레이어와 건강 몬스터는 맞지 않는다
@export_range(0.0, 6.0, 0.1) var blast_radius := 2.8
@export_range(0.0, 20.0, 0.5) var blast_damage := 3.0

@export_group("Stages")
## 웨이브 구성, 적 조합, 속도는 stage_table.gd에 스테이지별로 있다. 여기 값은 전체에 곱하는 배율.
## 게임 시작(실행, 전체 클리어 후 재시작) 시 적용. 진행 중에는 패널의 Prev/Next 버튼으로 옮긴다.
@export_range(1, 10, 1) var start_stage := 1
## 웨이브별 적 수 배율. 다음 웨이브부터 적용
@export_range(0.1, 3.0, 0.05) var wave_size_mult := 1.0
## 이 웨이브부터 적 떼(젤리, 피자, 핫도그)가 덤으로 몰려온다 (1부터 셈). 무기가 세진 뒤에 쓸어버리는 느낌을 준다
@export_range(1, 7, 1) var horde_wave := 4
## 덤으로 나오는 적의 몫. 그 웨이브의 적 수에 곱하는 비율 (0.8이면 80% 더)
@export_range(0.0, 3.0, 0.1) var horde_ratio := 0.8
## horde_wave 다음 웨이브부터는 쓰나미다. 필드를 뒤덮는 큰 떼로 오고 비율도 이 값을 쓴다
@export_range(0.0, 5.0, 0.1) var tsunami_ratio := 2.0
## 마지막 스테이지에서 위 두 비율에 곱하는 값. 스테이지 1(1.0)부터 고르게 줄어든다. 뒤 스테이지는 적이 이미 빠르고 많다
@export_range(0.0, 1.0, 0.05) var horde_last_stage_mult := 0.5
## 스폰 간격 배율. 작을수록 빽빽하다
@export_range(0.25, 3.0, 0.05) var spawn_interval_mult := 1.0
@export_range(1, 20, 1) var cluster_min := 2
@export_range(1, 30, 1) var cluster_max := 6
@export_range(0.0, 10.0, 0.5) var wave_break := 3.0
## 핫도그 출현 간격 배율. 작을수록 자주 나온다
@export_range(0.2, 4.0, 0.05) var hotdog_every_mult := 1.0
## 마지막 웨이브의 핫도그 간격 배율. 첫 웨이브(1.0)부터 이 값까지 웨이브마다 고르게 줄어든다
@export_range(0.2, 1.0, 0.05) var hotdog_last_wave_mult := 0.65
## 한 웨이브의 적이 절반 넘게 나온 뒤의 핫도그 간격 배율 (위 배율에 곱한다)
@export_range(0.2, 1.0, 0.05) var hotdog_late_mult := 0.8
## 한 무리의 핫도그가 한 마리씩 나오는 시차(초)
@export_range(0.05, 2.0, 0.05) var hotdog_stagger := 0.45
## 스테이지 시작 배너 시간
@export_range(0.0, 10.0, 0.5) var stage_intro := 2.5
## 스테이지 클리어 배너 시간
@export_range(0.0, 10.0, 0.5) var stage_clear_time := 3.0

@export_group("Healthy food (2.4)")
## 등장 차례 수(stage_table.gd)에 더하는 값. 웨이브마다 나눠 웨이브 중반에 나온다. 재시작 시 적용.
@export_range(-6, 6, 1) var crate_count_add := 0
## 부수는 데 필요한 발 수. 브로콜리와 수박은 0.6배, 당근은 0.4배 (supply_crate.gd)
@export_range(1, 60, 1) var crate_hits := 8
## 내려오는 속도 (m/s). 수박은 1.4배. 비교: 젤리는 첫 웨이브에서 4m/s
@export_range(0.2, 10.0, 0.1) var crate_speed := 3.0
## 첫 웨이브가 시작되고 샐러드가 나올 때까지의 시간 (초)
@export_range(0.0, 10.0, 0.5) var first_salad_delay := 2.5
## 브로콜리와 당근이 이어서 나오는 시간 차 (초, ±20%)
@export_range(0.0, 10.0, 0.5) var crate_pair_delay := 3.5
## 부수지 못하고 방어선에 닿았을 때 내려가는 칼로리
@export_range(0, 10, 1) var crate_heal := 2
## 웨이브의 적을 다 처치한 뒤 남은 건강 몬스터가 내려오는 속도 (m/s)
@export_range(0.2, 15.0, 0.1) var crate_clear_speed := 6.0

@export_group("Items")
## 아이템이 떨어지는 속도 (m/s)
@export_range(1.0, 15.0, 0.5) var item_fall_speed := 5.0
## 좌우로 흔들리며 떨어지는 속도 (m/s). 벽에 닿으면 튕긴다
@export_range(0.0, 5.0, 0.1) var item_drift := 0.8
@export_range(0.2, 2.0, 0.05) var item_pickup_radius := 0.75
## 상자에서 흩어지는 선택 아이템 2개가 벌어지는 최대 각도 (도). 하나를 먹으면 나머지는 사라진다
@export_range(5.0, 60.0, 1.0) var weapon_choice_spread := 40.0
## RUSH(최고 레벨에서 P 칸을 다 채우면 발동)의 지속 시간(초)과 연사 배율
@export_range(1.0, 20.0, 0.5) var rush_time := 8.0
@export_range(1.0, 4.0, 0.1) var rush_fire_mult := 1.5
## 핫도그를 처치했을 때 P 아이템이 떨어질 확률
@export_range(0.0, 1.0, 0.05) var power_drop_chance := 0.35
## 스테이지마다 떨어지는 물병 수 (다음 스테이지부터 적용)
@export_range(0, 6, 1) var water_per_stage := 1
@export_range(0, 20, 1) var water_heal := 5
## 폭탄: 스테이지 시작 때 가진 수, 최대로 가질 수 있는 수, 스테이지마다 나오는 수박 수(다음 스테이지부터 적용)
@export_range(0, 9, 1) var bomb_start := 1
@export_range(1, 9, 1) var bomb_max := 3
@export_range(0, 6, 1) var bomb_per_stage := 2
## 폭탄이 필드의 모든 적에게 주는 피해
@export_range(1.0, 100.0, 1.0) var bomb_damage := 10.0
