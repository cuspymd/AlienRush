extends Node3D
## 게임 루프: 웨이브 스폰, 자동 사격, 충돌 판정, 방어선 HP, 승패.
##
## 개발용 명령줄 인자 (-- 뒤에 붙인다):
##   --autopilot          플레이어 자동 좌우 이동
##   --stress=N           시작 시 젤리 N개 추가 스폰 (성능 측정)
##   --god                방어선 HP 감소 없음
##   --log-stats          1초마다 FPS와 개체 수 출력
##   --quit-after=SEC     SEC초 후 종료
##   --screenshot=PATH    종료 직전 화면을 PNG로 저장 (--quit-after와 함께)
##   --crate-now          시작하자마자 중앙에 샐러드 박스 하나 스폰
##   --hold-choice        autopilot이어도 보상을 자동 선택하지 않음 (선택 화면 캡처용)
##   --debug-panel        디버그 튜닝 패널을 연 상태로 시작
##   --debug-group=NAME   튜닝 패널을 열고 NAME 그룹을 펼친 상태로 시작
##
## 디버그 튜닝 패널: F1 또는 ` 키, 또는 화면 오른쪽 위 TUNE 버튼.

enum State { PLAYING, WAVE_BREAK, CHOOSING, GAME_OVER, VICTORY }
enum Reward { HEAL, FIRE_RATE, MULTI_SHOT, PIERCE }

const GRID_CELL := 1.0
const UPGRADE_POOL := [Reward.FIRE_RATE, Reward.MULTI_SHOT, Reward.PIERCE]
const AUTO_CHOOSE_DELAY := 0.6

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

# 보급 상자
var _crates: Array[SupplyCrate] = []
var _crate_thresholds := PackedInt32Array()
var _next_crate := 0
var _spawned_total := 0
var _crate_id := 0

# 임시 강화 (스테이지 시작 시 초기화)
var _fire_rate_mult := 1.0
var _extra_shots := 0
var _extra_pierce := 0

# 보상 선택
var _choices: Array[int] = []
var _resume_state := State.PLAYING
var _choice_timer := 0.0
var _choice_ui: Control
var _choice_buttons: Array[Button] = []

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
var _hold_choice := false

# 디버그 튜닝 패널
var _debug_panel: DebugPanel
var _tune_button: Button
var _debug_paused := false
var _debug_open_at_start := false
var _debug_group_at_start := ""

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
	_build_choice_ui()
	_build_debug_panel()
	_start_game()


func _process(delta: float) -> void:
	_elapsed += delta
	_update_dev(delta)
	_update_shake(delta)

	if state == State.GAME_OVER or state == State.VICTORY:
		if Input.is_action_just_pressed("restart"):
			_start_game()
	elif state == State.CHOOSING:
		_update_choosing(delta)
	elif _debug_paused:
		pass
	else:
		player.autopilot_target = _crates[0].position.x if not _crates.is_empty() else null
		player.pointer_blocked = _is_pointer_over_debug_ui()
		player.keyboard_blocked = get_viewport().gui_get_focus_owner() is LineEdit
		player.update_move(delta)
		if state == State.PLAYING:
			_update_spawning(delta)
		_update_firing(delta)
		bullets.advance(delta, tuning.bullet_speed, tuning.spawn_z - 3.0)
		enemies.advance(delta, player.position.x, tuning.move_speed * tuning.tracking_lateral_ratio, tuning.enemy_speed_mult)
		_update_crates(delta)
		_resolve_bullet_hits()
		_resolve_enemy_reach()
		_update_wave_state(delta)

	enemies.render(_elapsed)
	bullets.render()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.CHOOSING:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			var index := key.physical_keycode - KEY_1
			if index >= 0 and index < _choices.size():
				_apply_choice(index)
		return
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
	_fire_rate_mult = 1.0
	_extra_shots = 0
	_extra_pierce = 0
	_reset_crates()
	_hide_choice()
	_begin_wave()
	if _crate_now:
		_spawn_crate(0.0, -12.0)
	_spawn_burst(_stress)


## 웨이브와 별개로 젤리 n마리를 필드 위쪽에 흩뿌린다 (성능 측정, 디버그용)
func _spawn_burst(n: int) -> void:
	var half := tuning.field_width * 0.5 - 0.4
	for i in n:
		enemies.spawn(EnemyTypes.JELLY, _rng.randf_range(-half, half), _rng.randf_range(tuning.spawn_z, -8.0), tuning.enemy_hp_mult)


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
			enemies.spawn(_pick_type(), x, z, tuning.enemy_hp_mult)
		to_spawn -= n
		_spawned_total += n
		while _next_crate < _crate_thresholds.size() and _spawned_total >= _crate_thresholds[_next_crate]:
			_next_crate += 1
			_spawn_crate(_rng.randf_range(-half + 0.8, half - 0.8), tuning.spawn_z)


