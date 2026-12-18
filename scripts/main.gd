extends Node3D
## 게임 루프: 스테이지와 웨이브 진행, 무기와 자동 사격, 떨어지는 아이템, 충돌 판정,
## 칼로리 게이지(방어선 HP), 승패.
##
## 개발용 명령줄 인자 (-- 뒤에 붙인다):
##   --stage=N            스테이지 N부터 시작 (튜닝값 start_stage보다 우선)
##   --wave-mult=X        웨이브 적 수 배율 (튜닝값 wave_size_mult, 스테이지 진행 빠른 확인용)
##   --autopilot          플레이어 자동 좌우 이동
##   --smart-pilot        밸런스 측정용 자동 조종 (급한 적과 아이템을 쫓음)
##   --one-stage          스테이지 하나가 끝나면 결과 한 줄을 출력하고 종료 (밸런스 측정용)
##   --stress=N           시작 시 젤리 N개 추가 스폰 (성능 측정)
##   --god                방어선 HP 감소 없음
##   --log-stats          1초마다 FPS와 개체 수 출력
##   --quit-after=SEC     SEC초 후 종료
##   --screenshot=PATH    종료 직전 화면을 PNG로 저장 (--quit-after와 함께)
##   --crate-now          시작하자마자 중앙에 샐러드 박스 하나 스폰
##   --weapon=N           무기 계열 N으로 시작 (0 SPREAD, 1 LASER, 2 HOMING)
##   --level=N            무기 레벨 N으로 시작 (1~5)
##   --knife=N            칼질 오라 레벨 N으로 시작 (0~5)
##   --unlock-all         모든 무기 계열을 손에 넣은 상태로 시작 (시작 무기 고르기 확인용)
##   --choice-now         스테이지 시작 직후 무기 선택 아이템 3개를 떨어뜨린다
##   --debug-panel        디버그 튜닝 패널을 연 상태로 시작
##   --debug-group=NAME   튜닝 패널을 열고 NAME 그룹을 펼친 상태로 시작
##
## 디버그 튜닝 패널: F1 또는 ` 키, 또는 화면 오른쪽 위 TUNE 버튼.

## WAVE_BREAK는 웨이브 사이 휴식이고, wave_index가 -1이면 스테이지 시작 배너다.
enum State { PLAYING, WAVE_BREAK, STAGE_CLEAR, GAME_OVER, VICTORY }

const GRID_CELL := 1.0

@export var tuning: GameTuning

var state := State.PLAYING
var hp := 0
var stage_index := 0
var wave_index := 0
var to_spawn := 0
## 이번 스테이지에서 처치한 수와 그 칼로리 합 (먹지 않고 막아 낸 칼로리)
var kills := 0
var kcal_blocked := 0
## 이번 스테이지에서 먹은 양 합계. god 모드에서도 센다 (밸런스 측정용)
var eaten_total := 0

## 현재 스테이지 데이터 (StageTable.STAGES의 한 항목)
var _stage: Dictionary = {}

var _spawn_timer := 0.0
var _fire_timer := 0.0
var _stun_timer := 0.0
var _break_timer := 0.0
var _shake := 0.0
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()

# 보급 상자
var _crates: Array[SupplyCrate] = []
var _crate_thresholds := PackedInt32Array()
var _next_crate := 0
var _spawned_total := 0
var _crate_id := 0

# 무기 (기획서 4장). 스테이지마다 SPREAD 레벨 1, 칼 레벨 0으로 처음부터 다시 쌓는다.
var weapon := Weapons.SPREAD
var weapon_level := 1
## 이번 게임에서 손에 넣은 무기 계열. 스테이지를 시작할 때 이 중에서 고른다 (새 게임이면 SPREAD만)
var unlocked: Array[int] = [Weapons.SPREAD]
## 스테이지 시작 배너에서 시작 무기를 고르는 중
var choosing_weapon := false
var _picker: VBoxContainer
var _picker_row: HBoxContainer
var _pickup_group := 0
## 보조 무기 칼질 오라 레벨 (0 = 없음)
var knife_level := 0
var _knife_timer := 0.0
var _knife_aura: KnifeAura
## 샐러드 박스가 떨어뜨린 아이템 수. 칼과 무기 아이템을 번갈아 낸다
var _crate_drops := 0
## 유도탄을 좌우로 번갈아 쏘기 위한 발사 횟수
var _volley := 0

# 떨어지는 아이템
var _pickups: Array[Pickup] = []
var _water_thresholds := PackedInt32Array()
var _next_water := 0
var _hotdog_timer := 0.0
## 시차를 두고 나올 핫도그 수와 다음 핫도그까지 남은 시간
var _hotdog_queue := 0
var _hotdog_gap := 0.0
var _last_hotdog_x := 99.0

## 적을 X축 칸으로 나눈 공간 격자. 칸마다 적 인덱스 목록.
var _grid: Array[Array] = []
var _grid_cols := 0

# 개발용 옵션
var _stress := 0
var _god := false
var _log_stats := false
var _quit_after := -1.0
var _screenshot_path := ""
var _stats_timer := 0.0
var _crate_now := false
var _weapon_arg := -1
var _level_arg := 0
var _knife_arg := 0
var _unlock_all := false
var _choice_now := false
## 밸런스 측정용 자동 조종: 방어선에 가장 가까운 적을 쫓고, 낮게 떨어진 아이템은 받으러 간다
var _smart_pilot := false
## 측정용: 첫 스테이지가 끝나면 결과 한 줄을 출력하고 종료한다
var _one_stage := false
var _stage_time := 0.0
var _items_taken := 0

# 디버그 튜닝 패널
var _debug_panel: DebugPanel
var _tune_button: Button
var _debug_paused := false
var _debug_open_at_start := false
var _debug_group_at_start := ""
var _stage_arg := 0

# 연출
var _gauge: KcalGauge
var _banner_sub: Label
var _popups: KcalPopups

@onready var player: Player = $Player
@onready var enemies: EnemySwarm = $EnemySwarm
@onready var bullets: BulletPool = $BulletPool
@onready var camera: Camera3D = $Camera3D
@onready var stats_label: Label = $HUD/Stats
@onready var center_label: Label = $HUD/Center


