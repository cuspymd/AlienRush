extends SceneTree
## 디버그 튜닝 패널 자동 테스트.
## 실행: Godot --headless --path . -s res://tests/debug_panel_test.gd

const TEST_SAVE := "user://tuning_test.tres"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var tuning: GameTuning = main.tuning
	var panel: DebugPanel = main._debug_panel
	panel.save_path = TEST_SAVE
	var rows: Dictionary = panel._rows

	print("[rows]")
	_check(rows.has("fire_rate") and rows.has("enemy_speed_mult") and rows.has("crate_hits"), "range rows are generated")
	_check(rows.has("wave_sizes") and rows.wave_sizes.has("edit"), "wave_sizes gets a text field")
	_check(not rows.has("field_width"), "field_width is read-only (no editable row)")

	print("[slider / spinbox]")
	rows.fire_rate.slider.value = 12.0
	_check(is_equal_approx(tuning.fire_rate, 12.0), "slider sets fire_rate")
	_check(is_equal_approx(rows.fire_rate.spin.value, 12.0), "slider updates spinbox")
	rows.fire_rate.spin.value = 7.5
	_check(is_equal_approx(tuning.fire_rate, 7.5), "spinbox sets fire_rate")
	_check(is_equal_approx(rows.fire_rate.slider.value, 7.5), "spinbox updates slider")
	rows.base_hp.spin.value = 33.0
	_check(tuning.base_hp == 33 and typeof(tuning.base_hp) == TYPE_INT, "int value stays int")
	_check(panel._is_changed("fire_rate") and not panel._is_changed("move_speed"), "changed values are detected")

	print("[wave_sizes]")
	panel._set_array("wave_sizes", "10, 20, x, 30")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "comma list is parsed, junk skipped")
	panel._set_array("wave_sizes", "abc")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "invalid input keeps previous value")

	print("[save / load / defaults]")
	panel._save()
	_check(FileAccess.file_exists(TEST_SAVE), "save writes a file")
	panel._reset_defaults()
	_check(is_equal_approx(tuning.fire_rate, 6.0) and tuning.base_hp == 20, "defaults restore values")
	_check(tuning.wave_sizes == PackedInt32Array([60, 100, 150]), "defaults restore wave_sizes")
	_check(is_equal_approx(rows.fire_rate.slider.value, 6.0), "defaults refresh the UI")
	panel._load()
	_check(is_equal_approx(tuning.fire_rate, 7.5) and tuning.base_hp == 33, "load restores saved values")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "load restores wave_sizes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[live effect]")
	panel._reset_defaults()
	main._start_game()
	main._debug_paused = true
	var before: float = main.enemies.zs[0] if main.enemies.count > 0 else 0.0
	for i in 10:
		await process_frame
	_check(main.enemies.count == 0 or is_equal_approx(main.enemies.zs[0], before), "pause stops the simulation")
	main._debug_paused = false
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.JELLY, 0.0, -20.0)
	rows.enemy_speed_mult.slider.value = 2.0
	main.enemies.advance(1.0, 0.0, 0.0, tuning.enemy_speed_mult)
	_check(is_equal_approx(main.enemies.zs[0], -16.0), "enemy_speed_mult doubles advance speed")
	rows.enemy_hp_mult.slider.value = 3.0
	main._spawn_burst(1)
	_check(is_equal_approx(main.enemies.hps[main.enemies.count - 1], 3.0), "enemy_hp_mult applies to new spawns")

	print("RESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)