func _pick_type() -> int:
	var r := _rng.randf()
	if r < tuning.tracking_ratio:
		return EnemyTypes.DONUT
	if r < tuning.tracking_ratio + tuning.pizza_ratio:
		return EnemyTypes.PIZZA
	return EnemyTypes.JELLY


func _update_firing(delta: float) -> void:
	if _stun_timer > 0.0:
		_stun_timer -= delta
		return
	var interval := 1.0 / (tuning.fire_rate * _fire_rate_mult)
	var shots := 1 + _extra_shots
	var pierce := tuning.bullet_pierce + _extra_pierce
	var half := tuning.field_width * 0.5
	var z := tuning.player_z + tuning.muzzle_offset_z
	_fire_timer = maxf(_fire_timer - delta, -interval)
	while _fire_timer <= 0.0:
		_fire_timer += interval
		# 여러 발이면 플레이어 중심으로 나란히 쏜다
		for s in shots:
			var offset := (float(s) - float(shots - 1) * 0.5) * tuning.multishot_spacing
			bullets.spawn(clampf(player.position.x + offset, -half, half), z, pierce)


func _damage_line(amount: int) -> void:
	_shake = 0.3
	if _god:
		return
	hp = maxi(hp - amount, 0)
	if hp == 0:
		state = State.GAME_OVER
		_hide_choice()


# --- 보급 상자 (기획서 2.4) ---------------------------------------------------

func _reset_crates() -> void:
	for crate in _crates:
		crate.queue_free()
	_crates.clear()
	_spawned_total = 0
	_next_crate = 0
	# 스테이지 전체 적 수를 (상자 수 + 1)등분한 지점마다 상자를 낸다
	var total := 0
	for size in tuning.wave_sizes:
		total += size
	_crate_thresholds = PackedInt32Array()
	for k in tuning.crates_per_stage:
		_crate_thresholds.append(int(total * (k + 1) / float(tuning.crates_per_stage + 1)))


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


func _open_crate(crate: SupplyCrate) -> void:
	_crates.erase(crate)
	crate.queue_free()
	print("[crate] opened")
	_show_choice()


# --- 보상 선택 ---------------------------------------------------------------
# 선택 화면이 떠 있는 동안 게임 시뮬레이션은 멈춘다.

var _pending_choices := 0


func _build_choice_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_choice_ui = dim

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)

	var title := Label.new()
	title.text = "SALAD BOX!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	box.add_child(title)

	for i in 3:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(560, 110)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 34)
		btn.pressed.connect(_apply_choice.bind(i))
		box.add_child(btn)
		_choice_buttons.append(btn)

	$HUD.add_child(dim)
	dim.visible = false


func _show_choice() -> void:
	if state == State.CHOOSING:
		# 같은 프레임에 상자 두 개가 열린 경우 다음 선택으로 미룬다
		_pending_choices += 1
		return
	# HP 회복은 항상, 나머지 두 칸은 강화 풀에서 무작위로 고른다
	var pool := UPGRADE_POOL.duplicate()
	pool.shuffle()
	_choices = [Reward.HEAL, pool[0], pool[1]]
	for i in _choice_buttons.size():
		_choice_buttons[i].text = "%d.  %s" % [i + 1, _reward_text(_choices[i])]
	_resume_state = state
	state = State.CHOOSING
	_choice_timer = 0.0
	_choice_ui.visible = true


func _hide_choice() -> void:
	_pending_choices = 0
	if _choice_ui != null:
		_choice_ui.visible = false


func _reward_text(reward: int) -> String:
	match reward:
		Reward.HEAL:
			return "Workout: Kcal -%d   (%d / %d)" % [tuning.crate_heal, tuning.base_hp - hp, tuning.base_hp]
		Reward.FIRE_RATE:
			return "Fire rate +%d%%" % roundi((tuning.upgrade_fire_rate_mult - 1.0) * 100.0)
		Reward.MULTI_SHOT:
			return "Bullets +1   (%d -> %d)" % [1 + _extra_shots, 2 + _extra_shots]
		Reward.PIERCE:
			return "Pierce +1   (%d -> %d)" % [tuning.bullet_pierce + _extra_pierce, tuning.bullet_pierce + _extra_pierce + 1]
	return "?"