func _ready() -> void:
	if tuning == null:
		tuning = GameTuning.new()
	_register_input()
	_parse_dev_args()
	player.setup(tuning, camera)
	_grid_cols = int(ceil(tuning.field_width / GRID_CELL)) + 2
	enemies.half_width = tuning.field_width * 0.5 - 0.4
	for c in _grid_cols:
		_grid.append([])
	_popups = KcalPopups.new()
	_popups.name = "KcalPopups"
	add_child(_popups)
	_build_hud()
	_knife_aura = KnifeAura.new()
	_knife_aura.name = "KnifeAura"
	player.add_child(_knife_aura)
	_build_debug_panel()
	_start_game()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_dev(delta)
	_update_shake(delta)

	if state == State.GAME_OVER or state == State.VICTORY:
		if Input.is_action_just_pressed("restart"):
			_restart_after_end()
	elif _debug_paused:
		pass
	else:
		player.autopilot_target = _autopilot_target()
		player.pointer_blocked = _is_pointer_over_debug_ui()
		player.keyboard_blocked = get_viewport().gui_get_focus_owner() is LineEdit
		player.update_move(delta)
		_stage_time += delta
		if state == State.PLAYING:
			_update_spawning(delta)
		_update_firing(delta)
		_steer_homing(delta)
		enemies.split_hp_mult = tuning.enemy_hp_mult
		bullets.advance(delta, tuning.spawn_z - 3.0, tuning.field_width * 0.5 + 1.0, tuning.defense_z + 3.0)
		enemies.advance(delta, player.position.x, tuning.move_speed * tuning.tracking_lateral_ratio, _speed_mult())
		_update_crates(delta)
		_update_pickups(delta)
		_resolve_bullet_hits()
		_update_knife(delta)
		_resolve_enemy_reach()
		_update_wave_state(delta)
		_popups.update(delta)

	enemies.render(_elapsed)
	bullets.render()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if choosing_weapon:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			var i := key.physical_keycode - KEY_1
			if i >= 0 and i < unlocked.size():
				_choose_start_weapon(unlocked[i])
				get_viewport().set_input_as_handled()
		return
	if state != State.GAME_OVER and state != State.VICTORY:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_restart_after_end()


# --- 게임 흐름 ---------------------------------------------------------------

## 새 게임: start_stage(또는 --stage)부터 시작한다
func _start_game() -> void:
	unlocked = [Weapons.SPREAD]
	if _unlock_all:
		unlocked = [Weapons.SPREAD, Weapons.LASER, Weapons.HOMING]
	var first := _stage_arg if _stage_arg > 0 else tuning.start_stage
	_begin_stage(clampi(first, 1, StageTable.COUNT) - 1)


## 게임 오버면 같은 스테이지를 다시, 전체 클리어면 새 게임
func _restart_after_end() -> void:
	if state == State.VICTORY:
		_start_game()
	else:
		_retry_stage()


## 현재 스테이지를 처음부터 다시 한다
func _retry_stage() -> void:
	_begin_stage(stage_index)


## 스테이지를 처음부터 시작한다. 칼로리 게이지와 무기(메인, 보조)를 모두 처음으로 되돌린다.
## 손에 넣은 무기가 둘 이상이면 시작 배너에서 레벨 1로 시작할 계열을 고른다 (고를 때까지 웨이브를 기다린다).
## 개발용 --weapon, --level, --knife 인자가 있으면 그 상태로 시작한다.
func _begin_stage(index: int) -> void:
	stage_index = clampi(index, 0, StageTable.COUNT - 1)
	_stage = StageTable.get_stage(stage_index)
	weapon = clampi(_weapon_arg, 0, Weapons.COUNT - 1) if _weapon_arg >= 0 else Weapons.SPREAD
	weapon_level = clampi(_level_arg, 1, Weapons.MAX_LEVEL) if _level_arg > 0 else 1
	knife_level = clampi(_knife_arg, 0, Weapons.KNIFE_MAX)
	_knife_timer = 0.0
	_crate_drops = 0
	_apply_knife_level()
	enemies.clear()
	bullets.clear()
	_popups.clear()
	_clear_pickups()
	hp = tuning.base_hp
	kills = 0
	kcal_blocked = 0
	eaten_total = 0
	_stage_time = 0.0
	_items_taken = 0
	_stun_timer = 0.0
	_fire_timer = 0.0
	_hotdog_timer = float(_stage.hotdog_every) * tuning.hotdog_every_mult * 0.5
	_hotdog_queue = 0
	_hotdog_gap = 0.0
	player.position.x = 0.0
	_reset_crates()
	_gauge.set_value(0, tuning.base_hp, true)
	# 시작 배너를 띄운 뒤 첫 웨이브로 넘어간다
	wave_index = -1
	to_spawn = 0
	state = State.WAVE_BREAK
	_break_timer = tuning.stage_intro
	print("[stage] %d %s" % [stage_index + 1, _stage.title])
	if _crate_now:
		_spawn_crate(0.0, -12.0)
	if _choice_now:
		_drop_weapon_choice(0.0, -14.0)
	_spawn_burst(_stress)
	_show_weapon_picker(_weapon_arg < 0 and not player.autopilot and unlocked.size() > 1)


## 시작 무기 고르기 카드를 띄우거나 숨긴다
func _show_weapon_picker(on: bool) -> void:
	choosing_weapon = on
	for c in _picker_row.get_children():
		_picker_row.remove_child(c)
		c.queue_free()
	_picker.visible = on
	if not on:
		return
	for i in unlocked.size():
		var w := unlocked[i]
		var b := Button.new()
		b.text = "%d\n%s" % [i + 1, Weapons.NAMES[w]]
		b.custom_minimum_size = Vector2(150, 110)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_color", Weapons.COLOR[w])
		b.add_theme_color_override("font_hover_color", Weapons.COLOR[w].lightened(0.3))
		b.pressed.connect(_choose_start_weapon.bind(w))
		_picker_row.add_child(b)


func _choose_start_weapon(w: int) -> void:
	if not choosing_weapon:
		return
	weapon = w
	weapon_level = 1
	_show_weapon_picker(false)
	print("[stage] start weapon ", Weapons.NAMES[w])


func _wave_count() -> int:
	return (_stage.waves as Array).size()


func _wave_size(i: int) -> int:
	return maxi(1, roundi(float(_stage.waves[i]) * tuning.wave_size_mult))


func _speed_mult() -> float:
	return tuning.enemy_speed_mult * float(_stage.speed)


## 웨이브와 별개로 젤리 n마리를 필드 위쪽에 흩뿌린다 (성능 측정, 디버그용)
func _spawn_burst(n: int) -> void:
	var half := tuning.field_width * 0.5 - 0.4
	for i in n:
		enemies.spawn(EnemyTypes.JELLY, _rng.randf_range(-half, half), _rng.randf_range(tuning.spawn_z, -8.0), tuning.enemy_hp_mult)


func _begin_wave() -> void:
	state = State.PLAYING
	to_spawn = _wave_size(wave_index)
	_spawn_timer = 0.0


