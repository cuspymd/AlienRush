extends Node3D
## 게임 루프: 웨이브 스폰, 자동 사격, 충돌 판정, 방어선 HP, 승패.
##
## 개발용 명령줄 인자 (-- 뒤에 붙인다):
##   --autopilot          플레이어 자동 좌우 이동
##   --stress=N           시작 시 젤리 외계인 N마리 추가 스폰 (성능 측정)
##   --god                방어선 HP 감소 없음
##   --log-stats          1초마다 FPS와 개체 수 출력
##   --quit-after=SEC     SEC초 후 종료
##   --screenshot=PATH    종료 직전 화면을 PNG로 저장 (--quit-after와 함께)

enum State { PLAYING, WAVE_BREAK, GAME_OVER, VICTORY }

const GRID_CELL := 1.0

@export var tuning: GameTuning

var state := State.PLAYING
var hp := 0
var wave_index := 0
var to_spawn := 0
var kills := 0

var _spawn_timer := 0.0
var _fire_timer := 0.0
var _stun_timer := 0.0
var _break_timer := 0.0
var _shake := 0.0
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()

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
	for c in _grid_cols:
		_grid.append([])
	_start_game()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_dev(delta)
	_update_shake(delta)

	if state == State.GAME_OVER or state == State.VICTORY:
		if Input.is_action_just_pressed("restart"):
			_start_game()
	else:
		player.update_move(delta)
		if state == State.PLAYING:
			_update_spawning(delta)
		_update_firing(delta)
		bullets.advance(delta, tuning.bullet_speed, tuning.spawn_z - 3.0)
		enemies.advance(delta, player.position.x, tuning.move_speed * tuning.tracking_lateral_ratio)
		_resolve_bullet_hits()
		_resolve_enemy_reach()
		_update_wave_state(delta)

	enemies.render(_elapsed)
	bullets.render()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if state != State.GAME_OVER and state != State.VICTORY:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_start_game()


# --- 게임 흐름 ---------------------------------------------------------------

func _start_game() -> void:
	enemies.clear()
	bullets.clear()
	hp = tuning.base_hp
	kills = 0
	wave_index = 0
	_stun_timer = 0.0
	_fire_timer = 0.0
	player.position.x = 0.0
	_begin_wave()
	var half := tuning.field_width * 0.5 - 0.4
	for i in _stress:
		enemies.spawn(EnemyTypes.JELLY, _rng.randf_range(-half, half), _rng.randf_range(tuning.spawn_z, -8.0))


func _begin_wave() -> void:
	state = State.PLAYING
	to_spawn = tuning.wave_sizes[wave_index]
	_spawn_timer = 0.0


func _update_wave_state(delta: float) -> void:
	match state:
		State.PLAYING:
			if to_spawn == 0 and enemies.count == 0:
				if wave_index + 1 < tuning.wave_sizes.size():
					state = State.WAVE_BREAK
					_break_timer = tuning.wave_break
				else:
					state = State.VICTORY
		State.WAVE_BREAK:
			_break_timer -= delta
			if _break_timer <= 0.0:
				wave_index += 1
				_begin_wave()


func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	var half := tuning.field_width * 0.5
	while to_spawn > 0 and _spawn_timer <= 0.0:
		_spawn_timer += tuning.spawn_interval
		var n := mini(to_spawn, _rng.randi_range(tuning.cluster_min, tuning.cluster_max))
		var cx := _rng.randf_range(-half + 0.8, half - 0.8)
		for i in n:
			var x := clampf(cx + _rng.randf_range(-0.9, 0.9), -half + 0.4, half - 0.4)
			var z := tuning.spawn_z - _rng.randf_range(0.0, 1.5)
			enemies.spawn(_pick_type(), x, z)
		to_spawn -= n


func _pick_type() -> int:
	var r := _rng.randf()
	if r < tuning.tracking_ratio:
		return EnemyTypes.SPEED
	if r < tuning.tracking_ratio + tuning.shield_ratio:
		return EnemyTypes.SHIELD
	return EnemyTypes.JELLY


func _update_firing(delta: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer -= delta
		return
	var interval := 1.0 / tuning.fire_rate
	_fire_timer = maxf(_fire_timer - delta, -interval)
	while _fire_timer <= 0.0:
		_fire_timer += interval
		bullets.spawn(player.position.x, tuning.player_z + tuning.muzzle_offset_z, tuning.bullet_pierce)


func _damage_line(amount: int) -> void:
	_shake = 0.3
	if _god:
		return
	hp = maxi(hp - amount, 0)
	if hp == 0:
		state = State.GAME_OVER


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
	var br := tuning.bullet_radius
	var reach := br + EnemyTypes.MAX_RADIUS
	var b := 0
	while b < bullets.count:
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
		if best < 0:
			b += 1
			continue
		if enemies.damage(best, tuning.bullet_damage):
			kills += 1
		# damage()가 enemies.hps를 바꾸므로 지역 사본을 갱신한다.
		ehps = enemies.hps
		if bullets.pierce[b] > 0:
			bullets.consume_pierce(b, eids[best])
			b += 1
		else:
			bullets.remove_at(b)
	enemies.remove_dead()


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
			_damage_line(tuning.contact_damage)
			_stun_timer = tuning.contact_stun
			enemies.remove_at(e)
		elif z >= tuning.defense_z:
			_damage_line(EnemyTypes.LINE_DAMAGE[t])
			enemies.remove_at(e)
		e -= 1


# --- 표시 --------------------------------------------------------------------

func _update_shake(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	var amp := _shake * 0.5
	camera.h_offset = _rng.randf_range(-amp, amp)
	camera.v_offset = _rng.randf_range(-amp, amp)


func _update_hud() -> void:
	stats_label.text = "HP %d / %d\nWave %d / %d   Kills %d\nEnemies %d  Bullets %d  FPS %d" % [
		hp, tuning.base_hp,
		wave_index + 1, tuning.wave_sizes.size(), kills,
		enemies.count, bullets.count, Engine.get_frames_per_second(),
	]
	match state:
		State.GAME_OVER:
			center_label.text = "GAME OVER\n\nR / Click to restart"
		State.VICTORY:
			center_label.text = "STAGE CLEAR\n\nR / Click to restart"
		State.WAVE_BREAK:
			center_label.text = "WAVE %d" % (wave_index + 2)
		_:
			center_label.text = "JAMMED!" if _stun_timer > 0.0 else ""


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
		if arg == "--autopilot":
			player.autopilot = true
		elif arg == "--god":
			_god = true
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
			print("[stats] t=%.1f fps=%d enemies=%d bullets=%d hp=%d kills=%d wave=%d state=%s" % [
				_elapsed, Engine.get_frames_per_second(), enemies.count, bullets.count,
				hp, kills, wave_index + 1, State.keys()[state],
			])
	if _quit_after > 0.0 and _elapsed >= _quit_after:
		_quit_after = -1.0
		if _screenshot_path != "":
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(_screenshot_path)
				print("[dev] screenshot saved: ", _screenshot_path)
		get_tree().quit()