func _apply_choice(index: int) -> void:
	if state != State.CHOOSING or index < 0 or index >= _choices.size():
		return
	var reward := _choices[index]
	match reward:
		Reward.HEAL:
			hp = mini(hp + tuning.crate_heal, tuning.base_hp)
		Reward.FIRE_RATE:
			_fire_rate_mult *= tuning.upgrade_fire_rate_mult
		Reward.MULTI_SHOT:
			_extra_shots += 1
		Reward.PIERCE:
			_extra_pierce += 1
	print("[choice] ", Reward.keys()[reward])
	var pending := _pending_choices
	_hide_choice()
	state = _resume_state
	if pending > 0:
		_show_choice()
		_pending_choices = pending - 1


# --- 디버그 튜닝 패널 ---------------------------------------------------------

func _build_debug_panel() -> void:
	_debug_panel = DebugPanel.new()
	$HUD.add_child(_debug_panel)
	_debug_panel.setup(tuning)
	_debug_panel.add_toggle("Pause", func(on: bool) -> void: _debug_paused = on)
	_debug_panel.add_button("Restart", _start_game)
	_debug_panel.add_button("Crate", func() -> void: _spawn_crate(player.position.x, -14.0))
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
	stats_label.offset_right = (screen_w - DebugPanel.PANEL_WIDTH - 12.0) if open else screen_w - 20.0
	stats_label.offset_bottom = 230.0 if open else 160.0
	stats_label.add_theme_font_size_override("font_size", 24 if open else 28)
	# 가운데 안내 문구(GAME OVER 등)도 패널에 가리지 않게 남은 영역 가운데로 옮긴다
	center_label.offset_right = free_right
	center_label.add_theme_font_size_override("font_size", 40 if open else 56)


func _is_pointer_over_debug_ui() -> bool:
	var mouse := get_viewport().get_mouse_position()
	if _debug_panel.visible and _debug_panel.get_global_rect().has_point(mouse):
		return true
	return _tune_button.visible and _tune_button.get_global_rect().has_point(mouse)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo \
			and (key.physical_keycode == KEY_F1 or key.physical_keycode == KEY_QUOTELEFT):
		_toggle_debug_panel()
		get_viewport().set_input_as_handled()


func _update_choosing(delta: float) -> void:
	if player.autopilot and not _hold_choice:
		_choice_timer += delta
		if _choice_timer >= AUTO_CHOOSE_DELAY:
			_apply_choice(_rng.randi_range(0, _choices.size() - 1))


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
			if enemies.damage(best, tuning.bullet_damage):
				kills += 1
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
	var values := [
		# 칼로리 게이지는 먹은 양(base_hp - hp)이 차오르는 형태로 보여 준다
		tuning.base_hp - hp, tuning.base_hp,
		wave_index + 1, tuning.wave_sizes.size(), kills,
		_fire_rate_mult, 1 + _extra_shots, tuning.bullet_pierce + _extra_pierce,
		enemies.count, bullets.count, Engine.get_frames_per_second(),
	]
	if _debug_panel != null and _debug_panel.visible:
		# 패널이 화면 오른쪽을 덮으므로 남은 왼쪽 폭에 맞게 줄을 나눈다
		stats_label.text = "Kcal %d/%d\nWave %d/%d  Kills %d\nFire x%.2f\nShots %d  Pierce %d\nEnemies %d\nBullets %d  FPS %d" % values
	else:
		stats_label.text = "Kcal %d / %d\nWave %d / %d   Kills %d\nFire x%.2f  Shots %d  Pierce %d\nEnemies %d  Bullets %d  FPS %d" % values
	match state:
		State.GAME_OVER:
			center_label.text = "TOO FULL!\n\nR / Click to restart"
		State.VICTORY:
			center_label.text = "GOAL WEIGHT!\n\nR / Click to restart"
		State.WAVE_BREAK:
			center_label.text = "WAVE %d" % (wave_index + 2)
		State.CHOOSING:
			center_label.text = ""
		_:
			if _debug_paused:
				center_label.text = "PAUSED"
			else:
				center_label.text = "NOM NOM!" if _stun_timer > 0.0 else ""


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
		elif arg == "--crate-now":
			_crate_now = true
		elif arg == "--hold-choice":
			_hold_choice = true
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