func _update_wave_state(delta: float) -> void:
	match state:
		State.PLAYING:
			if to_spawn == 0 and enemies.count == 0:
				if wave_index + 1 < _wave_count():
					state = State.WAVE_BREAK
					_break_timer = tuning.wave_break
				elif stage_index + 1 < StageTable.COUNT:
					_clear_stage()
					state = State.STAGE_CLEAR
					_break_timer = tuning.stage_clear_time
				else:
					_clear_stage()
					state = State.VICTORY
		State.WAVE_BREAK:
			if choosing_weapon:
				return
			_break_timer -= delta
			if _break_timer <= 0.0:
				wave_index += 1
				_begin_wave()
		State.STAGE_CLEAR:
			_break_timer -= delta
			if _break_timer <= 0.0:
				_begin_stage(stage_index + 1)


func _clear_stage() -> void:
	if _one_stage:
		print("[result] stage=%d eaten=%d time=%.0f items=%d weapon=%s lv=%d knife=%d" % [
			stage_index + 1, eaten_total, _stage_time, _items_taken, Weapons.NAMES[weapon], weapon_level, knife_level])
		get_tree().quit()
	# 남은 샐러드 박스는 치운다 (클리어 배너 중에 열리지 않게). 떨어지는 아이템은 계속 먹을 수 있다.
	for crate in _crates:
		crate.queue_free()
	_crates.clear()
	print("[stage] %d clear hp=%d kills=%d" % [stage_index + 1, hp, kills])


func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	var half := tuning.field_width * 0.5
	while to_spawn > 0 and _spawn_timer <= 0.0:
		var pattern := StageTable.pick(_stage.patterns, _rng.randf())
		var n := _spawn_pattern(pattern)
		# 큰 패턴일수록 다음 패턴까지 오래 기다린다 (interval은 4마리분 간격)
		_spawn_timer += float(_stage.interval) * tuning.spawn_interval_mult * float(n) / 4.0
		to_spawn = maxi(to_spawn - n, 0)
		_spawned_total += n
		while _next_crate < _crate_thresholds.size() and _spawned_total >= _crate_thresholds[_next_crate]:
			_next_crate += 1
			_spawn_crate(_rng.randf_range(-half + 0.8, half - 0.8), tuning.spawn_z)
		while _next_water < _water_thresholds.size() and _spawned_total >= _water_thresholds[_next_water]:
			_next_water += 1
			_drop_item(Pickup.WATER, _rng.randf_range(-half + 0.8, half - 0.8), tuning.spawn_z + 2.0)
	_update_hotdogs(delta)


## 출현 패턴 하나를 필드 위쪽에 만들고, 웨이브 몫에서 뺄 적 수를 돌려준다 (stage_table.gd 참고).
## 튼튼한 적(피자, 감자튀김, 팝콘 통)은 여러 마리분으로 센다.
func _spawn_pattern(pattern: String) -> int:
	var half := tuning.field_width * 0.5
	var z0 := tuning.spawn_z
	var hpm := tuning.enemy_hp_mult
	var n := 0
	match pattern:
		"scatter":
			# 필드 절반 남짓한 폭에 듬성듬성 흩어진 젤리 떼. 앞뒤 간격도 제각각이라 줄을 이루지 않는다
			var cnt := _rng.randi_range(6, 8)
			var span := _rng.randf_range(4.0, 6.5)
			var left := _rng.randf_range(-half + 0.4, half - 0.4 - span)
			var slot := span / float(cnt)
			for i in cnt:
				var x := left + slot * (float(i) + _rng.randf_range(0.15, 0.85))
				enemies.spawn(EnemyTypes.JELLY, x, z0 - _rng.randf_range(0.0, 3.0), hpm)
			n = cnt
		"wall":
			# 어깨를 맞댄 피자 2~4개(앞뒤로 조금씩 어긋남)와 그 뒤에 숨은 젤리 무리.
			# 관통탄으로 뚫거나 옆으로 돌아간다
			var w := _rng.randi_range(2, 4)
			var span := float(w - 1) * 1.15
			var cx := _rng.randf_range(-half + 0.6 + span * 0.5, half - 0.6 - span * 0.5)
			for i in w:
				var x := cx - span * 0.5 + float(i) * 1.15 + _rng.randf_range(-0.12, 0.12)
				enemies.spawn(EnemyTypes.PIZZA, x, z0 - _rng.randf_range(0.0, 0.7), hpm)
			var behind := _rng.randi_range(4, 7)
			for i in behind:
				var x := clampf(cx + _rng.randf_range(-span * 0.5, span * 0.5), -half + 0.4, half - 0.4)
				enemies.spawn(EnemyTypes.JELLY, x, z0 - 1.2 - _rng.randf_range(0.0, 1.5), hpm)
			# 피자는 5발이 필요하므로 웨이브 몫을 3마리분으로 센다
			n = w * 3 + behind
		"column":
			# 한 레인을 따라 앞뒤로 이어진 행렬. 좌우로 조금씩 흔들리고 간격도 고르지 않다
			var length := _rng.randi_range(6, 9)
			var x := _rng.randf_range(-half + 0.9, half - 0.9)
			var z := z0
			for i in length:
				enemies.spawn(_pick_type(), x + _rng.randf_range(-0.3, 0.3), z, hpm)
				z -= _rng.randf_range(0.7, 1.2)
			n = length
		"donut_pack":
			var cnt := _rng.randi_range(4, 6)
			var cx := _rng.randf_range(-half + 1.0, half - 1.0)
			for i in cnt:
				enemies.spawn(EnemyTypes.DONUT, clampf(cx + _rng.randf_range(-1.0, 1.0), -half + 0.4, half - 0.4),
						z0 - _rng.randf_range(0.0, 1.5), hpm)
			n = cnt
		"fries_line":
			# 감자튀김 3~4개가 필드에 흩어져 지그재그로 내려온다 (앞뒤로 어긋나 있어 한 줄이 아니다)
			var cnt := _rng.randi_range(3, 4)
			var gap := (tuning.field_width - 1.6) / float(cnt)
			for i in cnt:
				var x := -half + 0.8 + gap * (float(i) + _rng.randf_range(0.2, 0.8))
				enemies.spawn(EnemyTypes.FRIES, x, z0 - _rng.randf_range(0.0, 3.0), hpm)
			# 감자튀김은 2발이 필요하므로 2마리분으로 센다
			n = cnt * 2
		"popcorn":
			# 팝콘 통 1~2개. 처치하면 팝콘 알 4개로 갈라지므로 통 하나를 5마리분으로 센다
			var cnt := _rng.randi_range(1, 2)
			for i in cnt:
				enemies.spawn(EnemyTypes.POPCORN, _rng.randf_range(-half + 0.8, half - 0.8), z0 - float(i) * 1.5, hpm)
			n = cnt * 5
		_:
			# cluster: mix 비율로 뽑은 무리
			var cnt := _rng.randi_range(tuning.cluster_min, maxi(tuning.cluster_min, tuning.cluster_max))
			var cx := _rng.randf_range(-half + 0.8, half - 0.8)
			for i in cnt:
				var x := clampf(cx + _rng.randf_range(-0.9, 0.9), -half + 0.4, half - 0.4)
				enemies.spawn(_pick_type(), x, z0 - _rng.randf_range(0.0, 1.5), hpm)
			n = cnt
	return n


