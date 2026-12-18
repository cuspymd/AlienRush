extends SceneTree
## 스테이지 진행, 칼로리 게이지, 처치 숫자, 탄환 궤적 자동 테스트.
## 실행: Godot --headless --path . -s res://tests/stage_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


## 현재 웨이브를 끝낸 것으로 만들고 한 프레임 진행
func _finish_wave(main: Node) -> void:
	main.to_spawn = 0
	main.enemies.clear()
	await process_frame


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var tuning: GameTuning = main.tuning

	print("[stage table]")
	_check(StageTable.STAGES.size() == StageTable.COUNT and StageTable.COUNT == 10, "10 stages")
	var ok_growth := true
	var prev_total := 0
	var prev_speed := 0.0
	for i in StageTable.COUNT:
		var st: Dictionary = StageTable.get_stage(i)
		var total := 0
		for w: int in st.waves:
			total += w
		if total <= prev_total or float(st.speed) < prev_speed:
			ok_growth = false
		prev_total = total
		prev_speed = st.speed
		print("       stage %d: %d enemies, %d waves, speed x%.2f" % [i + 1, total, (st.waves as Array).size(), st.speed])
	_check(ok_growth, "enemy count grows and speed never drops stage by stage")
	_check(float(StageTable.get_stage(0).donut) == 0.0 and float(StageTable.get_stage(0).pizza) == 0.0, "stage 1 is jelly only")

	print("[stage flow]")
	_check(main.stage_index == 0 and main.state == main.State.WAVE_BREAK and main.wave_index == -1, "game starts on the stage 1 banner")
	main._update_hud()
	_check((main.center_label as Label).text.contains("STAGE 1"), "banner shows STAGE 1")
	main._break_timer = 0.0
	await process_frame
	_check(main.state == main.State.PLAYING and main.wave_index == 0, "banner leads into wave 1")
	_check(main.to_spawn > 0 and main.to_spawn <= 60, "wave 1 size comes from the stage table")
	var waves: int = main._wave_count()
	for w in waves:
		await _finish_wave(main)
		if main.state == main.State.WAVE_BREAK:
			main._break_timer = 0.0
			await process_frame
	_check(main.state == main.State.STAGE_CLEAR, "last wave cleared -> STAGE_CLEAR")
	main._update_hud()
	_check((main.center_label as Label).text.contains("CLEAR"), "clear banner is shown")
	main._fire_rate_mult = 2.0
	main.hp = 3
	main._break_timer = 0.0
	await process_frame
	_check(main.stage_index == 1 and main.wave_index == -1, "stage 2 starts after the clear banner")
	_check(main.hp == tuning.base_hp and is_equal_approx(main._fire_rate_mult, 1.0), "hp and upgrades reset per stage")

	print("[game over -> retry]")
	main._break_timer = 0.0
	await process_frame
	main._damage_line(999, 0.0, 0.0)
	_check(main.state == main.State.GAME_OVER, "full gauge -> GAME_OVER")
	main._restart_after_end()
	_check(main.stage_index == 1 and main.hp == tuning.base_hp, "retry restarts the same stage")

	print("[victory]")
	main._begin_stage(StageTable.COUNT - 1)
	main._break_timer = 0.0
	await process_frame
	for w in main._wave_count():
		await _finish_wave(main)
		if main.state == main.State.WAVE_BREAK:
			main._break_timer = 0.0
			await process_frame
	_check(main.state == main.State.VICTORY, "clearing stage 10 -> VICTORY")
	tuning.start_stage = 3
	main._restart_after_end()
	_check(main.stage_index == 2, "new game after victory starts at start_stage")
	tuning.start_stage = 1

	print("[stage parameters]")
	main._begin_stage(9)
	_check(is_equal_approx(main._speed_mult(), 1.25), "stage 10 speed multiplier applies")
	tuning.enemy_speed_mult = 2.0
	_check(is_equal_approx(main._speed_mult(), 2.5), "global enemy_speed_mult stacks on stage speed")
	tuning.enemy_speed_mult = 1.0
	tuning.wave_size_mult = 0.5
	_check(main._wave_size(0) == 75, "wave_size_mult scales wave size (150 -> 75)")
	tuning.wave_size_mult = 1.0
	tuning.crate_count_add = 2
	main._begin_stage(0)
	_check(main._crate_thresholds.size() == 6, "crate_count_add adds crates (4 + 2)")
	tuning.crate_count_add = 0

	print("[kcal gauge]")
	main._begin_stage(0)
	main._damage_line(5, 0.0, 1.0)
	main._update_hud()
	var gauge: KcalGauge = main._gauge
	_check(gauge.eaten == 5 and gauge.max_value == 20, "gauge shows eaten kcal (5 / 20)")
	_check(gauge._bump > 0.0, "damage bumps the gauge")
	_check(gauge.fill_color(0.0).g > gauge.fill_color(1.0).g, "gauge turns from green to red")

	print("[kill popups]")
	main._begin_stage(0)
	main._break_timer = 0.0
	await process_frame
	main.enemies.clear()
	main.to_spawn = 0
	main.enemies.spawn(EnemyTypes.PIZZA, 0.0, -5.0)
	main.enemies.hps[0] = 0.5
	main.bullets.clear()
	main.bullets.spawn(0.0, -4.0, 0)
	main.bullets.advance(0.1, 30.0, -40.0)
	main._resolve_bullet_hits()
	_check(main.kills == 1 and main.kcal_blocked == 800, "pizza kill adds 800 kcal blocked")
	main._popups.update(0.01)
	_check(main._popups.active >= 1, "kill spawns a floating number")
	for i in 100:
		main._popups.spawn(0.0, 0.0, "x", Color.WHITE)
	main._popups.update(0.01)
	_check(main._popups.active <= KcalPopups.CAPACITY, "popup pool never grows past capacity")
	main._popups.update(1.0)
	_check(main._popups.active == 0, "popups fade out")
	_check(main._fmt_int(1234567) == "1,234,567" and main._fmt_int(80) == "80", "kcal numbers get thousands separators")

	print("[bullet trails]")
	main.bullets.clear()
	main.bullets.spawn(1.0, -0.6, 0)
	main.bullets.advance(0.5, 30.0, -40.0)
	main.bullets.render()
	var tbuf: PackedFloat32Array = main.bullets._trail_buffer
	_check(main.bullets._trail_mm.visible_instance_count == 1, "one trail per bullet")
	_check(is_equal_approx(tbuf[9], BulletPool.TRAIL_LENGTH), "trail length is capped")
	_check(is_equal_approx(tbuf[3], 1.0) and tbuf[11] > main.bullets.zs[0], "trail sits behind the bullet")

	print("RESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)