## 핫도그(돌격형): 웨이브 스폰 중 일정 간격으로 따로 나온다. 한 무리라도 동시에 나오지 않고
## 한 마리씩 시차(hotdog_stagger)를 두고 서로 다른 레인에 나온다.
## 등장 직후 잠깐 번쩍이며 예고한 뒤 빠르게 달려온다.
func _update_hotdogs(delta: float) -> void:
	if _hotdog_queue > 0:
		_hotdog_gap -= delta
		if _hotdog_gap <= 0.0:
			_hotdog_gap = tuning.hotdog_stagger
			_hotdog_queue -= 1
			_spawn_hotdog()
	var every: float = float(_stage.hotdog_every) * tuning.hotdog_every_mult
	if to_spawn <= 0 or every <= 0.0:
		return
	_hotdog_timer -= delta
	if _hotdog_timer > 0.0:
		return
	_hotdog_timer += every * _rng.randf_range(0.75, 1.25)
	_hotdog_queue += int(_stage.hotdog_group)
	_hotdog_gap = minf(_hotdog_gap, 0.0)


func _spawn_hotdog() -> void:
	var half := tuning.field_width * 0.5 - 0.6
	# 바로 전 핫도그와 다른 레인에 나온다
	var x := 0.0
	for attempt in 8:
		x = _rng.randf_range(-half, half)
		if absf(x - _last_hotdog_x) >= 2.0:
			break
	_last_hotdog_x = x
	var z := tuning.spawn_z + 1.0
	enemies.spawn(EnemyTypes.HOTDOG, x, z, tuning.enemy_hp_mult)
	_popups.spawn(x, z, "!", EnemyTypes.COLOR[EnemyTypes.HOTDOG].lerp(Color.WHITE, 0.3), 1.8)


func _pick_type() -> int:
	var kind := StageTable.pick(_stage.mix, _rng.randf())
	return EnemyTypes.BY_NAME.get(kind, EnemyTypes.JELLY)


func _update_firing(delta: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer -= delta
		return
	var rate: float = [tuning.fire_rate, tuning.laser_fire_rate, tuning.homing_fire_rate][weapon]
	var interval := 1.0 / rate
	_fire_timer = maxf(_fire_timer - delta, -interval)
	while _fire_timer <= 0.0:
		_fire_timer += interval
		_fire_volley()


## 무기 계열과 레벨에 따라 한 번 쏜다 (scripts/weapons.gd)
func _fire_volley() -> void:
	var half := tuning.field_width * 0.5
	var px := player.position.x
	var z := tuning.player_z + tuning.muzzle_offset_z
	var lv := weapon_level
	_volley += 1
	match weapon:
		Weapons.SPREAD:
			# 좁은 부채꼴
			var n := Weapons.spread_shots(lv)
			for s in n:
				var a := deg_to_rad((float(s) - float(n - 1) * 0.5) * tuning.spread_deg)
				bullets.spawn(BulletPool.FORK, px, z, sin(a) * tuning.bullet_speed, -cos(a) * tuning.bullet_speed,
						tuning.bullet_damage, tuning.bullet_pierce, tuning.bullet_radius)
		Weapons.LASER:
			# 나란한 직선 관통탄. 피해는 레벨마다 +15%
			var lines: int = Weapons.LASER_LINES[lv - 1]
			var pierce: int = Weapons.LASER_PIERCE[lv - 1]
			var dmg := tuning.laser_damage * (1.0 + 0.15 * float(lv - 1))
			for s in lines:
				var x := clampf(px + (float(s) - float(lines - 1) * 0.5) * tuning.laser_spacing, -half, half)
				bullets.spawn(BulletPool.LASER, x, z, 0.0, -tuning.laser_speed, dmg, pierce, tuning.laser_radius)
		Weapons.HOMING:
			# 좌우로 조금 벌어지며 나가서 앞쪽 좁은 폭 안의 가까운 적을 쫓는다
			var n: int = Weapons.HOMING_SHOTS[lv - 1]
			for s in n:
				var side := 1.0 if (s + _volley) % 2 == 0 else -1.0
				var a := deg_to_rad(side * (10.0 + 8.0 * floorf(s * 0.5)))
				bullets.spawn(BulletPool.CARROT, px + side * 0.3, z, sin(a) * tuning.homing_speed, -cos(a) * tuning.homing_speed,
						tuning.homing_damage, 0, tuning.homing_radius)


## 유도탄이 앞쪽의 가장 가까운 적을 향해 방향을 튼다. 속력은 그대로다.
## 탄 위치에서 좌우 homing_lock_width 안의 적만 노린다. 가만히 서서 필드 전체를 막을 수 없게 하기 위해서다.
func _steer_homing(delta: float) -> void:
	if enemies.count == 0:
		return
	var exs := enemies.xs
	var ezs := enemies.zs
	var eids := enemies.ids
	var max_turn := tuning.homing_turn * delta
	for b in bullets.count:
		if bullets.kinds[b] != BulletPool.CARROT:
			continue
		var bx := bullets.xs[b]
		var bz := bullets.zs[b]
		# 쫓던 적이 살아 있으면 계속 쫓고, 없으면 새로 고른다
		var target := -1
		var tid := bullets.targets[b]
		if tid != 0:
			for e in enemies.count:
				if eids[e] == tid:
					target = e
					break
		if target < 0 or ezs[target] > bz:
			target = -1
			var best := INF
			for e in enemies.count:
				var dz := bz - ezs[e]
				if dz < 0.0 or enemies.hps[e] <= 0.0 or absf(exs[e] - bx) > tuning.homing_lock_width:
					continue
				var d := dz * dz + (exs[e] - bx) * (exs[e] - bx) * 2.0
				if d < best:
					best = d
					target = e
			bullets.targets[b] = eids[target] if target >= 0 else 0
		if target < 0:
			continue
		var v := Vector2(bullets.vxs[b], bullets.vzs[b])
		var want := Vector2(exs[target] - bx, ezs[target] - bz).angle()
		var cur := v.angle()
		var diff := wrapf(want - cur, -PI, PI)
		var na := cur + clampf(diff, -max_turn, max_turn)
		var speed := v.length()
		bullets.vxs[b] = cos(na) * speed
		bullets.vzs[b] = sin(na) * speed


## 음식을 먹어 칼로리 게이지가 찬다. x, z는 먹은 위치 (연출용)
func _damage_line(amount: int, x: float, z: float) -> void:
	_shake = 0.3
	eaten_total += amount
	_gauge.bump()
	_popups.spawn(x, z, "+%d" % amount, Color(1.0, 0.3, 0.28), 1.3)
	if _god:
		return
	hp = maxi(hp - amount, 0)
	if hp == 0:
		state = State.GAME_OVER


# --- 보급 상자 (기획서 2.4) ---------------------------------------------------

func _reset_crates() -> void:
	for crate in _crates:
		crate.queue_free()
	_crates.clear()
	_spawned_total = 0
	_next_crate = 0
	# 스테이지 전체 적 수를 (상자 수 + 1)등분한 지점마다 상자를 낸다
	var total := 0
	for i in _wave_count():
		total += _wave_size(i)
	var n := maxi(0, int(_stage.crates) + tuning.crate_count_add)
	_crate_thresholds = PackedInt32Array()
	for k in n:
		_crate_thresholds.append(int(total * (k + 1) / float(n + 1)))
	# 물병은 상자 사이 구간에 떨어지게 조금 어긋나게 둔다
	_next_water = 0
	_water_thresholds = PackedInt32Array()
	for k in tuning.water_per_stage:
		_water_thresholds.append(int(total * (k + 0.6) / float(tuning.water_per_stage)))


func _spawn_crate(x: float, z: float) -> void:
	_crate_id += 1
	var crate := SupplyCrate.new()
	# 적 ID(양수)와 겹치지 않게 음수 ID를 쓴다. 관통탄 중복 타격 방지용.
	crate.setup(tuning.crate_hits, -_crate_id)
	crate.position = Vector3(x, 0.0, z)
	add_child(crate)
	_crates.append(crate)
	print("[crate] spawned x=%.1f" % x)


## 상자는 천천히 내려오고, 방어선에 닿으면 피해 없이 사라진다
func _update_crates(delta: float) -> void:
	for i in range(_crates.size() - 1, -1, -1):
		var crate := _crates[i]
		crate.position.z += tuning.crate_speed * delta
		if crate.position.z >= tuning.defense_z:
			crate.queue_free()
			_crates.remove_at(i)
			print("[crate] missed")


## 샐러드 박스를 열면 아이템이 떨어진다. 게임은 멈추지 않는다.
## 무기 아이템은 빨강·파랑·초록 3개가 나란히 떨어지고, 좌우로 움직여 하나를 고른다.
func _open_crate(crate: SupplyCrate) -> void:
	_crates.erase(crate)
	crate.queue_free()
	print("[crate] opened")
	# 칼과 무기 아이템을 번갈아 낸다 (첫 상자는 칼). 칼이 최고 레벨이면 무기 아이템만 낸다
	var kind := Pickup.KNIFE if _crate_drops % 2 == 0 and knife_level < Weapons.KNIFE_MAX else Pickup.WEAPON
	_crate_drops += 1
	if kind == Pickup.WEAPON:
		_drop_weapon_choice(crate.position.x, crate.position.z)
	else:
		_drop_item(kind, crate.position.x, crate.position.z)


# --- 떨어지는 아이템 ----------------------------------------------------------

func _drop_item(kind: int, x: float, z: float, weapon_kind := -1) -> Pickup:
	var item := Pickup.new()
	item.setup(kind, weapon_kind if weapon_kind >= 0 else _rng.randi_range(0, Weapons.COUNT - 1))
	item.position = Vector3(x, 0.0, z)
	item.vx = tuning.item_drift * (1.0 if _rng.randf() < 0.5 else -1.0)
	add_child(item)
	_pickups.append(item)
	return item


## 무기 아이템 3개(빨강, 파랑, 초록)를 왼쪽부터 나란히 떨어뜨린다. 하나를 먹으면 나머지는 사라진다.
## 지금 무기와 같은 색은 레벨 +1, 다른 색은 레벨을 유지한 채 계열이 바뀐다.
func _drop_weapon_choice(x: float, z: float) -> void:
	_pickup_group += 1
	var gap := tuning.weapon_choice_gap
	var half := tuning.field_width * 0.5 - 0.5
	var cx := clampf(x, -half + gap, half - gap)
	for w in Weapons.COUNT:
		var item := _drop_item(Pickup.WEAPON, cx + (float(w) - 1.0) * gap, z, w)
		item.vx = 0.0
		item.group = _pickup_group


func _clear_pickups() -> void:
	for item in _pickups:
		item.queue_free()
	_pickups.clear()


func _update_pickups(delta: float) -> void:
	var half := tuning.field_width * 0.5 - 0.5
	var px := player.position.x
	var taken_group := 0
	for i in range(_pickups.size() - 1, -1, -1):
		var item := _pickups[i]
		item.update(delta)
		item.position.z += tuning.item_fall_speed * delta
		item.position.x += item.vx * delta
		if absf(item.position.x) > half:
			item.position.x = clampf(item.position.x, -half, half)
			item.vx = -item.vx
		if absf(item.position.x - px) < tuning.item_pickup_radius \
				and absf(item.position.z - tuning.player_z) < tuning.item_pickup_radius:
			_collect(item)
			taken_group = item.group
			_pickups.remove_at(i)
			item.queue_free()
		elif item.position.z > tuning.defense_z + 1.0:
			_pickups.remove_at(i)
			item.queue_free()
	# 고르지 않은 나머지 선택지는 사라진다
	if taken_group != 0:
		for i in range(_pickups.size() - 1, -1, -1):
			if _pickups[i].group == taken_group:
				_pickups[i].queue_free()
				_pickups.remove_at(i)


## 아이템 효과. 같은 색 무기나 P는 레벨 +1, 다른 색 무기는 레벨을 유지한 채 계열만 바꾼다.
## 처음 먹은 계열은 손에 넣은 무기(unlocked)가 되어 다음 스테이지부터 시작 무기로 고를 수 있다.
func _collect(item: Pickup) -> void:
	_items_taken += 1
	var text := ""
	match item.kind:
		Pickup.WEAPON:
			if not unlocked.has(item.weapon):
				unlocked.append(item.weapon)
				unlocked.sort()
			if item.weapon == weapon:
				text = _level_up()
			else:
				weapon = item.weapon
				text = "%s Lv%d" % [Weapons.NAMES[weapon], weapon_level]
		Pickup.POWER:
			text = _level_up()
		Pickup.WATER:
			hp = mini(hp + tuning.water_heal, tuning.base_hp)
			text = "KCAL -%d" % tuning.water_heal
		Pickup.KNIFE:
			if knife_level >= Weapons.KNIFE_MAX:
				kcal_blocked += 1000
				text = "MAX +1000"
			else:
				knife_level += 1
				_apply_knife_level()
				text = "KNIFE Lv%d" % knife_level
	print("[item] ", text)
	_popups.spawn(player.position.x, tuning.player_z - 1.0, text, item.color().lerp(Color.WHITE, 0.2), 1.3)


func _level_up() -> String:
	if weapon_level >= Weapons.MAX_LEVEL:
		kcal_blocked += 1000
		return "MAX +1000"
	weapon_level += 1
	return "%s Lv%d" % [Weapons.NAMES[weapon], weapon_level]


## 측정용 자동 조종. 사람처럼 "급한 것부터" 처리한다:
## 낮게 내려온 아이템 > 방어선에 가장 가까운 적 > 상자
func _smart_target() -> Variant:
	for item in _pickups:
		if item.position.z > -8.0:
			return item.position.x
	var best := -1
	var best_z := -INF
	for e in enemies.count:
		var z := enemies.zs[e] + (6.0 if enemies.types[e] == EnemyTypes.HOTDOG else 0.0)
		if z > best_z and enemies.zs[e] < tuning.player_z + 0.5:
			best_z = z
			best = e
	if best >= 0 and best_z > -18.0:
		return enemies.xs[best]
	if not _crates.is_empty():
		return _crates[0].position.x
	return enemies.xs[best] if best >= 0 else null


# --- 보조 무기: 칼질 오라 ----------------------------------------------------

## 칼질 오라가 플레이어 중심보다 뒤로 닿는 거리 (m)
const KNIFE_BACK_MARGIN := 0.3


func _knife_radius() -> float:
	return Weapons.KNIFE_RADIUS[knife_level - 1] * tuning.knife_radius_mult if knife_level > 0 else 0.0


func _apply_knife_level() -> void:
	if _knife_aura != null:
		_knife_aura.set_level(knife_level, _knife_radius())


## 주기적으로 플레이어 앞쪽 반원(반경 안, 플레이어보다 위쪽) 안의 모든 음식을 벤다.
## 음식은 앞에서만 오므로 뒤쪽은 베지 않는다. 옆으로 스치는 적은 잡도록 몸 반지름만큼은 여유를 둔다.
func _update_knife(delta: float) -> void:
	if knife_level <= 0:
		return
	_knife_timer -= delta
	if _knife_timer > 0.0:
		return
	_knife_timer += Weapons.KNIFE_INTERVAL[knife_level - 1] * tuning.knife_interval_mult
	var r := _knife_radius()
	_knife_aura.set_level(knife_level, r)
	_knife_aura.pulse()
	var dmg: float = Weapons.KNIFE_DAMAGE[knife_level - 1] * tuning.knife_damage_mult
	var px := player.position.x
	var pz := tuning.player_z
	var r2 := r * r
	for e in enemies.count:
		var dx := enemies.xs[e] - px
		var dz := enemies.zs[e] - pz
		if dz > KNIFE_BACK_MARGIN or dx * dx + dz * dz > r2 or enemies.hps[e] <= 0.0:
			continue
		if enemies.damage(e, dmg):
			_on_kill(enemies.types[e], enemies.xs[e], enemies.zs[e])
	enemies.remove_dead()


## 자동 조종: 상자를 먼저, 없으면 가장 아래(급한) 아이템을 쫓는다
## (--smart-pilot이면 _smart_target)
func _autopilot_target() -> Variant:
	if _smart_pilot:
		return _smart_target()
	if not _crates.is_empty():
		return _crates[0].position.x
	var best: Pickup = null
	for item in _pickups:
		if best == null or item.position.z > best.position.z:
			best = item
	return best.position.x if best != null else null


# --- HUD ---------------------------------------------------------------------

func _build_hud() -> void:
	_gauge = KcalGauge.new()
	_gauge.name = "KcalGauge"
	$HUD.add_child(_gauge)
	$HUD.move_child(_gauge, 0)
	# 배너 아래 작은 글씨 (스테이지 설명, 클리어 기록 등)
	_banner_sub = Label.new()
	_banner_sub.name = "BannerSub"
	_banner_sub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_sub.offset_top = 260.0
	_banner_sub.offset_left = 30.0
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_sub.add_theme_constant_override("outline_size", 8)
	_banner_sub.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner_sub.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	$HUD.add_child(_banner_sub)
	# 시작 무기 고르기 카드 (화면 아래쪽 가운데)
	_picker = VBoxContainer.new()
	_picker.name = "WeaponPicker"
	_picker.anchor_left = 0.0
	_picker.anchor_right = 1.0
	_picker.anchor_top = 1.0
	_picker.anchor_bottom = 1.0
	_picker.offset_top = -340.0
	_picker.offset_bottom = -200.0
	_picker.alignment = BoxContainer.ALIGNMENT_END
	_picker.add_theme_constant_override("separation", 10)
	_picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker.visible = false
	var hint := Label.new()
	hint.text = "Choose your weapon"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 26)
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	_picker.add_child(hint)
	_picker_row = HBoxContainer.new()
	_picker_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_picker_row.add_theme_constant_override("separation", 16)
	_picker.add_child(_picker_row)
	$HUD.add_child(_picker)


# --- 디버그 튜닝 패널 ---------------------------------------------------------

func _build_debug_panel() -> void:
	_debug_panel = DebugPanel.new()
	$HUD.add_child(_debug_panel)
	_debug_panel.setup(tuning)
	_debug_panel.add_toggle("Pause", func(on: bool) -> void: _debug_paused = on)
	_debug_panel.add_button("Restart", _retry_stage)
	_debug_panel.add_button("Prev stage", _debug_prev_stage)
	_debug_panel.add_button("Next stage", func() -> void: _begin_stage(stage_index + 1))
	_debug_panel.add_button("Crate", func() -> void: _spawn_crate(player.position.x, -14.0))
	_debug_panel.add_button("Weapon item", func() -> void: _drop_weapon_choice(player.position.x, -10.0))
	_debug_panel.add_button("P item", func() -> void: _drop_item(Pickup.POWER, player.position.x, -10.0))
	_debug_panel.add_button("Knife item", func() -> void: _drop_item(Pickup.KNIFE, player.position.x, -10.0))
	_debug_panel.add_button("+100 enemies", func() -> void: _spawn_burst(100))
	_debug_panel.add_toggle("God", func(on: bool) -> void: _god = on, _god)
	_debug_panel.visible = _debug_open_at_start
	_debug_panel.set_group_open(_debug_group_at_start, true)

	# 터치/마우스용 열기 버튼 (화면 오른쪽 위)
	_tune_button = Button.new()
	_tune_button.text = "TUNE"
	_tune_button.focus_mode = Control.FOCUS_NONE
	_tune_button.add_theme_font_size_override("font_size", 20)
	_tune_button.anchor_left = 1.0
	_tune_button.anchor_right = 1.0
	_tune_button.offset_left = -96.0
	_tune_button.offset_right = -12.0
	_tune_button.offset_top = 12.0
	_tune_button.offset_bottom = 56.0
	_tune_button.pressed.connect(_toggle_debug_panel)
	$HUD.add_child(_tune_button)
	_tune_button.visible = not _debug_panel.visible
	_apply_hud_layout()


## 이전 스테이지로 옮긴다. 스테이지를 시작하면 무기는 항상 처음으로 돌아간다
func _debug_prev_stage() -> void:
	_begin_stage(stage_index - 1)


func _toggle_debug_panel() -> void:
	_debug_panel.visible = not _debug_panel.visible
	_tune_button.visible = not _debug_panel.visible
	_apply_hud_layout()
	if not _debug_panel.visible:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null:
			focus.release_focus()


## 패널이 열려 있으면 HUD를 패널 왼쪽 남은 영역에 맞춘다
func _apply_hud_layout() -> void:
	var open := _debug_panel.visible
	var free_right := -DebugPanel.PANEL_WIDTH if open else 0.0
	var screen_w := get_viewport().get_visible_rect().size.x
	# 칼로리 게이지는 맨 위 한 줄. 닫혀 있을 때는 오른쪽 TUNE 버튼 자리를 비운다
	_gauge.position = Vector2(20.0, 16.0)
	_gauge.size = Vector2((screen_w - DebugPanel.PANEL_WIDTH - 32.0) if open else screen_w - 128.0, 44.0)
	stats_label.offset_top = 70.0
	stats_label.offset_right = (screen_w - DebugPanel.PANEL_WIDTH - 12.0) if open else screen_w - 20.0
	stats_label.offset_bottom = 290.0 if open else 220.0
	stats_label.add_theme_font_size_override("font_size", 22 if open else 26)
	# 가운데 안내 문구(GAME OVER 등)도 패널에 가리지 않게 남은 영역 가운데로 옮긴다
	center_label.offset_right = free_right
	center_label.add_theme_font_size_override("font_size", 40 if open else 56)
	_banner_sub.offset_right = free_right
	_picker.offset_right = free_right
	_banner_sub.add_theme_font_size_override("font_size", 22 if open else 28)


func _is_pointer_over_debug_ui() -> bool:
	var mouse := get_viewport().get_mouse_position()
	if _debug_panel.visible and _debug_panel.get_global_rect().has_point(mouse):
		return true
	if _picker.visible and _picker.get_global_rect().has_point(mouse):
		return true
	return _tune_button.visible and _tune_button.get_global_rect().has_point(mouse)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo \
			and (key.physical_keycode == KEY_F1 or key.physical_keycode == KEY_QUOTELEFT):
		_toggle_debug_panel()
		get_viewport().set_input_as_handled()


# --- 충돌 --------------------------------------------------------------------

func _cell_of(x: float) -> int:
	return clampi(int(floor((x + tuning.field_width * 0.5) / GRID_CELL)) + 1, 0, _grid_cols - 1)


func _build_grid() -> void:
	for cell in _grid:
		cell.clear()
	var exs := enemies.xs
	for e in enemies.count:
		_grid[_cell_of(exs[e])].append(e)


## 탄환마다 이번 프레임 이동 선분과 겹치는 적 중 가장 앞(플레이어 쪽)의 적을 맞힌다.
func _resolve_bullet_hits() -> void:
	_build_grid()
	var exs := enemies.xs
	var ezs := enemies.zs
	var ehps := enemies.hps
	var etypes := enemies.types
	var eids := enemies.ids
	var b := 0
	while b < bullets.count:
		var br := bullets.radii[b]
		var reach := br + EnemyTypes.MAX_RADIUS
		var bx := bullets.xs[b]
		var z_new := bullets.zs[b]
		var z_old := bullets.prev_zs[b]
		var skip_id := bullets.last_hit[b]
		var best := -1
		var best_z := -INF
		for c in range(_cell_of(bx - reach), _cell_of(bx + reach) + 1):
			for e: int in _grid[c]:
				if ehps[e] <= 0.0 or eids[e] == skip_id:
					continue
				var er: float = EnemyTypes.RADIUS[etypes[e]]
				if absf(exs[e] - bx) > br + er:
					continue
				var ez := ezs[e]
				if ez < z_new - er or ez > z_old + er:
					continue
				if ez > best_z:
					best_z = ez
					best = e
		# 보급 상자도 같은 방식으로 판정하고, 적보다 앞에 있으면 상자를 맞힌다
		var hit_crate: SupplyCrate = null
		for crate in _crates:
			if crate.id == skip_id or absf(crate.position.x - bx) > br + crate.half_width:
				continue
			var cz := crate.position.z
			if cz < z_new - crate.half_depth or cz > z_old + crate.half_depth:
				continue
			if cz > best_z:
				best_z = cz
				hit_crate = crate
		var target_id := 0
		if hit_crate != null:
			target_id = hit_crate.id
			if hit_crate.hit():
				_open_crate(hit_crate)
		elif best >= 0:
			target_id = eids[best]
			if enemies.damage(best, bullets.damages[b]):
				_on_kill(etypes[best], exs[best], ezs[best])
			# damage()가 enemies.hps를 바꾸므로 지역 사본을 갱신한다.
			ehps = enemies.hps
		else:
			b += 1
			continue
		if bullets.pierce[b] > 0:
			bullets.consume_pierce(b, target_id)
			b += 1
		else:
			bullets.remove_at(b)
	enemies.remove_dead()


func _on_kill(t: int, x: float, z: float) -> void:
	kills += 1
	var kcal: int = EnemyTypes.KCAL[t]
	kcal_blocked += kcal
	var col: Color = EnemyTypes.COLOR[t]
	_popups.spawn(x, z, str(kcal), col.lerp(Color.WHITE, 0.35), 1.6 if t == EnemyTypes.PIZZA else 1.0)
	if t == EnemyTypes.PIZZA:
		_shake = maxf(_shake, 0.12)
	elif t == EnemyTypes.HOTDOG and _rng.randf() < tuning.power_drop_chance:
		_drop_item(Pickup.POWER, x, z)


## 방어선 통과(기획서 2.2)와 추적형 적의 플레이어 접촉(2.3)
func _resolve_enemy_reach() -> void:
	var px := player.position.x
	var e := enemies.count - 1
	while e >= 0:
		var t := enemies.types[e]
		var r: float = EnemyTypes.RADIUS[t]
		var z := enemies.zs[e]
		if EnemyTypes.TRACKING[t] \
				and absf(enemies.xs[e] - px) < tuning.contact_radius + r \
				and absf(z - tuning.player_z) < r + 0.35:
			if _log_stats:
				print("[eat] contact ", EnemyTypes.NAMES[t])
			_damage_line(tuning.contact_damage, enemies.xs[e], z)
			_stun_timer = tuning.contact_stun
			enemies.remove_at(e)
		elif z >= tuning.defense_z:
			if _log_stats:
				print("[eat] ", EnemyTypes.NAMES[t])
			_damage_line(EnemyTypes.LINE_DAMAGE[t], enemies.xs[e], tuning.defense_z - 0.5)
			enemies.remove_at(e)
		e -= 1


# --- 표시 --------------------------------------------------------------------

func _update_shake(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	var amp := _shake * 0.5
	camera.h_offset = _rng.randf_range(-amp, amp)
	camera.v_offset = _rng.randf_range(-amp, amp)


func _update_hud() -> void:
	# 칼로리 게이지는 먹은 양(base_hp - hp)이 차오르는 형태로 보여 준다
	_gauge.set_value(tuning.base_hp - hp, tuning.base_hp)
	var values := [
		stage_index + 1, StageTable.COUNT,
		clampi(wave_index + 1, 1, _wave_count()), _wave_count(),
		kills, _fmt_int(kcal_blocked),
		Weapons.NAMES[weapon], weapon_level, knife_level,
		enemies.count, bullets.count, Engine.get_frames_per_second(),
	]
	if _debug_panel != null and _debug_panel.visible:
		# 패널이 화면 오른쪽을 덮으므로 남은 왼쪽 폭에 맞게 줄을 나눈다
		stats_label.text = "Stage %d/%d\nWave %d/%d\nKills %d\nBlocked %s kcal\n%s Lv%d\nKnife Lv%d\nEnemies %d\nBullets %d  FPS %d" % values
	else:
		stats_label.text = "Stage %d / %d   Wave %d / %d\nKills %d   Blocked %s kcal\n%s Lv%d   Knife Lv%d\nEnemies %d  Bullets %d  FPS %d" % values
	var sub := ""
	match state:
		State.GAME_OVER:
			center_label.text = "TOO FULL!"
			sub = "Stage %d  -  Wave %d / %d\n\nR / Click to retry" % [stage_index + 1, wave_index + 1, _wave_count()]
		State.VICTORY:
			center_label.text = "GOAL WEIGHT!"
			sub = "All %d stages clear\n\nR / Click to play again" % StageTable.COUNT
		State.STAGE_CLEAR:
			center_label.text = "STAGE %d CLEAR!" % (stage_index + 1)
			sub = "Blocked %s kcal\nKcal %d / %d" % [_fmt_int(kcal_blocked), tuning.base_hp - hp, tuning.base_hp]
		State.WAVE_BREAK:
			if wave_index < 0:
				center_label.text = "STAGE %d\n%s" % [stage_index + 1, _stage.title]
				sub = "%s\n%d waves" % [_stage.note, _wave_count()]
				if _stage.boss:
					sub += "  -  Boss: coming soon"
			else:
				center_label.text = "WAVE %d / %d" % [wave_index + 2, _wave_count()]
		_:
			if _debug_paused:
				center_label.text = "PAUSED"
			else:
				center_label.text = "NOM NOM!" if _stun_timer > 0.0 else ""
	_banner_sub.text = sub


## 12345 -> "12,345"
func _fmt_int(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out


# --- 입력과 개발 도구 --------------------------------------------------------

func _register_input() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("restart", [KEY_R, KEY_SPACE])


func _add_key_action(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key as Key
		InputMap.action_add_event(action, ev)


func _parse_dev_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.substr(arg.find("=") + 1) if arg.contains("=") else ""
		if arg.begins_with("--stage="):
			_stage_arg = value.to_int()
		elif arg.begins_with("--wave-mult="):
			tuning.wave_size_mult = value.to_float()
		elif arg == "--autopilot":
			player.autopilot = true
		elif arg == "--one-stage":
			_one_stage = true
		elif arg == "--smart-pilot":
			player.autopilot = true
			_smart_pilot = true
		elif arg == "--god":
			_god = true
		elif arg == "--crate-now":
			_crate_now = true
		elif arg.begins_with("--weapon="):
			_weapon_arg = value.to_int()
		elif arg.begins_with("--level="):
			_level_arg = value.to_int()
		elif arg.begins_with("--knife="):
			_knife_arg = value.to_int()
		elif arg == "--unlock-all":
			_unlock_all = true
		elif arg == "--choice-now":
			_choice_now = true
		elif arg == "--debug-panel":
			_debug_open_at_start = true
		elif arg.begins_with("--debug-group="):
			_debug_open_at_start = true
			_debug_group_at_start = value
		elif arg == "--log-stats":
			_log_stats = true
		elif arg.begins_with("--stress="):
			_stress = value.to_int()
		elif arg.begins_with("--quit-after="):
			_quit_after = value.to_float()
		elif arg.begins_with("--screenshot="):
			_screenshot_path = value


func _update_dev(delta: float) -> void:
	if _log_stats:
		_stats_timer += delta
		if _stats_timer >= 1.0:
			_stats_timer -= 1.0
			print("[stats] t=%.1f fps=%d enemies=%d bullets=%d popups=%d hp=%d eaten=%d kills=%d stage=%d wave=%d state=%s" % [
				_elapsed, Engine.get_frames_per_second(), enemies.count, bullets.count, _popups.active,
				hp, eaten_total, kills, stage_index + 1, wave_index + 1, State.keys()[state],
			])
	if _quit_after > 0.0 and _elapsed >= _quit_after:
		_quit_after = -1.0
		if _screenshot_path != "":
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(_screenshot_path)
				print("[dev] screenshot saved: ", _screenshot_path)
		get_tree().quit()
